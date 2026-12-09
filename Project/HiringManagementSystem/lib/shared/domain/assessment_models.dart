import 'json_utils.dart';

enum AssessmentMode { business, technical }

enum PublishState { draft, published, archived }

enum QuestionDifficulty { easy, medium, hard }

class QuestionOption {
  const QuestionOption({required this.id, required this.text});

  final String id;
  final String text;

  Map<String, Object?> toJson() => <String, Object?>{'id': id, 'text': text};

  factory QuestionOption.fromJson(Map<String, Object?> json) =>
      QuestionOption(id: json['id']! as String, text: json['text']! as String);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuestionOption && other.id == id && other.text == text);

  @override
  int get hashCode => Object.hash(id, text);
}

/// HR-only question definition carrying the authoritative [correctOptionId].
///
/// MUST NEVER be exposed to candidate routes or candidate DTOs.
class QuestionDraft {
  QuestionDraft({
    required this.questionId,
    required this.category,
    required this.section,
    required this.difficulty,
    required this.prompt,
    required List<QuestionOption> options,
    required this.correctOptionId,
    required this.pointsUnits,
    this.penaltyUnits = 0,
    this.timeLimitMs,
    this.version = 1,
  }) : options = List<QuestionOption>.unmodifiable(options);

  final String questionId;
  final AssessmentMode category;
  final String section;
  final QuestionDifficulty difficulty;
  final String prompt;
  final List<QuestionOption> options;
  final String correctOptionId;

  /// Integer hundredths of a point (e.g. 100 = 1.00 point).
  final int pointsUnits;

  /// Non-negative integer hundredths deducted for wrong answer (<= pointsUnits).
  final int penaltyUnits;
  final int? timeLimitMs;
  final int version;

  QuestionDraft copyWith({
    String? section,
    QuestionDifficulty? difficulty,
    String? prompt,
    List<QuestionOption>? options,
    String? correctOptionId,
    int? pointsUnits,
    int? penaltyUnits,
    int? timeLimitMs,
    bool clearTimeLimit = false,
    int? version,
  }) => QuestionDraft(
    questionId: questionId,
    category: category,
    section: section ?? this.section,
    difficulty: difficulty ?? this.difficulty,
    prompt: prompt ?? this.prompt,
    options: options ?? this.options,
    correctOptionId: correctOptionId ?? this.correctOptionId,
    pointsUnits: pointsUnits ?? this.pointsUnits,
    penaltyUnits: penaltyUnits ?? this.penaltyUnits,
    timeLimitMs: clearTimeLimit ? null : (timeLimitMs ?? this.timeLimitMs),
    version: version ?? this.version,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'questionId': questionId,
    'category': category.name,
    'section': section,
    'difficulty': difficulty.name,
    'prompt': prompt,
    'options': options.map((e) => e.toJson()).toList(),
    'correctOptionId': correctOptionId,
    'pointsUnits': pointsUnits,
    'penaltyUnits': penaltyUnits,
    'timeLimitMs': timeLimitMs,
    'version': version,
  };

  factory QuestionDraft.fromJson(Map<String, Object?> json) => QuestionDraft(
    questionId: json['questionId']! as String,
    category: parseEnum(AssessmentMode.values, json['category']),
    section: json['section'] as String? ?? 'General',
    difficulty: parseEnum(QuestionDifficulty.values, json['difficulty']),
    prompt: json['prompt']! as String,
    options: (json['options']! as List<Object?>)
        .map((e) => QuestionOption.fromJson(expectJsonMap(e)))
        .toList(),
    correctOptionId: json['correctOptionId']! as String,
    pointsUnits: (json['pointsUnits']! as num).toInt(),
    penaltyUnits: (json['penaltyUnits'] as num?)?.toInt() ?? 0,
    timeLimitMs: (json['timeLimitMs'] as num?)?.toInt(),
    version: (json['version'] as num?)?.toInt() ?? 1,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QuestionDraft &&
          other.questionId == questionId &&
          other.category == category &&
          other.section == section &&
          other.difficulty == difficulty &&
          other.prompt == prompt &&
          listEquals(other.options, options) &&
          other.correctOptionId == correctOptionId &&
          other.pointsUnits == pointsUnits &&
          other.penaltyUnits == penaltyUnits &&
          other.timeLimitMs == timeLimitMs &&
          other.version == version);

