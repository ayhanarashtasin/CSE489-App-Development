package com.example.hr_recruitment.secure_exam

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Rect
import android.os.Build
import android.os.SystemClock
import android.util.Log
import java.nio.FloatBuffer
import kotlin.math.min

/**
 * Developer-only on-device benchmark for the vision pipeline (A037 / D035).
 *
 * Runs only when `adb shell setprop log.tag.HrProctorBenchRun DEBUG` is set
 * before app start; keep the app in the foreground with the screen on, or
 * Android confines it to the little cores. Uses a synthetic 640x480 frame (no
 * camera, no personal data) and logs timing numbers under `HrProctorBench` for:
 *  - `legacy-cpu-t2`: the pre-D035 per-frame path (rotated bitmap copy,
 *    nearest-neighbour letterbox, heap tensor and new output array per frame);
 *  - the current pipeline on each candidate ONNX Runtime configuration.
 * Frames are paced 100 ms apart to resemble burst sampling. YUV conversion
 * (done by CameraX) is excluded from both paths.
 */
object VisionBenchmark {
    /** Property tag that enables a benchmark run at app start. */
    const val RUN_TAG = "HrProctorBenchRun"
    private const val TAG = CameraCaptureController.PERF_LOG_TAG
    private const val WARMUP = 5
    private const val ITERATIONS = 40
    private const val PACING_MS = 100L

    fun run(context: Context) {
        try {
            val cores = Runtime.getRuntime().availableProcessors()
            val soc = if (Build.VERSION.SDK_INT >= 31) Build.SOC_MODEL else "n/a"
            Log.d(TAG, "bench start model=${Build.MODEL} soc=$soc sdk=${Build.VERSION.SDK_INT} cores=$cores")
            val source = syntheticFrame()
            benchLegacy(context, source)
            val configs = listOf(
                OnnxVisionDetector.RuntimeConfig(useXnnpack = false, threads = 2),
                OnnxVisionDetector.RuntimeConfig(useXnnpack = false, threads = 4),
                OnnxVisionDetector.RuntimeConfig(useXnnpack = false, threads = 4, allowSpinning = true),
                OnnxVisionDetector.RuntimeConfig(useXnnpack = true, threads = 2),
                OnnxVisionDetector.RuntimeConfig(useXnnpack = true, threads = 4),
                OnnxVisionDetector.defaultRuntimeConfig(),
            )
            for (config in configs) benchCurrent(context, source, config)
            Log.d(TAG, "bench done")
        } catch (t: Throwable) {
            Log.d(TAG, "bench failed: ${t.javaClass.simpleName}")
        }
    }

    private fun benchCurrent(context: Context, source: Bitmap, config: OnnxVisionDetector.RuntimeConfig) {
        val detector = OnnxVisionDetector(context)
        val createStart = SystemClock.elapsedRealtime()
        if (!detector.initialize(config)) {
            Log.d(TAG, "bench config=${config.label} init failed")
            return
        }
        val createMs = SystemClock.elapsedRealtime() - createStart
        val prep = DoubleArray(ITERATIONS)
        val infer = DoubleArray(ITERATIONS)
        val total = DoubleArray(ITERATIONS)
        repeat(WARMUP + ITERATIONS) { i ->
            val t0 = SystemClock.elapsedRealtimeNanos()
            val frame = detector.prepareFrame(source, 270, mirror = true)
            val t1 = SystemClock.elapsedRealtimeNanos()
            detector.detect(frame)
            val t2 = SystemClock.elapsedRealtimeNanos()
            if (i >= WARMUP) {
                prep[i - WARMUP] = (t1 - t0) / 1e6
                infer[i - WARMUP] = (t2 - t1) / 1e6
                total[i - WARMUP] = (t2 - t0) / 1e6
            }
            SystemClock.sleep(PACING_MS)
        }
        detector.close()
        log("${config.label} (resolved ${detector.runtimeLabel})", createMs, prep, infer, total)
    }

