import 'json_utils.dart';

enum EvidenceMode { metadataOnly, syntheticPreview }

class MonitoringPolicy {
  const MonitoringPolicy({
    required this.policyId,
    required this.version,
    required this.cameraRequired,
    required this.micRequired,
    required this.visionEnabled,
    required this.vadEnabled,
    this.evidenceMode = EvidenceMode.metadataOnly,
    this.disclosureSummary =
        'Foreground camera and microphone signals assist human review only. '
        'No raw audio is recorded and AI flags never change marks.',
  });

  final String policyId;
  final int version;
  final bool cameraRequired;
  final bool micRequired;
  final bool visionEnabled;
  final bool vadEnabled;
  final EvidenceMode evidenceMode;
  final String disclosureSummary;

  Map<String, Object?> toJson() => <String, Object?>{
    'policyId': policyId,
    'version': version,
    'cameraRequired': cameraRequired,
    'micRequired': micRequired,
    'visionEnabled': visionEnabled,
    'vadEnabled': vadEnabled,
    'evidenceMode': evidenceMode.name,
    'disclosureSummary': disclosureSummary,
  };

  factory MonitoringPolicy.fromJson(Map<String, Object?> json) =>
      MonitoringPolicy(
        policyId: json['policyId']! as String,
        version: (json['version']! as num).toInt(),
        cameraRequired: json['cameraRequired']! as bool,
        micRequired: json['micRequired']! as bool,
        visionEnabled: json['visionEnabled']! as bool,
        vadEnabled: json['vadEnabled']! as bool,
        evidenceMode: parseEnum(
          EvidenceMode.values,
          json['evidenceMode'],
          fallback: EvidenceMode.metadataOnly,
        ),
        disclosureSummary: json['disclosureSummary'] as String? ?? '',
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MonitoringPolicy &&
          other.policyId == policyId &&
          other.version == version &&
          other.cameraRequired == cameraRequired &&
          other.micRequired == micRequired &&
          other.visionEnabled == visionEnabled &&
          other.vadEnabled == vadEnabled &&
          other.evidenceMode == evidenceMode &&
          other.disclosureSummary == disclosureSummary);

  @override
  int get hashCode => Object.hash(
    policyId,
    version,
    cameraRequired,
    micRequired,
    visionEnabled,
    vadEnabled,
    evidenceMode,
    disclosureSummary,
  );
}

/// Canonical monitoring event types (ai-proctoring.md section 6).
enum IntegrityEventType {
  phoneVisible,
  additionalPersonVisible,
  personNotVisible,
  cameraPossiblyObstructed,
  speechActivity,
  appBackgrounded,
  multiWindowDetected,
  screenshotAttempted,
  cameraUnavailable,
  microphoneUnavailable,
  monitoringDegraded,
  monitoringRestored,
}

enum EventSource { native, simulated }

class IntegrityEvent {
  const IntegrityEvent({
    required this.eventId,
    required this.sessionId,
    required this.attemptId,
    required this.sequence,
    required this.type,
    required this.elapsedMs,
    this.occurredAtUtc,
    this.durationMs,
    this.confidence,
    this.modelVersion,
    required this.policyVersion,
    this.evidenceRef,
    required this.source,
    this.schemaVersion = 1,
    this.detail,
  });

  final String eventId;
  final String sessionId;
  final String attemptId;
  final int sequence;
  final IntegrityEventType type;
  final int elapsedMs;
  final DateTime? occurredAtUtc;
  final int? durationMs;

