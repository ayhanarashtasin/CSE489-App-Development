package com.example.hr_recruitment.secure_exam

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.os.SystemClock
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.security.MessageDigest
import kotlin.math.ceil
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min

/**
 * Pure-Kotlin YOLOX-Nano (Megvii 0.1.1rc0, Apache-2.0) postprocessor (decisions D030, D035).
 *
 * One forward pass scores COCO `person` (class 0) and `cell phone` (class 67).
 * Scores are `objectness x class probability`; the exported graph already applies
 * the sigmoids, but box offsets are raw grid values decoded here.
 */
object YoloxDecoder {
    const val INPUT_SIZE = 416
    const val NUM_ANCHORS = 3549
    const val CHANNELS = 85
    const val NUM_CLASSES = 80
    const val PERSON_CLASS_ID = 0
    const val CELL_PHONE_CLASS_ID = 67
    const val MAX_BOXES_PER_CLASS = 8
    const val MODEL_ASSET_PATH = "models/yolox_nano.onnx"
    const val MODEL_VERSION = "yolox-nano-0.1.1rc0"

    /** Decode and temporal rule set version (D035); travels with every model event. */
    const val RULES_VERSION = "rules-v2"
    const val EVENT_MODEL_VERSION = "$MODEL_VERSION+$RULES_VERSION"
    const val EXPECTED_SHA256 =
        "c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d"

    /**
     * Per-frame score thresholds. Calibrated offline on 793 COCO val2017 images
     * (held out from YOLOX training) with the app's exact letterbox (D035):
     * phone >= 0.20 finds 77% of large and 56% of medium phones at a 1.0%
     * phone-free false-image rate; a second person must score >= 0.50 and
     * nested boxes are merged, which cuts false multi-person frames from
     * 5.8% to 2.6% on single-person images.
     */
    data class Thresholds(
        /** Anyone at or above this score counts as present (no-person rule). */
        val personPresence: Float = 0.30f,
        /** Persons at or above this score (and min area) count toward multi-person rules. */
        val personCounted: Float = 0.50f,
        /** Counted persons must cover at least this fraction of the frame. */
        val personMinAreaFraction: Float = 0.005f,
        /** Phone hit (only when `cell phone` is the top class at that anchor). */
        val phone: Float = 0.20f,
        val nmsIou: Float = 0.45f,
        /** Suppress a box when this fraction of the smaller box lies inside a stronger box. */
        val containment: Float = 0.80f,
    )

    val DEFAULT_THRESHOLDS = Thresholds()

    data class DetectionBox(
        val classId: Int,
        val confidence: Float,
        val left: Float,
        val top: Float,
        val right: Float,
        val bottom: Float,
    ) {
        val area: Float get() = max(0f, right - left) * max(0f, bottom - top)

        fun toMap(): Map<String, Double> = mapOf(
            "left" to left.toDouble(),
            "top" to top.toDouble(),
            "right" to right.toDouble(),
            "bottom" to bottom.toDouble(),
            "confidence" to confidence.toDouble(),
        )
    }

    data class VisionResult(
        /** Persons at or above the presence threshold after suppression, strongest first. */
        val persons: List<DetectionBox>,
        /** Persons confident and large enough to count toward multi-person rules. */
        val countedPersons: List<DetectionBox>,
        /** Phones after class-wise suppression, strongest first. */
        val phones: List<DetectionBox>,
        val inferenceMs: Long,
    ) {
        val personPresent: Boolean get() = persons.isNotEmpty()

        /** People counted for policy rules: at least 1 whenever anyone is present. */
        val personCount: Int
            get() = when {
                countedPersons.isNotEmpty() -> countedPersons.size
                persons.isNotEmpty() -> 1
                else -> 0
            }

        val topPersonConfidence: Double? get() = persons.firstOrNull()?.confidence?.toDouble()

        /** Score of the weakest of the two strongest counted people, null if fewer than 2. */
        val secondPersonConfidence: Double?
            get() = countedPersons.getOrNull(1)?.confidence?.toDouble()

        val phoneCount: Int get() = phones.size
        val bestPhone: DetectionBox? get() = phones.firstOrNull()

        /** Boxes to draw on multi-person evidence. */
        val personBoxes: List<DetectionBox>
            get() = if (countedPersons.size >= 2) countedPersons else persons

        companion object {
            fun empty(inferenceMs: Long = 0L) = VisionResult(emptyList(), emptyList(), emptyList(), inferenceMs)
        }
    }