  @override
  int get hashCode => Object.hash(
    questionId,
    category,
    section,
    difficulty,
    prompt,
    Object.hashAll(options),
    correctOptionId,
    pointsUnits,
    penaltyUnits,
    timeLimitMs,
    version,
  );
}

/// Candidate-safe single-question DTO.
///
/// Strictly omits `correctOptionId` and answer rationales.
class CandidateQuestion {
  CandidateQuestion({
    required this.questionId,
    required this.attemptQuestionId,
    required this.position,
    required this.totalQuestions,
    required this.section,
    required this.prompt,
    required List<QuestionOption> shuffledOptions,
    required this.deadlineUtc,
    required this.questionVersion,
  }) : shuffledOptions = List<QuestionOption>.unmodifiable(shuffledOptions);

  final String questionId;
  final String attemptQuestionId;

  /// 1-based position within the attempt.
  final int position;
  final int totalQuestions;
  final String section;
  final String prompt;
  final List<QuestionOption> shuffledOptions;
  final DateTime deadlineUtc;
  final int questionVersion;

  Map<String, Object?> toJson() => <String, Object?>{
    'questionId': questionId,
    'attemptQuestionId': attemptQuestionId,
    'position': position,
    'totalQuestions': totalQuestions,
    'section': section,
    'prompt': prompt,
    'shuffledOptions': shuffledOptions.map((e) => e.toJson()).toList(),
    'deadlineUtc': deadlineUtc.toUtc().toIso8601String(),
    'questionVersion': questionVersion,
  };

  factory CandidateQuestion.fromJson(Map<String, Object?> json) =>
      CandidateQuestion(
        questionId: json['questionId']! as String,
        attemptQuestionId: json['attemptQuestionId']! as String,
        position: (json['position']! as num).toInt(),
        totalQuestions: (json['totalQuestions']! as num).toInt(),
        section: json['section'] as String? ?? 'General',
        prompt: json['prompt']! as String,
        shuffledOptions: (json['shuffledOptions']! as List<Object?>)
            .map((e) => QuestionOption.fromJson(expectJsonMap(e)))
            .toList(),
        deadlineUtc: parseUtc(json['deadlineUtc']),
        questionVersion: (json['questionVersion']! as num).toInt(),
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CandidateQuestion &&
          other.questionId == questionId &&
          other.attemptQuestionId == attemptQuestionId &&
          other.position == position &&
          other.totalQuestions == totalQuestions &&
          other.section == section &&
          other.prompt == prompt &&
          listEquals(other.shuffledOptions, shuffledOptions) &&
          other.deadlineUtc.toUtc() == deadlineUtc.toUtc() &&
          other.questionVersion == questionVersion);

  @override
  int get hashCode => Object.hash(
    questionId,
    attemptQuestionId,
    position,
    totalQuestions,
    section,
    prompt,
    Object.hashAll(shuffledOptions),
    deadlineUtc.toUtc(),
    questionVersion,
  );
}

class Assessment {
  Assessment({
    required this.assessmentId,
    required this.jobId,
    required this.version,
    required this.title,
    required this.instructions,
    required this.mode,
    required this.publishedState,
    required this.durationMs,
    required this.perQuestionTimerEnabled,
    this.defaultQuestionTimeMs,
    required this.shuffleQuestions,
    required this.shuffleOptions,
    required this.passPercent,
    required this.proctoringPolicyId,
    required List<String> questionIds,
    this.allowedResources = 'No external aids permitted.',
    this.accommodationNotes,
    required this.updatedAt,
  }) : questionIds = List<String>.unmodifiable(questionIds);

