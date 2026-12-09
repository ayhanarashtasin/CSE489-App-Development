import '../../core/errors/result.dart';
import 'assessment_models.dart';
import 'auth_models.dart';
import 'proctoring_models.dart';
import 'recruitment_models.dart';

/// Input DTO for creating or updating a draft/published job.
class JobDraftInput {
  const JobDraftInput({
    this.jobId,
    required this.title,
    required this.description,
    required this.category,
    required this.requirements,
    required this.formFields,
    this.instructions,
    required this.applicationDeadlineUtc,
  });

  final String? jobId;
  final String title;
  final String description;
  final JobCategory category;
  final List<JobRequirement> requirements;
  final List<JobFormField> formFields;
  final String? instructions;
  final DateTime applicationDeadlineUtc;
}

class ApplicationDraftInput {
  const ApplicationDraftInput({
    required this.jobId,
    required this.formResponses,
    this.cvFilename,
    this.cvSizeBytes,
    this.cvSha256,
    this.cvLocalPath,
    this.cvPageCount = 1,
  });

  final String jobId;
  final Map<String, String> formResponses;
  final String? cvFilename;
  final int? cvSizeBytes;
  final String? cvSha256;
  final String? cvLocalPath;
  final int cvPageCount;
}

class DecisionInput {
  const DecisionInput({
    required this.action,
    required this.reasonCode,
    this.reasonDetail,
    this.privateNote,
    this.candidateMessage,
    this.manualOriginalCvReviewed = false,
  });

  final DecisionAction action;
  final DecisionReasonCode reasonCode;
  final String? reasonDetail;
  final String? privateNote;
  final String? candidateMessage;
  final bool manualOriginalCvReviewed;
}

class AnswerCommand {
  const AnswerCommand({
    required this.attemptId,
    required this.attemptQuestionId,
    this.optionId,
    required this.sequence,
    required this.expectedRevision,
    required this.requestId,
  });

  final String attemptId;
  final String attemptQuestionId;
  final String? optionId;
  final int sequence;
  final int expectedRevision;
  final String requestId;
}

class AdvanceCommand {
  const AdvanceCommand({
    required this.attemptId,
    required this.attemptQuestionId,
    this.finalOptionId,
    required this.expectedRevision,
    required this.requestId,
    this.timedOut = false,
  });

  final String attemptId;
  final String attemptQuestionId;
  final String? finalOptionId;
  final int expectedRevision;
  final String requestId;
  final bool timedOut;
}

class SubmitCommand {
  const SubmitCommand({
    required this.attemptId,
    required this.expectedRevision,
    required this.requestId,
    this.timedOut = false,
  });

  final String attemptId;
  final int expectedRevision;
  final String requestId;
  final bool timedOut;
}

abstract interface class AuthRepository {
  Future<Result<UserSession?>> restoreSession();
  List<UserSession> listDemoAccounts();
  Future<Result<UserSession>> signInDemo(String userId);
  Future<Result<void>> signOut();
  Future<Result<CandidateProfile>> getCandidateProfile(UserSession session);
  Future<Result<CandidateProfile>> updateCandidateProfile(
    UserSession session,
    CandidateProfile profile,
  );
}

abstract interface class JobAuthoringRepository {
  Future<Result<Job>> getJob(UserSession? session, String jobId);
  Future<Result<Job>> saveJobDraft(
    UserSession session,
    JobDraftInput input, {
    required String requestId,
    int? expectedVersion,
  });
  Future<Result<Job>> publishJob(
    UserSession session,
    String jobId, {
    required int expectedVersion,
    required String requestId,
  });
  Future<Result<Job>> closeJob(
    UserSession session,
    String jobId, {
    required int expectedVersion,
    required String requestId,
  });
}

