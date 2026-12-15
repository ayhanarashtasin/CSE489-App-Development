package com.example.hr_recruitment.secure_exam

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import android.util.Size
import android.view.Surface
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.roundToLong

/**
 * Single-owner CameraX front-camera Preview + ImageAnalysis controller
 * (A028 / D030 / D031 / D035).
 *
 * Frames stay YUV_420_888 so skipped frames cost nothing; only sampled frames
 * are converted (CameraX's native `toBitmap()`, recycled right after use), and
 * [OnnxVisionDetector.prepareFrame] rotates, mirrors and scales them in a
 * single filtered draw. Sampling is adaptive:
 * [FrameScheduler] runs about 4 fps at rest, bursts to about 8 fps while a
 * phone or second person awaits confirmation, never exceeds a CPU duty budget
 * and slows down when Android reports thermal pressure. ImageProxy is always
 * closed in `finally`.
 */
class CameraCaptureController(
    private val context: Context,
) {
    data class FrameAnalysisResult(
        val elapsedMs: Long,
        val meanLuma: Double,
        val lumaVariance: Double,
        val possiblyObstructed: Boolean,
        val vision: YoloxDecoder.VisionResult?,
        /** Conversion + preprocessing + inference time for this frame. */
        val processingMs: Double = 0.0,
    )

    /**
     * Builds an upright, mirrored copy of the analyzed frame for evidence.
     * Valid only during the frame callback; the caller owns (and recycles) the bitmap.
     */
    fun interface FrameSnapshotProvider {
        fun createUprightBitmap(): Bitmap?
    }

    private var cameraProvider: ProcessCameraProvider? = null
    private var executor: ExecutorService? = null
    private val running = AtomicBoolean(false)
    private var sessionStartMs: Long = 0L
    private val scheduler = FrameScheduler()
    private val perf = VisionPerfStats()
    private var thermalListener: PowerManager.OnThermalStatusChangedListener? = null

    /** Rolling pipeline statistics for health reporting (no image content). */
    fun perfSnapshot(): Map<String, Any?> = perf.snapshot(scheduler)

    fun start(
        lifecycleOwner: LifecycleOwner,
        previewSurface: Surface? = null,
        detector: OnnxVisionDetector? = null,
        sessionStartMs: Long = SystemClock.elapsedRealtime(),
        onFrameAnalyzed: (FrameAnalysisResult, FrameSnapshotProvider) -> Unit,
        onError: (String) -> Unit,
    ) {
        if (running.getAndSet(true)) return
        this.sessionStartMs = sessionStartMs
        scheduler.reset()
        perf.reset()
        val analysisExecutor = Executors.newSingleThreadExecutor { r ->
            Thread(r, "hr-secure-vision").apply { priority = Thread.NORM_PRIORITY }
        }
        executor = analysisExecutor
        registerThermalListener()

        val future = ProcessCameraProvider.getInstance(context)
        future.addListener({
            if (!running.get()) {
                return@addListener
            }
            try {
                val provider = future.get()
                cameraProvider = provider
                val selector = CameraSelector.DEFAULT_FRONT_CAMERA
                if (!provider.hasCamera(selector)) {
                    running.set(false)
                    onError("Front camera unavailable on this device.")
                    return@addListener
                }

                val resolutionSelector = ResolutionSelector.Builder()
                    .setAspectRatioStrategy(AspectRatioStrategy.RATIO_4_3_FALLBACK_AUTO_STRATEGY)
                    .setResolutionStrategy(
                        ResolutionStrategy(
                            Size(640, 480),
                            ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER,
                        ),
                    )
                    .build()
                val useCases = mutableListOf<androidx.camera.core.UseCase>()

                if (previewSurface != null && previewSurface.isValid) {
                    val preview = Preview.Builder().setResolutionSelector(resolutionSelector).build()
                    val mainExecutor = ContextCompat.getMainExecutor(context)
                    preview.setSurfaceProvider { request ->
                        if (previewSurface.isValid) {
                            request.provideSurface(previewSurface, mainExecutor) {}
                        } else {
                            request.willNotProvideSurface()
                        }
                    }
                    useCases += preview
                }

                // YUV output: an RGBA output format would make CameraX convert all
                // ~30 frames/s, including the ones the scheduler skips.
                val analysis = ImageAnalysis.Builder()
                    .setResolutionSelector(resolutionSelector)
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()

                analysis.setAnalyzer(analysisExecutor) { imageProxy ->
                    analyzeFrame(imageProxy, detector, onFrameAnalyzed)
                }
                useCases += analysis

                provider.unbindAll()
                provider.bindToLifecycle(lifecycleOwner, selector, *useCases.toTypedArray())
            } catch (_: Exception) {
                running.set(false)
                onError("CameraX initialization failed.")
            }
        }, ContextCompat.getMainExecutor(context))
    }

    fun stop() {
        running.set(false)
        try {
            cameraProvider?.unbindAll()
        } catch (_: Exception) {
        }
        cameraProvider = null
        executor?.shutdownNow()
        executor = null
        unregisterThermalListener()
    }

    private fun analyzeFrame(
        imageProxy: ImageProxy,
        detector: OnnxVisionDetector?,
        onFrameAnalyzed: (FrameAnalysisResult, FrameSnapshotProvider) -> Unit,
    ) {
        var ownedBitmap: Bitmap? = null
        try {
            if (!running.get()) return
            val now = SystemClock.elapsedRealtime()
            if (!scheduler.shouldSample(now)) {
                perf.onSkipped()
                return
            }
            val started = SystemClock.elapsedRealtimeNanos()
            // Native YUV->ARGB conversion for sampled frames only; recycled in finally.
            val source = imageProxy.toBitmap().also { ownedBitmap = it }
            val rotation = imageProxy.imageInfo.rotationDegrees

            var vision: YoloxDecoder.VisionResult? = null
            var meanLuma = 128.0
            var variance = 100.0
            var obstructed = false
            var preprocessNanos = 0L
            if (detector != null) {
                val prepared = detector.prepareFrame(source, rotation, mirror = true)
                preprocessNanos = prepared.preprocessNanos
                meanLuma = prepared.meanLuma
                variance = prepared.lumaVariance
                obstructed = isObstructed(meanLuma, variance)
                if (!obstructed && detector.isReady) {
                    vision = detector.detect(prepared)
                }
            }

            val totalNanos = SystemClock.elapsedRealtimeNanos() - started
            val wantsBurst = vision != null && (vision.phoneCount > 0 || vision.countedPersons.size >= 2)
            scheduler.onFrameProcessed(now, totalNanos / 1_000_000.0, wantsBurst)
            perf.onAnalyzed(now, totalNanos, preprocessNanos, vision?.inferenceMs, obstructed)

            val snapshotProvider = FrameSnapshotProvider {
                try {
                    createUprightBitmap(source, rotation)
                } catch (_: Throwable) {
                    null
                }
            }
            onFrameAnalyzed(
                FrameAnalysisResult(
                    elapsedMs = now - sessionStartMs,
                    meanLuma = meanLuma,
                    lumaVariance = variance,
                    possiblyObstructed = obstructed,
                    vision = vision,
                    processingMs = totalNanos / 1_000_000.0,
                ),
                snapshotProvider,
            )
            perf.maybeLog(now, scheduler, detector?.runtimeLabel)
        } catch (_: Exception) {
            // Ignore transient single-frame conversion errors.
        } finally {
            ownedBitmap?.recycle()
            imageProxy.close()
        }
    }

    private fun createUprightBitmap(source: Bitmap, rotationDegrees: Int): Bitmap {
        val matrix = Matrix().apply {
            if (rotationDegrees != 0) postRotate(rotationDegrees.toFloat())
            // Mirror front-camera image so evidence matches the natural selfie view.
            postScale(-1f, 1f)
        }
        return Bitmap.createBitmap(source, 0, 0, source.width, source.height, matrix, true)
    }

    private fun registerThermalListener() {
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return
        try {
            scheduler.thermalStatus = pm.currentThermalStatus
            val listener = PowerManager.OnThermalStatusChangedListener { status ->
                scheduler.thermalStatus = status
            }
            pm.addThermalStatusListener(ContextCompat.getMainExecutor(context), listener)
            thermalListener = listener
        } catch (_: Exception) {
        }
    }

    private fun unregisterThermalListener() {
        val listener = thermalListener ?: return
        thermalListener = null
        try {
            (context.getSystemService(Context.POWER_SERVICE) as? PowerManager)
                ?.removeThermalStatusListener(listener)
        } catch (_: Exception) {
        }
    }

    companion object {
        const val PERF_LOG_TAG = "HrProctorBench"

        /** Dark-lens heuristic (unchanged thresholds): mean luma < 15 with almost no variance. */
        fun isObstructed(meanLuma: Double, variance: Double): Boolean = meanLuma < 15.0 && variance < 25.0
    }
}

