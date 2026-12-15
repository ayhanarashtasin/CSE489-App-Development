package com.example.hr_recruitment.secure_exam

import kotlin.math.ceil
import kotlin.math.max

/**
 * Pure-Kotlin temporal event aggregator (ai-proctoring.md section 6, D035).
 *
 * Every rule is an "episode" that tolerates missed frames (the gap tolerance
 * scales with the observed frame interval) and needs both a minimum duration
 * and a minimum hit ratio, so one noisy frame can neither raise nor cancel an
 * event. Speech uses Silero's hysteresis (onset 0.50, offset 0.35) with
 * 500 ms gap merging. Cooldown is 10 s per type, but a higher stable count
 * (a second phone, a third person) is reported at once. Queue bounded at 100.
 *
 * Emits contextual observation metadata only — never cheating verdicts or scores.
 */
class IncidentAggregator(
    private val maxQueueSize: Int = 100,
    private val cooldownMs: Long = 10_000L,
    private val rules: Rules = Rules(),
) {
    /** Rule set `rules-v2` (see [YoloxDecoder.RULES_VERSION]). */
    data class Rules(
        // Phone fast path: two strong (>= 0.40) frames within 1 s.
        val phoneStrongConfidence: Double = 0.40,
        val phoneStrongHits: Int = 2,
        val phoneStrongWindowMs: Long = 1_000L,
        // Phone sustained path: decoder hits (>= 0.20) on half the frames for 1 s.
        val phoneSustainMs: Long = 1_000L,
        val phoneSustainHits: Int = 3,
        val phoneSustainRatio: Double = 0.5,
        // A second counted person on 60% of frames for 1 s.
        val multiPersonSustainMs: Long = 1_000L,
        val multiPersonHits: Int = 3,
        val multiPersonRatio: Double = 0.6,
        // Nobody present on 85% of healthy frames for 5 s.
        val noPersonSustainMs: Long = 5_000L,
        val noPersonHits: Int = 3,
        val noPersonRatio: Double = 0.85,
        // Dark/blocked lens on 80% of frames for 5 s.
        val obstructedSustainMs: Long = 5_000L,
        val obstructedHits: Int = 3,
        val obstructedRatio: Double = 0.8,
        // Missed-frame tolerance = max(700 ms, 2.5 x observed frame interval).
        val minGapToleranceMs: Long = 700L,
        val gapToleranceFrames: Double = 2.5,
        // Window used to decide a stable phone/person count.
        val countWindowMs: Long = 1_500L,
        // Speech on 32 ms VAD windows.
        val speechOnset: Double = 0.50,
        val speechOffset: Double = 0.35,
        val speechSustainMs: Long = 1_500L,
        val speechGapMergeMs: Long = 500L,
        val speechHits: Int = 12,
        val speechRatio: Double = 0.5,
    )

    /** One analyzed camera frame, reduced to the signals the rules need. */
    data class VisualObservation(
        val elapsedMs: Long,
        val cameraObstructed: Boolean,
        /** False when the detector did not run (obstructed, still loading or failed). */
        val visionAvailable: Boolean,
        val personPresent: Boolean = true,
        val countedPersons: Int = 1,
        val secondPersonConfidence: Double? = null,
        val phoneCount: Int = 0,
        val bestPhoneConfidence: Double? = null,
    ) {
        companion object {
            fun from(
                elapsedMs: Long,
                cameraObstructed: Boolean,
                vision: YoloxDecoder.VisionResult?,
            ): VisualObservation = VisualObservation(
                elapsedMs = elapsedMs,
                cameraObstructed = cameraObstructed,
                visionAvailable = vision != null,
                personPresent = vision?.personPresent ?: true,
                countedPersons = vision?.countedPersons?.size ?: 1,
                secondPersonConfidence = vision?.secondPersonConfidence,
                phoneCount = vision?.phoneCount ?: 0,
                bestPhoneConfidence = vision?.bestPhone?.confidence?.toDouble(),
            )
        }
    }

    data class AggregatedEvent(
        val schemaVersion: Int = 1,
        val sessionId: String,
        val attemptId: String,
        val sequence: Int,
        val type: String,
        val elapsedMs: Long,
        val durationMs: Long? = null,
        val confidence: Double? = null,
        val modelVersion: String? = null,
        val policyVersion: Int = 1,
        val source: String = "native",
        val detail: String? = null,
        val snapshotPath: String? = null,
        val boundingBox: Map<String, Any?>? = null,
        /** Stable number of phones or people behind a count-based event. */
        val count: Int? = null,
    ) {
        fun toMap(): Map<String, Any?> = mapOf(
            "schemaVersion" to schemaVersion,
            "sessionId" to sessionId,
            "attemptId" to attemptId,
            "sequence" to sequence,
            "type" to type,
            "elapsedMs" to elapsedMs,
            "durationMs" to durationMs,
            "confidence" to confidence,
            "modelVersion" to modelVersion,
            "policyVersion" to policyVersion,
            "source" to source,
            "detail" to detail,
            "snapshotPath" to snapshotPath,
            "boundingBox" to boundingBox,
            "count" to count,
        )
    }

    /**
     * Gap-tolerant persistence tracker: an episode starts on a positive frame,
     * survives negative frames until no positive arrives within the gap
     * tolerance, and is confirmed once it has [minHits] positives spanning at
     * least [minDurationMs] with a positive ratio of at least [minRatio].
     */
    internal class Episode(
        private val minDurationMs: Long,
        private val minHits: Int,
        private val minRatio: Double,
    ) {
        var startMs: Long = -1L
            private set
        var lastHitMs: Long = -1L
            private set
        var hits: Int = 0
            private set
        var frames: Int = 0
            private set
        var peak: Double = 0.0
            private set

        val active: Boolean get() = startMs >= 0L

        fun observe(t: Long, positive: Boolean, value: Double, gapToleranceMs: Long): Boolean {
            if (positive) {
                if (!active || t - lastHitMs > gapToleranceMs) {
                    startMs = t
                    hits = 0
                    frames = 0
                    peak = 0.0
                }
                hits++
                frames++
                lastHitMs = t
                if (value > peak) peak = value
            } else {
                if (!active) return false
                if (t - lastHitMs > gapToleranceMs) {
                    reset()
                    return false
                }
                frames++
            }
            return confirmed()
        }

        fun confirmed(): Boolean =
            active && hits >= minHits && (lastHitMs - startMs) >= minDurationMs && hits >= minRatio * frames

        fun durationMs(): Long = if (active) lastHitMs - startMs else 0L

        fun reset() {
            startMs = -1L
            lastHitMs = -1L
            hits = 0
            frames = 0
            peak = 0.0
        }
    }

    /** Sliding window of per-frame counts; "stable" = seen on >= 2 and >= half of the frames. */
    internal class CountWindow(private val windowMs: Long) {
        private val samples = ArrayDeque<Pair<Long, Int>>()

        fun add(t: Long, count: Int) {
            samples.addLast(t to count)
            while (samples.isNotEmpty() && t - samples.first().first > windowMs) samples.removeFirst()
        }

        fun stable(maxCount: Int = MAX_REPORTED_COUNT): Int {
            val n = samples.size
            if (n < 2) return 0
            val need = max(2, ceil(n * 0.5).toInt())
            for (k in maxCount downTo 1) {
                if (samples.count { it.second >= k } >= need) return k
            }
            return 0
        }

        fun clear() = samples.clear()
    }

    private val lock = Any()
    private val queue = ArrayDeque<AggregatedEvent>()
    private var droppedCount: Int = 0
    private var sequence: Int = 0
    private val lastEmittedAtMs = mutableMapOf<String, Long>()
    private val lastEmittedCount = mutableMapOf<String, Int>()

    private var lastVisualMs: Long = -1L
    private var frameIntervalEmaMs: Double = 0.0
    private val obstructedEpisode = Episode(rules.obstructedSustainMs, rules.obstructedHits, rules.obstructedRatio)
    private val noPersonEpisode = Episode(rules.noPersonSustainMs, rules.noPersonHits, rules.noPersonRatio)
    private val phoneEpisode = Episode(rules.phoneSustainMs, rules.phoneSustainHits, rules.phoneSustainRatio)
    private val strongPhoneHits = ArrayDeque<Long>()
    private val phoneCounts = CountWindow(rules.countWindowMs)
    private val multiPersonEpisode = Episode(rules.multiPersonSustainMs, rules.multiPersonHits, rules.multiPersonRatio)
    private val personCounts = CountWindow(rules.countWindowMs)
    private var speechActive = false
    private val speechEpisode = Episode(rules.speechSustainMs, rules.speechHits, rules.speechRatio)

    fun reset() = synchronized(lock) {
        queue.clear()
        droppedCount = 0
        sequence = 0
        lastEmittedAtMs.clear()
        lastEmittedCount.clear()
        lastVisualMs = -1L
        frameIntervalEmaMs = 0.0
        obstructedEpisode.reset()
        noPersonEpisode.reset()
        phoneEpisode.reset()
        strongPhoneHits.clear()
        phoneCounts.clear()
        multiPersonEpisode.reset()
        personCounts.clear()
        resetSpeechLocked()
    }

    /** Clears speech hysteresis after an audio restart or discontinuity. */
    fun resetSpeech() = synchronized(lock) { resetSpeechLocked() }

    fun queuedCount(): Int = synchronized(lock) { queue.size }
    fun droppedCount(): Int = synchronized(lock) { droppedCount }

    fun drainQueued(): List<AggregatedEvent> = synchronized(lock) {
        val drained = queue.toList()
        queue.clear()
        drained
    }

    /**
     * Evaluates one analyzed frame (already off the UI thread).
     *
     * - phoneVisible: 2 frames >= 0.40 within 1 s, or hits >= 0.20 on half the frames for 1 s
     * - additionalPersonVisible: a second counted person on 60% of frames for 1 s
     * - personNotVisible: nobody present on 85% of healthy frames for 5 s
     * - cameraPossiblyObstructed: dark/blocked lens on 80% of frames for 5 s
     *
     * Model events fire only on a frame that shows the condition, so evidence
     * snapshots always contain the detection they describe.
     */
    fun recordVisualObservation(
        sessionId: String,
        attemptId: String,
        policyVersion: Int,
        observation: VisualObservation,
        modelVersion: String?,
        source: String = "native",
    ): List<AggregatedEvent> = synchronized(lock) {
        val t = observation.elapsedMs
        val emitted = mutableListOf<AggregatedEvent>()
        val gap = visualGapToleranceLocked(t)

        // 1. Camera obstruction heuristic.
        val obstructionConfirmed = obstructedEpisode.observe(t, observation.cameraObstructed, 1.0, gap)
        if (observation.cameraObstructed && obstructionConfirmed && canEmitLocked(OBSTRUCTED, t)) {
            emitted += enqueueLocked(
                sessionId = sessionId,
                attemptId = attemptId,
                type = OBSTRUCTED,
                elapsedMs = t,
                durationMs = obstructedEpisode.durationMs(),
                confidence = null,
                modelVersion = null,
                policyVersion = policyVersion,
                source = source,
                detail = "Sustained low brightness or low frame variance.",
            )
        }

        // Person and phone rules need detector output for this frame. Frames
        // without it neither confirm nor cancel; long gaps expire episodes.
        if (!observation.visionAvailable) return emitted

        // 2. Phone(s) visible.
        val phoneHit = observation.phoneCount > 0
        val phoneConfidence = observation.bestPhoneConfidence ?: 0.0
        if (phoneHit && phoneConfidence >= rules.phoneStrongConfidence) strongPhoneHits.addLast(t)
        while (strongPhoneHits.isNotEmpty() && t - strongPhoneHits.first() > rules.phoneStrongWindowMs) {
            strongPhoneHits.removeFirst()
        }
        phoneCounts.add(t, observation.phoneCount)
        val phoneSustained = phoneEpisode.observe(t, phoneHit, phoneConfidence, gap)
        val phoneFast = strongPhoneHits.size >= rules.phoneStrongHits
        if (phoneHit && (phoneFast || phoneSustained)) {
            val count = phoneCounts.stable().coerceIn(1, MAX_REPORTED_COUNT)
            if (canEmitLocked(PHONE, t, count)) {
                val fastSpan = if (strongPhoneHits.isEmpty()) 0L else t - strongPhoneHits.first()
                emitted += enqueueLocked(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    type = PHONE,
                    elapsedMs = t,
                    durationMs = max(phoneEpisode.durationMs(), fastSpan),
                    confidence = max(phoneEpisode.peak, phoneConfidence),
                    modelVersion = modelVersion,
                    policyVersion = policyVersion,
                    source = source,
                    detail = if (count >= 2) {
                        "$count mobile phones observed in camera view across multiple frames."
                    } else {
                        "Mobile phone observed in camera view across multiple frames."
                    },
                    count = count,
                )
            }
        }

        // 3. Additional person visible.
        val multiPerson = observation.countedPersons >= 2
        personCounts.add(t, observation.countedPersons)
        val multiConfirmed = multiPersonEpisode.observe(
            t,
            multiPerson,
            observation.secondPersonConfidence ?: 0.0,
            gap,
        )
        if (multiPerson && multiConfirmed) {
            val count = personCounts.stable().coerceIn(2, MAX_REPORTED_COUNT)
            if (canEmitLocked(MULTI_PERSON, t, count)) {
                emitted += enqueueLocked(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    type = MULTI_PERSON,
                    elapsedMs = t,
                    durationMs = multiPersonEpisode.durationMs(),
                    confidence = multiPersonEpisode.peak,
                    modelVersion = modelVersion,
                    policyVersion = policyVersion,
                    source = source,
                    detail = "$count people visible in frame.",
                    count = count,
                )
            }
        }

        // 4. Person not visible (healthy camera).
        val noPerson = !observation.personPresent && !observation.cameraObstructed
        val noPersonConfirmed = noPersonEpisode.observe(t, noPerson, 1.0, gap)
        if (noPerson && noPersonConfirmed && canEmitLocked(NO_PERSON, t)) {
            emitted += enqueueLocked(
                sessionId = sessionId,
                attemptId = attemptId,
                type = NO_PERSON,
                elapsedMs = t,
                durationMs = noPersonEpisode.durationMs(),
                confidence = null,
                modelVersion = modelVersion,
                policyVersion = policyVersion,
                source = source,
                detail = "No person detected in front camera view.",
            )
        }

        emitted
    }

    /**
     * Evaluates one 32 ms Silero VAD window. Speech starts at p >= 0.50, continues
     * while p >= 0.35, merges pauses up to 500 ms and must last 1.5 s on at least
     * half of the windows. Retains metadata only — never raw audio or transcripts.
     */
    fun recordVadObservation(
        sessionId: String,
        attemptId: String,
        policyVersion: Int,
        elapsedMs: Long,
        speechProbability: Double,
        modelVersion: String?,
        source: String = "native",
    ): AggregatedEvent? = synchronized(lock) {
        val speechFrame = if (speechActive) {
            speechProbability >= rules.speechOffset
        } else {
            speechProbability >= rules.speechOnset
        }
        speechActive = speechFrame
        val confirmed = speechEpisode.observe(elapsedMs, speechFrame, speechProbability, rules.speechGapMergeMs)
        if (speechFrame && confirmed && canEmitLocked(SPEECH, elapsedMs)) {
            return enqueueLocked(
                sessionId = sessionId,
                attemptId = attemptId,
                type = SPEECH,
                elapsedMs = elapsedMs,
                durationMs = speechEpisode.durationMs(),
                confidence = speechEpisode.peak,
                modelVersion = modelVersion,
                policyVersion = policyVersion,
                source = source,
                detail = "Sustained speech activity metadata (speaker/content unknown).",
            )
        }
        null
    }

    /** Records an immediate lifecycle or health event (never dropped before non-essential events). */
    fun recordSystemEvent(
        sessionId: String,
        attemptId: String,
        policyVersion: Int,
        elapsedMs: Long,
        type: String,
        durationMs: Long? = null,
        detail: String? = null,
        source: String = "native",
    ): AggregatedEvent = synchronized(lock) {
        enqueueLocked(
            sessionId = sessionId,
            attemptId = attemptId,
            type = type,
            elapsedMs = elapsedMs,
            durationMs = durationMs,
            confidence = null,
            modelVersion = null,
            policyVersion = policyVersion,
            source = source,
            detail = detail,
        )
    }

    private fun resetSpeechLocked() {
        speechActive = false
        speechEpisode.reset()
    }

    private fun visualGapToleranceLocked(t: Long): Long {
        if (lastVisualMs >= 0L && t > lastVisualMs) {
            val delta = (t - lastVisualMs).coerceIn(1L, 5_000L).toDouble()
            frameIntervalEmaMs = if (frameIntervalEmaMs <= 0.0) delta else frameIntervalEmaMs * 0.8 + delta * 0.2
        }
        lastVisualMs = t
        return max(rules.minGapToleranceMs, (rules.gapToleranceFrames * frameIntervalEmaMs).toLong())
    }

    /** Cooldown per type; a higher stable count than last reported bypasses it. */
    private fun canEmitLocked(type: String, elapsedMs: Long, count: Int? = null): Boolean {
        val last = lastEmittedAtMs[type] ?: return true
        if (elapsedMs - last >= cooldownMs) return true
        val lastCount = lastEmittedCount[type] ?: return false
        return count != null && count > lastCount
    }

    private fun enqueueLocked(
        sessionId: String,
        attemptId: String,
        type: String,
        elapsedMs: Long,
        durationMs: Long?,
        confidence: Double?,
        modelVersion: String?,
        policyVersion: Int,
        source: String,
        detail: String?,
        count: Int? = null,
    ): AggregatedEvent {
        lastEmittedAtMs[type] = elapsedMs
        if (count != null) lastEmittedCount[type] = count
        sequence += 1
        val event = AggregatedEvent(
            sessionId = sessionId,
            attemptId = attemptId,
            sequence = sequence,
            type = type,
            elapsedMs = elapsedMs,
            durationMs = durationMs,
            confidence = confidence,
            modelVersion = modelVersion,
            policyVersion = policyVersion,
            source = source,
            detail = detail,
            count = count,
        )
        if (queue.size >= maxQueueSize) {
            // Preserve essential lifecycle/health events by evicting the oldest non-essential event first.
            val nonEssentialIdx = queue.indexOfFirst { !isEssentialHealthEvent(it.type) }
            if (nonEssentialIdx >= 0) {
                queue.removeAt(nonEssentialIdx)
            } else {
                queue.removeFirst()
            }
            droppedCount += 1
        }
        queue.addLast(event)
        return event
    }

    private fun isEssentialHealthEvent(type: String): Boolean =
        type == "appBackgrounded" ||
            type == "multiWindowDetected" ||
            type == "screenshotAttempted" ||
            type == "cameraUnavailable" ||
            type == "microphoneUnavailable" ||
            type == "monitoringDegraded" ||
            type == "monitoringRestored"

    companion object {
        const val PHONE = "phoneVisible"
        const val MULTI_PERSON = "additionalPersonVisible"
        const val NO_PERSON = "personNotVisible"
        const val OBSTRUCTED = "cameraPossiblyObstructed"
        const val SPEECH = "speechActivity"

        /** Counts above this are reported as this value ("3 or more"). */
        const val MAX_REPORTED_COUNT = 3
    }
}
