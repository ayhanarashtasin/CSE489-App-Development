package com.example.hr_recruitment.secure_exam

/**
 * Pure-Kotlin temporal event aggregator implementing persistence thresholds,
 * 10-second cooldowns, and a bounded queue (max 100 events) per ai-proctoring.md section 6.
 *
 * Emits contextual observation metadata only — never cheating verdicts or scores.
 */
class IncidentAggregator(
    private val maxQueueSize: Int = 100,
    private val cooldownMs: Long = 10_000L,
) {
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
        )
    }

    private val lock = Any()
    private val queue = ArrayDeque<AggregatedEvent>()
    private var droppedCount: Int = 0
    private var sequence: Int = 0
    private val lastEmittedAtMs = mutableMapOf<String, Long>()

    // Temporal sliding-window trackers
    private val phoneHitsMs = ArrayDeque<Pair<Long, Double>>()
    private var multiPersonStartMs: Long? = null
    private var noPersonStartMs: Long? = null
    private var obstructedStartMs: Long? = null
    private var speechStartMs: Long? = null

    fun reset() = synchronized(lock) {
        queue.clear()
        droppedCount = 0
        sequence = 0
        lastEmittedAtMs.clear()
        phoneHitsMs.clear()
        multiPersonStartMs = null
        noPersonStartMs = null
        obstructedStartMs = null
        speechStartMs = null
    }

    fun queuedCount(): Int = synchronized(lock) { queue.size }
    fun droppedCount(): Int = synchronized(lock) { droppedCount }

    fun drainQueued(): List<AggregatedEvent> = synchronized(lock) {
        val drained = queue.toList()
        queue.clear()
        drained
    }

    /**
     * Evaluates a visual observation frame (already filtered off UI thread).
     *
     * Rules:
     * - phoneVisible: >= 3 hits with confidence >= 0.65 within 3,000 ms
     * - additionalPersonVisible: >= 2 persons above 0.65 persisting >= 2,000 ms
     * - personNotVisible: 0 persons (healthy camera) persisting >= 5,000 ms
     * - cameraPossiblyObstructed: sustained low brightness/variance >= 5,000 ms
     */
    fun recordVisualObservation(
        sessionId: String,
        attemptId: String,
        policyVersion: Int,
        elapsedMs: Long,
        personCount: Int,
        personConfidence: Double?,
        phoneConfidence: Double?,
        cameraObstructed: Boolean,
        modelVersion: String?,
        source: String = "native",
    ): List<AggregatedEvent> = synchronized(lock) {
        val emitted = mutableListOf<AggregatedEvent>()

        // 1. Camera obstruction heuristic (>= 5s)
        if (cameraObstructed) {
            if (obstructedStartMs == null) obstructedStartMs = elapsedMs
            val dur = elapsedMs - obstructedStartMs!!
            if (dur >= 5_000L && canEmitLocked("cameraPossiblyObstructed", elapsedMs)) {
                emitted += enqueueLocked(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    type = "cameraPossiblyObstructed",
                    elapsedMs = elapsedMs,
                    durationMs = dur,
                    confidence = null,
                    modelVersion = null,
                    policyVersion = policyVersion,
                    source = source,
                    detail = "Sustained low brightness or low frame variance.",
                )
            }
            // Do not fire personNotVisible when camera appears obstructed.
            noPersonStartMs = null
        } else {
            obstructedStartMs = null
        }

        // 2. Phone visible (>= 0.65 on >= 3 sampled frames within 3,000 ms)
        if (phoneConfidence != null && phoneConfidence >= 0.65) {
            phoneHitsMs.addLast(elapsedMs to phoneConfidence)
            while (phoneHitsMs.isNotEmpty() && elapsedMs - phoneHitsMs.first().first > 3_000L) {
                phoneHitsMs.removeFirst()
            }
            if (phoneHitsMs.size >= 3 && canEmitLocked("phoneVisible", elapsedMs)) {
                val dur = elapsedMs - phoneHitsMs.first().first
                val maxConf = phoneHitsMs.maxOf { it.second }
                phoneHitsMs.clear()
                emitted += enqueueLocked(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    type = "phoneVisible",
                    elapsedMs = elapsedMs,
                    durationMs = dur,
                    confidence = maxConf,
                    modelVersion = modelVersion,
                    policyVersion = policyVersion,
                    source = source,
                    detail = "Possible phone-like object observed across multiple frames.",
                )
            }
        }

        // 3. Additional person visible (>= 2 persons above 0.65 for >= 2s)
        if (personCount >= 2 && (personConfidence ?: 1.0) >= 0.65) {
            if (multiPersonStartMs == null) multiPersonStartMs = elapsedMs
            val dur = elapsedMs - multiPersonStartMs!!
            if (dur >= 2_000L && canEmitLocked("additionalPersonVisible", elapsedMs)) {
                emitted += enqueueLocked(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    type = "additionalPersonVisible",
                    elapsedMs = elapsedMs,
                    durationMs = dur,
                    confidence = personConfidence,
                    modelVersion = modelVersion,
                    policyVersion = policyVersion,
                    source = source,
                    detail = "More than one person visible in frame.",
                )
            }
        } else {
            multiPersonStartMs = null
        }

        // 4. Person not visible (healthy camera, 0 persons for >= 5s)
        if (!cameraObstructed && personCount == 0 && modelVersion != null) {
            if (noPersonStartMs == null) noPersonStartMs = elapsedMs
            val dur = elapsedMs - noPersonStartMs!!
            if (dur >= 5_000L && canEmitLocked("personNotVisible", elapsedMs)) {
                emitted += enqueueLocked(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    type = "personNotVisible",
                    elapsedMs = elapsedMs,
                    durationMs = dur,
                    confidence = null,
                    modelVersion = modelVersion,
                    policyVersion = policyVersion,
                    source = source,
                    detail = "No person detected in front camera view.",
                )
            }
        } else {
            noPersonStartMs = null
        }

        emitted
    }

    /**
     * Evaluates speech activity probability (VAD >= 0.60 sustained >= 2,000 ms).
     * Retains metadata only — never raw audio or transcripts.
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
        if (speechProbability >= 0.60) {
            if (speechStartMs == null) speechStartMs = elapsedMs
            val dur = elapsedMs - speechStartMs!!
            if (dur >= 2_000L && canEmitLocked("speechActivity", elapsedMs)) {
                return enqueueLocked(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    type = "speechActivity",
                    elapsedMs = elapsedMs,
                    durationMs = dur,
                    confidence = speechProbability,
                    modelVersion = modelVersion,
                    policyVersion = policyVersion,
                    source = source,
                    detail = "Sustained speech activity metadata (speaker/content unknown).",
                )
            }
        } else {
            speechStartMs = null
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

    private fun canEmitLocked(type: String, elapsedMs: Long): Boolean {
        val last = lastEmittedAtMs[type] ?: return true
        return (elapsedMs - last) >= cooldownMs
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
    ): AggregatedEvent {
        lastEmittedAtMs[type] = elapsedMs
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
            type == "cameraUnavailable" ||
            type == "microphoneUnavailable" ||
            type == "monitoringDegraded" ||
            type == "monitoringRestored"
}