abstract interface class RecruitmentRepository
    implements JobAuthoringRepository {
  Future<Result<List<Job>>> listJobs(
    UserSession? session, {
    JobStatus? status,
    JobCategory? category,
    String? search,
  });
  Future<Result<ApplicationDraftInput?>> loadApplicationDraft(
    UserSession session,
    String jobId,
  );
  Future<Result<void>> saveApplicationDraft(
    UserSession session,
    ApplicationDraftInput draft,
  );
  Future<Result<Application>> submitApplication(
    UserSession session,
    ApplicationDraftInput draft, {
    required String requestId,
  });
  Future<Result<Application>> submitClarification(
    UserSession session,
    String applicationId, {
    required Map<String, String> updatedResponses,
    CvDocument? replacementCv,
    required int expectedVersion,
    required String requestId,
  });
  Future<Result<Application>> withdrawApplication(
    UserSession session,
    String applicationId, {
    required int expectedVersion,
    required String requestId,
  });
  Future<Result<List<Application>>> listApplications(
    UserSession session, {
    String? jobId,
    ApplicationStatus? status,
  });
  Future<Result<Application>> getApplication(
    UserSession session,
    String applicationId,
  );
  Future<Result<CvDocument?>> getCvDocument(
    UserSession session,
    String applicationId,
  );
  Future<Result<CvInsight?>> getCvInsight(
    UserSession session,
    String applicationId,
  );
  Future<Result<List<RecruitmentDecision>>> listDecisions(
    UserSession session,
    String applicationId,
  );
  Future<Result<Application>> decide(
    UserSession session,
    String applicationId,
    DecisionInput input, {
    required int expectedVersion,
    required String requestId,
  });
  Future<Result<List<AuditEvent>>> listAuditEvents(UserSession session);
}

abstract interface class AssessmentRepository {
  Future<Result<List<QuestionDraft>>> listQuestions(
    UserSession session, {
    AssessmentMode? category,
  });
  Future<Result<QuestionDraft>> saveQuestion(
    UserSession session,
    QuestionDraft question, {
    required String requestId,
  });
  Future<Result<void>> deleteQuestion(UserSession session, String questionId);
  Future<Result<List<Assessment>>> listAssessments(
    UserSession session, {
    String? jobId,
  });
  Future<Result<Assessment>> getAssessment(
    UserSession session,
    String assessmentId,
  );
  Future<Result<Assessment>> saveAssessmentDraft(
    UserSession session,
    Assessment draft, {
    required String requestId,
  });
  Future<Result<Assessment>> publishAssessment(
    UserSession session,
    String assessmentId, {
    required int expectedVersion,
    required String requestId,
  });
  Future<Result<MonitoringPolicy>> getMonitoringPolicy(String policyId);
  Future<Result<ExamInvitation>> issueInvitation(
    UserSession session, {
    required String applicationId,
    required String assessmentId,
    required DateTime opensAtUtc,
    required DateTime closesAtUtc,
    int allowedAttempts = 1,
    int accommodationExtraTimeMs = 0,
    bool monitoringExempt = false,
    required String requestId,
  });
  Future<Result<List<ExamInvitation>>> listInvitations(
    UserSession session, {
    String? assessmentId,
  });
  Future<Result<ExamInvitation>> getInvitation(
    UserSession session,
    String invitationId,
  );
  Future<Result<ExamInvitation>> revokeInvitation(
    UserSession session,
    String invitationId, {
    required String requestId,
  });
  Future<Result<ExamInvitation>> acknowledgePolicy(
    UserSession session,
    String invitationId, {
    required int policyVersion,
  });
}

abstract interface class ExamRepository {
  Future<Result<AttemptSnapshot>> startAttempt(
    UserSession session,
    String invitationId, {
    required String requestId,
  });
  Future<Result<AttemptSnapshot>> resumeAttempt(
    UserSession session,
    String attemptId,
  );
  Future<Result<ExamAttempt?>> findActiveAttemptForCandidate(
    UserSession session,
  );
  Future<Result<AnswerReceipt>> saveAnswer(
    UserSession session,
    AnswerCommand command,
  );
  Future<Result<AttemptSnapshot>> advanceQuestion(
    UserSession session,
    AdvanceCommand command,
  );
  Future<Result<SubmissionReceipt>> submitAttempt(
    UserSession session,
    SubmitCommand command,
  );
  Future<Result<ExamResult>> getResultForCandidate(
    UserSession session,
    String attemptId,
  );
  Future<Result<List<ExamResult>>> listResultsForAssessment(
    UserSession session,
    String assessmentId,
  );
  Future<Result<List<ExamResult>>> publishResults(
    UserSession session,
    String assessmentId,
    List<String> attemptIds, {
    required String requestId,
  });
  Future<Result<void>> shortlistCandidates(
    UserSession session,
    String assessmentId,
    List<String> applicationIds, {
    required String reason,
    required String requestId,
  });
}