  final String assessmentId;
  final String jobId;
  final int version;
  final String title;
  final String instructions;
  final AssessmentMode mode;
  final PublishState publishedState;
  final int durationMs;
  final bool perQuestionTimerEnabled;
  final int? defaultQuestionTimeMs;
  final bool shuffleQuestions;
  final bool shuffleOptions;
  final int passPercent;
  final String proctoringPolicyId;
  final List<String> questionIds;
  final String allowedResources;
  final String? accommodationNotes;
  final DateTime updatedAt;

  int get questionsCount => questionIds.length;

  Assessment copyWith({
    int? version,
    String? title,
    String? instructions,
    AssessmentMode? mode,
    PublishState? publishedState,
    int? durationMs,
    bool? perQuestionTimerEnabled,
    int? defaultQuestionTimeMs,
    bool clearDefaultQuestionTime = false,
    bool? shuffleQuestions,
    bool? shuffleOptions,
    int? passPercent,
    String? proctoringPolicyId,
    List<String>? questionIds,
    String? allowedResources,
    String? accommodationNotes,
    DateTime? updatedAt,
  }) => Assessment(
    assessmentId: assessmentId,
    jobId: jobId,
    version: version ?? this.version,
    title: title ?? this.title,
    instructions: instructions ?? this.instructions,
    mode: mode ?? this.mode,
    publishedState: publishedState ?? this.publishedState,
    durationMs: durationMs ?? this.durationMs,
    perQuestionTimerEnabled:
        perQuestionTimerEnabled ?? this.perQuestionTimerEnabled,
    defaultQuestionTimeMs: clearDefaultQuestionTime
        ? null
        : (defaultQuestionTimeMs ?? this.defaultQuestionTimeMs),
    shuffleQuestions: shuffleQuestions ?? this.shuffleQuestions,
    shuffleOptions: shuffleOptions ?? this.shuffleOptions,
    passPercent: passPercent ?? this.passPercent,
    proctoringPolicyId: proctoringPolicyId ?? this.proctoringPolicyId,
    questionIds: questionIds ?? this.questionIds,
    allowedResources: allowedResources ?? this.allowedResources,
    accommodationNotes: accommodationNotes ?? this.accommodationNotes,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'assessmentId': assessmentId,
    'jobId': jobId,
    'version': version,
    'title': title,
    'instructions': instructions,
    'mode': mode.name,
    'publishedState': publishedState.name,
    'durationMs': durationMs,
    'perQuestionTimerEnabled': perQuestionTimerEnabled,
    'defaultQuestionTimeMs': defaultQuestionTimeMs,
    'shuffleQuestions': shuffleQuestions,
    'shuffleOptions': shuffleOptions,
    'passPercent': passPercent,
    'proctoringPolicyId': proctoringPolicyId,
    'questionIds': questionIds,
    'allowedResources': allowedResources,
    'accommodationNotes': accommodationNotes,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory Assessment.fromJson(Map<String, Object?> json) => Assessment(
    assessmentId: json['assessmentId']! as String,
    jobId: json['jobId']! as String,
    version: (json['version']! as num).toInt(),
    title: json['title']! as String,
    instructions: json['instructions'] as String? ?? '',
    mode: parseEnum(AssessmentMode.values, json['mode']),
    publishedState: parseEnum(PublishState.values, json['publishedState']),
    durationMs: (json['durationMs']! as num).toInt(),
    perQuestionTimerEnabled: json['perQuestionTimerEnabled']! as bool,
    defaultQuestionTimeMs: (json['defaultQuestionTimeMs'] as num?)?.toInt(),
    shuffleQuestions: json['shuffleQuestions'] as bool? ?? true,
    shuffleOptions: json['shuffleOptions'] as bool? ?? true,
    passPercent: (json['passPercent']! as num).toInt(),
    proctoringPolicyId: json['proctoringPolicyId']! as String,
    questionIds: parseStringList(json['questionIds']),
    allowedResources:
        json['allowedResources'] as String? ?? 'No external aids permitted.',
    accommodationNotes: json['accommodationNotes'] as String?,
    updatedAt: parseUtc(json['updatedAt']),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Assessment &&
          other.assessmentId == assessmentId &&
          other.jobId == jobId &&
          other.version == version &&
          other.title == title &&
          other.instructions == instructions &&
          other.mode == mode &&
          other.publishedState == publishedState &&
          other.durationMs == durationMs &&
          other.perQuestionTimerEnabled == perQuestionTimerEnabled &&
          other.defaultQuestionTimeMs == defaultQuestionTimeMs &&
          other.shuffleQuestions == shuffleQuestions &&
          other.shuffleOptions == shuffleOptions &&
          other.passPercent == passPercent &&
          other.proctoringPolicyId == proctoringPolicyId &&
          listEquals(other.questionIds, questionIds) &&
          other.allowedResources == allowedResources &&
          other.accommodationNotes == accommodationNotes &&
          other.updatedAt.toUtc() == updatedAt.toUtc());

  @override
  int get hashCode => Object.hash(
    assessmentId,
    jobId,
    version,
    title,
    instructions,
    mode,
    publishedState,
    durationMs,
    perQuestionTimerEnabled,
    defaultQuestionTimeMs,
    shuffleQuestions,
    shuffleOptions,
    passPercent,
    proctoringPolicyId,
    Object.hashAll(questionIds),
    allowedResources,
    accommodationNotes,
    updatedAt.toUtc(),
  );
}

enum InvitationStatus { issued, active, completed, expired, revoked }

class ExamInvitation {
  const ExamInvitation({
    required this.invitationId,
    required this.applicationId,
    required this.candidateId,
    required this.assessmentId,
    required this.assessmentVersion,
    required this.opensAtUtc,
    required this.closesAtUtc,
    this.allowedAttempts = 1,
    this.usedAttempts = 0,
    required this.status,
    this.policyAcknowledgedVersion,
    this.accommodationExtraTimeMs = 0,
    this.monitoringExempt = false,
  });

