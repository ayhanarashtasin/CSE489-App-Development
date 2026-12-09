import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../auth/application/connected_session_controller.dart';
import '../domain/form_models.dart';
import '../domain/hiring_models.dart';

final hiringApiProvider = FutureProvider<HiringApi>((ref) async {
  final auth = await ref.watch(supabaseAuthRepositoryProvider.future);
  return SupabaseHiringApi(auth.client);
});

/// Supabase-backed operations for the public hiring flow.
///
/// Every method throws [AppFailure] with a user-safe message. Server messages
/// from this project's own RPCs (validation, conflicts, access) are written
/// for end users and shown as-is.
abstract interface class HiringApi {
  Future<List<PublicJob>> listPublicJobs(int offset);
  Future<String> submitApplication(ApplicationDraft draft);

  Future<List<Applicant>> listApplicants(String jobId);
  Future<Uint8List> downloadCv(String path);
  Future<void> decide(Applicant applicant, String action, {String? note});
  Future<List<AssessmentSummary>> listAssessments(String jobId);
  Future<String> createAssessment({
    required String jobId,
    required String title,
    required String instructions,
    required int durationMinutes,
    required int passPercent,
    required List<QuestionInput> questions,
    required String requestId,
  });
  Future<List<InviteOutcome>> inviteCandidates({
    required List<String> applicationIds,
    required String assessmentId,
    required DateTime closesAt,
    required String message,
  });
  Future<int> releaseResults(List<String> applicationIds);

  /// The shareable application form of a job, or null if none exists yet.
  Future<ApplicationForm?> getForm(String jobId);
  Future<ApplicationForm> saveForm({
    required String jobId,
    required String title,
    required String intro,
    required List<FormFieldDef> fields,
    required ScreeningRules screening,
  });
  Future<ApplicationForm> setFormOpen(String jobId, {required bool open});

  /// Full AI screening result for one applicant (null if not screened).
  Future<ScreeningDetail?> getScreening(String applicationId);

  /// Screens waiting applications of a job (HR login). Returns how many
  /// finished; failed ones are retried when [retry] is set.
  Future<int> runScreening(String jobId, {bool retry = false});

  Future<List<MyExam>> listMyExams();
  Future<ExamSession> startExam(String invitationId);
  Future<void> saveAnswer(String attemptId, String questionId, String optionId);
  Future<ExamReceipt> submitExam(String attemptId);
}

class SupabaseHiringApi implements HiringApi {
  SupabaseHiringApi(this._client);

  final SupabaseClient _client;
  static const _timeout = Duration(seconds: 20);
  static const _cvBucket = 'cv-documents';

