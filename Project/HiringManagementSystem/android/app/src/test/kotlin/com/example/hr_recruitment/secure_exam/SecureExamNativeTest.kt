package com.example.hr_recruitment.secure_exam

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.math.ln

class SecureExamNativeTest {

    // ---------------------------------------------------------------- helpers

    private fun frame(
        t: Long,
        phones: Int = 0,
        phoneConf: Double? = null,
        counted: Int = 1,
        present: Boolean = true,
        secondConf: Double? = null,
        obstructed: Boolean = false,
        vision: Boolean = true,
    ) = IncidentAggregator.VisualObservation(
        elapsedMs = t,
        cameraObstructed = obstructed,
        visionAvailable = vision && !obstructed,
        personPresent = present,
        countedPersons = counted,
        secondPersonConfidence = secondConf,
        phoneCount = phones,
        bestPhoneConfidence = phoneConf ?: if (phones > 0) 0.8 else null,
    )

    private fun IncidentAggregator.see(obs: IncidentAggregator.VisualObservation) =
        recordVisualObservation("s1", "a1", 1, obs, "model-test")

    private fun IncidentAggregator.vad(t: Long, p: Double) =
        recordVadObservation("s1", "a1", 1, t, p, "vad-test")

    /** Writes one YOLOX anchor: centre (cx, cy) and size (w, h) in 416-input pixels. */
    private fun putAnchor(
        raw: FloatArray,
        stride: Int,
        gx: Int,
        gy: Int,
        w: Float,
        h: Float,
        obj: Float,
        classId: Int,
        cls: Float,
    ) {
        val offset = when (stride) {
            8 -> 0
            16 -> 52 * 52
            else -> 52 * 52 + 26 * 26
        }
        val grid = YoloxDecoder.INPUT_SIZE / stride
        val base = (offset + gy * grid + gx) * YoloxDecoder.CHANNELS
        raw[base] = 0.5f
        raw[base + 1] = 0.5f
        raw[base + 2] = ln(w / stride.toFloat())
        raw[base + 3] = ln(h / stride.toFloat())
        raw[base + 4] = obj
        raw[base + 5 + classId] = cls
    }

    private fun emptyRaw() = FloatArray(YoloxDecoder.NUM_ANCHORS * YoloxDecoder.CHANNELS)

    // ------------------------------------------------------------ coordinator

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
    fun lateStopPreflightCannotCancelActiveMonitoringSession() {
        val coord = SecureExamCoordinator()
        coord.startPreflight("pre_1", policyVersion = 2, cameraActive = true, micActive = true)
        coord.startMonitoring(
            sessionId = "mon_1",
            attemptId = "att_1",
            policyVersion = 2,
            cameraActive = true,
            micActive = true,
            cameraRequired = true,
            micRequired = true,
            inferenceStatus = "ready",
        )
        // Late dispose() stopPreflight must return false and preserve ACTIVE monitoring.
        assertFalse(coord.stopPreflight("pre_1"))
        assertEquals(SecureExamCoordinator.State.ACTIVE, coord.snapshot().state)
        assertEquals("mon_1", coord.snapshot().sessionId)
        // Stale stopMonitoring for another session must also return false.
        assertFalse(coord.stopMonitoring("mon_old"))
        assertEquals(SecureExamCoordinator.State.ACTIVE, coord.snapshot().state)
        assertTrue(coord.stopMonitoring("mon_1"))
        assertEquals(SecureExamCoordinator.State.IDLE, coord.snapshot().state)
    }

    // ------------------------------------------------------------- aggregator

    @Test
    fun singleFramesNeverEmit() {
        val agg = IncidentAggregator()
        assertTrue(agg.see(frame(1_000L, phones = 1, phoneConf = 0.95)).isEmpty())
        val agg2 = IncidentAggregator()
        assertTrue(agg2.see(frame(1_000L, counted = 3, secondConf = 0.9)).isEmpty())
        val agg3 = IncidentAggregator()
        assertTrue(agg3.see(frame(1_000L, present = false)).isEmpty())
        val agg4 = IncidentAggregator()
        assertNull(agg4.vad(1_000L, 0.99))
    }

