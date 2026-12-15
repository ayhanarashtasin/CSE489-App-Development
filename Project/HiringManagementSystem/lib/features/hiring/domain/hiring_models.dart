// Connected-mode models for the public hiring flow (D019-D023).
//
// Plain immutable values decoded from Supabase RPC rows. Kept separate from
// the legacy demo domain so the demo regression suite stays unchanged.

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toUtc() : null;

int? _int(Object? value) => value is num ? value.toInt() : null;

class PublicRequirement {
  const PublicRequirement({required this.label, required this.required});

  final String label;
  final bool required;
}

class PublicFormField {
  const PublicFormField({
    required this.fieldId,
    required this.prompt,
    required this.type,
    required this.required,
    this.options = const [],
  });

  factory PublicFormField.fromJson(Map<String, dynamic> json) =>
      PublicFormField(
        fieldId: json['fieldId'] as String,
        prompt: json['prompt'] as String,
        type: json['type'] as String? ?? 'shortText',
        required: json['required'] == true,
        options: (json['options'] as List<dynamic>? ?? const [])
            .whereType<String>()
            .toList(growable: false),
      );

  final String fieldId;
  final String prompt;

  /// One of `shortText`, `longText`, `singleSelect`, `boolean`.
  final String type;
  final bool required;
  final List<String> options;
}

class PublicJob {
  const PublicJob({
    required this.jobId,
    required this.title,
    required this.description,
    required this.category,
    required this.organizationName,
    required this.deadline,
    this.instructions,
    this.requirements = const [],
    this.formFields = const [],
  });