  @override
  Future<List<PublicJob>> listPublicJobs(int offset) => _guard(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'list_public_jobs',
      params: {'p_offset': offset},
    );
    return rows.cast<Map<String, dynamic>>().map(PublicJob.fromJson).toList();
  });

  @override
  Future<String> submitApplication(ApplicationDraft draft) => _guard(() async {
    final started = await _client.rpc<Map<String, dynamic>>(
      'submit_public_application',
      params: {
        'p_job_id': draft.jobId,
        'p_full_name': draft.fullName,
        'p_email': draft.email,
        'p_phone': draft.phone,
        'p_form_responses': draft.answers,
        'p_consent': true,
      },
    );
    final applicationId = started['application_id'] as String;
    final path = started['upload_path'] as String;
    await _client.storage
        .from(_cvBucket)
        .uploadBinary(
          path,
          Uint8List.fromList(draft.cvBytes),
          fileOptions: const FileOptions(contentType: 'application/pdf'),
        );
    await _client.rpc<dynamic>(
      'finalize_public_application',
      params: {
        'p_application_id': applicationId,
        'p_upload_path': path,
        'p_file_name': draft.cvFileName,
      },
    );
    return applicationId;
  });

  @override
  Future<List<Applicant>> listApplicants(String jobId) => _guard(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'list_job_applicants',
      params: {'p_job_id': jobId},
    );
    return rows.cast<Map<String, dynamic>>().map(Applicant.fromJson).toList();
  });

  @override
  Future<Uint8List> downloadCv(String path) =>
      _guard(() => _client.storage.from(_cvBucket).download(path));

  @override
  Future<void> decide(Applicant applicant, String action, {String? note}) =>
      _guard(
        () => _client.rpc<dynamic>(
          'decide_application',
          params: {
            'p_application_id': applicant.applicationId,
            'p_action': action,
            'p_expected_version': applicant.version,
            'p_note': note,
          },
        ),
      );

  @override
  Future<List<AssessmentSummary>> listAssessments(String jobId) =>
      _guard(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'list_job_assessments',
          params: {'p_job_id': jobId},
        );
        return rows
            .cast<Map<String, dynamic>>()
            .map(AssessmentSummary.fromJson)
            .toList();
      });

  @override
  Future<String> createAssessment({
    required String jobId,
    required String title,
    required String instructions,
    required int durationMinutes,
    required int passPercent,
    required List<QuestionInput> questions,
    required String requestId,
  }) => _guard(() async {
    final created = await _client.rpc<Map<String, dynamic>>(
      'create_assessment',
      params: {
        'p_job_id': jobId,
        'p_title': title,
        'p_instructions': instructions,
        'p_duration_minutes': durationMinutes,
        'p_pass_percent': passPercent,
        'p_questions': questions.map((q) => q.toJson()).toList(),
        'p_request_id': requestId,
      },
    );
    return created['assessment_id'] as String;
  });

  @override
  Future<List<InviteOutcome>> inviteCandidates({
    required List<String> applicationIds,
    required String assessmentId,
    required DateTime closesAt,
    required String message,
  }) async {
    try {
      final response = await _client.functions
          .invoke(
            'invite-candidates',
            body: {
              'application_ids': applicationIds,
              'assessment_id': assessmentId,
              'closes_at': closesAt.toUtc().toIso8601String(),
              'message': message,
            },
          )
          .timeout(const Duration(seconds: 60));
      final data = response.data as Map<String, dynamic>;
      return (data['results'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(InviteOutcome.fromJson)
          .toList();
    } on FunctionException catch (error) {
      final details = error.details;
      final message = details is Map && details['message'] is String
          ? details['message'] as String
          : 'The invitation service is unavailable. Try again.';
      throw AppFailure(
        code: error.status == 401
            ? FailureCode.unauthorized
            : FailureCode.server,
        message: message,
      );
    } on TimeoutException {
      throw const AppFailure(
        code: FailureCode.uncertainOutcome,
        message: 'The invitations could not be confirmed. Refresh the list before sending again.',
      );
    } on Exception {
      throw const AppFailure(
        code: FailureCode.network,
        message:
            'Could not reach the invitation service. Check your connection.',
      );
    }
  }

  @override
  Future<int> releaseResults(List<String> applicationIds) => _guard(
    () async => (await _client.rpc<num>(
      'release_results',
      params: {'p_application_ids': applicationIds},
    )).toInt(),
  );

  @override
  Future<ApplicationForm?> getForm(String jobId) => _guard(() async {
    final data = await _client.rpc<Map<String, dynamic>?>(
      'get_application_form',
      params: {'p_job_id': jobId},
    );
    return data == null ? null : ApplicationForm.fromJson(data);
  });

  @override
  Future<ApplicationForm> saveForm({
    required String jobId,
    required String title,
    required String intro,
    required List<FormFieldDef> fields,
    required ScreeningRules screening,
  }) => _guard(() async {
    final data = await _client.rpc<Map<String, dynamic>>(
      'save_application_form',
      params: {
        'p_job_id': jobId,
        'p_title': title,
        'p_intro': intro,
        'p_fields': fields.map((f) => f.toJson()).toList(),
        'p_screening': screening.toJson(),
      },
    );
    return ApplicationForm.fromJson(data);
  });

  @override
  Future<ApplicationForm> setFormOpen(String jobId, {required bool open}) =>
      _guard(() async {
        final data = await _client.rpc<Map<String, dynamic>>(
          'set_form_open',
          params: {'p_job_id': jobId, 'p_open': open},
        );
        return ApplicationForm.fromJson(data);
      });

  @override
  Future<ScreeningDetail?> getScreening(String applicationId) =>
      _guard(() async {
        final data = await _client.rpc<Map<String, dynamic>?>(
          'get_application_screening',
          params: {'p_application_id': applicationId},
        );
        return data == null ? null : ScreeningDetail.fromJson(data);
      });

  @override
  Future<int> runScreening(String jobId, {bool retry = false}) async {
    try {
      final response = await _client.functions
          .invoke('screen-application', body: {'job_id': jobId, 'retry': retry})
          .timeout(const Duration(seconds: 150));
      final data = response.data as Map<String, dynamic>;
      return (data['results'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .where((r) => r['status'] == 'done')
          .length;
    } on FunctionException catch (error) {
      final details = error.details;
      throw AppFailure(
        code: error.status == 503
            ? FailureCode.unsupported
            : FailureCode.server,
        message: details is Map && details['message'] is String
            ? details['message'] as String
            : 'AI screening is unavailable right now. Try again later.',
      );
    } on TimeoutException {
      throw const AppFailure(
        code: FailureCode.network,
        message:
            'Screening is taking longer than expected. Refresh in a minute.',
      );
    } on Exception {
      throw const AppFailure(
        code: FailureCode.network,
        message:
            'Could not reach the screening service. Check your connection.',
      );
    }
  }

  @override
  Future<List<MyExam>> listMyExams() => _guard(() async {
    final rows = await _client.rpc<List<dynamic>>('list_my_exams');
    return rows.cast<Map<String, dynamic>>().map(MyExam.fromJson).toList();
  });

  @override
  Future<ExamSession> startExam(String invitationId) => _guard(() async {
    final data = await _client.rpc<Map<String, dynamic>>(
      'start_exam',
      params: {'p_invitation_id': invitationId},
    );
    return ExamSession.fromJson(data);
  });

  @override
  Future<void> saveAnswer(
    String attemptId,
    String questionId,
    String optionId,
  ) => _guard(
    () => _client.rpc<dynamic>(
      'save_exam_answer',
      params: {
        'p_attempt_id': attemptId,
        'p_question_id': questionId,
        'p_option_id': optionId,
      },
    ),
  );

  @override
  Future<ExamReceipt> submitExam(String attemptId) => _guard(() async {
    final data = await _client.rpc<Map<String, dynamic>>(
      'submit_exam',
      params: {'p_attempt_id': attemptId},
    );
    return ExamReceipt.fromJson(data);
  });

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } on PostgrestException catch (error) {
      throw failureFromPostgrest(error);
    } on StorageException catch (error) {
      throw AppFailure(
        code: error.statusCode == '413'
            ? FailureCode.validation
            : FailureCode.storage,
        message: error.statusCode == '413'
            ? 'Your CV must be 10 MB or less.'
            : 'The file could not be transferred. Try again.',
      );
    } on TimeoutException {
      throw const AppFailure(
        code: FailureCode.network,
        message: 'The request timed out. Check your connection and try again.',
      );
    } on AppFailure {
      rethrow;
    } on Exception {
      throw const AppFailure(
        code: FailureCode.network,
        message: 'Could not connect. Check your connection and try again.',
      );
    }
  }
}

/// Maps this project's RPC errors to user-facing failures.
AppFailure failureFromPostgrest(PostgrestException error) {
  final code = switch (error.code) {
    '22023' || '22P02' || '23514' => FailureCode.validation,
    '42501' => FailureCode.forbidden,
    'PGRST301' || 'PGRST303' => FailureCode.unauthorized,
    'PT403' => FailureCode.expired,
    'PT404' => FailureCode.notFound,
    'PT409' || '23505' => FailureCode.conflict,
    'PT429' => FailureCode.rateLimited,
    _ => FailureCode.server,
  };
  final ownMessage =
      error.code != null &&
      (error.code!.startsWith('PT') ||
          error.code == '22023' ||
          error.code == '42501');
  return AppFailure(
    code: code,
    message: ownMessage
        ? error.message
        : switch (code) {
            FailureCode.unauthorized => 'Sign in again to continue.',
            FailureCode.conflict => 'This was already done. Refresh and check.',
            FailureCode.validation => 'Check the details and try again.',
            _ => 'The service is temporarily unavailable. Try again.',
          },
  );
}