    @Test
    fun phoneFastPathConfirmsTwoStrongFramesAndRespectsCooldown() {
        val agg = IncidentAggregator(maxQueueSize = 100, cooldownMs = 10_000L)
        assertTrue(agg.see(frame(1_000L, phones = 1, phoneConf = 0.80)).isEmpty())
        val second = agg.see(frame(1_500L, phones = 1, phoneConf = 0.72))
        assertEquals(1, second.size)
        assertEquals("phoneVisible", second.first().type)
        assertEquals(1, second.first().count)
        assertEquals("model-test", second.first().modelVersion)

        // Same single phone inside the 10 s cooldown stays quiet.
        var t = 2_000L
        while (t < 11_500L) {
            assertTrue(agg.see(frame(t, phones = 1, phoneConf = 0.85)).isEmpty())
            t += 500L
        }
        // Still visible after the cooldown: reported again as ongoing.
        val again = agg.see(frame(11_500L, phones = 1, phoneConf = 0.85))
        assertEquals(1, again.size)
        assertTrue(again.first().durationMs!! >= 10_000L)
    }

    @Test
    fun phoneSustainedPathToleratesAMissButIgnoresSparseWeakFlicker() {
        val agg = IncidentAggregator()
        // Weak (0.25) hits at ~4 fps with one missed frame at 750 ms.
        val pattern = listOf(0L to true, 250L to true, 500L to true, 750L to false, 1_000L to true)
        var events = emptyList<IncidentAggregator.AggregatedEvent>()
        for ((t, hit) in pattern) {
            events = agg.see(frame(t, phones = if (hit) 1 else 0, phoneConf = if (hit) 0.25 else null))
            if (t < 1_000L) assertTrue("no event before 1 s (t=$t)", events.isEmpty())
        }
        assertEquals(1, events.size)
        assertEquals("phoneVisible", events.first().type)

        // A weak detection on one frame per second never confirms.
        val flicker = IncidentAggregator()
        var t = 0L
        var count = 0
        while (t <= 8_000L) {
            val hit = (t % 1_000L) == 0L
            count += flicker.see(frame(t, phones = if (hit) 1 else 0, phoneConf = if (hit) 0.25 else null)).size
            t += 250L
        }
        assertEquals(0, count)
    }

    @Test
    fun secondPhoneEscalatesImmediatelyDespiteCooldown() {
        val agg = IncidentAggregator(cooldownMs = 10_000L)
        assertTrue(agg.see(frame(0L, phones = 1, phoneConf = 0.8)).isEmpty())
        val first = agg.see(frame(250L, phones = 1, phoneConf = 0.8))
        assertEquals(1, first.single().count)

        assertTrue(agg.see(frame(500L, phones = 2, phoneConf = 0.8)).isEmpty())
        val escalated = agg.see(frame(750L, phones = 2, phoneConf = 0.8))
        assertEquals(1, escalated.size)
        assertEquals("phoneVisible", escalated.first().type)
        assertEquals(2, escalated.first().count)
        assertTrue(escalated.first().detail!!.startsWith("2 mobile phones"))

        // Two phones continuing inside the cooldown add nothing new.
        var t = 1_000L
        while (t <= 5_000L) {
            assertTrue(agg.see(frame(t, phones = 2, phoneConf = 0.8)).isEmpty())
            t += 250L
        }
    }

    @Test
    fun additionalPersonSurvivesOneMissedFrame() {
        val agg = IncidentAggregator()
        val counts = listOf(0L to 2, 250L to 2, 500L to 1, 750L to 2, 1_000L to 2)
        var events = emptyList<IncidentAggregator.AggregatedEvent>()
        for ((t, c) in counts) {
            events = agg.see(frame(t, counted = c, secondConf = if (c >= 2) 0.7 else null))
            if (t < 1_000L) assertTrue(events.isEmpty())
        }
        assertEquals(1, events.size)
        assertEquals("additionalPersonVisible", events.first().type)
        assertEquals(2, events.first().count)
        assertEquals(0.7, events.first().confidence!!, 1e-9)
    }

