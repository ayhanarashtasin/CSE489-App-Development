import 'json_utils.dart';

enum JobCategory { business, technical }

enum JobStatus { draft, published, closed }

enum RequirementType { required, preferred }

enum FormFieldType { shortText, longText, singleSelect, boolean }

class JobRequirement {
  const JobRequirement({
    required this.requirementId,
    required this.label,
    required this.type,
    required this.rubric,
    required this.order,
  });

  final String requirementId;
  final String label;
  final RequirementType type;
  final String rubric;
  final int order;

  JobRequirement copyWith({
    String? requirementId,
    String? label,
    RequirementType? type,
    String? rubric,
    int? order,
  }) => JobRequirement(
    requirementId: requirementId ?? this.requirementId,
    label: label ?? this.label,
    type: type ?? this.type,
    rubric: rubric ?? this.rubric,
    order: order ?? this.order,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'requirementId': requirementId,
    'label': label,
    'type': type.name,
    'rubric': rubric,
    'order': order,
  };

  factory JobRequirement.fromJson(Map<String, Object?> json) => JobRequirement(
    requirementId: json['requirementId']! as String,
    label: json['label']! as String,
    type: parseEnum(RequirementType.values, json['type']),
    rubric: json['rubric']! as String,
    order: (json['order']! as num).toInt(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JobRequirement &&
          other.requirementId == requirementId &&
          other.label == label &&
          other.type == type &&
          other.rubric == rubric &&
          other.order == order);

  @override
  int get hashCode => Object.hash(requirementId, label, type, rubric, order);
}

class JobFormField {
  JobFormField({
    required this.fieldId,
    required this.prompt,
    required this.type,
    required this.required,
    List<String> options = const <String>[],
  }) : options = List<String>.unmodifiable(options);

  final String fieldId;
  final String prompt;
  final FormFieldType type;
  final bool required;
  final List<String> options;

  Map<String, Object?> toJson() => <String, Object?>{
    'fieldId': fieldId,
    'prompt': prompt,
    'type': type.name,
    'required': required,
    'options': options,
  };

  factory JobFormField.fromJson(Map<String, Object?> json) => JobFormField(
    fieldId: json['fieldId']! as String,
    prompt: json['prompt']! as String,
    type: parseEnum(FormFieldType.values, json['type']),
    required: json['required']! as bool,
    options: parseStringList(json['options']),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is JobFormField &&
          other.fieldId == fieldId &&
          other.prompt == prompt &&
          other.type == type &&
          other.required == required &&
          listEquals(other.options, options));

  @override
  int get hashCode =>
      Object.hash(fieldId, prompt, type, required, Object.hashAll(options));
}

class Job {
  Job({
    required this.jobId,
    required this.organizationId,
    required this.organizationName,
    required this.title,
    required this.description,
    required this.category,
    List<JobRequirement> requirements = const <JobRequirement>[],
    List<JobFormField> formFields = const <JobFormField>[],
    this.instructions,
    required this.applicationDeadlineUtc,
    required this.status,
    required this.version,
    required this.updatedAt,
  }) : requirements = List<JobRequirement>.unmodifiable(requirements),
       formFields = List<JobFormField>.unmodifiable(formFields);

  final String jobId;
  final String organizationId;
  final String organizationName;
  final String title;
  final String description;
  final JobCategory category;
  final List<JobRequirement> requirements;
  final List<JobFormField> formFields;
  final String? instructions;
  final DateTime applicationDeadlineUtc;
  final JobStatus status;
  final int version;
  final DateTime updatedAt;

