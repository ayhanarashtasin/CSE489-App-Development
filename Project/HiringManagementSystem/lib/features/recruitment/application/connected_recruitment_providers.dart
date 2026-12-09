import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/connected_session_controller.dart';
import '../../jobs/data/connected_jobs_repository.dart';
import '../data/connected_recruitment_reads.dart';

final connectedJobsRepositoryProvider = FutureProvider((ref) async {
  final auth = await ref.watch(supabaseAuthRepositoryProvider.future);
  return ConnectedJobsRepository(auth.client);
});

final connectedRecruitmentReadsProvider = FutureProvider((ref) async {
  final auth = await ref.watch(supabaseAuthRepositoryProvider.future);
  return ConnectedRecruitmentReads(auth.client);
});

final connectedJobsPageProvider = FutureProvider.autoDispose
    .family<List<Job>, int>((ref, offset) async {
      final repository = ref.watch(connectedJobsRepositoryProvider.future);
      final session = ref.watch(connectedSessionProvider).asData?.value;
      if (session == null) return const [];
      return (await repository).listJobs(session, offset);
    }, retry: (_, _) => null);

final connectedApplicationsPageProvider = FutureProvider.autoDispose
    .family<List<ApplicationSummary>, int>((ref, offset) async {
      final repository = ref.watch(connectedRecruitmentReadsProvider.future);
      final session = ref.watch(connectedSessionProvider).asData?.value;
      if (session == null) return const [];
      return (await repository).listApplications(session, offset);
    }, retry: (_, _) => null);

final connectedInboxPageProvider = FutureProvider.autoDispose
    .family<List<InboxEntry>, int>((ref, offset) async {
      final repository = ref.watch(connectedRecruitmentReadsProvider.future);
      final session = ref.watch(connectedSessionProvider).asData?.value;
      if (session == null) return const [];
      return (await repository).listInbox(offset);
    }, retry: (_, _) => null);
