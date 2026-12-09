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

  @override
  Future<String> createAssessment({
    required String jobId,
    required String title,
    required String instructions,
    required int durationMinutes,
    required int passPercent,
    required List<QuestionInput> questions,
    required String requestId,
  }) async => 'asm_1';

  @override
  Future<List<InviteOutcome>> inviteCandidates({
    required List<String> applicationIds,
    required String assessmentId,
    required DateTime closesAt,
    required String message,
  }) async {
    invites.add(applicationIds);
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
  Future<ExamReceipt> submitExam(String attemptId) async {
    submits++;
    return ExamReceipt(state: 'submitted', answered: saved.length, total: 2);
  }
}

Widget fakeApp(FakeHiringApi api, Widget home) => ProviderScope(
  overrides: [hiringApiProvider.overrideWith((_) async => api)],
  child: MaterialApp(home: home),
);