  Job copyWith({
    String? title,
    String? description,
    JobCategory? category,
    List<JobRequirement>? requirements,
    List<JobFormField>? formFields,
    String? instructions,
    DateTime? applicationDeadlineUtc,
    JobStatus? status,
    int? version,
    DateTime? updatedAt,
  }) => Job(
    jobId: jobId,
    organizationId: organizationId,
    organizationName: organizationName,
    title: title ?? this.title,
    description: description ?? this.description,
    category: category ?? this.category,
    requirements: requirements ?? this.requirements,
    formFields: formFields ?? this.formFields,
    instructions: instructions ?? this.instructions,
    applicationDeadlineUtc:
        applicationDeadlineUtc ?? this.applicationDeadlineUtc,
    status: status ?? this.status,
    version: version ?? this.version,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'jobId': jobId,
    'organizationId': organizationId,
    'organizationName': organizationName,
    'title': title,
    'description': description,
    'category': category.name,
    'requirements': requirements.map((e) => e.toJson()).toList(),
    'formFields': formFields.map((e) => e.toJson()).toList(),
    'instructions': instructions,
    'applicationDeadlineUtc': applicationDeadlineUtc.toUtc().toIso8601String(),
    'status': status.name,
    'version': version,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory Job.fromJson(Map<String, Object?> json) => Job(
    jobId: json['jobId']! as String,
    organizationId: json['organizationId']! as String,
    organizationName:
        json['organizationName'] as String? ?? 'Demo Organization',
    title: json['title']! as String,
    description: json['description']! as String,
    category: parseEnum(JobCategory.values, json['category']),
    requirements: (json['requirements'] as List<Object?>? ?? const <Object?>[])
        .map((e) => JobRequirement.fromJson(expectJsonMap(e)))
        .toList(),
    formFields: (json['formFields'] as List<Object?>? ?? const <Object?>[])
        .map((e) => JobFormField.fromJson(expectJsonMap(e)))
        .toList(),
    instructions: json['instructions'] as String?,
    applicationDeadlineUtc: parseUtc(json['applicationDeadlineUtc']),
    status: parseEnum(JobStatus.values, json['status']),
    version: (json['version']! as num).toInt(),
    updatedAt: parseUtc(json['updatedAt']),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Job &&
          other.jobId == jobId &&
          other.organizationId == organizationId &&
          other.organizationName == organizationName &&
          other.title == title &&
          other.description == description &&
          other.category == category &&
          listEquals(other.requirements, requirements) &&
          listEquals(other.formFields, formFields) &&
          other.instructions == instructions &&
          other.applicationDeadlineUtc.toUtc() ==
              applicationDeadlineUtc.toUtc() &&
          other.status == status &&
          other.version == version &&
          other.updatedAt.toUtc() == updatedAt.toUtc());

  @override
  int get hashCode => Object.hash(
    jobId,
    organizationId,
    organizationName,
    title,
    description,
    category,
    Object.hashAll(requirements),
    Object.hashAll(formFields),
    instructions,
    applicationDeadlineUtc.toUtc(),
    status,
    version,
    updatedAt.toUtc(),
  );
}

enum UploadState { pending, uploaded, quarantined, failed }

enum CvProcessingState { pending, processing, ready, failed }

class CvDocument {
  const CvDocument({
    required this.documentId,
    required this.applicationId,
    required this.filename,
    required this.mimeType,
    required this.sizeBytes,
    this.sha256,
    this.localPath,
    required this.uploadState,
    required this.processingState,
    required this.version,
    required this.pageCount,
  });

  final String documentId;
  final String applicationId;
  final String filename;
  final String mimeType;
  final int sizeBytes;
  final String? sha256;
  final String? localPath;
  final UploadState uploadState;
  final CvProcessingState processingState;
  final int version;
  final int pageCount;

  Map<String, Object?> toJson() => <String, Object?>{
    'documentId': documentId,
    'applicationId': applicationId,
    'filename': filename,
    'mimeType': mimeType,
    'sizeBytes': sizeBytes,
    'sha256': sha256,
    'localPath': localPath,
    'uploadState': uploadState.name,
    'processingState': processingState.name,
    'version': version,
    'pageCount': pageCount,
  };

  factory CvDocument.fromJson(Map<String, Object?> json) => CvDocument(
    documentId: json['documentId']! as String,
    applicationId: json['applicationId']! as String,
    filename: json['filename']! as String,
    mimeType: json['mimeType']! as String,
    sizeBytes: (json['sizeBytes']! as num).toInt(),
    sha256: json['sha256'] as String?,
    localPath: json['localPath'] as String?,
    uploadState: parseEnum(UploadState.values, json['uploadState']),
    processingState: parseEnum(
      CvProcessingState.values,
      json['processingState'],
    ),
    version: (json['version']! as num).toInt(),
    pageCount: (json['pageCount'] as num?)?.toInt() ?? 1,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CvDocument &&
          other.documentId == documentId &&
          other.applicationId == applicationId &&
          other.filename == filename &&
          other.mimeType == mimeType &&
          other.sizeBytes == sizeBytes &&
          other.sha256 == sha256 &&
          other.localPath == localPath &&
          other.uploadState == uploadState &&
          other.processingState == processingState &&
          other.version == version &&
          other.pageCount == pageCount);