  final String invitationId;
  final String applicationId;
  final String candidateId;
  final String assessmentId;
  final int assessmentVersion;
  final DateTime opensAtUtc;
  final DateTime closesAtUtc;
  final int allowedAttempts;
  final int usedAttempts;
  final InvitationStatus status;
  final int? policyAcknowledgedVersion;
  final int accommodationExtraTimeMs;
  final bool monitoringExempt;

  Map<String, Object?> toJson() => <String, Object?>{
    'invitationId': invitationId,
    'applicationId': applicationId,
    'candidateId': candidateId,
    'assessmentId': assessmentId,
    'assessmentVersion': assessmentVersion,
    'opensAtUtc': opensAtUtc.toUtc().toIso8601String(),
    'closesAtUtc': closesAtUtc.toUtc().toIso8601String(),
    'allowedAttempts': allowedAttempts,
    'usedAttempts': usedAttempts,
    'status': status.name,
    'policyAcknowledgedVersion': policyAcknowledgedVersion,
    'accommodationExtraTimeMs': accommodationExtraTimeMs,
    'monitoringExempt': monitoringExempt,
  };

  factory ExamInvitation.fromJson(Map<String, Object?> json) => ExamInvitation(
    invitationId: json['invitationId']! as String,
    applicationId: json['applicationId']! as String,
    candidateId: json['candidateId']! as String,
    assessmentId: json['assessmentId']! as String,
    assessmentVersion: (json['assessmentVersion']! as num).toInt(),
    opensAtUtc: parseUtc(json['opensAtUtc']),
    closesAtUtc: parseUtc(json['closesAtUtc']),
    allowedAttempts: (json['allowedAttempts'] as num?)?.toInt() ?? 1,
    usedAttempts: (json['usedAttempts'] as num?)?.toInt() ?? 0,
    status: parseEnum(InvitationStatus.values, json['status']),
    policyAcknowledgedVersion: (json['policyAcknowledgedVersion'] as num?)
        ?.toInt(),
    accommodationExtraTimeMs:
        (json['accommodationExtraTimeMs'] as num?)?.toInt() ?? 0,
    monitoringExempt: json['monitoringExempt'] as bool? ?? false,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamInvitation &&
          other.invitationId == invitationId &&
          other.applicationId == applicationId &&
          other.candidateId == candidateId &&
          other.assessmentId == assessmentId &&
          other.assessmentVersion == assessmentVersion &&
          other.opensAtUtc.toUtc() == opensAtUtc.toUtc() &&
          other.closesAtUtc.toUtc() == closesAtUtc.toUtc() &&
          other.allowedAttempts == allowedAttempts &&
          other.usedAttempts == usedAttempts &&
          other.status == status &&
          other.policyAcknowledgedVersion == policyAcknowledgedVersion &&
          other.accommodationExtraTimeMs == accommodationExtraTimeMs &&
          other.monitoringExempt == monitoringExempt);