abstract interface class NotificationRepository {
  Future<Result<List<AppNotification>>> listNotifications(UserSession session);
  Future<Result<AppNotification>> markRead(
    UserSession session,
    String notificationId,
  );
  Future<Result<List<AppNotification>>> listSimulatedOutbox(
    UserSession session,
  );
}

abstract interface class InterviewRepository {
  Future<Result<List<InterviewInvitation>>> listInterviews(UserSession session);
  Future<Result<InterviewInvitation?>> getForApplication(
    UserSession session,
    String applicationId,
  );
  Future<Result<InterviewInvitation>> scheduleInterview(
    UserSession session, {
    required String applicationId,
    required DateTime scheduledAtUtc,
    required String locationOrLink,
    required String instructions,
    required String requestId,
  });
  Future<Result<InterviewInvitation>> updateInterview(
    UserSession session, {
    required String interviewId,
    required DateTime scheduledAtUtc,
    required String locationOrLink,
    required String instructions,
    required InterviewStatus status,
    required String requestId,
  });
  Future<Result<InterviewInvitation>> acknowledgeInterview(
    UserSession session,
    String interviewId,
  );
}

abstract interface class IncidentRepository {
  Future<Result<void>> recordEvents(
    UserSession session,
    List<IntegrityEvent> events,
  );
  Future<Result<List<IntegrityEvent>>> listEventsForAttempt(
    UserSession session,
    String attemptId,
  );
  Future<Result<Map<String, IncidentReview>>> listReviewsForAttempt(
    UserSession session,
    String attemptId,
  );
  Future<Result<IncidentReview>> reviewIncident(
    UserSession session, {
    required String eventId,
    required IncidentReviewOutcome outcome,
    required String reason,
    required int expectedReviewVersion,
    required String requestId,
  });
  Future<Result<IncidentReview>> submitCandidateExplanation(
    UserSession session, {
    required String eventId,
    required String explanation,
  });
}

abstract interface class ProctoringPort {
  Future<CapabilityReport> getCapabilities();
  Future<PermissionStatusMap> checkPermissions({
    required bool cameraRequired,
    required bool micRequired,
  });
  Future<PermissionStatusMap> requestPermissions({
    required bool cameraRequired,
    required bool micRequired,
  });
  Future<bool> setSecureWindow({
    required bool enabled,
    required String sessionId,
  });
  Future<NativeHealthSnapshot> startPreflight({
    required String sessionId,
    required int policyVersion,
    required bool cameraRequired,
    required bool micRequired,
  });
  Future<void> stopPreflight(String sessionId);
  Future<NativeHealthSnapshot> startMonitoring(ProctoringSessionConfig config);
  Future<NativeHealthSnapshot> getHealth(String sessionId);
  Future<void> stopMonitoring(String sessionId);
  Stream<NativeEvent> get events;
}

/// Demo-only reset and fault-injection controls (never active in connected mode).
class DemoFaultSettings {
  const DemoFaultSettings({
    this.simulateOffline = false,
    this.dropNextSaveAck = false,
    this.dropNextSubmitResponse = false,
    this.simulateVersionConflictOnce = false,
  });

  final bool simulateOffline;
  final bool dropNextSaveAck;
  final bool dropNextSubmitResponse;
  final bool simulateVersionConflictOnce;

  DemoFaultSettings copyWith({
    bool? simulateOffline,
    bool? dropNextSaveAck,
    bool? dropNextSubmitResponse,
    bool? simulateVersionConflictOnce,
  }) => DemoFaultSettings(
    simulateOffline: simulateOffline ?? this.simulateOffline,
    dropNextSaveAck: dropNextSaveAck ?? this.dropNextSaveAck,
    dropNextSubmitResponse:
        dropNextSubmitResponse ?? this.dropNextSubmitResponse,
    simulateVersionConflictOnce:
        simulateVersionConflictOnce ?? this.simulateVersionConflictOnce,
  );
}

abstract interface class DemoAdminPort {
  Future<void> resetDemoData({bool reseed = true});
  DemoFaultSettings get faultSettings;
  void updateFaultSettings(DemoFaultSettings settings);
}