  @override
  int get hashCode => Object.hash(
    documentId,
    applicationId,
    filename,
    mimeType,
    sizeBytes,
    sha256,
    localPath,
    uploadState,
    processingState,
    version,
    pageCount,
  );
}

enum FindingStatus { evidenced, mentioned, notFound, needsReview }

enum InsightSource { mock, remote }

class EvidenceReference {
  const EvidenceReference({
    required this.documentId,
    required this.cvVersion,
    required this.pageNumber,
    required this.excerpt,
    this.section,
    this.extractionQuality,
  });

  final String documentId;
  final int cvVersion;
  final int pageNumber;
  final String excerpt;
  final String? section;
  final String? extractionQuality;

  Map<String, Object?> toJson() => <String, Object?>{
    'documentId': documentId,
    'cvVersion': cvVersion,
    'pageNumber': pageNumber,
    'excerpt': excerpt,
    'section': section,
    'extractionQuality': extractionQuality,
  };

  factory EvidenceReference.fromJson(Map<String, Object?> json) =>
      EvidenceReference(
        documentId: json['documentId']! as String,
        cvVersion: (json['cvVersion']! as num).toInt(),
        pageNumber: (json['pageNumber']! as num).toInt(),
        excerpt: json['excerpt']! as String,
        section: json['section'] as String?,
        extractionQuality: json['extractionQuality'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EvidenceReference &&
          other.documentId == documentId &&
          other.cvVersion == cvVersion &&
          other.pageNumber == pageNumber &&
          other.excerpt == excerpt &&
          other.section == section &&
          other.extractionQuality == extractionQuality);

  @override
  int get hashCode => Object.hash(
    documentId,
    cvVersion,
    pageNumber,
    excerpt,
    section,
    extractionQuality,
  );
}

class RequirementFinding {
  RequirementFinding({
    required this.requirementId,
    required this.requirementLabel,
    required this.status,
    required this.explanation,
    List<EvidenceReference> evidence = const <EvidenceReference>[],
  }) : evidence = List<EvidenceReference>.unmodifiable(evidence);

  final String requirementId;
  final String requirementLabel;
  final FindingStatus status;
  final String explanation;
  final List<EvidenceReference> evidence;

  Map<String, Object?> toJson() => <String, Object?>{
    'requirementId': requirementId,
    'requirementLabel': requirementLabel,
    'status': status.name,
    'explanation': explanation,
    'evidence': evidence.map((e) => e.toJson()).toList(),
  };

  factory RequirementFinding.fromJson(Map<String, Object?> json) =>
      RequirementFinding(
        requirementId: json['requirementId']! as String,
        requirementLabel:
            json['requirementLabel'] as String? ??
            json['requirementId']! as String,
        status: parseEnum(FindingStatus.values, json['status']),
        explanation: json['explanation']! as String,
        evidence: (json['evidence'] as List<Object?>? ?? const <Object?>[])
            .map((e) => EvidenceReference.fromJson(expectJsonMap(e)))
            .toList(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RequirementFinding &&
          other.requirementId == requirementId &&
          other.requirementLabel == requirementLabel &&
          other.status == status &&
          other.explanation == explanation &&
          listEquals(other.evidence, evidence));

  @override
  int get hashCode => Object.hash(
    requirementId,
    requirementLabel,
    status,
    explanation,
    Object.hashAll(evidence),
  );
}

class CvHighlight {
  const CvHighlight({
    required this.title,
    required this.summary,
    required this.pageNumber,
  });

  final String title;
  final String summary;
  final int pageNumber;

  Map<String, Object?> toJson() => <String, Object?>{
    'title': title,
    'summary': summary,
    'pageNumber': pageNumber,
  };

  factory CvHighlight.fromJson(Map<String, Object?> json) => CvHighlight(
    title: json['title']! as String,
    summary: json['summary']! as String,
    pageNumber: (json['pageNumber']! as num).toInt(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CvHighlight &&
          other.title == title &&
          other.summary == summary &&
          other.pageNumber == pageNumber);

  @override
  int get hashCode => Object.hash(title, summary, pageNumber);
}

class CvInsight {
  CvInsight({
    required this.insightId,
    required this.applicationId,
    required this.cvVersion,
    List<RequirementFinding> requirementFindings = const <RequirementFinding>[],
    List<CvHighlight> highlights = const <CvHighlight>[],
    List<String> unknowns = const <String>[],
    required this.generatedAt,
    this.modelVersion,
    required this.source,
  }) : requirementFindings = List<RequirementFinding>.unmodifiable(
         requirementFindings,
       ),
       highlights = List<CvHighlight>.unmodifiable(highlights),
       unknowns = List<String>.unmodifiable(unknowns);