    // Precomputed stride grids for 416x416: 52x52 (s=8), 26x26 (s=16), 13x13 (s=32) = 3549 anchors.
    private val gridX = IntArray(NUM_ANCHORS)
    private val gridY = IntArray(NUM_ANCHORS)
    private val strides = IntArray(NUM_ANCHORS)

    init {
        var idx = 0
        for (stride in intArrayOf(8, 16, 32)) {
            val gridSize = INPUT_SIZE / stride
            for (y in 0 until gridSize) {
                for (x in 0 until gridSize) {
                    gridX[idx] = x
                    gridY[idx] = y
                    strides[idx] = stride
                    idx++
                }
            }
        }
    }

    /**
     * Converts ARGB_8888 pixels into NCHW `[1, 3, size, size]` raw BGR `[0..255]`,
     * the Megvii YOLOX `0.1.1rc0` (non-legacy) contract. Verified offline: the
     * legacy RGB/ImageNet-normalized input yields zero detections with this model.
     */
    fun fillBgr255Input(argbPixels: IntArray, dst: FloatArray, size: Int = INPUT_SIZE) {
        val plane = size * size
        for (i in 0 until plane) {
            val px = argbPixels[i]
            dst[i] = (px and 0xFF).toFloat()
            dst[plane + i] = ((px shr 8) and 0xFF).toFloat()
            dst[2 * plane + i] = ((px shr 16) and 0xFF).toFloat()
        }
    }

    /**
     * Decodes raw `[1, 3549, 85]` YOLOX output into upright-frame pixel boxes
     * (Megvii `demo_postprocess`): cx = (raw_cx + gridX) * stride,
     * w = exp(raw_w) * stride, score(c) = obj * cls[c].
     */
    fun decode(
        rawOutput: FloatArray,
        ratio: Float,
        origWidth: Int,
        origHeight: Int,
        thresholds: Thresholds = DEFAULT_THRESHOLDS,
        inferenceMs: Long = 0L,
    ): VisionResult {
        if (rawOutput.size < NUM_ANCHORS * CHANNELS || ratio <= 0f || origWidth <= 0 || origHeight <= 0) {
            return VisionResult.empty(inferenceMs)
        }
        val minScore = min(thresholds.personPresence, thresholds.phone)
        val personCandidates = ArrayList<DetectionBox>(16)
        val phoneCandidates = ArrayList<DetectionBox>(8)
        val maxX = origWidth.toFloat()
        val maxY = origHeight.toFloat()

        for (i in 0 until NUM_ANCHORS) {
            val base = i * CHANNELS
            val obj = rawOutput[base + 4]
            // score = obj * cls <= obj, so anchors below the lowest threshold cannot qualify.
            if (obj < minScore) continue

            val personScore = obj * rawOutput[base + 5 + PERSON_CLASS_ID]
            val phoneScore = obj * rawOutput[base + 5 + CELL_PHONE_CLASS_ID]
            val wantPerson = personScore >= thresholds.personPresence
            val wantPhone = phoneScore >= thresholds.phone && isTopClass(rawOutput, base, CELL_PHONE_CLASS_ID)
            if (!wantPerson && !wantPhone) continue

            val stride = strides[i].toFloat()
            val cx = (rawOutput[base] + gridX[i]) * stride
            val cy = (rawOutput[base + 1] + gridY[i]) * stride
            val w = exp(rawOutput[base + 2].coerceIn(-10f, 10f)) * stride
            val h = exp(rawOutput[base + 3].coerceIn(-10f, 10f)) * stride

            val left = ((cx - w / 2f) / ratio).coerceIn(0f, maxX)
            val top = ((cy - h / 2f) / ratio).coerceIn(0f, maxY)
            val right = ((cx + w / 2f) / ratio).coerceIn(0f, maxX)
            val bottom = ((cy + h / 2f) / ratio).coerceIn(0f, maxY)
            if (right <= left || bottom <= top) continue

            if (wantPerson) {
                personCandidates.add(DetectionBox(PERSON_CLASS_ID, personScore, left, top, right, bottom))
            }
            if (wantPhone) {
                phoneCandidates.add(DetectionBox(CELL_PHONE_CLASS_ID, phoneScore, left, top, right, bottom))
            }
        }

        val persons = suppress(personCandidates, thresholds.nmsIou, thresholds.containment)
        val minArea = thresholds.personMinAreaFraction * maxX * maxY
        val counted = persons.filter { it.confidence >= thresholds.personCounted && it.area >= minArea }
        val phones = suppress(phoneCandidates, thresholds.nmsIou, thresholds.containment)
        return VisionResult(
            persons = persons,
            countedPersons = counted,
            phones = phones,
            inferenceMs = inferenceMs,
        )
    }