  @override
  int get hashCode => Object.hash(
    invitationId,
    applicationId,
    candidateId,
    assessmentId,
    assessmentVersion,
    opensAtUtc.toUtc(),
    closesAtUtc.toUtc(),
    allowedAttempts,
    usedAttempts,
    status,
    policyAcknowledgedVersion,
    accommodationExtraTimeMs,
    monitoringExempt,
  );
}

/// Canonical attempt states (exam-engine.md section 3).
enum AttemptState {
  notStarted,
  inProgress,
  submitting,
  submitted,
  expired,
  cancelled;

  bool get isTerminal =>
      this == submitted || this == expired || this == cancelled;
}

class ExamAttempt {
  const ExamAttempt({
    required this.attemptId,
    required this.invitationId,
    required this.candidateId,
    required this.assessmentId,
    required this.assessmentVersion,
    required this.state,
    required this.currentPosition,
    required this.totalQuestions,
    required this.examDeadlineUtc,
    this.questionDeadlineUtc,
    required this.revision,
    required this.lastAckSequence,
    this.startedAtUtc,
    this.submittedAtUtc,
  });

  final String attemptId;
  final String invitationId;
  final String candidateId;
  final String assessmentId;
  final int assessmentVersion;
  final AttemptState state;
  final int currentPosition;
  final int totalQuestions;
  final DateTime examDeadlineUtc;
  final DateTime? questionDeadlineUtc;
  final int revision;
  final int lastAckSequence;
  final DateTime? startedAtUtc;
  final DateTime? submittedAtUtc;

  Map<String, Object?> toJson() => <String, Object?>{
    'attemptId': attemptId,
    'invitationId': invitationId,
    'candidateId': candidateId,
    'assessmentId': assessmentId,
    'assessmentVersion': assessmentVersion,
    'state': state.name,
    'currentPosition': currentPosition,
    'totalQuestions': totalQuestions,
    'examDeadlineUtc': examDeadlineUtc.toUtc().toIso8601String(),
    'questionDeadlineUtc': questionDeadlineUtc?.toUtc().toIso8601String(),
    'revision': revision,
    'lastAckSequence': lastAckSequence,
    'startedAtUtc': startedAtUtc?.toUtc().toIso8601String(),
    'submittedAtUtc': submittedAtUtc?.toUtc().toIso8601String(),
  };

  factory ExamAttempt.fromJson(Map<String, Object?> json) => ExamAttempt(
    attemptId: json['attemptId']! as String,
    invitationId: json['invitationId']! as String,
    candidateId: json['candidateId']! as String,
    assessmentId: json['assessmentId']! as String,
    assessmentVersion: (json['assessmentVersion']! as num).toInt(),
    state: parseEnum(AttemptState.values, json['state']),
    currentPosition: (json['currentPosition']! as num).toInt(),
    totalQuestions: (json['totalQuestions']! as num).toInt(),
    examDeadlineUtc: parseUtc(json['examDeadlineUtc']),
    questionDeadlineUtc: parseNullableUtc(json['questionDeadlineUtc']),
    revision: (json['revision']! as num).toInt(),
    lastAckSequence: (json['lastAckSequence']! as num).toInt(),
    startedAtUtc: parseNullableUtc(json['startedAtUtc']),
    submittedAtUtc: parseNullableUtc(json['submittedAtUtc']),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamAttempt &&
          other.attemptId == attemptId &&
          other.invitationId == invitationId &&
          other.candidateId == candidateId &&
          other.assessmentId == assessmentId &&
          other.assessmentVersion == assessmentVersion &&
          other.state == state &&
          other.currentPosition == currentPosition &&
          other.totalQuestions == totalQuestions &&
          other.examDeadlineUtc.toUtc() == examDeadlineUtc.toUtc() &&
          other.questionDeadlineUtc?.toUtc() == questionDeadlineUtc?.toUtc() &&
          other.revision == revision &&
          other.lastAckSequence == lastAckSequence &&
          other.startedAtUtc?.toUtc() == startedAtUtc?.toUtc() &&
          other.submittedAtUtc?.toUtc() == submittedAtUtc?.toUtc());