  final String insightId;
  final String applicationId;
  final int cvVersion;
  final List<RequirementFinding> requirementFindings;
  final List<CvHighlight> highlights;
  final List<String> unknowns;
  final DateTime generatedAt;
  final String? modelVersion;
  final InsightSource source;

  Map<String, Object?> toJson() => <String, Object?>{
    'insightId': insightId,
    'applicationId': applicationId,
    'cvVersion': cvVersion,
    'requirementFindings': requirementFindings.map((e) => e.toJson()).toList(),
    'highlights': highlights.map((e) => e.toJson()).toList(),
    'unknowns': unknowns,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'modelVersion': modelVersion,
    'source': source.name,
  };

  factory CvInsight.fromJson(Map<String, Object?> json) => CvInsight(
    insightId: json['insightId']! as String,
    applicationId: json['applicationId']! as String,
    cvVersion: (json['cvVersion']! as num).toInt(),
    requirementFindings:
        (json['requirementFindings'] as List<Object?>? ?? const <Object?>[])
            .map((e) => RequirementFinding.fromJson(expectJsonMap(e)))
            .toList(),
    highlights: (json['highlights'] as List<Object?>? ?? const <Object?>[])
        .map((e) => CvHighlight.fromJson(expectJsonMap(e)))
        .toList(),
    unknowns: parseStringList(json['unknowns']),
    generatedAt: parseUtc(json['generatedAt']),
    modelVersion: json['modelVersion'] as String?,
    source: parseEnum(InsightSource.values, json['source']),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CvInsight &&
          other.insightId == insightId &&
          other.applicationId == applicationId &&
          other.cvVersion == cvVersion &&
          listEquals(other.requirementFindings, requirementFindings) &&
          listEquals(other.highlights, highlights) &&
          listEquals(other.unknowns, unknowns) &&
          other.generatedAt.toUtc() == generatedAt.toUtc() &&
          other.modelVersion == modelVersion &&
          other.source == source);

  @override
  int get hashCode => Object.hash(
    insightId,
    applicationId,
    cvVersion,
    Object.hashAll(requirementFindings),
    Object.hashAll(highlights),
    Object.hashAll(unknowns),
    generatedAt.toUtc(),
    modelVersion,
    source,
  );
}

/// Canonical recruitment statuses (recruitment.md section 4).
enum ApplicationStatus {
  draft,
  submitted,
  pendingReview,
  clarificationRequested,
  approved,
  declined,
  examInvited,
  examInProgress,
  examCompleted,
  resultsReady,
  interviewShortlisted,
  interviewInvited,
  interviewCompleted,
  selected,
  notSelected,
  withdrawn;

  bool get isTerminal =>
      this == declined ||
      this == notSelected ||
      this == selected ||
      this == withdrawn;

  bool get canCandidateWithdraw =>
      !isTerminal &&
      this != examInProgress &&
      this != interviewShortlisted &&
      this != interviewInvited &&
      this != interviewCompleted;
}

class Application {
  Application({
    required this.applicationId,
    required this.jobId,
    required this.jobVersion,
    required this.candidateId,
    required this.candidateName,
    required this.candidateEmail,
    this.cvDocumentId,
    Map<String, String> formResponses = const <String, String>{},
    required this.status,
    this.clarificationPrompt,
    this.submittedAt,
    required this.updatedAt,
    required this.version,
  }) : formResponses = Map<String, String>.unmodifiable(formResponses);

  final String applicationId;
  final String jobId;
  final int jobVersion;
  final String candidateId;
  final String candidateName;
  final String candidateEmail;
  final String? cvDocumentId;
  final Map<String, String> formResponses;
  final ApplicationStatus status;
  final String? clarificationPrompt;
  final DateTime? submittedAt;
  final DateTime updatedAt;
  final int version;