/**
 * Pure-Kotlin adaptive frame sampler (D035).
 *
 * Interval = max(target, duty budget), where target is 250 ms at rest, 125 ms
 * for 2 s after a phone/extra-person frame, 500/1,000 ms under moderate/severe
 * thermal status, and the duty budget keeps analysis below ~40% (rest) or
 * ~80% (burst) of wall time on slow CPUs. Never slower than 1 fps.
 */
class FrameScheduler(
    private val idleIntervalMs: Long = 250L,
    private val burstIntervalMs: Long = 125L,
    private val burstHoldMs: Long = 2_000L,
    private val maxIntervalMs: Long = 1_000L,
) {
    @Volatile
    var thermalStatus: Int = 0

    private var lastSampledAtMs: Long = Long.MIN_VALUE
    private var burstUntilMs: Long = Long.MIN_VALUE

    @Volatile
    private var processingEmaMs: Double = 0.0

    fun reset() {
        lastSampledAtMs = Long.MIN_VALUE
        burstUntilMs = Long.MIN_VALUE
        processingEmaMs = 0.0
    }

    fun shouldSample(nowMs: Long): Boolean {
        if (lastSampledAtMs == Long.MIN_VALUE || nowMs - lastSampledAtMs >= currentIntervalMs(nowMs)) {
            lastSampledAtMs = nowMs
            return true
        }
        return false
    }

    fun onFrameProcessed(nowMs: Long, processingMs: Double, wantsBurst: Boolean) {
        processingEmaMs = if (processingEmaMs <= 0.0) processingMs else processingEmaMs * 0.8 + processingMs * 0.2
        if (wantsBurst) burstUntilMs = nowMs + burstHoldMs
    }

    fun isBursting(nowMs: Long): Boolean = nowMs < burstUntilMs

    fun processingEmaMs(): Double = processingEmaMs

    fun currentIntervalMs(nowMs: Long): Long {
        val thermal = thermalStatus
        val burst = isBursting(nowMs) && thermal < THERMAL_STATUS_MODERATE
        val target = when {
            thermal >= THERMAL_STATUS_SEVERE -> 1_000L
            thermal >= THERMAL_STATUS_MODERATE -> 500L
            burst -> burstIntervalMs
            else -> idleIntervalMs
        }
        val budget = (processingEmaMs * if (burst) 1.25 else 2.5).roundToLong()
        return max(target, budget).coerceAtMost(maxIntervalMs)
    }

    companion object {
        // android.os.PowerManager.THERMAL_STATUS_MODERATE / _SEVERE (API 29).
        const val THERMAL_STATUS_MODERATE = 2
        const val THERMAL_STATUS_SEVERE = 3
    }
}