  @override
  int get hashCode => Object.hash(
    attemptId,
    invitationId,
    candidateId,
    assessmentId,
    assessmentVersion,
    state,
    currentPosition,
    totalQuestions,
    examDeadlineUtc.toUtc(),
    questionDeadlineUtc?.toUtc(),
    revision,
    lastAckSequence,
    startedAtUtc?.toUtc(),
    submittedAtUtc?.toUtc(),
  );
}

class AttemptSnapshot {
  const AttemptSnapshot({
    required this.attempt,
    required this.serverNowUtc,
    this.currentQuestion,
    this.acceptedOptionId,
  });

  final ExamAttempt attempt;
  final DateTime serverNowUtc;
  final CandidateQuestion? currentQuestion;
  final String? acceptedOptionId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AttemptSnapshot &&
          other.attempt == attempt &&
          other.serverNowUtc.toUtc() == serverNowUtc.toUtc() &&
          other.currentQuestion == currentQuestion &&
          other.acceptedOptionId == acceptedOptionId);

  @override
  int get hashCode => Object.hash(
    attempt,
    serverNowUtc.toUtc(),
    currentQuestion,
    acceptedOptionId,
  );
}

enum AnswerDisposition { accepted, locked, rejectedExpired, rejectedStale }

class AnswerDraft {
  const AnswerDraft({
    required this.attemptId,
    required this.attemptQuestionId,
    this.optionId,
    required this.sequence,
    required this.requestId,
    required this.locallySavedAtUtc,
  });

  final String attemptId;
  final String attemptQuestionId;
  final String? optionId;
  final int sequence;
  final String requestId;
  final DateTime locallySavedAtUtc;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AnswerDraft &&
          other.attemptId == attemptId &&
          other.attemptQuestionId == attemptQuestionId &&
          other.optionId == optionId &&
          other.sequence == sequence &&
          other.requestId == requestId &&
          other.locallySavedAtUtc.toUtc() == locallySavedAtUtc.toUtc());

  @override
  int get hashCode => Object.hash(
    attemptId,
    attemptQuestionId,
    optionId,
    sequence,
    requestId,
    locallySavedAtUtc.toUtc(),
  );
}

class AnswerReceipt {
  const AnswerReceipt({
    required this.attemptId,
    required this.attemptQuestionId,
    this.acceptedOptionId,
    required this.sequence,
    required this.disposition,
    this.lockedAtUtc,
    required this.revision,
    required this.serverNowUtc,
  });

  final String attemptId;
  final String attemptQuestionId;
  final String? acceptedOptionId;
  final int sequence;
  final AnswerDisposition disposition;
  final DateTime? lockedAtUtc;
  final int revision;
  final DateTime serverNowUtc;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AnswerReceipt &&
          other.attemptId == attemptId &&
          other.attemptQuestionId == attemptQuestionId &&
          other.acceptedOptionId == acceptedOptionId &&
          other.sequence == sequence &&
          other.disposition == disposition &&
          other.lockedAtUtc?.toUtc() == lockedAtUtc?.toUtc() &&
          other.revision == revision &&
          other.serverNowUtc.toUtc() == serverNowUtc.toUtc());

  @override
  int get hashCode => Object.hash(
    attemptId,
    attemptQuestionId,
    acceptedOptionId,
    sequence,
    disposition,
    lockedAtUtc?.toUtc(),
    revision,
    serverNowUtc.toUtc(),
  );
}