    @Test
    fun noPersonToleratesOccasionalFalsePresenceAndPausesWhenObstructed() {
        val agg = IncidentAggregator()
        var fired: Long? = null
        var i = 0
        var t = 0L
        while (t <= 6_000L) {
            val falsePresence = i % 8 == 7
            val events = agg.see(frame(t, present = falsePresence, counted = if (falsePresence) 1 else 0))
            if (events.any { it.type == "personNotVisible" } && fired == null) fired = t
            i++
            t += 250L
        }
        assertEquals(5_000L, fired)

        // An obstructed camera never reports "no person".
        val dark = IncidentAggregator()
        var t2 = 0L
        var noPerson = 0
        while (t2 <= 8_000L) {
            noPerson += dark.see(frame(t2, present = false, obstructed = true)).count { it.type == "personNotVisible" }
            t2 += 250L
        }
        assertEquals(0, noPerson)
    }

    @Test
    fun speechUsesHysteresisAndMergesShortPauses() {
        val agg = IncidentAggregator()
        var event: IncidentAggregator.AggregatedEvent? = null
        var t = 0L
        while (t <= 2_400L) {
            val p = when {
                t < 640L -> 0.80
                t < 840L -> 0.40 // below onset but above offset: still speech
                t < 1_150L -> 0.10 // 310 ms pause: merged
                else -> 0.80
            }
            val e = agg.vad(t, p)
            if (e != null) {
                assertNull("only one speech event", event)
                assertTrue("not before 1.5 s", t >= 1_500L)
                event = e
            }
            t += 32L
        }
        assertNotNull(event)
        assertEquals("speechActivity", event!!.type)
        assertTrue(event.durationMs!! >= 1_500L)

        // One second of speech followed by silence is too short.
        val short = IncidentAggregator()
        var t2 = 0L
        var n = 0
        while (t2 <= 4_000L) {
            if (short.vad(t2, if (t2 < 1_000L) 0.95 else 0.05) != null) n++
            t2 += 32L
        }
        assertEquals(0, n)

        // Probability that never reaches the 0.50 onset never starts speech.
        val murmur = IncidentAggregator()
        var t3 = 0L
        var m = 0
        while (t3 <= 4_000L) {
            if (murmur.vad(t3, 0.45) != null) m++
            t3 += 32L
        }
        assertEquals(0, m)
    }

    @Test
    fun boundedQueuePreservesEssentialEvents() {
        val agg = IncidentAggregator(maxQueueSize = 3, cooldownMs = 10_000L)
        var speech: IncidentAggregator.AggregatedEvent? = null
        var t = 0L
        while (t <= 2_000L && speech == null) {
            speech = agg.vad(t, 0.8)
            t += 32L
        }
        assertNotNull(speech)

        agg.recordSystemEvent("s1", "a1", 1, 4_000L, "appBackgrounded", durationMs = 1500L)
        agg.recordSystemEvent("s1", "a1", 1, 5_000L, "cameraUnavailable")
        agg.recordSystemEvent("s1", "a1", 1, 6_000L, "monitoringRestored")

        assertEquals(3, agg.queuedCount())
        assertEquals(1, agg.droppedCount())
        val drained = agg.drainQueued()
        // Essential lifecycle/health events preserved; speechActivity evicted first.
        assertTrue(drained.any { it.type == "appBackgrounded" })
        assertTrue(drained.any { it.type == "cameraUnavailable" })
        assertTrue(drained.any { it.type == "monitoringRestored" })
    }

    // ---------------------------------------------------------------- decoder

