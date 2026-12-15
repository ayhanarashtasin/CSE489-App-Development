package com.example.hr_recruitment.secure_exam

import android.annotation.SuppressLint
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Process
import android.os.SystemClock
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.sqrt

/**
 * Pure-Kotlin bounded speech clip accumulator (16 kHz mono 16-bit PCM).
 *
 * Owner-approved transcription rule (D032), unchanged by D035: keeps a 1 s
 * pre-roll buffer, confirms a clip once speech (VAD >= [speechThreshold]) adds up
 * to [minSpeechMs] (2,000 ms), stops on [silenceCutoffMs] (1,500 ms) of silence
 * or [maxClipMs] (15,000 ms), and enforces [cooldownMs] (15,000 ms) and
 * [maxClipsPerSession] (12) to bound cost, bandwidth and battery.
 * [consumeConfirmation] reports the moment a clip is confirmed so the candidate
 * can be alerted right away instead of after the clip ends.
 */
class SpeechClipAccumulator(
    private val sampleRate: Int = 16_000,
    private val speechThreshold: Double = 0.55,
    private val minSpeechMs: Long = 2_000L,
    private val silenceCutoffMs: Long = 1_500L,
    private val maxClipMs: Long = 15_000L,
    private val cooldownMs: Long = 15_000L,
    private val maxClipsPerSession: Int = 12,
) {
    data class CompletedClip(
        val samples: ShortArray,
        val startElapsedMs: Long,
        val durationMs: Long,
        val peakProbability: Double,
    )

    private val preRollCapacity = sampleRate // 1 second pre-roll
    private val preRoll = ShortArray(preRollCapacity)
    private var preRollWritePos = 0
    private var preRollCount = 0

    private val maxClipSamples = ((maxClipMs * sampleRate) / 1000L).toInt()
    private val activeBuffer = ShortArray(maxClipSamples)
    private var activeSize = 0

    private var capturing = false
    private var speechConfirmed = false
    private var clipStartMs = 0L
    private var speechAccumMs = 0L
    private var silenceAccumMs = 0L
    private var peakProb = 0.0
    private var lastClipEndMs = Long.MIN_VALUE
    private var emittedClips = 0

    private var confirmationPending = false

    /** True while a candidate clip is being captured (outside cooldown, under the cap). */
    val isCapturing: Boolean get() = capturing

    /** True once the per-session clip cap is spent: no further transcription clips. */
    val budgetExhausted: Boolean get() = emittedClips >= maxClipsPerSession

    /**
     * True exactly once per clip, right after the window in which the clip reached
     * the sustained-speech minimum. That clip is guaranteed to be emitted when it ends.
     */
    fun consumeConfirmation(): Boolean {
        if (!confirmationPending) return false
        confirmationPending = false
        return true
    }

    fun reset() {
        preRollWritePos = 0
        preRollCount = 0
        activeSize = 0
        capturing = false
        speechConfirmed = false
        confirmationPending = false
        speechAccumMs = 0L
        silenceAccumMs = 0L
        peakProb = 0.0
        lastClipEndMs = Long.MIN_VALUE
        emittedClips = 0
    }

    fun feed(pcmChunk: ShortArray, elapsedMs: Long, probability: Double): CompletedClip? {
        if (emittedClips >= maxClipsPerSession) return null
        val chunkMs = (pcmChunk.size * 1000L) / sampleRate
        val inCooldown = lastClipEndMs != Long.MIN_VALUE && (elapsedMs - lastClipEndMs) < cooldownMs

        if (!capturing) {
            if (!inCooldown && probability >= speechThreshold) {
                capturing = true
                speechConfirmed = false
                clipStartMs = max(0L, elapsedMs - (preRollCount * 1000L) / sampleRate)
                speechAccumMs = chunkMs
                silenceAccumMs = 0L
                peakProb = probability
                activeSize = 0
                copyPreRollIntoActive()
                appendToActive(pcmChunk)
            } else {
                appendToPreRoll(pcmChunk)
            }
            return null
        }

        // Currently capturing a candidate speech clip
        appendToActive(pcmChunk)
        if (probability >= speechThreshold) {
            speechAccumMs += chunkMs
            silenceAccumMs = 0L
            if (probability > peakProb) peakProb = probability
            if (speechAccumMs >= minSpeechMs && !speechConfirmed) {
                speechConfirmed = true
                confirmationPending = true
            }
        } else {
            silenceAccumMs += chunkMs
        }

        val clipDurMs = (activeSize * 1000L) / sampleRate
        val hitMax = activeSize >= maxClipSamples || clipDurMs >= maxClipMs
        val hitSilenceEnd = silenceAccumMs >= silenceCutoffMs

        if (hitMax || hitSilenceEnd) {
            val result = if (speechConfirmed && activeSize > 0) {
                emittedClips += 1
                lastClipEndMs = elapsedMs
                CompletedClip(
                    samples = activeBuffer.copyOf(activeSize),
                    startElapsedMs = clipStartMs,
                    durationMs = clipDurMs,
                    peakProbability = peakProb,
                )
            } else {
                null
            }
            capturing = false
            speechConfirmed = false
            confirmationPending = false
            activeSize = 0
            speechAccumMs = 0L
            silenceAccumMs = 0L
            peakProb = 0.0
            preRollWritePos = 0
            preRollCount = 0
            return result
        }
        return null
    }

    private fun appendToPreRoll(chunk: ShortArray) {
        for (s in chunk) {
            preRoll[preRollWritePos] = s
            preRollWritePos = (preRollWritePos + 1) % preRollCapacity
            if (preRollCount < preRollCapacity) preRollCount++
        }
    }

    private fun copyPreRollIntoActive() {
        if (preRollCount == 0) return
        val start = (preRollWritePos - preRollCount + preRollCapacity) % preRollCapacity
        var remaining = preRollCount
        var pos = start
        while (remaining > 0 && activeSize < maxClipSamples) {
            activeBuffer[activeSize++] = preRoll[pos]
            pos = (pos + 1) % preRollCapacity
            remaining--
        }
    }

    private fun appendToActive(chunk: ShortArray) {
        val space = maxClipSamples - activeSize
        val toCopy = minOf(space, chunk.size)
        if (toCopy > 0) {
            System.arraycopy(chunk, 0, activeBuffer, activeSize, toCopy)
            activeSize += toCopy
        }
    }

    companion object {
        /** Writes a standard 44-byte RIFF/WAVE header + 16-bit mono little-endian PCM. */
        fun writeMono16BitWav(file: File, samples: ShortArray, sampleRate: Int = 16_000) {
            val dataBytes = samples.size * 2
            val byteRate = sampleRate * 2
            val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN).apply {
                put("RIFF".toByteArray(Charsets.US_ASCII))
                putInt(36 + dataBytes)
                put("WAVE".toByteArray(Charsets.US_ASCII))
                put("fmt ".toByteArray(Charsets.US_ASCII))
                putInt(16) // PCM fmt chunk size
                putShort(1) // PCM format
                putShort(1) // Mono
                putInt(sampleRate)
                putInt(byteRate)
                putShort(2) // Block align
                putShort(16) // Bits per sample
                put("data".toByteArray(Charsets.US_ASCII))
                putInt(dataBytes)
            }.array()

            val pcmBytes = ByteBuffer.allocate(dataBytes).order(ByteOrder.LITTLE_ENDIAN)
            for (s in samples) pcmBytes.putShort(s)

            FileOutputStream(file).use { fos ->
                fos.write(header)
                fos.write(pcmBytes.array())
            }
        }
    }
}

