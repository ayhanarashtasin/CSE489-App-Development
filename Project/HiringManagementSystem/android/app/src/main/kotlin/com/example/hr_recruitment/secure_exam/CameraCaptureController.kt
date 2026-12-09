package com.example.hr_recruitment.secure_exam

import android.content.Context
import android.os.SystemClock
import android.util.Size
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Single-owner AndroidX CameraX front-camera analysis controller (A028).
 *
 * Uses STRATEGY_KEEP_ONLY_LATEST, 2 fps analysis throttling, off-main-thread
 * executor, and guarantees ImageProxy.close() in finally. Runs only in
 * disclosed foreground preflight or active exam; unbinds immediately on stop.
 */
class CameraCaptureController(
    private val context: Context,
) {
    data class FrameHealthSample(
        val elapsedMs: Long,
        val meanLuma: Double,
        val lumaVariance: Double,
        val possiblyObstructed: Boolean,
    )

    private var cameraProvider: ProcessCameraProvider? = null
    private var executor: ExecutorService? = null
    private val running = AtomicBoolean(false)
    private var lastSampledAtMs: Long = 0L
    private var sessionStartMs: Long = 0L

    fun start(
        lifecycleOwner: LifecycleOwner,
        onFrameSample: (FrameHealthSample) -> Unit,
        onError: (String) -> Unit,
    ) {
        if (running.getAndSet(true)) return
        sessionStartMs = SystemClock.elapsedRealtime()
        lastSampledAtMs = 0L
        val analysisExecutor = Executors.newSingleThreadExecutor()
        executor = analysisExecutor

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

                @Suppress("DEPRECATION")
                val analysis = ImageAnalysis.Builder()
                    .setTargetResolution(Size(640, 480))
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()

                analysis.setAnalyzer(analysisExecutor) { imageProxy ->
                    try {
                        if (!running.get()) return@setAnalyzer
                        val now = SystemClock.elapsedRealtime()
                        // Throttle analysis to ~2 fps (500 ms interval).
                        if (now - lastSampledAtMs < 500L) return@setAnalyzer
                        lastSampledAtMs = now

                        val sample = computeLumaHealth(
                            imageProxy = imageProxy,
                            elapsedMs = now - sessionStartMs,
                        )
                        onFrameSample(sample)
                    } finally {
                        // Always release ImageProxy to prevent CameraX pipeline stalls.
                        imageProxy.close()
                    }
                }

                provider.unbindAll()
                provider.bindToLifecycle(lifecycleOwner, selector, analysis)
            } catch (e: Exception) {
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
            // Safe idempotent cleanup.
        }
        cameraProvider = null
        executor?.shutdownNow()
        executor = null
    }

    /**
     * Computes sampled Y-plane brightness mean & variance without allocating bitmaps.
     * Used strictly as a low-light / lens-obstruction health heuristic.
     */
    private fun computeLumaHealth(
        imageProxy: ImageProxy,
        elapsedMs: Long,
    ): FrameHealthSample {
        val plane = imageProxy.planes.firstOrNull()
            ?: return FrameHealthSample(elapsedMs, 128.0, 100.0, false)
        val buffer = plane.buffer
        val length = buffer.remaining()
        if (length <= 0) {
            return FrameHealthSample(elapsedMs, 0.0, 0.0, true)
        }
        // Strided sampling (every 64th byte) keeps CPU usage negligible.
        val step = 64
        var count = 0
        var sum = 0.0
        var sumSq = 0.0
        var i = 0
        while (i < length) {
            val luma = (buffer.get(i).toInt() and 0xFF).toDouble()
            sum += luma
            sumSq += luma * luma
            count++
            i += step
        }
        val mean = if (count > 0) sum / count else 0.0
        val variance = if (count > 0) (sumSq / count) - (mean * mean) else 0.0
        val obstructed = mean < 15.0 && variance < 25.0
        return FrameHealthSample(
            elapsedMs = elapsedMs,
            meanLuma = mean,
            lumaVariance = variance,
            possiblyObstructed = obstructed,
        )
    }
}
