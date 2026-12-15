import 'dart:async';

import 'package:flutter/services.dart';

import '../../shared/domain/proctoring_models.dart';
import '../../shared/domain/repositories.dart';

/// Typed Flutter client for the Android Kotlin `secure_exam` platform bridge.
///
/// Communicates exclusively over versioned MethodChannel
/// `hr_recruitment/secure_exam/v1` and EventChannel
/// `hr_recruitment/secure_exam/events/v1`. Never transfers raw camera frames or
/// audio PCM samples.
class NativeSecureExamPort implements ProctoringPort {
  NativeSecureExamPort({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _method =
           methodChannel ??
           const MethodChannel('hr_recruitment/secure_exam/v1'),
       _event =
           eventChannel ??
           const EventChannel('hr_recruitment/secure_exam/events/v1');

  final MethodChannel _method;
  final EventChannel _event;
  Stream<NativeEvent>? _eventStream;

  @override
  Stream<NativeEvent> get events {
    _eventStream ??= _event.receiveBroadcastStream().map((dynamic raw) {
      if (raw is! Map<Object?, Object?>) {
        return NativeEvent(
          sessionId: '',
          sequence: 0,
          kind: NativeEventKind.error,
          payload: const <String, Object?>{
            'detail': 'Malformed native envelope',
          },
        );
      }
      final kindRaw = raw['kind'] as String? ?? 'error';
      final kind = NativeEventKind.values.firstWhere(
        (k) => k.name == kindRaw,
        orElse: () => NativeEventKind.error,
      );
      final rawPayload = raw['payload'];
      final payload = <String, Object?>{};
      if (rawPayload is Map<Object?, Object?>) {
        for (final entry in rawPayload.entries) {
          payload[entry.key.toString()] = entry.value;
        }
      }
      return NativeEvent(
        schemaVersion: (raw['schemaVersion'] as num?)?.toInt() ?? 1,
        sessionId: raw['sessionId'] as String? ?? '',
        sequence: (raw['sequence'] as num?)?.toInt() ?? 0,
        kind: kind,
        payload: payload,
      );
    }).asBroadcastStream();
    return _eventStream!;
  }

  @override
  Future<CapabilityReport> getCapabilities() async {
    try {
      final raw = await _method.invokeMapMethod<String, Object?>(
        'getCapabilities',
      );
      if (raw == null) return _unavailableCapabilities();
      return CapabilityReport(
        androidSdkInt: (raw['androidSdkInt'] as num?)?.toInt() ?? 0,
        hasFrontCamera: raw['hasFrontCamera'] as bool? ?? false,
        hasMicrophone: raw['hasMicrophone'] as bool? ?? false,
        multiWindowSupported: raw['multiWindowSupported'] as bool? ?? false,
        secureWindowSupported: raw['secureWindowSupported'] as bool? ?? false,
        modelStatus: raw['modelStatus'] as String? ?? 'unapproved_not_bundled',
        playIntegrityStatus:
            raw['playIntegrityStatus'] as String? ?? 'notConfigured',
        simulated: raw['simulated'] as bool? ?? false,
      );
    } on MissingPluginException {
      return _unavailableCapabilities();
    } on PlatformException {
      return _unavailableCapabilities();
    }
  }

  @override
  Future<PermissionStatusMap> checkPermissions({
    required bool cameraRequired,
    required bool micRequired,
  }) async {
    final raw = await _method.invokeMapMethod<String, Object?>(
      'checkPermissions',
      <String, Object?>{
        'cameraRequired': cameraRequired,
        'micRequired': micRequired,
      },
    );
    return _parsePermissions(raw);
  }

  @override
  Future<PermissionStatusMap> requestPermissions({
    required bool cameraRequired,
    required bool micRequired,
  }) async {
    final raw = await _method.invokeMapMethod<String, Object?>(
      'requestPermissions',
      <String, Object?>{
        'cameraRequired': cameraRequired,
        'micRequired': micRequired,
      },
    );
    return _parsePermissions(raw);
  }

  @override
  Future<bool> setSecureWindow({
    required bool enabled,
    required String sessionId,
  }) async {
    try {
      final result = await _method.invokeMethod<bool>(
        'setSecureWindow',
        <String, Object?>{'enabled': enabled, 'sessionId': sessionId},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<NativeHealthSnapshot> startPreflight({
    required String sessionId,
    required int policyVersion,
    required bool cameraRequired,
    required bool micRequired,
  }) async {
    final raw = await _method.invokeMapMethod<String, Object?>(
      'startPreflight',
      <String, Object?>{
        'sessionId': sessionId,
        'policyVersion': policyVersion,
        'cameraRequired': cameraRequired,
        'micRequired': micRequired,
      },
    );
    return _parseHealth(sessionId, raw);
  }

  @override
  Future<void> stopPreflight(String sessionId) async {
    try {
      await _method.invokeMethod<void>('stopPreflight', <String, Object?>{
        'sessionId': sessionId,
      });
    } on MissingPluginException {
      // Safe no-op in non-Android test hosts.
    }
  }

  @override
  Future<NativeHealthSnapshot> startMonitoring(
    ProctoringSessionConfig config,
  ) async {
    final raw = await _method.invokeMapMethod<String, Object?>(
      'startMonitoring',
      <String, Object?>{
        'sessionId': config.sessionId,
        'attemptId': config.attemptId,
        'policyVersion': config.policy.version,
        'cameraRequired': config.policy.cameraRequired,
        'micRequired': config.policy.micRequired,
        'modelConfigVersion': config.modelConfigVersion,
        'snapshotOnViolation': config.snapshotOnViolation,
        'voiceTranscription': config.voiceTranscription,
      },
    );
    return _parseHealth(config.sessionId, raw);
  }

  @override
  Future<NativeHealthSnapshot> getHealth(String sessionId) async {
    final raw = await _method.invokeMapMethod<String, Object?>(
      'getHealth',
      <String, Object?>{'sessionId': sessionId},
    );
    return _parseHealth(sessionId, raw);
  }

  @override
  Future<void> stopMonitoring(String sessionId) async {
    try {
      await _method.invokeMethod<void>('stopMonitoring', <String, Object?>{
        'sessionId': sessionId,
      });
    } on MissingPluginException {
      // Safe no-op in non-Android test hosts.
    }
  }

  static PermissionStatusMap _parsePermissions(Map<String, Object?>? raw) {
    PermissionGrantState parseOne(Object? v) {
      if (v is String) {
        for (final s in PermissionGrantState.values) {
          if (s.name == v) return s;
        }
      }
      return PermissionGrantState.unavailable;
    }

    return PermissionStatusMap(
      camera: parseOne(raw?['camera']),
      microphone: parseOne(raw?['microphone']),
    );
  }

  static NativeHealthSnapshot _parseHealth(
    String fallbackSessionId,
    Map<String, Object?>? raw,
  ) {
    return NativeHealthSnapshot(
      sessionId: raw?['sessionId'] as String? ?? fallbackSessionId,
      state: raw?['state'] as String? ?? 'idle',
      cameraActive: raw?['cameraActive'] as bool? ?? false,
      micActive: raw?['micActive'] as bool? ?? false,
      secureWindowActive: raw?['secureWindowActive'] as bool? ?? false,
      inMultiWindow: raw?['inMultiWindow'] as bool? ?? false,
      inferenceStatus:
          raw?['inferenceStatus'] as String? ?? 'unapproved_not_bundled',
      queuedEvents: (raw?['queuedEvents'] as num?)?.toInt() ?? 0,
      droppedEvents: (raw?['droppedEvents'] as num?)?.toInt() ?? 0,
      simulated: raw?['simulated'] as bool? ?? false,
      textureId: (raw?['textureId'] as num?)?.toInt(),
    );
  }

  static CapabilityReport _unavailableCapabilities() => const CapabilityReport(
    androidSdkInt: 0,
    hasFrontCamera: false,
    hasMicrophone: false,
    multiWindowSupported: false,
    secureWindowSupported: false,
    modelStatus: 'unapproved_not_bundled',
    playIntegrityStatus: 'notConfigured',
    simulated: true,
  );
}