    @Test
    fun yoloxDecoderDetectsPhoneAndMultiPersonAndRejectsCompetingClass() {
        val raw = FloatArray(YoloxDecoder.NUM_ANCHORS * YoloxDecoder.CHANNELS)
        val stride8Anchor0 = 0 * YoloxDecoder.CHANNELS
        // Person 1 at anchor 0 (grid 0,0 stride 8 -> cx=8, cy=8, w=e^3*8~160, h=e^3*8~160)
        raw[stride8Anchor0] = 1.0f
        raw[stride8Anchor0 + 1] = 1.0f
        raw[stride8Anchor0 + 2] = 3.0f
        raw[stride8Anchor0 + 3] = 3.0f
        raw[stride8Anchor0 + 4] = 0.90f
        raw[stride8Anchor0 + 5 + YoloxDecoder.PERSON_CLASS_ID] = 0.85f

        // Person 2 far away at anchor 50 (x=50, y=0 -> cx=400, cy=8)
        val p2 = 50 * YoloxDecoder.CHANNELS
        raw[p2] = 0.0f
        raw[p2 + 1] = 1.0f
        raw[p2 + 2] = 2.5f
        raw[p2 + 3] = 2.5f
        raw[p2 + 4] = 0.88f
        raw[p2 + 5 + YoloxDecoder.PERSON_CLASS_ID] = 0.80f

        // Competing non-phone object (class 65 remote beats class 67 phone) at anchor 100
        val fakePhone = 100 * YoloxDecoder.CHANNELS
        raw[fakePhone] = 0.0f
        raw[fakePhone + 1] = 0.0f
        raw[fakePhone + 2] = 2.0f
        raw[fakePhone + 3] = 2.0f
        raw[fakePhone + 4] = 0.90f
        raw[fakePhone + 5 + 65] = 0.92f // remote wins!
        raw[fakePhone + 5 + YoloxDecoder.CELL_PHONE_CLASS_ID] = 0.70f

        // Genuine cell phone at anchor 200 (class 67 wins all 80 classes)
        val realPhone = 200 * YoloxDecoder.CHANNELS
        raw[realPhone] = 0.5f
        raw[realPhone + 1] = 0.5f
        raw[realPhone + 2] = 2.0f
        raw[realPhone + 3] = 2.5f
        raw[realPhone + 4] = 0.85f
        raw[realPhone + 5 + YoloxDecoder.CELL_PHONE_CLASS_ID] = 0.78f

        val result = YoloxDecoder.decode(
            rawOutput = raw,
            ratio = 0.65f,
            origWidth = 640,
            origHeight = 480,
        )
        assertEquals(2, result.personCount)
        assertEquals(1, result.phoneCount)
        val phone = result.bestPhone
        assertNotNull(phone)
        assertEquals(YoloxDecoder.CELL_PHONE_CLASS_ID, phone!!.classId)
        assertTrue(phone.confidence > 0.60f)
    }

    @Test
    fun yoloxDecoderMergesNestedPersonBoxesAndKeepsSeveralPhones() {
        val raw = emptyRaw()
        // Large person box [58..358] and a part-of-the-same-person box [172..252] inside it.
        putAnchor(raw, stride = 32, gx = 6, gy = 6, w = 300f, h = 300f, obj = 0.9f, classId = 0, cls = 0.9f)
        putAnchor(raw, stride = 8, gx = 26, gy = 26, w = 80f, h = 80f, obj = 0.85f, classId = 0, cls = 0.8f)
        // Two separate phones on the left and right.
        putAnchor(raw, stride = 16, gx = 5, gy = 20, w = 40f, h = 80f, obj = 0.8f, classId = 67, cls = 0.7f)
        putAnchor(raw, stride = 16, gx = 20, gy = 20, w = 40f, h = 80f, obj = 0.7f, classId = 67, cls = 0.6f)

        val result = YoloxDecoder.decode(raw, ratio = 1f, origWidth = 416, origHeight = 416)
        assertEquals("nested box is the same person", 1, result.persons.size)
        assertEquals(1, result.personCount)
        assertNull(result.secondPersonConfidence)
        assertEquals(2, result.phoneCount)
        assertTrue(result.phones[0].confidence >= result.phones[1].confidence)
    }

