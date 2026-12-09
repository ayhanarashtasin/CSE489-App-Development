import 'dart:async';

import '../../../shared/domain/proctoring_models.dart';
import '../../../shared/domain/repositories.dart';

/// Visibly labeled simulated ProctoringPort used before native Kotlin bridge
/// activation and in host unit/widget tests.
///
/// Never claims real hardware capture or verified Play Integrity.
class SimulatedProctoringPort implements ProctoringPort {
  SimulatedProctoringPort({
    this.cameraPermission = PermissionGrantState.granted,
    this.micPermission = PermissionGrantState.granted,
    this.hasFrontCamera = true,
    this.hasMicrophone = true,
  });

  PermissionGrantState cameraPermission;
  PermissionGrantState micPermission;
  final bool hasFrontCamera;
  final bool hasMicrophone;

  final StreamController<NativeEvent> _eventsController =
      StreamController<NativeEvent>.broadcast();

  String? _activeSessionId;
  String _state = 'idle';
  bool _secureWindow = false;
  bool _cameraActive = false;
  bool _micActive = false;
  int _sequence = 0;

  bool get secureWindowEnabled => _secureWindow;
  String? get activeSessionId => _activeSessionId;

  void emitSimulatedEvent({
    required NativeEventKind kind,
    required Map<String, Object?> payload,
    String? sessionId,
  }) {
    final targetSession = sessionId ?? _activeSessionId;
    if (targetSession == null) return;
    _sequence++;
    _eventsController.add(
      NativeEvent(
        sessionId: targetSession,
        sequence: _sequence,
        kind: kind,
        payload: payload,
      ),
    );
  }

  Future<void> dispose() async {
    await _eventsController.close();
  }

  @override
  Stream<NativeEvent> get events => _eventsController.stream;

  @override
  Future<CapabilityReport> getCapabilities() async => CapabilityReport(
    androidSdkInt: 36,
    hasFrontCamera: hasFrontCamera,
    hasMicrophone: hasMicrophone,
    multiWindowSupported: true,
    secureWindowSupported: true,
    modelStatus: 'unapproved_not_bundled',
    playIntegrityStatus: 'notConfigured',
    simulated: true,
  );

  @override
  Future<PermissionStatusMap> checkPermissions({
    required bool cameraRequired,
    required bool micRequired,
  }) async => PermissionStatusMap(
    camera: hasFrontCamera
        ? cameraPermission
        : PermissionGrantState.unavailable,
    microphone: hasMicrophone
        ? micPermission
        : PermissionGrantState.unavailable,
  );

  @override
  Future<PermissionStatusMap> requestPermissions({
    required bool cameraRequired,
    required bool micRequired,
  }) async => checkPermissions(
    cameraRequired: cameraRequired,
    micRequired: micRequired,
  );

  @override
  Future<bool> setSecureWindow({
    required bool enabled,
    required String sessionId,
  }) async {
    _secureWindow = enabled;
    return enabled;
  }

  @override
  Future<NativeHealthSnapshot> startPreflight({
    required String sessionId,
    required int policyVersion,
    required bool cameraRequired,
    required bool micRequired,
  }) async {
    _activeSessionId = sessionId;
    _state = 'preflight';
    _cameraActive =
        cameraRequired &&
        hasFrontCamera &&
        cameraPermission == PermissionGrantState.granted;
    _micActive =
        micRequired &&
        hasMicrophone &&
        micPermission == PermissionGrantState.granted;
    return getHealth(sessionId);
  }

  @override
  Future<void> stopPreflight(String sessionId) async {
    if (_activeSessionId == sessionId && _state == 'preflight') {
      _cameraActive = false;
      _micActive = false;
      _state = 'idle';
      _activeSessionId = null;
    }
  }

  @override
  Future<NativeHealthSnapshot> startMonitoring(
    ProctoringSessionConfig config,
  ) async {
    _activeSessionId = config.sessionId;
    _cameraActive =
        config.policy.cameraRequired &&
        hasFrontCamera &&
        cameraPermission == PermissionGrantState.granted;
    _micActive =
        config.policy.micRequired &&
        hasMicrophone &&
        micPermission == PermissionGrantState.granted;
    _state = (_cameraActive || !config.policy.cameraRequired)
        ? 'active'
        : 'degraded';
    return getHealth(config.sessionId);
  }

  @override
  Future<NativeHealthSnapshot> getHealth(String sessionId) async =>
      NativeHealthSnapshot(
        sessionId: sessionId,
        state: _activeSessionId == sessionId ? _state : 'idle',
        cameraActive: _activeSessionId == sessionId && _cameraActive,
        micActive: _activeSessionId == sessionId && _micActive,
        secureWindowActive: _secureWindow,
        inMultiWindow: false,
        inferenceStatus: 'simulated_model_not_approved',
        queuedEvents: 0,
        droppedEvents: 0,
        simulated: true,
      );

  @override
  Future<void> stopMonitoring(String sessionId) async {
    if (_activeSessionId == sessionId || sessionId.isEmpty) {
      _cameraActive = false;
      _micActive = false;
      _secureWindow = false;
      _state = 'idle';
      _activeSessionId = null;
    }
  }
}