    private fun benchLegacy(context: Context, source: Bitmap) {
        val bytes = context.assets.open(YoloxDecoder.MODEL_ASSET_PATH).use { it.readBytes() }
        val env = OrtEnvironment.getEnvironment()
        val createStart = SystemClock.elapsedRealtime()
        val (session, _) = OnnxVisionDetector.createSession(
            env,
            bytes,
            OnnxVisionDetector.RuntimeConfig(useXnnpack = false, threads = 2, allowSpinning = true),
        )
        val createMs = SystemClock.elapsedRealtime() - createStart
        val size = YoloxDecoder.INPUT_SIZE
        val letterbox = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(letterbox)
        val pixels = IntArray(size * size)
        val floats = FloatArray(3 * size * size)
        val shape = longArrayOf(1L, 3L, size.toLong(), size.toLong())
        val inputName = session.inputNames.first()
        val prep = DoubleArray(ITERATIONS)
        val infer = DoubleArray(ITERATIONS)
        val total = DoubleArray(ITERATIONS)
        repeat(WARMUP + ITERATIONS) { i ->
            val t0 = SystemClock.elapsedRealtimeNanos()
            val upright = Bitmap.createBitmap(
                source,
                0,
                0,
                source.width,
                source.height,
                Matrix().apply {
                    postRotate(270f)
                    postScale(-1f, 1f)
                },
                false,
            )
            val ratio = min(size.toFloat() / upright.width, size.toFloat() / upright.height)
            val drawW = (upright.width * ratio).toInt().coerceIn(1, size)
            val drawH = (upright.height * ratio).toInt().coerceIn(1, size)
            canvas.drawColor(Color.rgb(114, 114, 114))
            canvas.drawBitmap(upright, Rect(0, 0, upright.width, upright.height), Rect(0, 0, drawW, drawH), null)
            letterbox.getPixels(pixels, 0, size, 0, 0, size, size)
            YoloxDecoder.fillBgr255Input(pixels, floats, size)
            val t1 = SystemClock.elapsedRealtimeNanos()
            val tensor = OnnxTensor.createTensor(env, FloatBuffer.wrap(floats), shape)
            val result = session.run(mapOf(inputName to tensor))
            val out = (result[0] as OnnxTensor).floatBuffer
            val flat = FloatArray(out.remaining())
            out.get(flat)
            YoloxDecoder.decode(flat, ratio, upright.width, upright.height)
            result.close()
            tensor.close()
            upright.recycle()
            val t2 = SystemClock.elapsedRealtimeNanos()
            if (i >= WARMUP) {
                prep[i - WARMUP] = (t1 - t0) / 1e6
                infer[i - WARMUP] = (t2 - t1) / 1e6
                total[i - WARMUP] = (t2 - t0) / 1e6
            }
            SystemClock.sleep(PACING_MS)
        }
        session.close()
        log("legacy-cpu-t2", createMs, prep, infer, total)
    }

    private fun log(label: String, createMs: Long, prep: DoubleArray, infer: DoubleArray, total: DoubleArray) {
        fun p(a: DoubleArray, q: Double): String {
            val s = a.sorted()
            return "%.1f".format(VisionPerfStats.percentile(s, q))
        }
        Log.d(
            TAG,
            "bench config=$label create=${createMs}ms prep_p50=${p(prep, 0.5)} prep_p95=${p(prep, 0.95)} " +
                "infer_p50=${p(infer, 0.5)} infer_p95=${p(infer, 0.95)} total_p50=${p(total, 0.5)} " +
                "total_p95=${p(total, 0.95)} n=${total.size}",
        )
    }

    /** Deterministic synthetic 640x480 frame with gradients and blocks (no real imagery). */
    private fun syntheticFrame(): Bitmap {
        val bmp = Bitmap.createBitmap(640, 480, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val paint = Paint()
        for (y in 0 until 480 step 8) {
            paint.color = Color.rgb((y * 255) / 480, 90, 255 - (y * 255) / 480)
            canvas.drawRect(0f, y.toFloat(), 640f, (y + 8).toFloat(), paint)
        }
        paint.color = Color.rgb(30, 30, 30)
        canvas.drawRect(380f, 120f, 470f, 300f, paint)
        paint.color = Color.rgb(220, 190, 160)
        canvas.drawCircle(220f, 200f, 90f, paint)
        return bmp
    }
}