  /// Model output score only (never probability of cheating); null for non-model events.
  final double? confidence;
  final String? modelVersion;
  final int policyVersion;
  final String? evidenceRef;
  final EventSource source;
  final int schemaVersion;
  final String? detail;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'sessionId': sessionId,
    'attemptId': attemptId,
    'eventId': eventId,
    'sequence': sequence,
    'type': type.name,
    'elapsedMs': elapsedMs,
    'occurredAtUtc': occurredAtUtc?.toUtc().toIso8601String(),
    'durationMs': durationMs,
    'confidence': confidence,
    'modelVersion': modelVersion,
    'policyVersion': policyVersion,
    'evidenceRef': evidenceRef,
    'source': source.name,
    if (detail != null) 'detail': detail,
  };

  factory IntegrityEvent.fromJson(Map<String, Object?> json) => IntegrityEvent(
    schemaVersion: (json['schemaVersion'] as num?)?.toInt() ?? 1,
    sessionId: json['sessionId']! as String,
    attemptId: json['attemptId']! as String,
    eventId: json['eventId']! as String,
    sequence: (json['sequence']! as num).toInt(),
    type: parseEnum(IntegrityEventType.values, json['type']),
    elapsedMs: (json['elapsedMs']! as num).toInt(),
    occurredAtUtc: parseNullableUtc(json['occurredAtUtc']),
    durationMs: (json['durationMs'] as num?)?.toInt(),
    confidence: (json['confidence'] as num?)?.toDouble(),
    modelVersion: json['modelVersion'] as String?,
    policyVersion: (json['policyVersion'] as num?)?.toInt() ?? 1,
    evidenceRef: json['evidenceRef'] as String?,
    source: parseEnum(EventSource.values, json['source']),
    detail: json['detail'] as String?,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IntegrityEvent &&
          other.schemaVersion == schemaVersion &&
          other.sessionId == sessionId &&
          other.attemptId == attemptId &&
          other.eventId == eventId &&
          other.sequence == sequence &&
          other.type == type &&
          other.elapsedMs == elapsedMs &&
          other.occurredAtUtc?.toUtc() == occurredAtUtc?.toUtc() &&
          other.durationMs == durationMs &&
          other.confidence == confidence &&
          other.modelVersion == modelVersion &&
          other.policyVersion == policyVersion &&
          other.evidenceRef == evidenceRef &&
          other.source == source &&
          other.detail == detail);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    sessionId,
    attemptId,
    eventId,
    sequence,
    type,
    elapsedMs,
    occurredAtUtc?.toUtc(),
    durationMs,
    confidence,
    modelVersion,
    policyVersion,
    evidenceRef,
    source,
    detail,
  );
}

enum IncidentReviewOutcome {
  pending,
  dismissed,
  needsClarification,
  confirmedPolicyIssue,
}

class IncidentReview {
  const IncidentReview({
    required this.eventId,
    this.reviewerId,
    required this.outcome,
    this.reason,
    this.reviewedAtUtc,
    this.candidateExplanation,
    this.reviewVersion = 1,
  });

  final String eventId;
  final String? reviewerId;
  final IncidentReviewOutcome outcome;
  final String? reason;
  final DateTime? reviewedAtUtc;
  final String? candidateExplanation;
  final int reviewVersion;

  Map<String, Object?> toJson() => <String, Object?>{
    'eventId': eventId,
    'reviewerId': reviewerId,
    'outcome': outcome.name,
    'reason': reason,
    'reviewedAtUtc': reviewedAtUtc?.toUtc().toIso8601String(),
    'candidateExplanation': candidateExplanation,
    'reviewVersion': reviewVersion,
  };

  factory IncidentReview.fromJson(Map<String, Object?> json) => IncidentReview(
    eventId: json['eventId']! as String,
    reviewerId: json['reviewerId'] as String?,
    outcome: parseEnum(
      IncidentReviewOutcome.values,
      json['outcome'],
      fallback: IncidentReviewOutcome.pending,
    ),
    reason: json['reason'] as String?,
    reviewedAtUtc: parseNullableUtc(json['reviewedAtUtc']),
    candidateExplanation: json['candidateExplanation'] as String?,
    reviewVersion: (json['reviewVersion'] as num?)?.toInt() ?? 1,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is IncidentReview &&
          other.eventId == eventId &&
          other.reviewerId == reviewerId &&
          other.outcome == outcome &&
          other.reason == reason &&
          other.reviewedAtUtc?.toUtc() == reviewedAtUtc?.toUtc() &&
          other.candidateExplanation == candidateExplanation &&
          other.reviewVersion == reviewVersion);