/**
 * Disclosed foreground AudioRecord PCM capture loop with Silero VAD v5 and
 * optional bounded speech-clip capture for Groq Whisper transcription (D030/D032).
 */
class AudioVadController(
    private val vadEvaluator: ((FloatArray) -> Double?)? = null,
) {
    data class SpeechClipReady(
        val filePath: String,
        val elapsedMs: Long,
        val durationMs: Long,
        val confidence: Double,
    )

    private val running = AtomicBoolean(false)
    private var workerThread: Thread? = null

    /**
     * Starts capture. [onSpeechProbability] runs on the audio thread for every
     * 32 ms window; when clip recording is on it also receives the clip
     * accumulator so the caller can confirm the clip being captured.
     */
    @SuppressLint("MissingPermission")
    fun start(
        onSpeechProbability: (elapsedMs: Long, probability: Double, clipCapture: SpeechClipAccumulator?) -> Unit,
        onError: (String) -> Unit,
        recordSpeechClips: Boolean = false,
        cacheDir: File? = null,
        attemptId: String = "att",
        sessionStartMs: Long = SystemClock.elapsedRealtime(),
        onSpeechClipReady: ((SpeechClipReady) -> Unit)? = null,
    ) {
        if (running.getAndSet(true)) return
        val startMs = sessionStartMs
        val clipAccumulator = SpeechClipAccumulator()
        var clipSeq = 0

        val thread = Thread({
            // Capture must not starve behind vision inference: audio priority plus a
            // 0.5 s AudioRecord buffer avoid overruns that would punch holes in VAD.
            try {
                Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
            } catch (_: Exception) {
            }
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
                val bufferBytes = maxOf(minBuf, sampleRate) // >= 0.5 s of 16-bit mono PCM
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
                            val elapsed = (SystemClock.elapsedRealtime() - startMs).coerceAtLeast(0L)
                            val clipsOn = recordSpeechClips && cacheDir != null && onSpeechClipReady != null
                            // Feed first so the callback sees this window's capture state.
                            val completed = if (clipsOn) clipAccumulator.feed(pcmBuffer, elapsed, prob) else null
                            onSpeechProbability(elapsed, prob, if (clipsOn) clipAccumulator else null)

                            if (clipsOn) {
                                if (completed != null) {
                                    clipSeq += 1
                                    try {
                                        val dir = File(cacheDir, "proctor").apply { mkdirs() }
                                        val safeId = attemptId.replace(Regex("[^A-Za-z0-9_-]"), "_")
                                        val wavFile = File(dir, "${safeId}_clip_$clipSeq.wav")
                                        SpeechClipAccumulator.writeMono16BitWav(
                                            wavFile,
                                            completed.samples,
                                            sampleRate,
                                        )
                                        onSpeechClipReady(
                                            SpeechClipReady(
                                                filePath = wavFile.absolutePath,
                                                elapsedMs = completed.startElapsedMs,
                                                durationMs = completed.durationMs,
                                                confidence = completed.peakProbability,
                                            ),
                                        )
                                    } catch (_: Exception) {
                                        // Best-effort clip save; VAD metadata event still emits.
                                    }
                                }
                            }
                        }
                    } else if (read == windowSamples) {
                        // Compute transient RMS only to verify live mic hardware health.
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
            } catch (_: Throwable) {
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
