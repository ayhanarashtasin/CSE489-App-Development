package com.example.hr_recruitment.secure_exam

import kotlin.math.max

/**
 * Instant, never-recorded camera status for the candidate's on-screen badge (D036).
 *
 * Recorded incidents keep the rules-v2 persistence in [IncidentAggregator] so HR
 * is not flooded with one-frame violations; this tracker only tells the
 * candidate, within one analyzed frame, what the camera sees right now:
 * - phone: on at the first frame scoring >= 0.40, or two consecutive weaker hits;
 * - extra people: on at the first frame with two or more counted people;
 * - nobody in view: after two consecutive healthy frames without a person;
 * - camera covered: after two consecutive dark frames.
 * Phone and people turn off [offDelayMs] after their last hit (no cooldown), and
 * [update] returns a value only when the visible state changes.
 */
class LiveDetectionTracker(
    private val strongPhoneConfidence: Double = 0.40,
    private val offDelayMs: Long = 500L,
) {
    data class Status(
        val phones: Int = 0,
        /** Counted people when two or more are in view, otherwise 0. */
        val extraPeople: Int = 0,
        val personPresent: Boolean = true,
        val obstructed: Boolean = false,
    ) {
        val anyIssue: Boolean get() = phones > 0 || extraPeople >= 2 || !personPresent || obstructed

        fun toPayload(sessionId: String, elapsedMs: Long, phoneConfidence: Double?): Map<String, Any?> = mapOf(
            "schemaVersion" to 1,
            "sessionId" to sessionId,
            "type" to LIVE_STATUS_TYPE,
            "elapsedMs" to elapsedMs,
            "phones" to phones,
            "people" to extraPeople,
            "personPresent" to personPresent,
            "obstructed" to obstructed,
            "phoneConfidence" to phoneConfidence,
            "source" to "native",
        )
    }

    /** A visible state change plus first-hit-to-indicator latencies for diagnostics. */
    data class Change(
        val status: Status,
        val phoneOnAfterFirstHitMs: Long?,
        val peopleOnAfterFirstHitMs: Long?,
    )

    private var status = Status()
    private var previousFramePhoneHit = false
    private var phoneStreakStartMs = -1L
    private var lastPhoneHitMs = -1L
    private val phoneCounts = ArrayDeque<Pair<Long, Int>>()
    private var lastPeopleHitMs = -1L
    private val peopleCounts = ArrayDeque<Pair<Long, Int>>()
    private var absentFrames = 0
    private var obstructedFrames = 0

    fun current(): Status = status

    fun reset() {
        status = Status()
        previousFramePhoneHit = false
        phoneStreakStartMs = -1L
        lastPhoneHitMs = -1L
        phoneCounts.clear()
        lastPeopleHitMs = -1L
        peopleCounts.clear()
        absentFrames = 0
        obstructedFrames = 0
    }

    fun update(observation: IncidentAggregator.VisualObservation): Change? {
        val t = observation.elapsedMs
        var phoneOnLatency: Long? = null
        var peopleOnLatency: Long? = null

        obstructedFrames = if (observation.cameraObstructed) obstructedFrames + 1 else 0
        val obstructed = obstructedFrames >= 2

        var personPresent = status.personPresent
        if (observation.visionAvailable) {
            // Phone(s): on at one strong frame or two consecutive hits.
            val hit = observation.phoneCount > 0
            val phoneOn = status.phones > 0 && lastPhoneHitMs >= 0L && t - lastPhoneHitMs <= offDelayMs
            if (hit) {
                if (!phoneOn && !previousFramePhoneHit) phoneStreakStartMs = t
                val strong = (observation.bestPhoneConfidence ?: 0.0) >= strongPhoneConfidence
                if (phoneOn || strong || previousFramePhoneHit) {
                    if (!phoneOn) phoneOnLatency = t - phoneStreakStartMs
                    lastPhoneHitMs = t
                    phoneCounts.addLast(t to observation.phoneCount)
                }
            }
            previousFramePhoneHit = hit

            // Two or more counted people: on at the first such frame.
            if (observation.countedPersons >= 2) {
                if (status.extraPeople < 2) peopleOnLatency = 0L
                lastPeopleHitMs = t
                peopleCounts.addLast(t to observation.countedPersons)
            }

            // Nobody in view (healthy frame only).
            absentFrames = if (!observation.personPresent && !observation.cameraObstructed) absentFrames + 1 else 0
            personPresent = when {
                observation.personPresent -> true
                absentFrames >= 2 -> false
                else -> status.personPresent
            }
        }

        val phones = recentMax(phoneCounts, lastPhoneHitMs, t)
        val people = recentMax(peopleCounts, lastPeopleHitMs, t)

        val next = Status(
            phones = phones,
            extraPeople = if (people >= 2) people else 0,
            personPresent = personPresent,
            obstructed = obstructed,
        )
        if (next == status) return null
        status = next
        return Change(next, phoneOnLatency, peopleOnLatency)
    }

    /** Largest count among hits still inside the off-delay window, or 0 once it expired. */
    private fun recentMax(counts: ArrayDeque<Pair<Long, Int>>, lastHitMs: Long, t: Long): Int {
        while (counts.isNotEmpty() && t - counts.first().first > offDelayMs) counts.removeFirst()
        if (lastHitMs < 0L || t - lastHitMs > offDelayMs || counts.isEmpty()) return 0
        var best = 0
        for ((_, c) in counts) best = max(best, c)
        return best.coerceAtMost(IncidentAggregator.MAX_REPORTED_COUNT)
    }

    companion object {
        const val LIVE_STATUS_TYPE = "liveStatus"
        const val LIVE_SPEECH_TYPE = "liveSpeech"
    }
}

/**
 * Instant "speaking" indicator from Silero VAD windows (D036), never recorded.
 * On after [onWindows] consecutive windows at >= [onset] (about 100 ms); stays on
 * while VAD >= [offset]; off after [offHoldMs] below it. Returns the new state
 * only when it changes.
 */
class LiveSpeechTracker(
    private val onset: Double = 0.50,
    private val offset: Double = 0.35,
    private val onWindows: Int = 3,
    private val offHoldMs: Long = 400L,
) {
    private var speaking = false
    private var onsetCount = 0
    private var belowSinceMs = -1L

    fun isSpeaking(): Boolean = speaking

    fun reset() {
        speaking = false
        onsetCount = 0
        belowSinceMs = -1L
    }

    fun update(elapsedMs: Long, probability: Double): Boolean? {
        if (!speaking) {
            onsetCount = if (probability >= onset) onsetCount + 1 else 0
            if (onsetCount >= onWindows) {
                speaking = true
                belowSinceMs = -1L
                return true
            }
            return null
        }
        if (probability >= offset) {
            belowSinceMs = -1L
            return null
        }
        if (belowSinceMs < 0L) belowSinceMs = elapsedMs
        if (elapsedMs - belowSinceMs >= offHoldMs) {
            speaking = false
            onsetCount = 0
            belowSinceMs = -1L
            return false
        }
        return null
    }
}
