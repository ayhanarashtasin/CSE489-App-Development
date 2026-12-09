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
      );

  final String assessmentId;
  final String title;
  final String instructions;
  final int durationMinutes;
  final int passPercent;
  final int questionCount;
  final int totalPoints;
}

class QuestionInput {
  const QuestionInput({
    required this.prompt,
    required this.options,
    required this.correctIndex,
    this.points = 1,
  });

  final String prompt;
  final List<String> options;
  final int correctIndex;
  final int points;

  Map<String, Object> toJson() => {
    'prompt': prompt,
    'options': options,
    'correct_index': correctIndex,
    'points': points,
  };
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

  bool get isFinished =>
      attemptState == 'submitted' || attemptState == 'expired';
  bool get isInProgress => attemptState == 'inProgress';
  bool canStart(DateTime nowUtc) =>
      !isFinished && (isInProgress || nowUtc.isBefore(closesAt));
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
  );

  final String attemptId;
  final String title;
  final DateTime deadlineAt;

  /// Server time when the session was loaded; used to correct device clock skew.
  final DateTime serverNow;
  final List<ExamQuestion> questions;
  final Map<String, String> answers;
}

class ExamReceipt {
  const ExamReceipt({
    required this.state,
    required this.answered,
    required this.total,
    this.submittedAt,
  });

  factory ExamReceipt.fromJson(Map<String, dynamic> json) => ExamReceipt(
    state: json['state'] as String? ?? 'submitted',
    answered: _int(json['answered']) ?? 0,
    total: _int(json['total']) ?? 0,
    submittedAt: _date(json['submitted_at']),
  );

  final String state;
  final int answered;
  final int total;
  final DateTime? submittedAt;
}
