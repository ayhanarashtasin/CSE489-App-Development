package com.example.hr_recruitment.secure_exam

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Versioned Android platform bridge (`hr_recruitment/secure_exam/v1`).
 *
 * Owns FLAG_SECURE, FLAG_KEEP_SCREEN_ON, runtime CAMERA/RECORD_AUDIO prompts,
 * Activity lifecycle/multi-window observers, CameraX analysis, and AudioRecord
 * teardown. Never transfers raw video frames or audio PCM over Flutter channels.
 */
class SecureExamBridge(
    private val activity: Activity,
    private val lifecycleOwner: LifecycleOwner,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "hr_recruitment/secure_exam/v1"
        const val EVENT_CHANNEL = "hr_recruitment/secure_exam/events/v1"
        const val PERMISSION_REQUEST_CODE = 4201
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val coordinator = SecureExamCoordinator()
    private val aggregator = IncidentAggregator()
    private val cameraController = CameraCaptureController(activity.applicationContext)
    private val audioController = AudioVadController(vadEvaluator = null)

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)

    @Volatile
    private var eventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingCamReq: Boolean = false
    private var pendingMicReq: Boolean = false
    private var backgroundedAtMs: Long? = null
    private var sessionStartedAtMs: Long = 0L
    private var envelopeSeq: Int = 0

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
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

    private fun handleGetCapabilities(result: MethodChannel.Result) {
        val pm = activity.packageManager
        val hasFrontCam = pm.hasSystemFeature(PackageManager.FEATURE_CAMERA_FRONT)
        val hasMic = pm.hasSystemFeature(PackageManager.FEATURE_MICROPHONE)
        result.success(
            mapOf(
                "androidSdkInt" to Build.VERSION.SDK_INT,
                "hasFrontCamera" to hasFrontCam,
                "hasMicrophone" to hasMic,
                "multiWindowSupported" to true,
                "secureWindowSupported" to true,
                "modelStatus" to "unapproved_not_bundled",
                "playIntegrityStatus" to "notConfigured",
                "simulated" to false,
            ),
        )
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

    private fun handleStartPreflight(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId") ?: ""
        val policyVersion = call.argument<Int>("policyVersion") ?: 1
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
        if (camGranted) {
            cameraController.start(
                lifecycleOwner = lifecycleOwner,
                onFrameSample = { /* Preflight health check only — no incidents recorded. */ },
                onError = { /* Reported via health state. */ },
            )
        }
        result.success(healthMapFrom(snap))
    }

    private fun handleStopPreflight(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId") ?: ""
        cameraController.stop()
        coordinator.stopPreflight(sessionId)
        result.success(null)
    }

    private fun handleStartMonitoring(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId") ?: ""
        val attemptId = call.argument<String>("attemptId") ?: ""
        val policyVersion = call.argument<Int>("policyVersion") ?: 1
        val camReq = call.argument<Boolean>("cameraRequired") ?: false
        val micReq = call.argument<Boolean>("micRequired") ?: false

        val camGranted = camReq && hasPermission(Manifest.permission.CAMERA)
        val micGranted = micReq && hasPermission(Manifest.permission.RECORD_AUDIO)

        aggregator.reset()
        sessionStartedAtMs = SystemClock.elapsedRealtime()
        backgroundedAtMs = null

        val snap = coordinator.startMonitoring(
            sessionId = sessionId,
            attemptId = attemptId,
            policyVersion = policyVersion,
            cameraActive = camGranted,
            micActive = micGranted,
            cameraRequired = camReq,
            micRequired = micReq,
            inferenceStatus = "model_unapproved_metadata_only",
        )

        if (camGranted) {
            cameraController.start(
                lifecycleOwner = lifecycleOwner,
                onFrameSample = { sample ->
                    if (!coordinator.isCurrentSession(sessionId)) return@start
                    val events = aggregator.recordVisualObservation(
                        sessionId = sessionId,
                        attemptId = attemptId,
                        policyVersion = policyVersion,
                        elapsedMs = sample.elapsedMs,
                        personCount = 1,
                        personConfidence = null,
                        phoneConfidence = null,
                        cameraObstructed = sample.possiblyObstructed,
                        modelVersion = null,
                    )
                    for (e in events) emitEnvelope(sessionId, "incident", e.toMap())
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

        if (micGranted) {
            audioController.start(
                onSpeechProbability = { elapsedMs, prob ->
                    if (!coordinator.isCurrentSession(sessionId)) return@start
                    val evt = aggregator.recordVadObservation(
                        sessionId = sessionId,
                        attemptId = attemptId,
                        policyVersion = policyVersion,
                        elapsedMs = elapsedMs,
                        speechProbability = prob,
                        modelVersion = null,
                    )
                    if (evt != null) emitEnvelope(sessionId, "incident", evt.toMap())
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
            )
        }

        result.success(healthMapFrom(snap))
    }

    private fun handleGetHealth(call: MethodCall, result: MethodChannel.Result) {
        val snap = coordinator.snapshot()
        result.success(healthMapFrom(snap))
    }

    private fun handleStopMonitoring(call: MethodCall, result: MethodChannel.Result) {
        val sessionId = call.argument<String>("sessionId")
        stopSensorsAndWindow(sessionId)
        result.success(null)
    }

    /** Called from MainActivity.onPause: stops sensors immediately (no background capture). */
    fun onActivityPaused() {
        val snap = coordinator.snapshot()
        if (snap.state == SecureExamCoordinator.State.ACTIVE ||
            snap.state == SecureExamCoordinator.State.DEGRADED ||
            snap.state == SecureExamCoordinator.State.PREFLIGHT
        ) {
            backgroundedAtMs = SystemClock.elapsedRealtime()
            cameraController.stop()
            audioController.stop()
        }
    }

    /** Called from MainActivity.onResume: emits interruption duration without auto-restarting capture. */
    fun onActivityResumed() {
        val bgStart = backgroundedAtMs ?: return
        backgroundedAtMs = null
        val snap = coordinator.snapshot()
        val sessionId = snap.sessionId ?: return
        val attemptId = snap.attemptId ?: return
        val dur = (SystemClock.elapsedRealtime() - bgStart).coerceAtLeast(0L)
        val evt = aggregator.recordSystemEvent(
            sessionId = sessionId,
            attemptId = attemptId,
            policyVersion = snap.policyVersion,
            elapsedMs = (SystemClock.elapsedRealtime() - sessionStartedAtMs).coerceAtLeast(0L),
            type = "appBackgrounded",
            durationMs = dur,
            detail = "Activity paused and returned to foreground.",
        )
        emitEnvelope(sessionId, "lifecycle", evt.toMap())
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
                detail = "Android multi-window mode active during attempt.",
            )
            emitEnvelope(snap.sessionId, "lifecycle", evt.toMap())
        }
    }

    fun dispose() {
        stopSensorsAndWindow(null)
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
    }

    private fun stopSensorsAndWindow(sessionId: String?) {
        cameraController.stop()
        audioController.stop()
        coordinator.stopMonitoring(sessionId)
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

    private fun healthMapFrom(snap: SecureExamCoordinator.SessionSnapshot): Map<String, Any?> =
        mapOf(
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
        )
}