    @Test
    fun yoloxDecoderCountsOnlyConfidentAndLargeEnoughPeople() {
        val raw = emptyRaw()
        // Candidate: large and confident.
        putAnchor(raw, stride = 32, gx = 6, gy = 6, w = 300f, h = 300f, obj = 0.9f, classId = 0, cls = 0.9f)
        // Weak second person (0.36): present but not counted.
        putAnchor(raw, stride = 32, gx = 1, gy = 1, w = 100f, h = 100f, obj = 0.6f, classId = 0, cls = 0.6f)
        // Tiny confident blob (10x10 px, < 0.5% of frame): not counted.
        putAnchor(raw, stride = 8, gx = 50, gy = 2, w = 10f, h = 10f, obj = 0.9f, classId = 0, cls = 0.9f)

        val result = YoloxDecoder.decode(raw, ratio = 1f, origWidth = 416, origHeight = 416)
        assertEquals(3, result.persons.size)
        assertEquals(1, result.countedPersons.size)
        assertEquals(1, result.personCount)
        assertTrue(result.personPresent)

        val nobody = YoloxDecoder.decode(emptyRaw(), ratio = 1f, origWidth = 416, origHeight = 416)
        assertFalse(nobody.personPresent)
        assertEquals(0, nobody.personCount)
    }

    @Test
    fun yoloxBgr255PreprocWritesRawBgrChannels() {
        // 2x2 ARGB pixels: (R=10, G=20, B=30), (R=200, G=150, B=100), (R=114, G=114, B=114), (R=255, G=0, B=128)
        val pixels = intArrayOf(
            (0xFF shl 24) or (10 shl 16) or (20 shl 8) or 30,
            (0xFF shl 24) or (200 shl 16) or (150 shl 8) or 100,
            (0xFF shl 24) or (114 shl 16) or (114 shl 8) or 114,
            (0xFF shl 24) or (255 shl 16) or (0 shl 8) or 128,
        )
        val dst = FloatArray(3 * 4)
        YoloxDecoder.fillBgr255Input(pixels, dst, size = 2)
        // Plane 0: B [0..255]
        assertEquals(30f, dst[0], 0.001f)
        assertEquals(100f, dst[1], 0.001f)
        assertEquals(114f, dst[2], 0.001f)
        assertEquals(128f, dst[3], 0.001f)
        // Plane 1: G [0..255]
        assertEquals(20f, dst[4], 0.001f)
        assertEquals(150f, dst[5], 0.001f)
        assertEquals(114f, dst[6], 0.001f)
        assertEquals(0f, dst[7], 0.001f)
        // Plane 2: R [0..255]
        assertEquals(10f, dst[8], 0.001f)
        assertEquals(200f, dst[9], 0.001f)
        assertEquals(114f, dst[10], 0.001f)
        assertEquals(255f, dst[11], 0.001f)
    }

    // ------------------------------------------------------- live indicators

    @Test
    fun liveStatusShowsAStrongPhoneOnTheFirstFrameAndHasNoCooldown() {
        val live = LiveDetectionTracker()
        val on = live.update(frame(0L, phones = 1, phoneConf = 0.6))
        assertNotNull(on)
        assertEquals(1, on!!.status.phones)
        assertEquals(0L, on.phoneOnAfterFirstHitMs)
        // Unchanged state is not re-sent.
        assertNull(live.update(frame(125L, phones = 1, phoneConf = 0.6)))
        // A second phone is shown at once.
        assertEquals(2, live.update(frame(250L, phones = 2, phoneConf = 0.6))!!.status.phones)
        // Phone gone: held through the 500 ms off-delay, then cleared.
        assertNull(live.update(frame(500L)))
        assertNull(live.update(frame(700L)))
        val off = live.update(frame(800L))
        assertNotNull(off)
        assertEquals(0, off!!.status.phones)
        assertFalse(off.status.anyIssue)
        // Shown again immediately: no 10 s cooldown for the live badge.
        assertEquals(1, live.update(frame(900L, phones = 1, phoneConf = 0.5))!!.status.phones)
    }

