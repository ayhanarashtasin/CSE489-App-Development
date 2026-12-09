import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/json_utils.dart';
import '../../../shared/domain/recruitment_models.dart';

typedef ApplicationSummary = ({
  String id,
  String jobTitle,
  ApplicationStatus status,
  String? clarification,
});

typedef InboxEntry = ({String id, String title, String message, bool isRead});

class ConnectedRecruitmentReads {
  const ConnectedRecruitmentReads(this._client);

  final SupabaseClient _client;
  static const pageSize = 25;

  Future<List<ApplicationSummary>> listApplications(
    UserSession session,
    int offset,
  ) async {
    final query = _client
        .from('applications')
        .select(
          'application_id, job_id, status, clarification_prompt, jobs(title)',
        );
    final scoped = session.role.isCandidate
        ? query.eq('candidate_id', session.userId)
        : query;
    final rows = await scoped
        .order('updated_at')
        .order('application_id', ascending: true)
        .range(offset, offset + pageSize - 1);
    return rows.map((row) {
      final job = row['jobs'] as Map<String, dynamic>?;
      return (
        id: row['application_id'] as String,
        jobTitle: job?['title'] as String? ?? 'Job ${row['job_id']}',
        status: parseEnum(ApplicationStatus.values, row['status']),
        clarification: row['clarification_prompt'] as String?,
      );
    }).toList();
  }

  Future<List<InboxEntry>> listInbox(int offset) async {
    final rows = await _client
        .from('notifications')
        .select('notification_id, title, message, read_at')
        .order('created_at')
        .order('notification_id', ascending: true)
        .range(offset, offset + pageSize - 1);
    return rows
        .map(
          (row) => (
            id: row['notification_id'] as String,
            title: row['title'] as String,
            message: row['message'] as String,
            isRead: row['read_at'] != null,
          ),
        )
        .toList();
  }

  Future<void> markRead(String id, DateTime now) async {
    await _client
        .from('notifications')
        .update({'read_at': now.toUtc().toIso8601String()})
        .eq('notification_id', id)
        .isFilter('read_at', null)
        .select('notification_id');
  }
}
