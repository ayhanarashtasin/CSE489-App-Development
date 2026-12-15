import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hr_recruitment/features/hiring/data/hiring_api.dart';
import 'package:hr_recruitment/features/hiring/domain/form_models.dart';
import 'package:hr_recruitment/features/hiring/domain/hiring_models.dart';

class FakeHiringApi implements HiringApi {
  List<PublicJob> jobs = [];
  List<Applicant> applicants = [];
  List<AssessmentSummary> exams = [];
  List<InviteOutcome> inviteResults = [];
  final invites = <List<String>>[];
  final decisions = <(String, String)>[];
  final saved = <(String, String)>[];
  int submits = 0;

  ApplicationForm? form;
  ScreeningDetail? screeningDetail;
  final savedForms = <Map<String, Object?>>[];
  final openCalls = <bool>[];
  final screeningRuns = <({String jobId, bool retry})>[];
  Object? saveFormError;

  @override
  Future<List<PublicJob>> listPublicJobs(int offset) async => jobs;

  @override
  Future<String> submitApplication(ApplicationDraft draft) async => 'app_1';

  @override
  Future<List<Applicant>> listApplicants(String jobId) async => applicants;

  @override
  Future<Uint8List> downloadCv(String path) async => Uint8List(0);

  @override
  Future<void> decide(
    Applicant applicant,
    String action, {
    String? note,
  }) async => decisions.add((applicant.applicationId, action));

  @override
  Future<List<AssessmentSummary>> listAssessments(String jobId) async => exams;

  List<BankQuestion> bankQuestions = [];
  List<ProctoringCandidateSummary> proctoringSummaries = [];
  List<ProctorEventRecord> proctorEvents = [];
  final recordedProctorEvents = <Map<String, Object?>>[];
  final uploadedSnapshots = <String>[];
  final reviewedEvents = <(String, String, String)>[];
  final reviewedCandidates = <(String, String, String)>[];
  String lastSubmitReason = 'normal';

  @override
  Future<String> createAssessment({
    required String jobId,
    required String title,
    required String instructions,
    required int durationMinutes,
    required int passPercent,
    required List<QuestionInput> questions,
    required String requestId,
    DateTime? opensAt,
    DateTime? closesAt,
    int negativeMarkingUnits = 0,
    ProctoringConfig proctoringConfig = const ProctoringConfig(),
    List<String> bankQuestionIds = const [],
  }) async => 'asm_1';

  @override
  Future<List<BankQuestion>> listQuestionBank(
    String jobId, {
    String? search,
    String? difficulty,
    int offset = 0,
  }) async => bankQuestions;

  @override
  Future<String> saveBankQuestion({
    required String jobId,
    required QuestionInput question,
  }) async => 'q_bank_1';

  @override
  Future<List<QuestionInput>> extractMcqQuestions({
    Uint8List? imageBytes,
    String mimeType = 'image/jpeg',
    String? rawText,
  }) async => const [];

  @override
  Future<List<InviteOutcome>> inviteCandidates({
    required List<String> applicationIds,
    required String assessmentId,
    required DateTime closesAt,
    required String message,
    DateTime? opensAt,
    void Function(int done, int total)? onProgress,
  }) async {
    invites.add(applicationIds);
    onProgress?.call(applicationIds.length, applicationIds.length);
    return inviteResults;
  }

  @override
  Future<int> releaseResults(List<String> applicationIds) async =>
      applicationIds.length;

  @override
  Future<ApplicationForm?> getForm(String jobId) async => form;

  @override
  Future<ApplicationForm> saveForm({
    required String jobId,
    required String title,
    required String intro,
    required List<FormFieldDef> fields,
    required ScreeningRules screening,
  }) async {
    if (saveFormError != null) throw saveFormError!;
    savedForms.add({
      'jobId': jobId,
      'title': title,
      'intro': intro,
      'fields': fields.map((f) => f.toJson()).toList(),
      'screening': screening.toJson(),
    });
    return form = ApplicationForm(
      formId: 'form_1',
      jobId: jobId,
      slug: 'abc123def456',
      title: title,
      intro: intro,
      fields: fields,
      screening: screening,
      isOpen: form?.isOpen ?? false,
    );
  }

