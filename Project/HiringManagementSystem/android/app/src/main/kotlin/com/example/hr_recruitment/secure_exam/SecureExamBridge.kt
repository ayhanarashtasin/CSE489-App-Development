package com.example.hr_recruitment.secure_exam

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.Surface
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.io.File
import java.util.concurrent.Executors

/**
 * Versioned Android platform bridge (`hr_recruitment/secure_exam/v1`).
 *
 * Owns FLAG_SECURE, FLAG_KEEP_SCREEN_ON, Android 14+ ScreenCaptureCallback,
 * runtime CAMERA/RECORD_AUDIO prompts, Activity lifecycle/multi-window
 * observers, CameraX preview texture + YOLOX-Nano ONNX vision analysis,
 * violation JPEG snapshotting, and AudioRecord + Silero VAD v5 speech clips.
 */
class SecureExamBridge(
    private val activity: Activity,
    private val lifecycleOwner: LifecycleOwner,
    messenger: BinaryMessenger,
    private val textureRegistry: TextureRegistry,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "hr_recruitment/secure_exam/v1"
        const val EVENT_CHANNEL = "hr_recruitment/secure_exam/events/v1"
        const val PERMISSION_REQUEST_CODE = 4201
        private const val MAX_EVIDENCE_BOXES = 5
        private val SNAPSHOT_EVENT_TYPES = setOf(
            IncidentAggregator.PHONE,
            IncidentAggregator.MULTI_PERSON,
            IncidentAggregator.NO_PERSON,
        )
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val modelInitExecutor = Executors.newSingleThreadExecutor()
    private val snapshotExecutor = Executors.newSingleThreadExecutor { r -> Thread(r, "hr-secure-evidence") }
    private val coordinator = SecureExamCoordinator()
    private val aggregator = IncidentAggregator()
    private val visionDetector = OnnxVisionDetector(activity.applicationContext)
    private val sileroVad = SileroVadEvaluator(activity.applicationContext)
    private val cameraController = CameraCaptureController(activity.applicationContext)
    private val audioController = AudioVadController(vadEvaluator = { samples ->
        if (sileroVad.isReady) sileroVad.evaluate(samples) else null
    })

    // Instant, unrecorded status for the candidate's badge (D036); guarded by their own monitors.
    private val liveTracker = LiveDetectionTracker()
    private val liveSpeech = LiveSpeechTracker()

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)

    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingCamReq: Boolean = false
    private var pendingMicReq: Boolean = false
    private var backgroundedAtMs: Long? = null
    private var backgroundedSeq: Int? = null
    private var sessionStartedAtMs: Long = 0L
    private var envelopeSeq: Int = 0
    private var previewTextureEntry: TextureRegistry.SurfaceTextureEntry? = null
    private var previewSurface: Surface? = null
    private var screenCaptureCallback: Any? = null

    private data class ActiveSensorConfig(
        val sessionId: String,
        val attemptId: String,
        val policyVersion: Int,
        val camGranted: Boolean,
        val micGranted: Boolean,
        val snapshotOnViolation: Boolean,
        val voiceTranscription: Boolean,
    )

    private var activeSensorConfig: ActiveSensorConfig? = null
    private var preflightCamGranted: Boolean = false

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
        // Warm up verified ONNX models off the main thread so preflight is fast.
        modelInitExecutor.execute {
            visionDetector.initialize()
            sileroVad.initialize()
            // Developer benchmark only: `adb shell setprop log.tag.HrProctorBenchRun DEBUG`
            // (separate from the live summary tag so it never competes with an exam).
            if (Log.isLoggable(VisionBenchmark.RUN_TAG, Log.DEBUG)) {
                Thread({ VisionBenchmark.run(activity.applicationContext) }, "hr-vision-bench").start()
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getCapabilities" -> handleGetCapabilities(result)
                "checkPermissions" -> handleCheckPermissions(call, result)
                "requestPermissions" -> handleRequestPermissions(call, result)
                "setSecureWindow" -> handleSetSecureWindow(call, result)
                "startPreflight" -> handleStartPreflight(call, result)
                "stopPreflight" -> handleStopPreflight(call, result)
                "startMonitoring" -> handleStartMonitoring(call, result)
                "getHealth" -> handleGetHealth(call, result)
                "stopMonitoring" -> handleStopMonitoring(call, result)
                else -> result.notImplemented()
            }
        } catch (e: SecureExamCoordinator.CoordinatorException) {
            result.error(e.code, e.message, null)
        } catch (_: Exception) {
            result.error("INTERNAL", "Unexpected native secure_exam error.", null)
        }
    }

    private fun currentModelStatus(): String = when {
        visionDetector.isReady && sileroVad.isReady -> "ready"
        visionDetector.isReady -> "vision_only_ready"
        sileroVad.isReady -> "audio_only_ready"
        else -> "initializing_or_degraded"
    }

    private fun handleGetCapabilities(result: MethodChannel.Result) {
        val pm = activity.packageManager
        val hasFrontCam = pm.hasSystemFeature(PackageManager.FEATURE_CAMERA_FRONT)
        val hasMic = pm.hasSystemFeature(PackageManager.FEATURE_MICROPHONE)
        // Ensure models have had a chance to initialize off-UI thread before reporting.
        modelInitExecutor.execute {
            if (!visionDetector.isReady) visionDetector.initialize()
            if (!sileroVad.isReady) sileroVad.initialize()
            val status = currentModelStatus()
            mainHandler.post {
                result.success(
                    mapOf(
                        "androidSdkInt" to Build.VERSION.SDK_INT,
                        "hasFrontCamera" to hasFrontCam,
                        "hasMicrophone" to hasMic,
                        "multiWindowSupported" to true,
                        "secureWindowSupported" to true,
                        "modelStatus" to status,
                        "playIntegrityStatus" to "notConfigured",
                        "simulated" to false,
                    ),
                )
            }
        }
    }

    private fun handleCheckPermissions(call: MethodCall, result: MethodChannel.Result) {
        val camReq = call.argument<Boolean>("cameraRequired") ?: false
        val micReq = call.argument<Boolean>("micRequired") ?: false
        result.success(currentPermissionsMap(camReq, micReq))
    }

    private fun handleRequestPermissions(call: MethodCall, result: MethodChannel.Result) {
        if (pendingPermissionResult != null) {
            result.error("SESSION_CONFLICT", "Permission request already in progress.", null)
            return
        }
        val camReq = call.argument<Boolean>("cameraRequired") ?: false
        val micReq = call.argument<Boolean>("micRequired") ?: false
        val toRequest = mutableListOf<String>()
        if (camReq && !hasPermission(Manifest.permission.CAMERA)) {
            toRequest += Manifest.permission.CAMERA
        }
        if (micReq && !hasPermission(Manifest.permission.RECORD_AUDIO)) {
            toRequest += Manifest.permission.RECORD_AUDIO
        }
        if (toRequest.isEmpty()) {
            result.success(currentPermissionsMap(camReq, micReq))
            return
        }
        pendingPermissionResult = result
        pendingCamReq = camReq
        pendingMicReq = micReq
        ActivityCompat.requestPermissions(
            activity,
            toRequest.toTypedArray(),
            PERMISSION_REQUEST_CODE,
        )
    }

    fun onRequestPermissionsResult(requestCode: Int): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        val pending = pendingPermissionResult ?: return false
        pendingPermissionResult = null
        mainHandler.post {
            pending.success(currentPermissionsMap(pendingCamReq, pendingMicReq))
        }
        return true
    }

    private fun handleSetSecureWindow(call: MethodCall, result: MethodChannel.Result) {
        val enabled = call.argument<Boolean>("enabled")
        val sessionId = call.argument<String>("sessionId") ?: ""
        if (enabled == null || sessionId.isBlank()) {
            result.error("INVALID_ARGUMENT", "enabled and sessionId are required.", null)
            return
        }
        mainHandler.post {
            try {
                if (enabled) {
                    activity.window.addFlags(
                        WindowManager.LayoutParams.FLAG_SECURE or
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                    )
                } else {
                    activity.window.clearFlags(
                        WindowManager.LayoutParams.FLAG_SECURE or
                            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                    )
                }
                val applied = coordinator.setSecureWindowState(sessionId, enabled)
                result.success(applied)
            } catch (_: Exception) {
                result.error("INTERNAL", "Failed to update secure window flag.", null)
            }
        }
    }

    private fun ensurePreviewTexture(): Long {
        val existing = previewTextureEntry
        if (existing != null && previewSurface?.isValid == true) {
            return existing.id()
        }
        releasePreviewTexture()
        val entry = textureRegistry.createSurfaceTexture()
        entry.surfaceTexture().setDefaultBufferSize(640, 480)
        previewTextureEntry = entry
        previewSurface = Surface(entry.surfaceTexture())
        return entry.id()
    }

    private fun releasePreviewTexture() {
        try {
            previewSurface?.release()
        } catch (_: Exception) {
        }
        previewSurface = null
        try {
            previewTextureEntry?.release()
        } catch (_: Exception) {
        }
        previewTextureEntry = null
    }

    private fun handleStartPreflight(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId") ?: ""
        val policyVersion = call.argument<Int>("policyVersion") ?: 2
        val camReq = call.argument<Boolean>("cameraRequired") ?: false
        val micReq = call.argument<Boolean>("micRequired") ?: false

        val camGranted = camReq && hasPermission(Manifest.permission.CAMERA)
        val micGranted = micReq && hasPermission(Manifest.permission.RECORD_AUDIO)

        val snap = coordinator.startPreflight(
            sessionId = sessionId,
            policyVersion = policyVersion,
            cameraActive = camGranted,
            micActive = micGranted,
        )
        var texId: Long? = null
        preflightCamGranted = camGranted
        if (camGranted) {
            texId = ensurePreviewTexture()
            startPreflightCamera(sessionId)
        }
        result.success(healthMapFrom(snap, textureId = texId))
    }

    /** Resets the instant badge and tells Dart, so no stale state survives a restart. */
    private fun resetLiveStatus(sessionId: String) {
        synchronized(liveTracker) { liveTracker.reset() }
        emitEnvelope(sessionId, "health", LiveDetectionTracker.Status().toPayload(sessionId, 0L, null))
    }

    /** Preflight preview: live status only, never incidents. */
    private fun startPreflightCamera(sessionId: String) {
        resetLiveStatus(sessionId)
        cameraController.start(
            lifecycleOwner = lifecycleOwner,
            previewSurface = previewSurface,
            detector = visionDetector,
            onFrameAnalyzed = { sample, _ ->
                if (coordinator.isCurrentSession(sessionId)) {
                    publishLiveStatus(
                        sessionId,
                        IncidentAggregator.VisualObservation.from(
                            elapsedMs = sample.elapsedMs,
                            cameraObstructed = sample.possiblyObstructed,
                            vision = sample.vision,
                        ),
                        sample,
                    )
                }
            },
            onError = { /* Reported via health state. */ },
        )
    }

    /** Emits a `health` liveStatus envelope when what the camera sees changes. */
    private fun publishLiveStatus(
        sessionId: String,
        observation: IncidentAggregator.VisualObservation,
        sample: CameraCaptureController.FrameAnalysisResult,
    ) {
        val change = synchronized(liveTracker) { liveTracker.update(observation) } ?: return
        emitEnvelope(
            sessionId,
            "health",
            change.status.toPayload(
                sessionId = sessionId,
                elapsedMs = observation.elapsedMs,
                phoneConfidence = sample.vision?.bestPhone?.confidence?.toDouble(),
            ),
        )
        if (Log.isLoggable(CameraCaptureController.PERF_LOG_TAG, Log.DEBUG)) {
            val s = change.status
            Log.d(
                CameraCaptureController.PERF_LOG_TAG,
                "liveStatus phones=${s.phones} people=${s.extraPeople} present=${s.personPresent} " +
                    "obstructed=${s.obstructed} phone_on_after_first_hit=${change.phoneOnAfterFirstHitMs ?: "-"}ms " +
                    "people_on_after_first_hit=${change.peopleOnAfterFirstHitMs ?: "-"}ms " +
                    "frame=${"%.1f".format(sample.processingMs)}ms",
            )
        }
    }

    private fun handleStopPreflight(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId") ?: ""
        if (coordinator.stopPreflight(sessionId)) {
            preflightCamGranted = false
            cameraController.stop()
            releasePreviewTexture()
        }
        result.success(null)
    }

    private fun handleStartMonitoring(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId") ?: ""
        val attemptId = call.argument<String>("attemptId") ?: ""
        val policyVersion = call.argument<Int>("policyVersion") ?: 2
        val camReq = call.argument<Boolean>("cameraRequired") ?: false
        val micReq = call.argument<Boolean>("micRequired") ?: false
        val snapshotOnViolation = call.argument<Boolean>("snapshotOnViolation") ?: true
        val voiceTranscription = call.argument<Boolean>("voiceTranscription") ?: false

        val camGranted = camReq && hasPermission(Manifest.permission.CAMERA)
        val micGranted = micReq && hasPermission(Manifest.permission.RECORD_AUDIO)

        preflightCamGranted = false
        cameraController.stop()
        audioController.stop()
        aggregator.reset()
        sileroVad.reset()
        sessionStartedAtMs = SystemClock.elapsedRealtime()
        backgroundedAtMs = null
        backgroundedSeq = null

        val snap = coordinator.startMonitoring(
            sessionId = sessionId,
            attemptId = attemptId,
            policyVersion = policyVersion,
            cameraActive = camGranted,
            micActive = micGranted,
            cameraRequired = camReq,
            micRequired = micReq,
            inferenceStatus = currentModelStatus(),
        )

        registerScreenCaptureCallback(sessionId, attemptId, policyVersion)

        val config = ActiveSensorConfig(
            sessionId = sessionId,
            attemptId = attemptId,
            policyVersion = policyVersion,
            camGranted = camGranted,
            micGranted = micGranted,
            snapshotOnViolation = snapshotOnViolation,
            voiceTranscription = voiceTranscription,
        )
        activeSensorConfig = config
        val texId = startMonitoringSensors(config)
        result.success(healthMapFrom(snap, textureId = texId))
    }

    private fun startMonitoringSensors(cfg: ActiveSensorConfig): Long? {
        val sessionId = cfg.sessionId
        val attemptId = cfg.attemptId
        val policyVersion = cfg.policyVersion
        var texId: Long? = null
        if (cfg.camGranted) {
            texId = ensurePreviewTexture()
            resetLiveStatus(sessionId)
            cameraController.start(
                lifecycleOwner = lifecycleOwner,
                previewSurface = previewSurface,
                // Always attach: frames are analyzed as soon as the model finishes
                // loading instead of staying disabled for the whole session.
                detector = visionDetector,
                sessionStartMs = sessionStartedAtMs,
                onFrameAnalyzed = { sample, snapshotProvider ->
                    if (!coordinator.isCurrentSession(sessionId)) return@start
                    val vision = sample.vision
                    val observation = IncidentAggregator.VisualObservation.from(
                        elapsedMs = sample.elapsedMs,
                        cameraObstructed = sample.possiblyObstructed,
                        vision = vision,
                    )
                    // Instant badge first (unrecorded), then the persistence rules
                    // that decide what is recorded for HR.
                    publishLiveStatus(sessionId, observation, sample)
                    val events = aggregator.recordVisualObservation(
                        sessionId = sessionId,
                        attemptId = attemptId,
                        policyVersion = policyVersion,
                        observation = observation,
                        modelVersion = if (vision != null) YoloxDecoder.EVENT_MODEL_VERSION else null,
                    ).map { e -> e.copy(boundingBox = evidenceFor(e, vision).boundingBox) }
                    if (events.isEmpty()) return@start
                    val wantsSnapshot = cfg.snapshotOnViolation && events.any { it.type in SNAPSHOT_EVENT_TYPES }
                    // The provider is valid only inside this callback: copy the frame now,
                    // then annotate/encode off the camera thread so analysis never stalls.
                    // Every event goes through the same queue to keep emission order.
                    val upright = if (wantsSnapshot) snapshotProvider.createUprightBitmap() else null
                    submitEvidence(sessionId, attemptId, events, vision, upright)
                },
                onError = { msg ->
                    if (!coordinator.isCurrentSession(sessionId)) return@start
                    val evt = aggregator.recordSystemEvent(
                        sessionId = sessionId,
                        attemptId = attemptId,
                        policyVersion = policyVersion,
                        elapsedMs = SystemClock.elapsedRealtime() - sessionStartedAtMs,
                        type = "cameraUnavailable",
                        detail = msg,
                    )
                    emitEnvelope(sessionId, "incident", evt.toMap())
                },
            )
        }

        if (cfg.micGranted) {
            // New capture = discontinuity: restart recurrent VAD state and hysteresis.
            sileroVad.reset()
            aggregator.resetSpeech()
            synchronized(liveSpeech) { liveSpeech.reset() }
            audioController.start(
                onSpeechProbability = { elapsedMs, prob, clipCapture ->
                    if (!coordinator.isCurrentSession(sessionId)) return@start
                    // Instant, unrecorded "speaking" badge.
                    synchronized(liveSpeech) { liveSpeech.update(elapsedMs, prob) }?.let { speaking ->
                        emitEnvelope(
                            sessionId,
                            "health",
                            mapOf(
                                "schemaVersion" to 1,
                                "sessionId" to sessionId,
                                "type" to LiveDetectionTracker.LIVE_SPEECH_TYPE,
                                "elapsedMs" to elapsedMs,
                                "speaking" to speaking,
                                "source" to "native",
                            ),
                        )
                    }
                    if (clipCapture != null) {
                        // Transcription on: clips carry the HR records under D032's rules
                        // (2 s of speech, 12 clips). Alert the candidate the moment a clip
                        // is confirmed instead of after it ends; this signal is never recorded.
                        if (clipCapture.consumeConfirmation()) {
                            emitEnvelope(sessionId, "health", liveSpeechPayload(sessionId, attemptId, policyVersion, elapsedMs, prob))
                        }
                        // Only once the clip budget is spent do metadata-only speech
                        // records take over, so monitoring has no gap and the server's
                        // 12-clip cap is not consumed early.
                        if (!clipCapture.budgetExhausted) return@start
                    }
                    val evt = aggregator.recordVadObservation(
                        sessionId = sessionId,
                        attemptId = attemptId,
                        policyVersion = policyVersion,
                        elapsedMs = elapsedMs,
                        speechProbability = prob,
                        modelVersion = if (sileroVad.isReady) SileroVadEvaluator.EVENT_MODEL_VERSION else null,
                    ) ?: return@start
                    emitEnvelope(sessionId, "incident", evt.toMap())
                },
                onError = { msg ->
                    if (!coordinator.isCurrentSession(sessionId)) return@start
                    val evt = aggregator.recordSystemEvent(
                        sessionId = sessionId,
                        attemptId = attemptId,
                        policyVersion = policyVersion,
                        elapsedMs = SystemClock.elapsedRealtime() - sessionStartedAtMs,
                        type = "microphoneUnavailable",
                        detail = msg,
                    )
                    emitEnvelope(sessionId, "incident", evt.toMap())
                },
                recordSpeechClips = cfg.voiceTranscription && sileroVad.isReady,
                cacheDir = activity.cacheDir,
                attemptId = attemptId,
                sessionStartMs = sessionStartedAtMs,
                onSpeechClipReady = { clip ->
                    if (!coordinator.isCurrentSession(sessionId)) {
                        try {
                            File(clip.filePath).delete()
                        } catch (_: Exception) {
                        }
                        return@start
                    }
                    val evt = aggregator.recordSystemEvent(
                        sessionId = sessionId,
                        attemptId = attemptId,
                        policyVersion = policyVersion,
                        elapsedMs = clip.elapsedMs,
                        type = "speechActivity",
                        durationMs = clip.durationMs,
                        detail = "Sustained speech clip ready for transcription.",
                    )
                    val payload = evt.toMap().toMutableMap()
                    payload["audioClipPath"] = clip.filePath
                    payload["confidence"] = clip.confidence
                    payload["modelVersion"] = SileroVadEvaluator.EVENT_MODEL_VERSION
                    emitEnvelope(sessionId, "incident", payload)
                },
            )
        }

        return texId
    }

    /** Alert-only payload for a confirmed transcription clip (envelope kind `health`). */
    private fun liveSpeechPayload(
        sessionId: String,
        attemptId: String,
        policyVersion: Int,
        elapsedMs: Long,
        probability: Double,
    ): Map<String, Any?> = mapOf(
        "schemaVersion" to 1,
        "sessionId" to sessionId,
        "attemptId" to attemptId,
        "type" to IncidentAggregator.SPEECH,
        "elapsedMs" to elapsedMs,
        "confidence" to probability,
        "modelVersion" to SileroVadEvaluator.EVENT_MODEL_VERSION,
        "policyVersion" to policyVersion,
        "source" to "native",
        "phase" to "live",
        "detail" to "Sustained speech confirmed; clip will be transcribed for HR review.",
    )

    private data class Evidence(
        val boxes: List<YoloxDecoder.DetectionBox>,
        val label: String,
        val boundingBox: Map<String, Any?>?,
    )

    /** Boxes, banner label and stored bounding-box metadata for a model event. */
    private fun evidenceFor(
        event: IncidentAggregator.AggregatedEvent,
        vision: YoloxDecoder.VisionResult?,
    ): Evidence {
        fun boxMeta(boxes: List<YoloxDecoder.DetectionBox>, count: Int): Map<String, Any?>? {
            val primary = boxes.firstOrNull() ?: return null
            val meta = LinkedHashMap<String, Any?>(primary.toMap())
            meta["count"] = count
            meta["boxes"] = boxes.take(MAX_EVIDENCE_BOXES).map { it.toMap() }
            return meta
        }
        return when (event.type) {
            IncidentAggregator.PHONE -> {
                val phones = vision?.phones.orEmpty()
                val count = maxOf(event.count ?: 1, phones.size)
                val pct = ((phones.firstOrNull()?.confidence ?: 0f) * 100f).toInt()
                Evidence(
                    boxes = phones,
                    label = if (phones.size >= 2) "${phones.size} Mobile Phones" else "Mobile Phone $pct%",
                    boundingBox = boxMeta(phones, count),
                )
            }
            IncidentAggregator.MULTI_PERSON -> {
                val people = vision?.personBoxes.orEmpty()
                val count = maxOf(event.count ?: 2, people.size)
                Evidence(people, "${people.size} Persons Detected", boxMeta(people, count))
            }
            IncidentAggregator.NO_PERSON -> Evidence(emptyList(), "No Person Visible", null)
            else -> Evidence(emptyList(), event.type, null)
        }
    }

    /** Annotates and encodes evidence on a background thread, then emits in order. */
    private fun submitEvidence(
        sessionId: String,
        attemptId: String,
        events: List<IncidentAggregator.AggregatedEvent>,
        vision: YoloxDecoder.VisionResult?,
        upright: android.graphics.Bitmap?,
    ) {
        val task = Runnable {
            try {
                for (e in events) {
                    if (!coordinator.isCurrentSession(sessionId)) break
                    var enriched = e
                    if (upright != null && e.type in SNAPSHOT_EVENT_TYPES) {
                        val evidence = evidenceFor(e, vision)
                        val path = SnapshotEncoder.saveAnnotatedSnapshot(
                            cacheDir = activity.cacheDir,
                            attemptId = attemptId,
                            sequence = e.sequence,
                            sourceBitmap = upright,
                            boxes = evidence.boxes,
                            label = evidence.label,
                        )
                        enriched = e.copy(snapshotPath = path)
                    }
                    if (Log.isLoggable(CameraCaptureController.PERF_LOG_TAG, Log.DEBUG)) {
                        Log.d(
                            CameraCaptureController.PERF_LOG_TAG,
                            "incident type=${e.type} count=${e.count ?: "-"} " +
                                "after_first_hit=${e.durationMs ?: "-"}ms",
                        )
                    }
                    emitEnvelope(sessionId, "incident", enriched.toMap())
                }
            } finally {
                upright?.recycle()
            }
        }
        try {
            snapshotExecutor.execute(task)
        } catch (_: Exception) {
            // Executor shut down (disposal): drop the frame copy.
            upright?.recycle()
        }
    }

    private fun registerScreenCaptureCallback(
        sessionId: String,
        attemptId: String,
        policyVersion: Int,
    ) {
        unregisterScreenCaptureCallback()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val cb = Activity.ScreenCaptureCallback {
                if (!coordinator.isCurrentSession(sessionId)) return@ScreenCaptureCallback
                val evt = aggregator.recordSystemEvent(
                    sessionId = sessionId,
                    attemptId = attemptId,
                    policyVersion = policyVersion,
                    elapsedMs = (SystemClock.elapsedRealtime() - sessionStartedAtMs).coerceAtLeast(0L),
                    type = "screenshotAttempted",
                    detail = "Android detected a screenshot capture attempt during the exam.",
                )
                emitEnvelope(sessionId, "incident", evt.toMap())
            }
            try {
                activity.registerScreenCaptureCallback(activity.mainExecutor, cb)
                screenCaptureCallback = cb
            } catch (_: Exception) {
            }
        }
    }

    private fun unregisterScreenCaptureCallback() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val cb = screenCaptureCallback as? Activity.ScreenCaptureCallback
            if (cb != null) {
                try {
                    activity.unregisterScreenCaptureCallback(cb)
                } catch (_: Exception) {
                }
            }
        }
        screenCaptureCallback = null
    }

    private fun handleGetHealth(call: MethodCall, result: MethodChannel.Result) {
        val snap = coordinator.snapshot()
        result.success(healthMapFrom(snap, textureId = previewTextureEntry?.id()))
    }

    private fun handleStopMonitoring(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId")
        stopSensorsAndWindow(sessionId)
        result.success(null)
    }

    /** Stops sensors immediately on pause and emits appBackgrounded for strike enforcement. */
    fun onActivityPaused() {
        val snap = coordinator.snapshot()
        if (snap.state == SecureExamCoordinator.State.ACTIVE ||
            snap.state == SecureExamCoordinator.State.DEGRADED ||
            snap.state == SecureExamCoordinator.State.PREFLIGHT
        ) {
            backgroundedAtMs = SystemClock.elapsedRealtime()
            cameraController.stop()
            audioController.stop()

            if (snap.state != SecureExamCoordinator.State.PREFLIGHT &&
                snap.sessionId != null && snap.attemptId != null
            ) {
                val evt = aggregator.recordSystemEvent(
                    sessionId = snap.sessionId,
                    attemptId = snap.attemptId,
                    policyVersion = snap.policyVersion,
                    elapsedMs = (SystemClock.elapsedRealtime() - sessionStartedAtMs).coerceAtLeast(0L),
                    type = "appBackgrounded",
                    detail = "Candidate left or minimized the exam app.",
                )
                backgroundedSeq = evt.sequence
                val payload = evt.toMap().toMutableMap()
                payload["phase"] = "paused"
                emitEnvelope(snap.sessionId, "lifecycle", payload)
            }
        }
    }

    /** Emits interruption duration on resume and restarts foreground sensors if still active. */
    fun onActivityResumed() {
        val bgStart = backgroundedAtMs ?: return
        backgroundedAtMs = null
        val prevSeq = backgroundedSeq
        backgroundedSeq = null
        val snap = coordinator.snapshot()
        if (snap.state == SecureExamCoordinator.State.PREFLIGHT && preflightCamGranted) {
            ensurePreviewTexture()
            snap.sessionId?.let { startPreflightCamera(it) }
            return
        }
        val sessionId = snap.sessionId ?: return
        val attemptId = snap.attemptId ?: return
        val dur = (SystemClock.elapsedRealtime() - bgStart).coerceAtLeast(0L)
        val payload = mapOf<String, Any?>(
            "schemaVersion" to 1,
            "sessionId" to sessionId,
            "attemptId" to attemptId,
            "sequence" to (prevSeq ?: 1),
            "type" to "appBackgrounded",
            "elapsedMs" to (SystemClock.elapsedRealtime() - sessionStartedAtMs).coerceAtLeast(0L),
            "durationMs" to dur,
            "policyVersion" to snap.policyVersion,
            "source" to "native",
            "detail" to "Returned to exam after ${dur / 1000}s away.",
            "phase" to "resumed",
        )
        emitEnvelope(sessionId, "lifecycle", payload)
        val cfg = activeSensorConfig
        if (cfg != null && cfg.sessionId == sessionId &&
            (snap.state == SecureExamCoordinator.State.ACTIVE ||
                snap.state == SecureExamCoordinator.State.DEGRADED)
        ) {
            startMonitoringSensors(cfg)
        }
    }

    fun onMultiWindowChanged(isInMultiWindow: Boolean) {
        val snap = coordinator.updateMultiWindow(isInMultiWindow)
        if (isInMultiWindow && snap.sessionId != null && snap.attemptId != null) {
            val evt = aggregator.recordSystemEvent(
                sessionId = snap.sessionId,
                attemptId = snap.attemptId,
                policyVersion = snap.policyVersion,
                elapsedMs = (SystemClock.elapsedRealtime() - sessionStartedAtMs).coerceAtLeast(0L),
                type = "multiWindowDetected",
                detail = "Android split-screen / multi-window mode detected during exam.",
            )
            emitEnvelope(snap.sessionId, "lifecycle", evt.toMap())
        }
    }

    fun dispose() {
        stopSensorsAndWindow(null)
        snapshotExecutor.shutdownNow()
        visionDetector.close()
        sileroVad.close()
        modelInitExecutor.shutdownNow()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
    }

    private fun stopSensorsAndWindow(sessionId: String?) {
        val current = coordinator.snapshot()
        if (!sessionId.isNullOrBlank() &&
            current.sessionId != null &&
            current.sessionId != sessionId
        ) {
            return
        }
        coordinator.stopMonitoring(sessionId)
        activeSensorConfig = null
        preflightCamGranted = false
        unregisterScreenCaptureCallback()
        cameraController.stop()
        audioController.stop()
        releasePreviewTexture()
        SnapshotEncoder.clearCache(activity.cacheDir)
        mainHandler.post {
            try {
                activity.window.clearFlags(
                    WindowManager.LayoutParams.FLAG_SECURE or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                )
            } catch (_: Exception) {
            }
        }
    }

    private fun emitEnvelope(sessionId: String, kind: String, payload: Map<String, Any?>) {
        val sink = eventSink ?: return
        envelopeSeq += 1
        val envelope = mapOf(
            "schemaVersion" to 1,
            "sessionId" to sessionId,
            "sequence" to envelopeSeq,
            "kind" to kind,
            "payload" to payload,
        )
        mainHandler.post {
            try {
                sink.success(envelope)
            } catch (_: Exception) {
            }
        }
    }

    private fun hasPermission(permission: String): Boolean =
        ContextCompat.checkSelfPermission(activity, permission) == PackageManager.PERMISSION_GRANTED

    private fun currentPermissionsMap(camReq: Boolean, micReq: Boolean): Map<String, String> {
        val pm = activity.packageManager
        val camState = when {
            !pm.hasSystemFeature(PackageManager.FEATURE_CAMERA_FRONT) -> "unavailable"
            hasPermission(Manifest.permission.CAMERA) -> "granted"
            !camReq -> "denied"
            else -> "denied"
        }
        val micState = when {
            !pm.hasSystemFeature(PackageManager.FEATURE_MICROPHONE) -> "unavailable"
            hasPermission(Manifest.permission.RECORD_AUDIO) -> "granted"
            !micReq -> "denied"
            else -> "denied"
        }
        return mapOf("camera" to camState, "microphone" to micState)
    }

    private fun healthMapFrom(
        snap: SecureExamCoordinator.SessionSnapshot,
        textureId: Long? = null,
    ): Map<String, Any?> = mapOf(
        "sessionId" to (snap.sessionId ?: ""),
        "state" to snap.state.name.lowercase(),
        "cameraActive" to snap.cameraActive,
        "micActive" to snap.micActive,
        "secureWindowActive" to snap.secureWindowActive,
        "inMultiWindow" to snap.inMultiWindow,
        "inferenceStatus" to snap.inferenceStatus,
        "queuedEvents" to aggregator.queuedCount(),
        "droppedEvents" to aggregator.droppedCount(),
        "simulated" to false,
        "textureId" to textureId,
        // Pipeline timing/coverage counters only (no image data), for A037 evidence.
        "visionRuntime" to visionDetector.runtimeLabel,
        "visionStats" to cameraController.perfSnapshot(),
    )
}