    @Test
    fun liveStatusNeedsTwoWeakPhoneFramesButOneFrameForExtraPeople() {
        val weak = LiveDetectionTracker()
        assertNull(weak.update(frame(0L, phones = 1, phoneConf = 0.25)))
        val second = weak.update(frame(125L, phones = 1, phoneConf = 0.25))
        assertNotNull(second)
        assertEquals(1, second!!.status.phones)
        assertEquals(125L, second.phoneOnAfterFirstHitMs)

        // Isolated weak hits never light the badge.
        val flicker = LiveDetectionTracker()
        var shown = 0
        var t = 0L
        while (t <= 3_000L) {
            val hit = (t % 500L) == 0L
            if (flicker.update(frame(t, phones = if (hit) 1 else 0, phoneConf = if (hit) 0.25 else null)) != null) shown++
            t += 125L
        }
        assertEquals(0, shown)

        val people = LiveDetectionTracker()
        assertEquals(3, people.update(frame(0L, counted = 3, secondConf = 0.7))!!.status.extraPeople)
    }

    @Test
    fun liveStatusReportsAbsenceAndCoveredCameraAfterTwoFrames() {
        val live = LiveDetectionTracker()
        assertNull(live.update(frame(0L, present = false, counted = 0)))
        assertFalse(live.update(frame(250L, present = false, counted = 0))!!.status.personPresent)
        assertTrue(live.update(frame(500L))!!.status.personPresent)

        assertNull(live.update(frame(750L, obstructed = true)))
        assertTrue(live.update(frame(1_000L, obstructed = true))!!.status.obstructed)
        assertFalse(live.update(frame(1_250L))!!.status.obstructed)
    }

    @Test
    fun liveSpeechTurnsOnAfterAboutOneHundredMillisecondsAndHoldsThroughPauses() {
        val s = LiveSpeechTracker()
        assertNull(s.update(0L, 0.9))
        assertNull(s.update(32L, 0.9))
        assertEquals(true, s.update(64L, 0.9))
        assertNull(s.update(96L, 0.40)) // above the 0.35 offset: still speaking
        assertNull(s.update(128L, 0.10))
        assertNull(s.update(400L, 0.10)) // short pause held
        assertEquals(false, s.update(528L, 0.10))
        // A single loud window (click, cough) does not light the badge.
        assertNull(s.update(600L, 0.9))
        assertNull(s.update(632L, 0.1))
        assertFalse(s.isSpeaking())
    }

    // -------------------------------------------------------------- scheduler

    @Test
    fun frameSchedulerBurstsOnDetectionsAndBacksOffWhenSlowOrHot() {
        val s = FrameScheduler()
        assertTrue(s.shouldSample(0L))
        s.onFrameProcessed(0L, processingMs = 30.0, wantsBurst = false)
        assertEquals(250L, s.currentIntervalMs(10L))
        assertFalse(s.shouldSample(100L))
        assertTrue(s.shouldSample(250L))

        s.onFrameProcessed(250L, processingMs = 30.0, wantsBurst = true)
        assertEquals(125L, s.currentIntervalMs(300L))
        assertEquals(250L, s.currentIntervalMs(250L + 2_001L))

        // Slow device: the duty budget wins (300 ms x 1.25 burst, x 2.5 rest).
        val slow = FrameScheduler()
        slow.onFrameProcessed(0L, processingMs = 300.0, wantsBurst = true)
        assertEquals(375L, slow.currentIntervalMs(10L))
        assertEquals(750L, slow.currentIntervalMs(5_000L))

        // Thermal pressure caps the rate and disables bursts; never slower than 1 fps.
        val hot = FrameScheduler()
        hot.onFrameProcessed(0L, processingMs = 30.0, wantsBurst = true)
        hot.thermalStatus = FrameScheduler.THERMAL_STATUS_MODERATE
        assertEquals(500L, hot.currentIntervalMs(10L))
        hot.thermalStatus = FrameScheduler.THERMAL_STATUS_SEVERE
        assertEquals(1_000L, hot.currentIntervalMs(10L))
    }