/** Rolling timing statistics for the vision pipeline; numbers only, never pixels. */
class VisionPerfStats(private val capacity: Int = 64) {
    private val lock = Any()
    private val totalMs = DoubleArray(capacity)
    private val inferMs = DoubleArray(capacity)
    private val prepMs = DoubleArray(capacity)
    private val stampMs = LongArray(capacity)
    private var next = 0
    private var filled = 0
    private var analyzed = 0L
    private var skipped = 0L
    private var obstructedFrames = 0L
    private var lastLogMs = 0L

    fun reset() = synchronized(lock) {
        next = 0
        filled = 0
        analyzed = 0L
        skipped = 0L
        obstructedFrames = 0L
        lastLogMs = 0L
    }

    fun onSkipped() = synchronized(lock) { skipped++ }

    fun onAnalyzed(nowMs: Long, totalNanos: Long, prepNanos: Long, inferenceMs: Long?, obstructed: Boolean) =
        synchronized(lock) {
            analyzed++
            if (obstructed) obstructedFrames++
            totalMs[next] = totalNanos / 1_000_000.0
            prepMs[next] = prepNanos / 1_000_000.0
            inferMs[next] = inferenceMs?.toDouble() ?: -1.0
            stampMs[next] = nowMs
            next = (next + 1) % capacity
            if (filled < capacity) filled++
        }

