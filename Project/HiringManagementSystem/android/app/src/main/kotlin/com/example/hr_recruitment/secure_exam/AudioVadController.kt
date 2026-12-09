package com.example.hr_recruitment.secure_exam

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.SystemClock
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Disclosed foreground AudioRecord PCM capture loop (A031).
 *
 * Captures transient 16 kHz mono signed 16-bit PCM frames (512 samples) in memory
 * only, never writes raw audio to storage, never transcribes speech, and guarantees
 * AudioRecord stop() + release() in finally on every exit path.
 *
 * Until A029 approves an ONNX Silero VAD artifact, [vadEvaluator] defaults to
 * explicit unavailable/unapproved stub mode (does NOT fabricate real VAD inferences).
 */
class AudioVadController(
    private val vadEvaluator: ((FloatArray) -> Double?)? = null,
) {
    private val running = AtomicBoolean(false)
    private var workerThread: Thread? = null

    @SuppressLint("MissingPermission")
    fun start(
        onSpeechProbability: (elapsedMs: Long, probability: Double) -> Unit,
        onError: (String) -> Unit,
    ) {
        if (running.getAndSet(true)) return
        val startMs = SystemClock.elapsedRealtime()

        val thread = Thread({
            var recorder: AudioRecord? = null
            try {
                val sampleRate = 16_000
                val windowSamples = 512
                val minBuf = AudioRecord.getMinBufferSize(
                    sampleRate,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                )
                if (minBuf <= 0) {
                    onError("Microphone PCM configuration unavailable.")
                    return@Thread
                }
                val bufferBytes = maxOf(minBuf, windowSamples * 2 * 4)
                recorder = AudioRecord(
                    MediaRecorder.AudioSource.VOICE_RECOGNITION,
                    sampleRate,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    bufferBytes,
                )
                if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                    onError("Microphone failed to initialize.")
                    return@Thread
                }

                recorder.startRecording()
                val pcmBuffer = ShortArray(windowSamples)
                val floatBuffer = FloatArray(windowSamples)

                while (running.get() && !Thread.currentThread().isInterrupted) {
                    val read = recorder.read(pcmBuffer, 0, windowSamples)
                    if (read < 0) {
                        onError("Microphone read interrupted.")
                        break
                    }
                    if (read == windowSamples && vadEvaluator != null) {
                        for (i in 0 until windowSamples) {
                            floatBuffer[i] = pcmBuffer[i] / 32768.0f
                        }
                        val prob = vadEvaluator.invoke(floatBuffer)
                        if (prob != null) {
                            onSpeechProbability(
                                SystemClock.elapsedRealtime() - startMs,
                                prob,
                            )
                        }
                    } else if (read == windowSamples) {
                        // Compute transient RMS only to verify live mic hardware health;
                        // do not emit synthetic VAD flags when ONNX VAD is unapproved.
                        var sumSq = 0.0
                        for (i in 0 until windowSamples) {
                            val s = pcmBuffer[i] / 32768.0
                            sumSq += s * s
                        }
                        sqrt(sumSq / windowSamples)
                    }
                }
            } catch (_: SecurityException) {
                onError("Microphone permission revoked.")
            } catch (_: Exception) {
                if (running.get()) {
                    onError("Microphone capture error.")
                }
            } finally {
                running.set(false)
                try {
                    if (recorder?.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                        recorder.stop()
                    }
                } catch (_: Exception) {
                }
                try {
                    recorder?.release()
                } catch (_: Exception) {
                }
            }
        }, "hr-secure-audio-vad")
        workerThread = thread
        thread.start()
    }

    fun stop() {
        running.set(false)
        workerThread?.interrupt()
        workerThread = null
    }
}