    // ---------------------------------------------------------- speech clips

    @Test
    fun speechClipAccumulatorEmitsClipOnSustainedSpeechAndEnforcesMaxCap() {
        val acc = SpeechClipAccumulator(
            sampleRate = 16_000,
            speechThreshold = 0.55,
            minSpeechMs = 640L,
            silenceCutoffMs = 320L,
            maxClipMs = 5_000L,
            cooldownMs = 0L,
            maxClipsPerSession = 2,
        )
        val chunk = ShortArray(512) { 1000 } // 32 ms per chunk
        var elapsed = 0L

        // Feed 25 chunks of speech (800 ms >= 640 ms)
        for (i in 0 until 25) {
            elapsed += 32L
            assertNull(acc.feed(chunk, elapsed, 0.85))
        }
        // Feed 10 chunks of silence (320 ms) -> clip completes!
        var emitted: SpeechClipAccumulator.CompletedClip? = null
        for (i in 0 until 10) {
            elapsed += 32L
            val res = acc.feed(chunk, elapsed, 0.05)
            if (res != null) emitted = res
        }
        assertNotNull(emitted)
        assertTrue(emitted!!.durationMs >= 800L)
        assertEquals(0.85, emitted.peakProbability, 0.001)

        // Emit 2nd clip
        for (i in 0 until 25) {
            elapsed += 32L
            acc.feed(chunk, elapsed, 0.90)
        }
        var second: SpeechClipAccumulator.CompletedClip? = null
        for (i in 0 until 10) {
            elapsed += 32L
            val res = acc.feed(chunk, elapsed, 0.05)
            if (res != null) second = res
        }
        assertNotNull(second)

        // 3rd clip suppressed by maxClipsPerSession = 2
        for (i in 0 until 40) {
            elapsed += 32L
            assertNull(acc.feed(chunk, elapsed, 0.95))
        }
    }

    @Test
    fun clipConfirmationFiresOnceAtTheD032MinimumAndBudgetIsTracked() {
        val chunk = ShortArray(512) { 500 }
        // Owner-approved defaults (D032): VAD >= 0.55, 2 s of speech, 1.5 s silence cut-off.
        val acc = SpeechClipAccumulator(cooldownMs = 0L, maxClipsPerSession = 1)
        var t = 0L
        var confirmations = 0
        var confirmedAt = -1L
        for (i in 0 until 78) { // ~2.5 s of speech
            t += 32L
            assertNull(acc.feed(chunk, t, 0.9))
            if (acc.consumeConfirmation()) {
                confirmations++
                confirmedAt = t
            }
        }
        assertTrue(acc.isCapturing)
        assertEquals(1, confirmations)
        assertTrue("not before 2 s of speech", confirmedAt >= 2_000L)

        var clip: SpeechClipAccumulator.CompletedClip? = null
        for (i in 0 until 50) {
            t += 32L
            acc.feed(chunk, t, 0.05)?.let { clip = it }
            assertFalse(acc.consumeConfirmation())
        }
        assertNotNull("a confirmed clip is always emitted", clip)
        assertTrue(acc.budgetExhausted)

        // 1.6 s of speech stays below the minimum: no alert signal, no clip.
        val short = SpeechClipAccumulator(cooldownMs = 0L)
        var t2 = 0L
        var signalled = false
        for (i in 0 until 50) {
            t2 += 32L
            short.feed(chunk, t2, 0.9)
            if (short.consumeConfirmation()) signalled = true
        }
        for (i in 0 until 60) {
            t2 += 32L
            assertNull(short.feed(chunk, t2, 0.05))
        }
        assertFalse(signalled)
        assertFalse(short.budgetExhausted)
    }
}