class SubmissionReceipt {
  const SubmissionReceipt({
    required this.receiptId,
    required this.attemptId,
    required this.finalState,
    required this.submittedAtUtc,
    required this.answeredCount,
    required this.totalQuestions,
  });

  final String receiptId;
  final String attemptId;
  final AttemptState finalState;
  final DateTime submittedAtUtc;
  final int answeredCount;
  final int totalQuestions;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SubmissionReceipt &&
          other.receiptId == receiptId &&
          other.attemptId == attemptId &&
          other.finalState == finalState &&
          other.submittedAtUtc.toUtc() == submittedAtUtc.toUtc() &&
          other.answeredCount == answeredCount &&
          other.totalQuestions == totalQuestions);

  @override
  int get hashCode => Object.hash(
    receiptId,
    attemptId,
    finalState,
    submittedAtUtc.toUtc(),
    answeredCount,
    totalQuestions,
  );
}

class SectionScore {
  const SectionScore({
    required this.section,
    required this.rawUnits,
    required this.maxUnits,
    required this.correctCount,
    required this.wrongCount,
    required this.unansweredCount,
  });

  final String section;
  final int rawUnits;
  final int maxUnits;
  final int correctCount;
  final int wrongCount;
  final int unansweredCount;

  /// Floored display units (never negative); total exam score uses raw sum.
  int get displayEarnedUnits => rawUnits < 0 ? 0 : rawUnits;

  double get displayPercentage =>
      maxUnits <= 0 ? 0.0 : (displayEarnedUnits * 100.0) / maxUnits;

  Map<String, Object?> toJson() => <String, Object?>{
    'section': section,
    'rawUnits': rawUnits,
    'maxUnits': maxUnits,
    'correctCount': correctCount,
    'wrongCount': wrongCount,
    'unansweredCount': unansweredCount,
  };

  factory SectionScore.fromJson(Map<String, Object?> json) => SectionScore(
    section: json['section']! as String,
    rawUnits: (json['rawUnits']! as num).toInt(),
    maxUnits: (json['maxUnits']! as num).toInt(),
    correctCount: (json['correctCount']! as num).toInt(),
    wrongCount: (json['wrongCount']! as num).toInt(),
    unansweredCount: (json['unansweredCount']! as num).toInt(),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SectionScore &&
          other.section == section &&
          other.rawUnits == rawUnits &&
          other.maxUnits == maxUnits &&
          other.correctCount == correctCount &&
          other.wrongCount == wrongCount &&
          other.unansweredCount == unansweredCount);

  @override
  int get hashCode => Object.hash(
    section,
    rawUnits,
    maxUnits,
    correctCount,
    wrongCount,
    unansweredCount,
  );
}

enum ResultPublicationStatus { withheld, released }

class ExamResult {
  ExamResult({
    required this.attemptId,
    required this.applicationId,
    required this.candidateId,
    required this.candidateName,
    required this.assessmentId,
    required this.assessmentVersion,
    required this.rawUnits,
    required this.earnedUnits,
    required this.maxUnits,
    required this.passPercent,
    required this.correctCount,
    required this.wrongCount,
    required this.unansweredCount,
    required List<SectionScore> sectionScores,
    required this.passed,
    required this.publicationStatus,
    required this.gradedAtUtc,
    this.releasedAtUtc,
  }) : sectionScores = List<SectionScore>.unmodifiable(sectionScores);

  final String attemptId;
  final String applicationId;
  final String candidateId;
  final String candidateName;
  final String assessmentId;
  final int assessmentVersion;
  final int rawUnits;
  final int earnedUnits;
  final int maxUnits;
  final int passPercent;
  final int correctCount;
  final int wrongCount;
  final int unansweredCount;
  final List<SectionScore> sectionScores;
  final bool passed;
  final ResultPublicationStatus publicationStatus;
  final DateTime gradedAtUtc;
  final DateTime? releasedAtUtc;