  Application copyWith({
    String? cvDocumentId,
    Map<String, String>? formResponses,
    ApplicationStatus? status,
    String? clarificationPrompt,
    bool clearClarificationPrompt = false,
    DateTime? submittedAt,
    DateTime? updatedAt,
    int? version,
  }) => Application(
    applicationId: applicationId,
    jobId: jobId,
    jobVersion: jobVersion,
    candidateId: candidateId,
    candidateName: candidateName,
    candidateEmail: candidateEmail,
    cvDocumentId: cvDocumentId ?? this.cvDocumentId,
    formResponses: formResponses ?? this.formResponses,
    status: status ?? this.status,
    clarificationPrompt: clearClarificationPrompt
        ? null
        : (clarificationPrompt ?? this.clarificationPrompt),
    submittedAt: submittedAt ?? this.submittedAt,
    updatedAt: updatedAt ?? this.updatedAt,
    version: version ?? this.version,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'applicationId': applicationId,
    'jobId': jobId,
    'jobVersion': jobVersion,
    'candidateId': candidateId,
    'candidateName': candidateName,
    'candidateEmail': candidateEmail,
    'cvDocumentId': cvDocumentId,
    'formResponses': formResponses,
    'status': status.name,
    'clarificationPrompt': clarificationPrompt,
    'submittedAt': submittedAt?.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'version': version,
  };