  @override
  Future<ApplicationForm> setFormOpen(
    String jobId, {
    required bool open,
  }) async {
    openCalls.add(open);
    final current = form!;
    return form = ApplicationForm(
      formId: current.formId,
      jobId: current.jobId,
      slug: current.slug,
      title: current.title,
      intro: current.intro,
      fields: current.fields,
      screening: current.screening,
      isOpen: open,
    );
  }

  @override
  Future<ScreeningDetail?> getScreening(String applicationId) async =>
      screeningDetail;

  @override
  Future<int> runScreening(String jobId, {bool retry = false}) async {
    screeningRuns.add((jobId: jobId, retry: retry));
    return 1;
  }

  @override
  Future<List<MyExam>> listMyExams() async => [];

  @override
  Future<ExamSession> startExam(String invitationId) =>
      throw UnimplementedError();

  @override
  Future<void> saveAnswer(
    String attemptId,
    String questionId,
    String optionId,
  ) async => saved.add((questionId, optionId));

  @override
  Future<ExamReceipt> submitExam(
    String attemptId, {
    String reason = 'normal',
  }) async {
    submits++;
    lastSubmitReason = reason;
    return ExamReceipt(
      state: 'submitted',
      answered: saved.length,
      total: 2,
      terminationReason: reason,
    );
  }

  @override
  Future<String> uploadProctorSnapshot({
    required String attemptId,
    required String eventKey,
    required Uint8List jpegBytes,
  }) async {
    final path = '$attemptId/$eventKey.jpg';
    uploadedSnapshots.add(path);
    return path;
  }

  @override
  Future<({String? eventId, int appSwitchCount, int violationCount})>
  recordProctorEvent({
    required String attemptId,
    required String sessionId,
    required int sequence,
    required String type,
    required int elapsedMs,
    int? durationMs,
    double? confidence,
    String? modelVersion,
    String? detail,
    int? questionIndex,
    String? evidenceStoragePath,
    Map<String, Object?>? boundingBox,
  }) async {
    recordedProctorEvents.add({
      'attemptId': attemptId,
      'type': type,
      'sequence': sequence,
      'evidenceStoragePath': evidenceStoragePath,
      'detail': detail,
    });
    final switches = recordedProctorEvents
        .where(
          (e) =>
              e['type'] == 'appBackgrounded' ||
              e['type'] == 'multiWindowDetected',
        )
        .length;
    return (
      eventId: 'evt_$sequence',
      appSwitchCount: switches,
      violationCount: recordedProctorEvents.length,
    );
  }

  @override
  Future<void> transcribeProctorAudio({
    required String attemptId,
    required String sessionId,
    required int sequence,
    required int elapsedMs,
    required int durationMs,
    required Uint8List wavBytes,
    double? confidence,
    int? questionIndex,
  }) async {
    recordedProctorEvents.add({
      'attemptId': attemptId,
      'type': 'speechActivity',
      'sequence': sequence,
      'audioBytes': wavBytes.length,
    });
  }

  @override
  Future<List<ProctoringCandidateSummary>> listJobProctoringSummary(
    String jobId,
  ) async => proctoringSummaries;

  @override
  Future<List<ProctorEventRecord>> listAttemptProctorEvents(
    String attemptId,
  ) async => proctorEvents;

  @override
  Future<Uint8List> downloadProctorEvidence(String storagePath) async =>
      Uint8List(0);

  @override
  Future<void> reviewProctorEvent({
    required String eventId,
    required String outcome,
    required String reason,
  }) async => reviewedEvents.add((eventId, outcome, reason));

  @override
  Future<void> reviewCandidateProctoring({
    required String attemptId,
    required String outcome,
    required String reason,
  }) async => reviewedCandidates.add((attemptId, outcome, reason));
}

Widget fakeApp(FakeHiringApi api, Widget home) => ProviderScope(
  overrides: [hiringApiProvider.overrideWith((_) async => api)],
  child: MaterialApp(home: home),
);
