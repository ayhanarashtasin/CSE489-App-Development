import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../../shared/domain/repositories.dart';

class ConnectedJobsRepository implements JobAuthoringRepository {
  const ConnectedJobsRepository(this._client);

  final SupabaseClient _client;
  static const pageSize = 25;

  Future<List<Job>> listJobs(UserSession session, int offset) async {
    final current = await _client.rpc<List<Map<String, dynamic>>>(
      'list_recruitment_jobs',
      params: {'p_hr': session.role.isHr, 'p_offset': offset},
    );
    return current.map((row) => _decodeJob(row, session)).toList();
  }

  @override
  Future<Result<Job>> getJob(UserSession? session, String jobId) async {
    try {
      final row = await _client
          .from('jobs')
          .select()
          .eq('job_id', jobId)
          .maybeSingle();
      if (row == null) {
        return const Failure(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Job is unavailable.',
          ),
        );
      }
      return Success(_decodeJob(row, session));
    } on PostgrestException catch (error) {
      return Failure(_failure(error));
    } on Exception {
      return const Failure(
        AppFailure(
          code: FailureCode.network,
          message: 'Could not load the job.',
        ),
      );
    }
  }

  @override
  Future<Result<Job>> saveJobDraft(
    UserSession session,
    JobDraftInput input, {
    required String requestId,
    int? expectedVersion,
  }) => _change(
    session,
    jobId: input.jobId ?? 'job_$requestId',
    action: 'save',
    expectedVersion: expectedVersion,
    requestId: requestId,
    draft: {
      'title': input.title,
      'description': input.description,
      'category': input.category.name,
      'requirements': input.requirements.map((item) => item.toJson()).toList(),
      'form_fields': input.formFields.map((item) => item.toJson()).toList(),
      'instructions': input.instructions,
      'application_deadline_utc': input.applicationDeadlineUtc
          .toIso8601String(),
    },
  );

  @override
  Future<Result<Job>> publishJob(
    UserSession session,
    String jobId, {
    required int expectedVersion,
    required String requestId,
  }) => _change(
    session,
    jobId: jobId,
    action: 'publish',
    expectedVersion: expectedVersion,
    requestId: requestId,
  );

  @override
  Future<Result<Job>> closeJob(
    UserSession session,
    String jobId, {
    required int expectedVersion,
    required String requestId,
  }) => _change(
    session,
    jobId: jobId,
    action: 'close',
    expectedVersion: expectedVersion,
    requestId: requestId,
  );

  Future<Result<Job>> _change(
    UserSession session, {
    required String jobId,
    required String action,
    required int? expectedVersion,
    required String requestId,
    Map<String, Object?>? draft,
  }) async {
    try {
      final row = await _client
          .rpc<Map<String, dynamic>>(
            'change_recruitment_job',
            params: {
              'p_job_id': jobId,
              'p_action': action,
              'p_expected_version': expectedVersion,
              'p_request_id': requestId,
              'p_draft': draft,
            },
          )
          .timeout(const Duration(seconds: 12));
      return Success(_decodeJob(row, session));
    } on PostgrestException catch (error) {
      return Failure(_failure(error, requestId: requestId));
    } on Exception {
      return Failure(_uncertain(requestId));
    }
  }

  static AppFailure _failure(PostgrestException error, {String? requestId}) {
    final (code, message) = switch (error.code) {
      '42501' => (FailureCode.forbidden, 'You do not have access to this job.'),
      'PGRST301' ||
      'PGRST303' => (FailureCode.unauthorized, 'Sign in again to continue.'),
      'PT404' => (FailureCode.notFound, 'This job is unavailable.'),
      'PT409' || '23505' => (
        FailureCode.conflict,
        'Refresh the job list before trying again.',
      ),
      '22023' || '22007' || '22008' => (
        FailureCode.validation,
        'Check the job details, requirements and deadline.',
      ),
      _ => (FailureCode.server, 'The job service is temporarily unavailable.'),
    };
    if (code == FailureCode.server && requestId != null) {
      return _uncertain(requestId);
    }
    return AppFailure(code: code, message: message, requestId: requestId);
  }

  static AppFailure _uncertain(String requestId) => AppFailure(
    code: FailureCode.uncertainOutcome,
    message:
        'The change could not be confirmed. Retry to check the same request.',
    requestId: requestId,
  );

  static Job _decodeJob(Map<String, dynamic> row, UserSession? session) =>
      Job.fromJson({
        'jobId': row['job_id'],
        'organizationId': row['organization_id'],
        'organizationName': session?.organizationId == row['organization_id']
            ? session?.organizationName ?? 'Recruiting organization'
            : 'Recruiting organization',
        'title': row['title'],
        'description': row['description'],
        'category': row['category'],
        'requirements': row['requirements'],
        'formFields': row['form_fields'],
        'instructions': row['instructions'],
        'applicationDeadlineUtc': row['application_deadline_utc'],
        'status': row['status'],
        'version': row['version'],
        'updatedAt': row['updated_at'],
      });
}