  /// Display percentage only — never use doubles for pass/rank comparisons.
  double get displayPercentage =>
      maxUnits <= 0 ? 0.0 : (earnedUnits * 100.0) / maxUnits;

  /// Exact integer cross-multiplication comparison against [other].
  int compareScoreRatioTo(ExamResult other) {
    final lhs = earnedUnits * other.maxUnits;
    final rhs = other.earnedUnits * maxUnits;
    return lhs.compareTo(rhs);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'attemptId': attemptId,
    'applicationId': applicationId,
    'candidateId': candidateId,
    'candidateName': candidateName,
    'assessmentId': assessmentId,
    'assessmentVersion': assessmentVersion,
    'rawUnits': rawUnits,
    'earnedUnits': earnedUnits,
    'maxUnits': maxUnits,
    'passPercent': passPercent,
    'correctCount': correctCount,
    'wrongCount': wrongCount,
    'unansweredCount': unansweredCount,
    'sectionScores': sectionScores.map((e) => e.toJson()).toList(),
    'passed': passed,
    'publicationStatus': publicationStatus.name,
    'gradedAtUtc': gradedAtUtc.toUtc().toIso8601String(),
    'releasedAtUtc': releasedAtUtc?.toUtc().toIso8601String(),
  };

  factory ExamResult.fromJson(Map<String, Object?> json) => ExamResult(
    attemptId: json['attemptId']! as String,
    applicationId: json['applicationId']! as String,
    candidateId: json['candidateId']! as String,
    candidateName: json['candidateName'] as String? ?? 'Candidate',
    assessmentId: json['assessmentId']! as String,
    assessmentVersion: (json['assessmentVersion']! as num).toInt(),
    rawUnits: (json['rawUnits']! as num).toInt(),
    earnedUnits: (json['earnedUnits']! as num).toInt(),
    maxUnits: (json['maxUnits']! as num).toInt(),
    passPercent: (json['passPercent']! as num).toInt(),
    correctCount: (json['correctCount']! as num).toInt(),
    wrongCount: (json['wrongCount']! as num).toInt(),
    unansweredCount: (json['unansweredCount']! as num).toInt(),
    sectionScores:
        (json['sectionScores'] as List<Object?>? ?? const <Object?>[])
            .map((e) => SectionScore.fromJson(expectJsonMap(e)))
            .toList(),
    passed: json['passed']! as bool,
    publicationStatus: parseEnum(
      ResultPublicationStatus.values,
      json['publicationStatus'],
    ),
    gradedAtUtc: parseUtc(json['gradedAtUtc']),
    releasedAtUtc: parseNullableUtc(json['releasedAtUtc']),
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ExamResult &&
          other.attemptId == attemptId &&
          other.applicationId == applicationId &&
          other.candidateId == candidateId &&
          other.candidateName == candidateName &&
          other.assessmentId == assessmentId &&
          other.assessmentVersion == assessmentVersion &&
          other.rawUnits == rawUnits &&
          other.earnedUnits == earnedUnits &&
          other.maxUnits == maxUnits &&
          other.passPercent == passPercent &&
          other.correctCount == correctCount &&
          other.wrongCount == wrongCount &&
          other.unansweredCount == unansweredCount &&
          listEquals(other.sectionScores, sectionScores) &&
          other.passed == passed &&
          other.publicationStatus == publicationStatus &&
          other.gradedAtUtc.toUtc() == gradedAtUtc.toUtc() &&
          other.releasedAtUtc?.toUtc() == releasedAtUtc?.toUtc());

  @override
  int get hashCode => Object.hash(
    attemptId,
    applicationId,
    candidateId,
    candidateName,
    assessmentId,
    assessmentVersion,
    rawUnits,
    earnedUnits,
    maxUnits,
    passPercent,
    correctCount,
    wrongCount,
    unansweredCount,
    Object.hashAll(sectionScores),
    passed,
    publicationStatus,
    gradedAtUtc.toUtc(),
    releasedAtUtc?.toUtc(),
  );
}
