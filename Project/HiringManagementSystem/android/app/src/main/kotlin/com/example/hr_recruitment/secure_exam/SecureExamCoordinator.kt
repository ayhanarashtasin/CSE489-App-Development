package com.example.hr_recruitment.secure_exam

/**
 * Pure-Kotlin single-session state machine owning native foreground exam monitoring.
 *
 * State transitions (ai-proctoring.md section 7):
 *   IDLE -> PREFLIGHT -> IDLE -> STARTING -> ACTIVE/DEGRADED -> STOPPING -> IDLE
 * Stop is idempotent from any state. Stale session callbacks are ignored.
 */
class SecureExamCoordinator {
    enum class State {
        IDLE,
        PREFLIGHT,
        STARTING,
        ACTIVE,
        DEGRADED,
        STOPPING,
    }

    data class SessionSnapshot(
        val sessionId: String?,
        val attemptId: String?,
        val state: State,
        val policyVersion: Int,
        val cameraActive: Boolean,
        val micActive: Boolean,
        val secureWindowActive: Boolean,
        val inMultiWindow: Boolean,
        val inferenceStatus: String,
    )

    class CoordinatorException(
        val code: String,
        override val message: String,
    ) : RuntimeException(message)

    private val lock = Any()
    private var state: State = State.IDLE
    private var activeSessionId: String? = null
    private var activeAttemptId: String? = null
    private var policyVersion: Int = 1
    private var cameraActive: Boolean = false
    private var micActive: Boolean = false
    private var secureWindowActive: Boolean = false
    private var inMultiWindow: Boolean = false
    private var inferenceStatus: String = "unapproved_not_bundled"

    fun startPreflight(
        sessionId: String,
        policyVersion: Int,
        cameraActive: Boolean,
        micActive: Boolean,
    ): SessionSnapshot = synchronized(lock) {
        if (sessionId.isBlank()) {
            throw CoordinatorException("INVALID_ARGUMENT", "sessionId must not be blank.")
        }
        if (state != State.IDLE && activeSessionId != sessionId) {
            throw CoordinatorException(
                "SESSION_CONFLICT",
                "Another monitoring session is already active.",
            )
        }
        activeSessionId = sessionId
        activeAttemptId = null
        this.policyVersion = policyVersion
        this.cameraActive = cameraActive
        this.micActive = micActive
        this.state = State.PREFLIGHT
        snapshotLocked()
    }

    fun stopPreflight(sessionId: String): Boolean = synchronized(lock) {
        if (state == State.PREFLIGHT && (sessionId.isBlank() || activeSessionId == sessionId)) {
            resetLocked()
            return true
        }
        false
    }

    fun startMonitoring(
        sessionId: String,
        attemptId: String,
        policyVersion: Int,
        cameraActive: Boolean,
        micActive: Boolean,
        cameraRequired: Boolean,
        micRequired: Boolean,
        inferenceStatus: String,
    ): SessionSnapshot = synchronized(lock) {
        if (sessionId.isBlank() || attemptId.isBlank()) {
            throw CoordinatorException(
                "INVALID_ARGUMENT",
                "sessionId and attemptId are required.",
            )
        }
        if (state != State.IDLE && state != State.PREFLIGHT && activeSessionId != sessionId) {
            throw CoordinatorException(
                "SESSION_CONFLICT",
                "Another monitoring session is already active.",
            )
        }
        state = State.STARTING
        activeSessionId = sessionId
        activeAttemptId = attemptId
        this.policyVersion = policyVersion
        this.cameraActive = cameraActive
        this.micActive = micActive
        this.inferenceStatus = inferenceStatus
        val degraded = (cameraRequired && !cameraActive) || (micRequired && !micActive)
        state = if (degraded) State.DEGRADED else State.ACTIVE
        snapshotLocked()
    }

    fun setSecureWindowState(sessionId: String, enabled: Boolean): Boolean = synchronized(lock) {
        if (sessionId.isBlank()) {
            throw CoordinatorException("INVALID_ARGUMENT", "sessionId is required.")
        }
        secureWindowActive = enabled
        secureWindowActive
    }

    fun updateMultiWindow(inMultiWindow: Boolean): SessionSnapshot = synchronized(lock) {
        this.inMultiWindow = inMultiWindow
        snapshotLocked()
    }

    fun isCurrentSession(sessionId: String?): Boolean = synchronized(lock) {
        sessionId != null && activeSessionId == sessionId &&
            (state == State.PREFLIGHT || state == State.ACTIVE || state == State.DEGRADED)
    }

    fun stopMonitoring(sessionId: String?): Boolean = synchronized(lock) {
        if (state == State.IDLE) return false
        if (!sessionId.isNullOrBlank() && activeSessionId != null && activeSessionId != sessionId) {
            return false
        }
        state = State.STOPPING
        resetLocked()
        true
    }

    fun snapshot(): SessionSnapshot = synchronized(lock) { snapshotLocked() }

    private fun resetLocked() {
        activeSessionId = null
        activeAttemptId = null
        cameraActive = false
        micActive = false
        secureWindowActive = false
        state = State.IDLE
    }

    private fun snapshotLocked(): SessionSnapshot = SessionSnapshot(
        sessionId = activeSessionId,
        attemptId = activeAttemptId,
        state = state,
        policyVersion = policyVersion,
        cameraActive = cameraActive,
        micActive = micActive,
        secureWindowActive = secureWindowActive,
        inMultiWindow = inMultiWindow,
        inferenceStatus = inferenceStatus,
    )
}