  @override
  int get hashCode => Object.hash(
    eventId,
    reviewerId,
    outcome,
    reason,
    reviewedAtUtc?.toUtc(),
    candidateExplanation,
    reviewVersion,
  );
}

enum PermissionGrantState { granted, denied, permanentlyDenied, unavailable }

class PermissionStatusMap {
  const PermissionStatusMap({required this.camera, required this.microphone});

  final PermissionGrantState camera;
  final PermissionGrantState microphone;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PermissionStatusMap &&
          other.camera == camera &&
          other.microphone == microphone);

  @override
  int get hashCode => Object.hash(camera, microphone);
}

class CapabilityReport {
  const CapabilityReport({
    required this.androidSdkInt,
    required this.hasFrontCamera,
    required this.hasMicrophone,
    required this.multiWindowSupported,
    required this.secureWindowSupported,
    required this.modelStatus,
    required this.playIntegrityStatus,
    required this.simulated,
  });

  final int androidSdkInt;
  final bool hasFrontCamera;
  final bool hasMicrophone;
  final bool multiWindowSupported;
  final bool secureWindowSupported;

  /// e.g. `unapproved_not_bundled`, `ready`, `unavailable`
  final String modelStatus;

  /// Deferred per security-privacy.md: `notConfigured`
  final String playIntegrityStatus;
  final bool simulated;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CapabilityReport &&
          other.androidSdkInt == androidSdkInt &&
          other.hasFrontCamera == hasFrontCamera &&
          other.hasMicrophone == hasMicrophone &&
          other.multiWindowSupported == multiWindowSupported &&
          other.secureWindowSupported == secureWindowSupported &&
          other.modelStatus == modelStatus &&
          other.playIntegrityStatus == playIntegrityStatus &&
          other.simulated == simulated);

  @override
  int get hashCode => Object.hash(
    androidSdkInt,
    hasFrontCamera,
    hasMicrophone,
    multiWindowSupported,
    secureWindowSupported,
    modelStatus,
    playIntegrityStatus,
    simulated,
  );
}

class NativeHealthSnapshot {
  const NativeHealthSnapshot({
    required this.sessionId,
    required this.state,
    required this.cameraActive,
    required this.micActive,
    required this.secureWindowActive,
    required this.inMultiWindow,
    required this.inferenceStatus,
    required this.queuedEvents,
    required this.droppedEvents,
    required this.simulated,
    this.textureId,
  });

  final String sessionId;
  final String state;
  final bool cameraActive;
  final bool micActive;
  final bool secureWindowActive;
  final bool inMultiWindow;
  final String inferenceStatus;
  final int queuedEvents;
  final int droppedEvents;
  final bool simulated;
  final int? textureId;
}

enum NativeEventKind { health, incident, lifecycle, error }

class NativeEvent {
  NativeEvent({
    this.schemaVersion = 1,
    required this.sessionId,
    required this.sequence,
    required this.kind,
    required Map<String, Object?> payload,
  }) : payload = Map<String, Object?>.unmodifiable(payload);

  final int schemaVersion;
  final String sessionId;
  final int sequence;
  final NativeEventKind kind;
  final Map<String, Object?> payload;
}

class ProctoringSessionConfig {
  const ProctoringSessionConfig({
    required this.sessionId,
    required this.attemptId,
    required this.policy,
    this.modelConfigVersion = 'yolox-nano+silero-vad-v3',
    this.snapshotOnViolation = true,
    this.voiceTranscription = false,
  });

  final String sessionId;
  final String attemptId;
  final MonitoringPolicy policy;
  final String modelConfigVersion;
  final bool snapshotOnViolation;
  final bool voiceTranscription;
}