    /**
     * Highest-class-wins guard: the `cell phone` class must beat every other COCO
     * class at this anchor, so remotes or books whose top class is not a phone
     * never count. The offline sweep showed this costs no phone recall.
     */
    private fun isTopClass(raw: FloatArray, base: Int, classId: Int): Boolean {
        val target = raw[base + 5 + classId]
        for (c in 0 until NUM_CLASSES) {
            if (c != classId && raw[base + 5 + c] >= target) return false
        }
        return true
    }

    /** Greedy NMS plus containment suppression, strongest first, capped per class. */
    fun suppress(
        boxes: List<DetectionBox>,
        iouThreshold: Float,
        containmentThreshold: Float,
    ): List<DetectionBox> {
        if (boxes.isEmpty()) return emptyList()
        val sorted = boxes.sortedByDescending { it.confidence }
        val kept = ArrayList<DetectionBox>(min(sorted.size, MAX_BOXES_PER_CLASS))
        for (candidate in sorted) {
            var suppressed = false
            for (chosen in kept) {
                if (overlaps(candidate, chosen, iouThreshold, containmentThreshold)) {
                    suppressed = true
                    break
                }
            }
            if (!suppressed) {
                kept.add(candidate)
                if (kept.size >= MAX_BOXES_PER_CLASS) break
            }
        }
        return kept
    }

    private fun overlaps(a: DetectionBox, b: DetectionBox, iouThreshold: Float, containmentThreshold: Float): Boolean {
        val x1 = max(a.left, b.left)
        val y1 = max(a.top, b.top)
        val x2 = min(a.right, b.right)
        val y2 = min(a.bottom, b.bottom)
        val inter = max(0f, x2 - x1) * max(0f, y2 - y1)
        if (inter <= 0f) return false
        val areaA = a.area
        val areaB = b.area
        val union = areaA + areaB - inter
        if (union > 0f && inter / union > iouThreshold) return true
        val smaller = min(areaA, areaB)
        return smaller > 0f && inter / smaller > containmentThreshold
    }
}

/**
 * ONNX Runtime Android wrapper for the verified YOLOX-Nano asset.
 *
 * Per frame it performs exactly one filtered matrix draw (rotate + mirror +
 * bilinear scale) into a reused 416x416 letterbox, fills a reused direct input
 * buffer, and runs into a pinned direct output buffer, so steady-state frames
 * allocate no bitmaps, tensors or 1.2 MB output arrays (D035).
 */