  factory PublicJob.fromJson(Map<String, dynamic> json) => PublicJob(
    jobId: json['job_id'] as String,
    title: json['title'] as String,
    description: json['description'] as String? ?? '',
    category: json['category'] as String? ?? 'business',
    organizationName: json['organization_name'] as String? ?? 'Company',
    deadline: _date(json['application_deadline_utc']) ?? DateTime.utc(2100),
    instructions: json['instructions'] as String?,
    requirements: (json['requirements'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => PublicRequirement(
            label: item['label'] as String? ?? '',
            required: item['type'] == 'required',
          ),
        )
        .where((item) => item.label.isNotEmpty)
        .toList(growable: false),
    formFields: (json['form_fields'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((item) => item['fieldId'] is String && item['prompt'] is String)
        .map(PublicFormField.fromJson)
        .toList(growable: false),
  );

  final String jobId;
  final String title;
  final String description;
  final String category;
  final String organizationName;
  final DateTime deadline;
  final String? instructions;
  final List<PublicRequirement> requirements;
  final List<PublicFormField> formFields;
}

class ApplicationDraft {
  const ApplicationDraft({
    required this.jobId,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.answers,
    required this.cvFileName,
    required this.cvBytes,
  });

  final String jobId;
  final String fullName;
  final String email;
  final String? phone;
  final Map<String, Object> answers;
  final String cvFileName;
  final List<int> cvBytes;
}

/// Pipeline stages shown in the HR portal.
enum ApplicantStage {
  newApplicants('New'),
  shortlisted('Shortlisted'),
  invited('Invited'),
  completed('Completed'),
  rejected('Rejected');

  const ApplicantStage(this.label);
  final String label;

  static ApplicantStage forStatus(String status) => switch (status) {
    'approved' => shortlisted,
    'examInvited' || 'examInProgress' => invited,
    'examCompleted' ||
    'resultsReady' ||
    'interviewShortlisted' ||
    'interviewInvited' ||
    'interviewCompleted' ||
    'selected' ||
    'notSelected' => completed,
    'declined' || 'withdrawn' => rejected,
    _ => newApplicants,
  };
}

/// Per-assessment proctoring & anti-cheat configuration (D029-D032).
class ProctoringConfig {
  const ProctoringConfig({
    this.cameraRequired = true,
    this.micRequired = true,
    this.voiceTranscription = true,
    this.snapshotOnViolation = true,
    this.maxAppSwitches = 2,
    this.autoSubmitOnViolation = true,
    this.questionSeconds = 45,
  });

  factory ProctoringConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ProctoringConfig();
    return ProctoringConfig(
      cameraRequired: json['camera_required'] != false,
      micRequired: json['mic_required'] != false,
      voiceTranscription: json['voice_transcription'] != false,
      snapshotOnViolation: json['snapshot_on_violation'] != false,
      maxAppSwitches: _int(json['max_app_switches']) ?? 2,
      autoSubmitOnViolation: json['auto_submit_on_violation'] != false,
      questionSeconds: _int(json['question_seconds']) ?? 45,
    );
  }

  final bool cameraRequired;
  final bool micRequired;
  final bool voiceTranscription;
  final bool snapshotOnViolation;

  /// Allowed leaves before automatic submission (`0` = end on 1st leave).
  final int maxAppSwitches;
  final bool autoSubmitOnViolation;

  /// Per-question countdown in seconds (`0` = disabled, `10..300` = auto-advance).
  final int questionSeconds;

  bool get anySensorRequired => cameraRequired || micRequired;

  Map<String, Object> toJson() => {
    'camera_required': cameraRequired,
    'mic_required': micRequired,
    'voice_transcription': micRequired && voiceTranscription,
    'snapshot_on_violation': cameraRequired && snapshotOnViolation,
    'max_app_switches': maxAppSwitches,
    'auto_submit_on_violation': autoSubmitOnViolation,
    'question_seconds': questionSeconds,
  };

  ProctoringConfig copyWith({
    bool? cameraRequired,
    bool? micRequired,
    bool? voiceTranscription,
    bool? snapshotOnViolation,
    int? maxAppSwitches,
    bool? autoSubmitOnViolation,
    int? questionSeconds,
  }) => ProctoringConfig(
    cameraRequired: cameraRequired ?? this.cameraRequired,
    micRequired: micRequired ?? this.micRequired,
    voiceTranscription: voiceTranscription ?? this.voiceTranscription,
    snapshotOnViolation: snapshotOnViolation ?? this.snapshotOnViolation,
    maxAppSwitches: maxAppSwitches ?? this.maxAppSwitches,
    autoSubmitOnViolation: autoSubmitOnViolation ?? this.autoSubmitOnViolation,
    questionSeconds: questionSeconds ?? this.questionSeconds,
  );
}

class Applicant {
  const Applicant({
    required this.applicationId,
    required this.status,
    required this.version,
    required this.name,
    required this.email,
    this.phone,
    this.answers = const {},
    this.submittedAt,
    this.cvPath,
    this.cvFileName,
    this.cvSizeBytes,
    this.invitationStatus,
    this.invitationClosesAt,
    this.emailState,
    this.attemptState,
    this.earnedUnits,
    this.maxUnits,
    this.passed,
    this.publicationStatus,
    this.screeningStatus,
    this.matchScore,
    this.recommendation,
    this.shortlistSource,
    this.attemptId,
    this.violationCount = 0,
    this.integrityStatus,
    this.disqualified = false,
  });

  factory Applicant.fromJson(Map<String, dynamic> json) => Applicant(
    applicationId: json['application_id'] as String,
    status: json['status'] as String,
    version: _int(json['version']) ?? 1,
    name: json['applicant_name'] as String? ?? 'Applicant',
    email: json['applicant_email'] as String? ?? '',
    phone: json['applicant_phone'] as String?,
    answers: (json['form_responses'] as Map<String, dynamic>?) ?? const {},
    submittedAt: _date(json['submitted_at']),
    cvPath: json['cv_path'] as String?,
    cvFileName: json['cv_file_name'] as String?,
    cvSizeBytes: _int(json['cv_size_bytes']),
    invitationStatus: json['invitation_status'] as String?,
    invitationClosesAt: _date(json['invitation_closes_at']),
    emailState: json['email_state'] as String?,
    attemptState: json['attempt_state'] as String?,
    earnedUnits: _int(json['earned_units']),
    maxUnits: _int(json['max_units']),
    passed: json['passed'] as bool?,
    publicationStatus: json['publication_status'] as String?,
    screeningStatus: json['screening_status'] as String?,
    matchScore: _int(json['match_score']),
    recommendation: json['recommendation'] as String?,
    shortlistSource: json['shortlist_source'] as String?,
    attemptId: json['attempt_id'] as String?,
    violationCount: _int(json['violation_count']) ?? 0,
    integrityStatus: json['integrity_status'] as String?,
    disqualified: json['disqualified'] == true,
  );

  final String applicationId;
  final String status;
  final int version;
  final String name;
  final String email;
  final String? phone;
  final Map<String, dynamic> answers;
  final DateTime? submittedAt;
  final String? cvPath;
  final String? cvFileName;
  final int? cvSizeBytes;
  final String? invitationStatus;
  final DateTime? invitationClosesAt;

  /// `queued`, `sent`, `failed` or `notConfigured`.
  final String? emailState;
  final String? attemptState;
  final int? earnedUnits;
  final int? maxUnits;
  final bool? passed;
  final String? publicationStatus;

  /// AI screening: `queued`, `processing`, `done`, `unreadable`, `failed`, or
  /// null for applications that did not come through a form link.
  final String? screeningStatus;
  final int? matchScore;
  final String? recommendation;

  /// `ai` when the match score moved the applicant to Shortlisted, `hr` when
  /// a person did.
  final String? shortlistSource;
  final String? attemptId;
  final int violationCount;

  /// `clean`, `review_required`, `cleared`, or `confirmed_cheating`.
  final String? integrityStatus;
  final bool disqualified;

  bool get screeningPending =>
      screeningStatus == 'queued' || screeningStatus == 'failed';

  ApplicantStage get stage => ApplicantStage.forStatus(status);
  bool get hasResult => earnedUnits != null && maxUnits != null;
  bool get resultReleased => publicationStatus == 'released';
  int? get scorePercent => hasResult && maxUnits! > 0
      ? (earnedUnits! * 100 / maxUnits!).round()
      : null;
}

class AssessmentSummary {
  const AssessmentSummary({
    required this.assessmentId,
    required this.title,
    required this.durationMinutes,
    required this.passPercent,
    required this.questionCount,
    required this.totalPoints,
    this.instructions = '',
    this.opensAt,
    this.closesAt,
    this.negativeMarkingUnits = 0,
    this.proctoringConfig = const ProctoringConfig(),
  });

  factory AssessmentSummary.fromJson(Map<String, dynamic> json) =>
      AssessmentSummary(
        assessmentId: json['assessment_id'] as String,
        title: json['title'] as String,
        instructions: json['instructions'] as String? ?? '',
        durationMinutes: _int(json['duration_minutes']) ?? 0,
        passPercent: _int(json['pass_percent']) ?? 0,
        questionCount: _int(json['question_count']) ?? 0,
        totalPoints: _int(json['total_points']) ?? 0,
        opensAt: _date(json['opens_at']),
        closesAt: _date(json['closes_at']),
        negativeMarkingUnits: _int(json['negative_marking_units']) ?? 0,
        proctoringConfig: ProctoringConfig.fromJson(
          json['proctoring_config'] as Map<String, dynamic>?,
        ),
      );

  final String assessmentId;
  final String title;
  final String instructions;
  final int durationMinutes;
  final int passPercent;
  final int questionCount;
  final int totalPoints;
  final DateTime? opensAt;
  final DateTime? closesAt;
  final int negativeMarkingUnits;
  final ProctoringConfig proctoringConfig;
}

class QuestionInput {
  const QuestionInput({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.points = 1,
    this.section = 'General',
    this.difficulty = 'medium',
    this.explanation = '',
  });

  factory QuestionInput.fromJson(Map<String, dynamic> json) => QuestionInput(
    prompt: json['prompt'] as String? ?? '',
    options: (json['options'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList(growable: false),
    correctIndex: _int(json['correct_index']) ?? 0,
    points: _int(json['points']) ?? 1,
    section: json['section'] as String? ?? 'General',
    difficulty: json['difficulty'] as String? ?? 'medium',
    explanation: json['explanation'] as String? ?? '',
  );

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final int points;
  final String section;
  final String difficulty;
  final String explanation;

  Map<String, Object> toJson() => {
    'prompt': prompt,
    'options': options,
    'correct_index': correctIndex,
    'points': points,
    'section': section,
    'difficulty': difficulty,
    if (explanation.trim().isNotEmpty) 'explanation': explanation.trim(),
  };
}

/// Reusable organization MCQ stored in `assessment_question_keys`.
class BankQuestion {
  const BankQuestion({
    required this.questionId,
    required this.section,
    required this.difficulty,
    required this.prompt,
    required this.options,
    required this.correctOptionId,
    required this.points,
    this.explanation,
    this.createdAt,
  });

  factory BankQuestion.fromJson(Map<String, dynamic> json) => BankQuestion(
    questionId: json['question_id'] as String,
    section: json['section'] as String? ?? 'General',
    difficulty: json['difficulty'] as String? ?? 'medium',
    prompt: json['prompt'] as String? ?? '',
    options: (json['options'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => ExamOption(
            id: item['id'] as String? ?? '',
            text: item['text'] as String? ?? '',
          ),
        )
        .toList(growable: false),
    correctOptionId: json['correct_option_id'] as String? ?? 'o1',
    points: _int(json['points_units']) ?? 1,
    explanation: json['explanation'] as String?,
    createdAt: _date(json['created_at']),
  );

  final String questionId;
  final String section;
  final String difficulty;
  final String prompt;
  final List<ExamOption> options;
  final String correctOptionId;
  final int points;
  final String? explanation;
  final DateTime? createdAt;
}

class InviteOutcome {
  const InviteOutcome({
    required this.applicationId,
    required this.ok,
    this.reason,
    this.emailState,
    this.login,
    this.temporaryPassword,
  });

  factory InviteOutcome.fromJson(Map<String, dynamic> json) => InviteOutcome(
    applicationId: json['application_id'] as String? ?? '',
    ok: json['ok'] == true,
    reason: json['reason'] as String?,
    emailState: json['email_state'] as String?,
    login: json['login'] as String?,
    temporaryPassword: json['temporary_password'] as String?,
  );

  final String applicationId;
  final bool ok;
  final String? reason;
  final String? emailState;

  /// Present only when the email was not sent, so HR can share it once.
  final String? login;
  final String? temporaryPassword;
}

class MyExam {
  const MyExam({
    required this.invitationId,
    required this.jobTitle,
    required this.organizationName,
    required this.assessmentTitle,
    required this.instructions,
    required this.durationMinutes,
    required this.questionCount,
    required this.closesAt,
    required this.invitationStatus,
    this.opensAt,
    this.attemptId,
    this.attemptState,
    this.deadlineAt,
    this.resultReleased = false,
    this.earnedUnits,
    this.maxUnits,
    this.passed,
    this.proctoringConfig = const ProctoringConfig(),
    this.terminationReason,
    this.disqualified = false,
  });

  factory MyExam.fromJson(Map<String, dynamic> json) => MyExam(
    invitationId: json['invitation_id'] as String,
    jobTitle: json['job_title'] as String? ?? '',
    organizationName: json['organization_name'] as String? ?? '',
    assessmentTitle: json['assessment_title'] as String? ?? 'Exam',
    instructions: json['instructions'] as String? ?? '',
    durationMinutes: _int(json['duration_minutes']) ?? 0,
    questionCount: _int(json['question_count']) ?? 0,
    opensAt: _date(json['opens_at']),
    closesAt: _date(json['closes_at']) ?? DateTime.utc(2000),
    invitationStatus: json['invitation_status'] as String? ?? 'issued',
    attemptId: json['attempt_id'] as String?,
    attemptState: json['attempt_state'] as String?,
    deadlineAt: _date(json['deadline_at']),
    resultReleased: json['result_released'] == true,
    earnedUnits: _int(json['earned_units']),
    maxUnits: _int(json['max_units']),
    passed: json['passed'] as bool?,
    proctoringConfig: ProctoringConfig.fromJson(
      json['proctoring_config'] as Map<String, dynamic>?,
    ),
    terminationReason: json['termination_reason'] as String?,
    disqualified: json['disqualified'] == true,
  );

  final String invitationId;
  final String jobTitle;
  final String organizationName;
  final String assessmentTitle;
  final String instructions;
  final int durationMinutes;
  final int questionCount;
  final DateTime? opensAt;
  final DateTime closesAt;
  final String invitationStatus;
  final String? attemptId;
  final String? attemptState;
  final DateTime? deadlineAt;
  final bool resultReleased;
  final int? earnedUnits;
  final int? maxUnits;
  final bool? passed;
  final ProctoringConfig proctoringConfig;
  final String? terminationReason;
  final bool disqualified;

  bool get isFinished =>
      attemptState == 'submitted' || attemptState == 'expired';
  bool get isInProgress => attemptState == 'inProgress';
  bool isScheduledLater(DateTime nowUtc) =>
      !isFinished &&
      !isInProgress &&
      opensAt != null &&
      nowUtc.isBefore(opensAt!);
  bool canStart(DateTime nowUtc) =>
      !isFinished &&
      (isInProgress ||
          (nowUtc.isBefore(closesAt) &&
              (opensAt == null || !nowUtc.isBefore(opensAt!))));
}

class ExamOption {
  const ExamOption({required this.id, required this.text});

  final String id;
  final String text;
}

class ExamQuestion {
  const ExamQuestion({
    required this.questionId,
    required this.prompt,
    required this.points,
    required this.options,
  });

  factory ExamQuestion.fromJson(Map<String, dynamic> json) => ExamQuestion(
    questionId: json['question_id'] as String,
    prompt: json['prompt'] as String,
    points: _int(json['points']) ?? 1,
    options: (json['options'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(
          (item) => ExamOption(
            id: item['id'] as String,
            text: item['text'] as String,
          ),
        )
        .toList(growable: false),
  );

  final String questionId;
  final String prompt;
  final int points;
  final List<ExamOption> options;
}

class ExamSession {
  const ExamSession({
    required this.attemptId,
    required this.title,
    required this.deadlineAt,
    required this.serverNow,
    required this.questions,
    required this.answers,
    this.proctoringConfig = const ProctoringConfig(),
    this.appSwitchCount = 0,
    this.negativeMarkingUnits = 0,
  });

  factory ExamSession.fromJson(Map<String, dynamic> json) => ExamSession(
    attemptId: json['attempt_id'] as String,
    title: json['title'] as String? ?? 'Exam',
    deadlineAt: _date(json['deadline_at']) ?? DateTime.utc(2000),
    serverNow: _date(json['server_now']) ?? DateTime.now().toUtc(),
    questions: (json['questions'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ExamQuestion.fromJson)
        .toList(growable: false),
    answers: ((json['answers'] as Map<String, dynamic>?) ?? const {}).map(
      (key, value) => MapEntry(key, value as String),
    ),
    proctoringConfig: ProctoringConfig.fromJson(
      json['proctoring_config'] as Map<String, dynamic>?,
    ),
    appSwitchCount: _int(json['app_switch_count']) ?? 0,
    negativeMarkingUnits: _int(json['negative_marking_units']) ?? 0,
  );

  final String attemptId;
  final String title;
  final DateTime deadlineAt;

  /// Server time when the session was loaded; used to correct device clock skew.
  final DateTime serverNow;
  final List<ExamQuestion> questions;
  final Map<String, String> answers;
  final ProctoringConfig proctoringConfig;
  final int appSwitchCount;
  final int negativeMarkingUnits;
}

class ExamReceipt {
  const ExamReceipt({
    required this.state,
    required this.answered,
    required this.total,
    this.submittedAt,
    this.terminationReason = 'normal',
  });

  factory ExamReceipt.fromJson(Map<String, dynamic> json) => ExamReceipt(
    state: json['state'] as String? ?? 'submitted',
    answered: _int(json['answered']) ?? 0,
    total: _int(json['total']) ?? 0,
    submittedAt: _date(json['submitted_at']),
    terminationReason: json['termination_reason'] as String? ?? 'normal',
  );

  final String state;
  final int answered;
  final int total;
  final DateTime? submittedAt;
  final String terminationReason;
}

/// HR Tier-1/Tier-2 proctoring summary per exam attempt.
class ProctoringCandidateSummary {
  const ProctoringCandidateSummary({
    required this.attemptId,
    required this.applicationId,
    required this.applicantName,
    required this.applicantEmail,
    required this.assessmentTitle,
    required this.attemptState,
    required this.terminationReason,
    this.submittedAt,
    this.earnedUnits,
    this.maxUnits,
    this.passed,
    this.integrityStatus = 'clean',
    this.disqualified = false,
    this.disqualificationReason,
    this.totalViolations = 0,
    this.pendingReviews = 0,
    this.confirmedReviews = 0,
    this.dismissedReviews = 0,
    this.phoneCount = 0,
    this.personCount = 0,
    this.speechCount = 0,
    this.appSwitchCount = 0,
    this.screenshotCount = 0,
  });

  factory ProctoringCandidateSummary.fromJson(Map<String, dynamic> json) =>
      ProctoringCandidateSummary(
        attemptId: json['attempt_id'] as String,
        applicationId: json['application_id'] as String,
        applicantName: json['applicant_name'] as String? ?? 'Candidate',
        applicantEmail: json['applicant_email'] as String? ?? '',
        assessmentTitle: json['assessment_title'] as String? ?? 'Exam',
        attemptState: json['attempt_state'] as String? ?? 'submitted',
        terminationReason: json['termination_reason'] as String? ?? 'normal',
        submittedAt: _date(json['submitted_at']),
        earnedUnits: _int(json['earned_units']),
        maxUnits: _int(json['max_units']),
        passed: json['passed'] as bool?,
        integrityStatus: json['integrity_status'] as String? ?? 'clean',
        disqualified: json['disqualified'] == true,
        disqualificationReason: json['disqualification_reason'] as String?,
        totalViolations: _int(json['total_violations']) ?? 0,
        pendingReviews: _int(json['pending_reviews']) ?? 0,
        confirmedReviews: _int(json['confirmed_reviews']) ?? 0,
        dismissedReviews: _int(json['dismissed_reviews']) ?? 0,
        phoneCount: _int(json['phone_count']) ?? 0,
        personCount: _int(json['person_count']) ?? 0,
        speechCount: _int(json['speech_count']) ?? 0,
        appSwitchCount: _int(json['app_switch_count']) ?? 0,
        screenshotCount: _int(json['screenshot_count']) ?? 0,
      );

  final String attemptId;
  final String applicationId;
  final String applicantName;
  final String applicantEmail;
  final String assessmentTitle;
  final String attemptState;
  final String terminationReason;
  final DateTime? submittedAt;
  final int? earnedUnits;
  final int? maxUnits;
  final bool? passed;
  final String integrityStatus;
  final bool disqualified;
  final String? disqualificationReason;
  final int totalViolations;
  final int pendingReviews;
  final int confirmedReviews;
  final int dismissedReviews;
  final int phoneCount;
  final int personCount;
  final int speechCount;
  final int appSwitchCount;
  final int screenshotCount;

  int? get scorePercent =>
      earnedUnits != null && maxUnits != null && maxUnits! > 0
      ? (earnedUnits! * 100 / maxUnits!).round()
      : null;
}

/// HR Tier-3 evidence event row (snapshot path, transcript, review status).
class ProctorEventRecord {
  const ProctorEventRecord({
    required this.eventId,
    required this.type,
    required this.elapsedMs,
    this.occurredAtUtc,
    this.durationMs,
    this.confidence,
    this.modelVersion,
    this.detail,
    this.evidenceStoragePath,
    this.transcript,
    this.questionIndex,
    this.reviewOutcome = 'pending',
    this.reviewReason,
    this.reviewedAtUtc,
  });

  factory ProctorEventRecord.fromJson(Map<String, dynamic> json) =>
      ProctorEventRecord(
        eventId: json['event_id'] as String,
        type: json['type'] as String? ?? 'unknown',
        elapsedMs: _int(json['elapsed_ms']) ?? 0,
        occurredAtUtc: _date(json['occurred_at_utc']),
        durationMs: _int(json['duration_ms']),
        confidence: (json['confidence'] as num?)?.toDouble(),
        modelVersion: json['model_version'] as String?,
        detail: json['detail'] as String?,
        evidenceStoragePath: json['evidence_storage_path'] as String?,
        transcript: json['transcript'] as String?,
        questionIndex: _int(json['question_index']),
        reviewOutcome: json['review_outcome'] as String? ?? 'pending',
        reviewReason: json['review_reason'] as String?,
        reviewedAtUtc: _date(json['reviewed_at_utc']),
      );

  final String eventId;
  final String type;
  final int elapsedMs;
  final DateTime? occurredAtUtc;
  final int? durationMs;
  final double? confidence;
  final String? modelVersion;
  final String? detail;
  final String? evidenceStoragePath;
  final String? transcript;
  final int? questionIndex;
  final String reviewOutcome;
  final String? reviewReason;
  final DateTime? reviewedAtUtc;
}
