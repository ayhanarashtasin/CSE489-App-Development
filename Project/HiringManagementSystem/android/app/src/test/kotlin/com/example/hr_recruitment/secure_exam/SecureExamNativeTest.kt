package com.example.hr_recruitment.secure_exam

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SecureExamNativeTest {

    @Test
    fun coordinatorRejectsInvalidArgumentsAndDuplicateSessions() {
        val coord = SecureExamCoordinator()
        assertEquals(SecureExamCoordinator.State.IDLE, coord.snapshot().state)

        // Blank sessionId rejected with INVALID_ARGUMENT.
        var caughtCode: String? = null
        try {
            coord.startPreflight("", 1, cameraActive = true, micActive = false)
        } catch (e: SecureExamCoordinator.CoordinatorException) {
            caughtCode = e.code
        }
        assertEquals("INVALID_ARGUMENT", caughtCode)

        // Valid monitoring start succeeds and transitions to ACTIVE.
        val snap = coord.startMonitoring(
            sessionId = "sess_1",
            attemptId = "att_1",
            policyVersion = 1,
            cameraActive = true,
            micActive = true,
            cameraRequired = true,
            micRequired = true,
            inferenceStatus = "model_unapproved_metadata_only",
        )
        assertEquals(SecureExamCoordinator.State.ACTIVE, snap.state)
        assertTrue(coord.isCurrentSession("sess_1"))
        assertFalse(coord.isCurrentSession("sess_old"))

        // Second concurrent session rejected with SESSION_CONFLICT.
        var conflictCode: String? = null
        try {
            coord.startMonitoring(
                sessionId = "sess_2",
                attemptId = "att_2",
                policyVersion = 1,
                cameraActive = true,
                micActive = true,
                cameraRequired = true,
                micRequired = true,
                inferenceStatus = "model_unapproved_metadata_only",
            )
        } catch (e: SecureExamCoordinator.CoordinatorException) {
            conflictCode = e.code
        }
        assertEquals("SESSION_CONFLICT", conflictCode)

        // Stale session stop ignored; owning session stop is idempotent.
        assertFalse(coord.stopMonitoring("sess_wrong"))
        assertTrue(coord.stopMonitoring("sess_1"))
        assertEquals(SecureExamCoordinator.State.IDLE, coord.snapshot().state)
        assertFalse(coord.stopMonitoring("sess_1"))
    }

    @Test
    fun coordinatorMarksDegradedWhenRequiredSensorUnavailable() {
        val coord = SecureExamCoordinator()
        val snap = coord.startMonitoring(
            sessionId = "sess_deg",
            attemptId = "att_deg",
            policyVersion = 1,
            cameraActive = false,
            micActive = true,
            cameraRequired = true,
            micRequired = false,
            inferenceStatus = "unavailable",
        )
        assertEquals(SecureExamCoordinator.State.DEGRADED, snap.state)
    }

    @Test
    fun aggregatorSuppressesSingleFalseFrameAndAppliesPersistenceAndCooldown() {
        val agg = IncidentAggregator(maxQueueSize = 100, cooldownMs = 10_000L)

        // Single phone detection frame does NOT emit an incident!
        val f1 = agg.recordVisualObservation(
            sessionId = "s1",
            attemptId = "a1",
            policyVersion = 1,
            elapsedMs = 1_000L,
            personCount = 1,
            personConfidence = 0.9,
            phoneConfidence = 0.80,
            cameraObstructed = false,
            modelVersion = "approved-test-v1",
        )
        assertTrue(f1.isEmpty())

        // 2nd and 3rd detections within 3 seconds emit ONE phoneVisible event!
        assertTrue(
            agg.recordVisualObservation(
                "s1", "a1", 1, 2_000L, 1, 0.9, 0.72, false, "approved-test-v1",
            ).isEmpty(),
        )
        val f3 = agg.recordVisualObservation(
            "s1", "a1", 1, 3_000L, 1, 0.9, 0.85, false, "approved-test-v1",
        )
        assertEquals(1, f3.size)
        assertEquals("phoneVisible", f3.first().type)

        // Immediate repeat inside 10s cooldown is suppressed!
        for (t in listOf(4_000L, 5_000L, 6_000L)) {
            val repeat = agg.recordVisualObservation(
                "s1", "a1", 1, t, 1, 0.9, 0.88, false, "approved-test-v1",
            )
            assertTrue(repeat.isEmpty())
        }
    }

    @Test
    fun aggregatorEnforcesPersonAndSpeechPersistenceAndBoundedQueue() {
        val agg = IncidentAggregator(maxQueueSize = 3, cooldownMs = 10_000L)

        // Speech activity requires >= 2,000 ms sustained VAD >= 0.60.
        assertNull(agg.recordVadObservation("s1", "a1", 1, 1_000L, 0.75, "vad-v1"))
        assertNull(agg.recordVadObservation("s1", "a1", 1, 2_500L, 0.75, "vad-v1"))
        val speech = agg.recordVadObservation("s1", "a1", 1, 3_100L, 0.80, "vad-v1")
        assertNotNull(speech)
        assertEquals("speechActivity", speech!!.type)

        // Bounded queue preserves essential health/lifecycle events during overflow!
        agg.recordSystemEvent("s1", "a1", 1, 4_000L, "appBackgrounded", durationMs = 1500L)
        agg.recordSystemEvent("s1", "a1", 1, 5_000L, "cameraUnavailable")
        agg.recordSystemEvent("s1", "a1", 1, 6_000L, "monitoringRestored")

        assertEquals(3, agg.queuedCount())
        assertEquals(1, agg.droppedCount())
        val drained = agg.drainQueued()
        // Essential lifecycle/health events preserved; speechActivity evicted first!
        assertTrue(drained.any { it.type == "appBackgrounded" })
        assertTrue(drained.any { it.type == "cameraUnavailable" })
        assertTrue(drained.any { it.type == "monitoringRestored" })
    }
}
