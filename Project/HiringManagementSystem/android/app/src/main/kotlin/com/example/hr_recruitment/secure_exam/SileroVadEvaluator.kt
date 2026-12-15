package com.example.hr_recruitment.secure_exam

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import java.nio.FloatBuffer
import java.nio.LongBuffer

/**
 * On-device Silero VAD v5.1.2 (MIT) evaluator running on ONNX Runtime Android
 * (decision D030).
 *
 * Matches upstream `snakers4/silero-vad` v5.1.2 `OnnxWrapper` contract:
 *   - 16 kHz mono PCM, 512-sample chunks prepended with 64 context samples -> `[1, 576]`
 *   - Recurrent LSTM state `[2, 1, 128]` updated from `stateN` every step
 *   - Scalar `int64` `sr = 16000L`
 */
class SileroVadEvaluator(
    private val context: Context,
) : AutoCloseable {
    companion object {
        const val MODEL_ASSET_PATH = "models/silero_vad.onnx"
        const val MODEL_VERSION = "silero-vad-v5.1.2"

        /** Model plus speech rule set (hysteresis + gap merge, D035) reported on events. */
        const val EVENT_MODEL_VERSION = "$MODEL_VERSION+${YoloxDecoder.RULES_VERSION}"
        const val EXPECTED_SHA256 =
            "2623a2953f6ff3d2c1e61740c6cdb7168133479b267dfef114a4a3cc5bdd788f"
        const val SAMPLE_RATE = 16_000L
        const val WINDOW_SAMPLES = 512
        const val CONTEXT_SAMPLES = 64
        const val STATE_SIZE = 2 * 1 * 128
    }

    private val lock = Any()
    private var env: OrtEnvironment? = null
    private var session: OrtSession? = null
    private val prevContext = FloatArray(CONTEXT_SAMPLES)
    private val inputWithContext = FloatArray(CONTEXT_SAMPLES + WINDOW_SAMPLES)
    private val state = FloatArray(STATE_SIZE)

    val isReady: Boolean
        get() = synchronized(lock) { session != null }

    fun initialize(): Boolean = synchronized(lock) {
        if (session != null) return true
        try {
            val bytes = context.assets.open(MODEL_ASSET_PATH).use { it.readBytes() }
            if (OnnxVisionDetector.sha256Hex(bytes) != EXPECTED_SHA256) {
                return false
            }
            val ortEnv = OrtEnvironment.getEnvironment()
            val opts = OrtSession.SessionOptions().apply {
                setIntraOpNumThreads(1)
                setInterOpNumThreads(1)
            }
            val ortSession = ortEnv.createSession(bytes, opts)
            env = ortEnv
            session = ortSession
            resetLocked()
            true
        } catch (_: Throwable) {
            closeLocked()
            false
        }
    }

    fun reset() = synchronized(lock) { resetLocked() }

    private fun resetLocked() {
        prevContext.fill(0f)
        state.fill(0f)
    }

    fun evaluate(samples512: FloatArray): Double? = synchronized(lock) {
        val ortEnv = env ?: return null
        val ortSession = session ?: return null
        if (samples512.size != WINDOW_SAMPLES) return null

        System.arraycopy(prevContext, 0, inputWithContext, 0, CONTEXT_SAMPLES)
        System.arraycopy(samples512, 0, inputWithContext, CONTEXT_SAMPLES, WINDOW_SAMPLES)

        var inputTensor: OnnxTensor? = null
        var stateTensor: OnnxTensor? = null
        var srTensor: OnnxTensor? = null
        var result: OrtSession.Result? = null
        try {
            inputTensor = OnnxTensor.createTensor(
                ortEnv,
                FloatBuffer.wrap(inputWithContext),
                longArrayOf(1L, (CONTEXT_SAMPLES + WINDOW_SAMPLES).toLong()),
            )
            stateTensor = OnnxTensor.createTensor(
                ortEnv,
                FloatBuffer.wrap(state),
                longArrayOf(2L, 1L, 128L),
            )
            srTensor = OnnxTensor.createTensor(
                ortEnv,
                LongBuffer.wrap(longArrayOf(SAMPLE_RATE)),
                longArrayOf(),
            )
            result = ortSession.run(
                mapOf(
                    "input" to inputTensor,
                    "state" to stateTensor,
                    "sr" to srTensor,
                ),
            )
            val probTensor = result["output"].orElse(null) as? OnnxTensor ?: return null
            val stateNTensor = result["stateN"].orElse(null) as? OnnxTensor
            val prob = probTensor.floatBuffer.get(0).toDouble()
            if (stateNTensor != null) {
                val sb = stateNTensor.floatBuffer
                if (sb.remaining() == STATE_SIZE) sb.get(state)
            }
            System.arraycopy(
                samples512,
                WINDOW_SAMPLES - CONTEXT_SAMPLES,
                prevContext,
                0,
                CONTEXT_SAMPLES,
            )
            return prob
        } catch (_: Throwable) {
            return null
        } finally {
            try {
                result?.close()
            } catch (_: Exception) {
            }
            try {
                inputTensor?.close()
            } catch (_: Exception) {
            }
            try {
                stateTensor?.close()
            } catch (_: Exception) {
            }
            try {
                srTensor?.close()
            } catch (_: Exception) {
            }
        }
    }

    override fun close() = synchronized(lock) { closeLocked() }

    private fun closeLocked() {
        try {
            session?.close()
        } catch (_: Exception) {
        }
        session = null
        resetLocked()
    }
}