class OnnxVisionDetector(
    private val context: Context,
) : AutoCloseable {

    /** Letterbox geometry and health statistics for the last prepared frame. */
    data class PreparedFrame(
        val ratio: Float,
        val uprightWidth: Int,
        val uprightHeight: Int,
        val meanLuma: Double,
        val lumaVariance: Double,
        val preprocessNanos: Long,
    )

    /** Session configuration; the benchmark compares variants on-device. */
    data class RuntimeConfig(
        val useXnnpack: Boolean,
        val threads: Int,
        val allowSpinning: Boolean = false,
    ) {
        val label: String get() = (if (useXnnpack) "xnnpack" else "cpu") + "-t$threads" + if (allowSpinning) "-spin" else ""
    }

    private val lock = Any()
    private var env: OrtEnvironment? = null
    private var session: OrtSession? = null
    private var inputTensor: OnnxTensor? = null
    private var outputTensor: OnnxTensor? = null
    private var inputName: String = "images"
    private var outputName: String = "output"

    @Volatile
    var runtimeLabel: String = "uninitialized"
        private set

    private val size = YoloxDecoder.INPUT_SIZE
    private val letterboxBitmap: Bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
    private val letterboxCanvas = Canvas(letterboxBitmap)
    private val filterPaint = Paint(Paint.FILTER_BITMAP_FLAG)
    private val drawMatrix = Matrix()
    private val pixelBuffer = IntArray(size * size)
    private val floatInput = FloatArray(3 * size * size)
    private val inputBuffer: FloatBuffer = ByteBuffer
        .allocateDirect(4 * 3 * size * size)
        .order(ByteOrder.nativeOrder())
        .asFloatBuffer()
    private val outputBuffer: FloatBuffer = ByteBuffer
        .allocateDirect(4 * YoloxDecoder.NUM_ANCHORS * YoloxDecoder.CHANNELS)
        .order(ByteOrder.nativeOrder())
        .asFloatBuffer()
    private val rawOutput = FloatArray(YoloxDecoder.NUM_ANCHORS * YoloxDecoder.CHANNELS)
    private var lastPrepared: PreparedFrame? = null

    val isReady: Boolean
        get() = synchronized(lock) { session != null }

    fun initialize(config: RuntimeConfig = defaultRuntimeConfig()): Boolean = synchronized(lock) {
        if (session != null) return true
        try {
            val bytes = context.assets.open(YoloxDecoder.MODEL_ASSET_PATH).use { it.readBytes() }
            if (sha256Hex(bytes) != YoloxDecoder.EXPECTED_SHA256) {
                runtimeLabel = "checksum_mismatch"
                return false
            }
            val ortEnv = OrtEnvironment.getEnvironment()
            val (ortSession, label) = createSession(ortEnv, bytes, config)
            env = ortEnv
            session = ortSession
            runtimeLabel = label
            inputName = ortSession.inputNames.firstOrNull() ?: "images"
            outputName = ortSession.outputNames.firstOrNull() ?: "output"
            inputTensor = OnnxTensor.createTensor(
                ortEnv,
                inputBuffer,
                longArrayOf(1L, 3L, size.toLong(), size.toLong()),
            )
            outputTensor = OnnxTensor.createTensor(
                ortEnv,
                outputBuffer,
                longArrayOf(1L, YoloxDecoder.NUM_ANCHORS.toLong(), YoloxDecoder.CHANNELS.toLong()),
            )
            warmUpLocked()
            true
        } catch (_: Throwable) {
            closeLocked()
            runtimeLabel = "init_failed"
            false
        }
    }

    /**
     * Draws [source] (sensor orientation) upright, optionally mirrored, into the
     * top-left 416x416 letterbox padded with gray 114 and measures luma health.
     * Works before the model is ready so obstruction health is always available.
     */
    fun prepareFrame(source: Bitmap, rotationDegrees: Int, mirror: Boolean): PreparedFrame = synchronized(lock) {
        val started = SystemClock.elapsedRealtimeNanos()
        val rotation = ((rotationDegrees % 360) + 360) % 360
        val swap = rotation == 90 || rotation == 270
        val uprightW = if (swap) source.height else source.width
        val uprightH = if (swap) source.width else source.height
        val ratio = min(size.toFloat() / uprightW.toFloat(), size.toFloat() / uprightH.toFloat())

        drawMatrix.reset()
        drawMatrix.postTranslate(-source.width / 2f, -source.height / 2f)
        if (rotation != 0) drawMatrix.postRotate(rotation.toFloat())
        if (mirror) drawMatrix.postScale(-1f, 1f)
        drawMatrix.postScale(ratio, ratio)
        drawMatrix.postTranslate(uprightW * ratio / 2f, uprightH * ratio / 2f)

        letterboxCanvas.drawColor(PAD_COLOR)
        // Bilinear filtering: the old null-Paint draw sampled nearest-neighbour,
        // which lost 8-10 points of medium/large phone recall offline (D035).
        letterboxCanvas.drawBitmap(source, drawMatrix, filterPaint)
        letterboxBitmap.getPixels(pixelBuffer, 0, size, 0, 0, size, size)

        val drawW = ceil(uprightW * ratio).toInt().coerceIn(1, size)
        val drawH = ceil(uprightH * ratio).toInt().coerceIn(1, size)
        var sum = 0L
        var sumSq = 0L
        var count = 0
        var y = 0
        while (y < drawH) {
            val row = y * size
            var x = 0
            while (x < drawW) {
                val px = pixelBuffer[row + x]
                val luma = (77 * ((px shr 16) and 0xFF) + 150 * ((px shr 8) and 0xFF) + 29 * (px and 0xFF)) shr 8
                sum += luma
                sumSq += luma.toLong() * luma
                count++
                x += LUMA_SAMPLE_STEP
            }
            y += LUMA_SAMPLE_STEP
        }
        val mean = if (count > 0) sum.toDouble() / count else 0.0
        val variance = if (count > 0) (sumSq.toDouble() / count) - mean * mean else 0.0
        val prepared = PreparedFrame(
            ratio = ratio,
            uprightWidth = uprightW,
            uprightHeight = uprightH,
            meanLuma = mean,
            lumaVariance = max(0.0, variance),
            preprocessNanos = SystemClock.elapsedRealtimeNanos() - started,
        )
        lastPrepared = prepared
        prepared
    }

    /** Runs the model on the frame last passed to [prepareFrame]; null if unavailable. */
    fun detect(
        frame: PreparedFrame,
        thresholds: YoloxDecoder.Thresholds = YoloxDecoder.DEFAULT_THRESHOLDS,
    ): YoloxDecoder.VisionResult? = synchronized(lock) {
        val ortSession = session ?: return null
        val inTensor = inputTensor ?: return null
        val outTensor = outputTensor ?: return null
        if (lastPrepared !== frame) return null
        val started = SystemClock.elapsedRealtime()
        try {
            YoloxDecoder.fillBgr255Input(pixelBuffer, floatInput, size)
            inputBuffer.rewind()
            inputBuffer.put(floatInput)
            inputBuffer.rewind()
            // Pinned output: ONNX Runtime writes straight into outputBuffer and the
            // Result does not own (or close) the pinned tensor.
            ortSession.run(mapOf(inputName to inTensor), mapOf(outputName to outTensor)).close()
            outputBuffer.rewind()
            outputBuffer.get(rawOutput)
            outputBuffer.rewind()
        } catch (_: Throwable) {
            return null
        }
        val elapsed = SystemClock.elapsedRealtime() - started
        YoloxDecoder.decode(
            rawOutput = rawOutput,
            ratio = frame.ratio,
            origWidth = frame.uprightWidth,
            origHeight = frame.uprightHeight,
            thresholds = thresholds,
            inferenceMs = elapsed,
        )
    }

    override fun close() = synchronized(lock) { closeLocked() }

    private fun warmUpLocked() {
        val ortSession = session ?: return
        val inTensor = inputTensor ?: return
        val outTensor = outputTensor ?: return
        // First runs pay one-time kernel packing; do it now, not on the first exam frame.
        floatInput.fill(PAD_GRAY.toFloat())
        inputBuffer.rewind()
        inputBuffer.put(floatInput)
        inputBuffer.rewind()
        repeat(2) {
            ortSession.run(mapOf(inputName to inTensor), mapOf(outputName to outTensor)).close()
        }
        outputBuffer.rewind()
    }

    private fun closeLocked() {
        try {
            session?.close()
        } catch (_: Exception) {
        }
        session = null
        try {
            inputTensor?.close()
        } catch (_: Exception) {
        }
        inputTensor = null
        try {
            outputTensor?.close()
        } catch (_: Exception) {
        }
        outputTensor = null
        lastPrepared = null
    }

    companion object {
        const val PAD_GRAY = 114
        private val PAD_COLOR = Color.rgb(PAD_GRAY, PAD_GRAY, PAD_GRAY)
        private const val LUMA_SAMPLE_STEP = 4

        /**
         * Default: ONNX Runtime CPU provider with up to 4 threads and no spin-waiting
         * between frames. On the Pixel 6 Pro benchmark (workflow.md, D035) 4 threads
         * cut inference from 425 to 266 ms versus 2, spinning only added p95 jitter,
         * and XNNPACK was slower (354 ms) because YOLOX's SiLU chain splits it into
         * many partitions.
         */
        fun defaultRuntimeConfig(): RuntimeConfig {
            val cores = Runtime.getRuntime().availableProcessors()
            return RuntimeConfig(useXnnpack = false, threads = (cores / 2).coerceIn(1, 4))
        }

        /** Creates a session for [config]; falls back to the CPU provider if XNNPACK fails. */
        fun createSession(
            env: OrtEnvironment,
            modelBytes: ByteArray,
            config: RuntimeConfig,
        ): Pair<OrtSession, String> {
            if (config.useXnnpack) {
                try {
                    OrtSession.SessionOptions().use { opts ->
                        opts.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
                        // XNNPACK runs its own pool; ORT's pool only covers leftover nodes.
                        opts.setIntraOpNumThreads(1)
                        if (!config.allowSpinning) opts.addConfigEntry("session.intra_op.allow_spinning", "0")
                        opts.addXnnpack(mapOf("intra_op_num_threads" to config.threads.toString()))
                        return env.createSession(modelBytes, opts) to config.label
                    }
                } catch (_: Throwable) {
                    // Provider unavailable on this build/device: fall through to CPU.
                }
            }
            val cpuConfig = config.copy(useXnnpack = false)
            OrtSession.SessionOptions().use { opts ->
                opts.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
                opts.setIntraOpNumThreads(cpuConfig.threads)
                if (!cpuConfig.allowSpinning) opts.addConfigEntry("session.intra_op.allow_spinning", "0")
                return env.createSession(modelBytes, opts) to cpuConfig.label
            }
        }

        fun sha256Hex(bytes: ByteArray): String {
            val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
            val sb = StringBuilder(digest.size * 2)
            for (b in digest) sb.append(String.format("%02x", b))
            return sb.toString()
        }
    }
}