  factory Application.fromJson(Map<String, Object?> json) => Application(
    applicationId: json['applicationId']! as String,
    jobId: json['jobId']! as String,
    jobVersion: (json['jobVersion'] as num?)?.toInt() ?? 1,
    candidateId: json['candidateId']! as String,
    candidateName: json['candidateName'] as String? ?? 'Candidate',
    candidateEmail: json['candidateEmail'] as String? ?? '',
    cvDocumentId: json['cvDocumentId'] as String?,
    formResponses: parseStringMap(json['formResponses']),
    status: parseEnum(ApplicationStatus.values, json['status']),
    clarificationPrompt: json['clarificationPrompt'] as String?,
    submittedAt: parseNullableUtc(json['submittedAt']),
    updatedAt: parseUtc(json['updatedAt']),
    version: (json['version']! as num).toInt(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Application &&
          other.applicationId == applicationId &&
          other.jobId == jobId &&
          other.jobVersion == jobVersion &&
          other.candidateId == candidateId &&
          other.candidateName == candidateName &&
          other.candidateEmail == candidateEmail &&
          other.cvDocumentId == cvDocumentId &&
          mapEquals(other.formResponses, formResponses) &&
          other.status == status &&
          other.clarificationPrompt == clarificationPrompt &&
          other.submittedAt?.toUtc() == submittedAt?.toUtc() &&
          other.updatedAt.toUtc() == updatedAt.toUtc() &&
          other.version == version);

  @override
  int get hashCode => Object.hash(
    applicationId,
    jobId,
    jobVersion,
    candidateId,
    candidateName,
    candidateEmail,
    cvDocumentId,
    Object.hashAllUnordered(
      formResponses.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    status,
    clarificationPrompt,
    submittedAt?.toUtc(),
    updatedAt.toUtc(),
    version,
  );
}

enum DecisionAction {
  approve,
  requestClarification,
  decline,
  shortlistForInterview,
  markSelected,
  markNotSelected,
}

enum DecisionReasonCode {
  requirementsMet,
  insufficientEvidenceAfterReview,
  eligibilityNotMet,
  clarificationNeeded,
  other,
}

class RecruitmentDecision {
  const RecruitmentDecision({
    required this.decisionId,
    required this.applicationId,
    required this.actorId,
    required this.action,
    required this.reasonCode,
    this.reasonDetail,
    this.privateNote,
    this.candidateMessage,
    required this.manualOriginalCvReviewed,
    required this.createdAt,
  });

  final String decisionId;
  final String applicationId;
  final String actorId;
  final DecisionAction action;
  final DecisionReasonCode reasonCode;
  final String? reasonDetail;

  /// HR-only internal note. MUST NEVER be exposed to candidate screens/DTOs.
  final String? privateNote;
  final String? candidateMessage;
  final bool manualOriginalCvReviewed;
  final DateTime createdAt;

  /// Candidate-safe projection stripping [privateNote].
  RecruitmentDecision redactedForCandidate() => RecruitmentDecision(
    decisionId: decisionId,
    applicationId: applicationId,
    actorId: 'hr_reviewer',
    action: action,
    reasonCode: reasonCode,
    reasonDetail: null,
    privateNote: null,
    candidateMessage: candidateMessage,
    manualOriginalCvReviewed: manualOriginalCvReviewed,
    createdAt: createdAt,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'decisionId': decisionId,
    'applicationId': applicationId,
    'actorId': actorId,
    'action': action.name,
    'reasonCode': reasonCode.name,
    'reasonDetail': reasonDetail,
    'privateNote': privateNote,
    'candidateMessage': candidateMessage,
    'manualOriginalCvReviewed': manualOriginalCvReviewed,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };

  factory RecruitmentDecision.fromJson(Map<String, Object?> json) =>
      RecruitmentDecision(
        decisionId: json['decisionId']! as String,
        applicationId: json['applicationId']! as String,
        actorId: json['actorId']! as String,
        action: parseEnum(DecisionAction.values, json['action']),
        reasonCode: parseEnum(DecisionReasonCode.values, json['reasonCode']),
        reasonDetail: json['reasonDetail'] as String?,
        privateNote: json['privateNote'] as String?,
        candidateMessage: json['candidateMessage'] as String?,
        manualOriginalCvReviewed:
            json['manualOriginalCvReviewed'] as bool? ?? false,
        createdAt: parseUtc(json['createdAt']),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecruitmentDecision &&
          other.decisionId == decisionId &&
          other.applicationId == applicationId &&
          other.actorId == actorId &&
          other.action == action &&
          other.reasonCode == reasonCode &&
          other.reasonDetail == reasonDetail &&
          other.privateNote == privateNote &&
          other.candidateMessage == candidateMessage &&
          other.manualOriginalCvReviewed == manualOriginalCvReviewed &&
          other.createdAt.toUtc() == createdAt.toUtc());

  @override
  int get hashCode => Object.hash(
    decisionId,
    applicationId,
    actorId,
    action,
    reasonCode,
    reasonDetail,
    privateNote,
    candidateMessage,
    manualOriginalCvReviewed,
    createdAt.toUtc(),
  );
}

enum NotificationDeliveryState { simulated, queued, delivered, failed }

class AppNotification {
  const AppNotification({
    required this.notificationId,
    required this.recipientId,
    required this.type,
    required this.title,
    required this.message,
    this.relatedId,
    this.actionRoute,
    required this.createdAt,
    this.readAt,
    required this.deliveryState,
  });

  final String notificationId;
  final String recipientId;
  final String type;
  final String title;
  final String message;
  final String? relatedId;
  final String? actionRoute;
  final DateTime createdAt;
  final DateTime? readAt;
  final NotificationDeliveryState deliveryState;

  bool get isRead => readAt != null;

  AppNotification copyWith({DateTime? readAt}) => AppNotification(
    notificationId: notificationId,
    recipientId: recipientId,
    type: type,
    title: title,
    message: message,
    relatedId: relatedId,
    actionRoute: actionRoute,
    createdAt: createdAt,
    readAt: readAt ?? this.readAt,
    deliveryState: deliveryState,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'notificationId': notificationId,
    'recipientId': recipientId,
    'type': type,
    'title': title,
    'message': message,
    'relatedId': relatedId,
    'actionRoute': actionRoute,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'readAt': readAt?.toUtc().toIso8601String(),
    'deliveryState': deliveryState.name,
  };

  factory AppNotification.fromJson(Map<String, Object?> json) =>
      AppNotification(
        notificationId: json['notificationId']! as String,
        recipientId: json['recipientId']! as String,
        type: json['type']! as String,
        title: json['title']! as String,
        message: json['message']! as String,
        relatedId: json['relatedId'] as String?,
        actionRoute: json['actionRoute'] as String?,
        createdAt: parseUtc(json['createdAt']),
        readAt: parseNullableUtc(json['readAt']),
        deliveryState: parseEnum(
          NotificationDeliveryState.values,
          json['deliveryState'],
        ),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppNotification &&
          other.notificationId == notificationId &&
          other.recipientId == recipientId &&
          other.type == type &&
          other.title == title &&
          other.message == message &&
          other.relatedId == relatedId &&
          other.actionRoute == actionRoute &&
          other.createdAt.toUtc() == createdAt.toUtc() &&
          other.readAt?.toUtc() == readAt?.toUtc() &&
          other.deliveryState == deliveryState);

  @override
  int get hashCode => Object.hash(
    notificationId,
    recipientId,
    type,
    title,
    message,
    relatedId,
    actionRoute,
    createdAt.toUtc(),
    readAt?.toUtc(),
    deliveryState,
  );
}

enum InterviewStatus { scheduled, rescheduled, cancelled, completed }

class InterviewInvitation {
  const InterviewInvitation({
    required this.interviewId,
    required this.applicationId,
    required this.scheduledAtUtc,
    required this.locationOrLink,
    required this.instructions,
    required this.status,
    this.candidateAcknowledgedAt,
    required this.revision,
  });

  final String interviewId;
  final String applicationId;
  final DateTime scheduledAtUtc;
  final String locationOrLink;
  final String instructions;
  final InterviewStatus status;
  final DateTime? candidateAcknowledgedAt;
  final int revision;

  Map<String, Object?> toJson() => <String, Object?>{
    'interviewId': interviewId,
    'applicationId': applicationId,
    'scheduledAtUtc': scheduledAtUtc.toUtc().toIso8601String(),
    'locationOrLink': locationOrLink,
    'instructions': instructions,
    'status': status.name,
    'candidateAcknowledgedAt': candidateAcknowledgedAt
        ?.toUtc()
        .toIso8601String(),
    'revision': revision,
  };

  factory InterviewInvitation.fromJson(Map<String, Object?> json) =>
      InterviewInvitation(
        interviewId: json['interviewId']! as String,
        applicationId: json['applicationId']! as String,
        scheduledAtUtc: parseUtc(json['scheduledAtUtc']),
        locationOrLink: json['locationOrLink']! as String,
        instructions: json['instructions']! as String,
        status: parseEnum(InterviewStatus.values, json['status']),
        candidateAcknowledgedAt: parseNullableUtc(
          json['candidateAcknowledgedAt'],
        ),
        revision: (json['revision'] as num?)?.toInt() ?? 1,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is InterviewInvitation &&
          other.interviewId == interviewId &&
          other.applicationId == applicationId &&
          other.scheduledAtUtc.toUtc() == scheduledAtUtc.toUtc() &&
          other.locationOrLink == locationOrLink &&
          other.instructions == instructions &&
          other.status == status &&
          other.candidateAcknowledgedAt?.toUtc() ==
              candidateAcknowledgedAt?.toUtc() &&
          other.revision == revision);

  @override
  int get hashCode => Object.hash(
    interviewId,
    applicationId,
    scheduledAtUtc.toUtc(),
    locationOrLink,
    instructions,
    status,
    candidateAcknowledgedAt?.toUtc(),
    revision,
  );
}

class AuditEvent {
  const AuditEvent({
    required this.auditId,
    required this.action,
    required this.targetType,
    required this.targetId,
    required this.actorId,
    required this.createdAt,
    this.previousState,
    this.newState,
    required this.correlationId,
  });

  final String auditId;
  final String action;
  final String targetType;
  final String targetId;
  final String actorId;
  final DateTime createdAt;
  final String? previousState;
  final String? newState;
  final String correlationId;

  Map<String, Object?> toJson() => <String, Object?>{
    'auditId': auditId,
    'action': action,
    'targetType': targetType,
    'targetId': targetId,
    'actorId': actorId,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'previousState': previousState,
    'newState': newState,
    'correlationId': correlationId,
  };

  factory AuditEvent.fromJson(Map<String, Object?> json) => AuditEvent(
    auditId: json['auditId']! as String,
    action: json['action']! as String,
    targetType: json['targetType']! as String,
    targetId: json['targetId']! as String,
    actorId: json['actorId']! as String,
    createdAt: parseUtc(json['createdAt']),
    previousState: json['previousState'] as String?,
    newState: json['newState'] as String?,
    correlationId: json['correlationId']! as String,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AuditEvent &&
          other.auditId == auditId &&
          other.action == action &&
          other.targetType == targetType &&
          other.targetId == targetId &&
          other.actorId == actorId &&
          other.createdAt.toUtc() == createdAt.toUtc() &&
          other.previousState == previousState &&
          other.newState == newState &&
          other.correlationId == correlationId);

  @override
  int get hashCode => Object.hash(
    auditId,
    action,
    targetType,
    targetId,
    actorId,
    createdAt.toUtc(),
    previousState,
    newState,
    correlationId,
  );
}