    fun snapshot(scheduler: FrameScheduler? = null): Map<String, Any?> = synchronized(lock) {
        val totals = totalMs.copyOf(filled).sorted()
        val infers = inferMs.copyOf(filled).filter { it >= 0 }.sorted()
        val preps = prepMs.copyOf(filled).sorted()
        val fps = if (filled >= 2) {
            val newest = stampMs[(next - 1 + capacity) % capacity]
            val oldest = stampMs[if (filled < capacity) 0 else next]
            if (newest > oldest) (filled - 1) * 1000.0 / (newest - oldest) else 0.0
        } else {
            0.0
        }
        mapOf(
            "framesAnalyzed" to analyzed,
            "framesSkipped" to skipped,
            "framesObstructed" to obstructedFrames,
            "analysisFps" to round1(fps),
            "totalMsP50" to round1(percentile(totals, 0.50)),
            "totalMsP95" to round1(percentile(totals, 0.95)),
            "preprocessMsP50" to round1(percentile(preps, 0.50)),
            "inferenceMsP50" to round1(percentile(infers, 0.50)),
            "inferenceMsP95" to round1(percentile(infers, 0.95)),
            "processingEmaMs" to round1(scheduler?.processingEmaMs() ?: 0.0),
            "thermalStatus" to (scheduler?.thermalStatus ?: 0),
        )
    }

    /** Debug-only summary every 5 s: `adb shell setprop log.tag.HrProctorBench DEBUG`. */
    fun maybeLog(nowMs: Long, scheduler: FrameScheduler, runtimeLabel: String?) {
        if (!Log.isLoggable(CameraCaptureController.PERF_LOG_TAG, Log.DEBUG)) return
        val due = synchronized(lock) {
            if (nowMs - lastLogMs >= 5_000L) {
                lastLogMs = nowMs
                true
            } else {
                false
            }
        }
        if (!due) return
        val s = snapshot(scheduler)
        Log.d(
            CameraCaptureController.PERF_LOG_TAG,
            "live runtime=$runtimeLabel fps=${s["analysisFps"]} total_p50=${s["totalMsP50"]}ms " +
                "total_p95=${s["totalMsP95"]}ms prep_p50=${s["preprocessMsP50"]}ms " +
                "infer_p50=${s["inferenceMsP50"]}ms infer_p95=${s["inferenceMsP95"]}ms " +
                "analyzed=${s["framesAnalyzed"]} skipped=${s["framesSkipped"]} " +
                "burst=${scheduler.isBursting(nowMs)} thermal=${scheduler.thermalStatus}",
        )
    }

    companion object {
        fun percentile(sorted: List<Double>, q: Double): Double {
            if (sorted.isEmpty()) return 0.0
            val idx = ((sorted.size - 1) * q).toInt().coerceIn(0, sorted.size - 1)
            return sorted[idx]
        }

        private fun round1(v: Double): Double = Math.round(v * 10.0) / 10.0
    }
}
