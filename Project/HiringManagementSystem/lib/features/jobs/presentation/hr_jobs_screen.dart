import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';
import 'share_job_sheet.dart';

/// H02 HR Job list with Draft / Published / Closed tabs, search, publish & close.
class HrJobsScreen extends ConsumerStatefulWidget {
  const HrJobsScreen({super.key});

  @override
  ConsumerState<HrJobsScreen> createState() => _HrJobsScreenState();
}

class _HrJobsScreenState extends ConsumerState<HrJobsScreen> {
  JobStatus? _statusFilter;
  String _search = '';
  bool _loading = true;
  String? _error;
  List<Job> _jobs = const <Job>[];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .listJobs(session, status: _statusFilter, search: _search);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res is Success<List<Job>>) {
        _jobs = res.value;
      } else if (res is Failure<List<Job>>) {
        _error = res.failure.message;
      }
    });
  }

  Future<void> _publishJob(Job job) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final ok = await showConfirmationDialog(
      context,
      title: 'Publish "${job.title}"?',
      message:
          'Published jobs become visible to candidates and pin their form '
          'schema and requirements.',
      confirmLabel: 'Publish job',
    );
    if (!ok || !mounted) return;
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .publishJob(
          session,
          job.jobId,
          expectedVersion: job.version,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    if (res is Success<Job>) {
      ref.read(dataRevisionProvider.notifier).bump();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Job published.')));
      await _load();
    } else if (res is Failure<Job>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  Future<void> _closeJob(Job job) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final ok = await showConfirmationDialog(
      context,
      title: 'Close "${job.title}"?',
      message:
          'Closing prevents new candidate applications while preserving '
          'review access for existing applicants.',
      confirmLabel: 'Close job',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .closeJob(
          session,
          job.jobId,
          expectedVersion: job.version,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    if (res is Success<Job>) {
      ref.read(dataRevisionProvider.notifier).bump();
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Job closed.')));
      await _load();
    } else if (res is Failure<Job>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final session = ref.watch(sessionControllerProvider).session;
    final canWrite = session?.hasPermission('jobs:write') ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('HR Jobs')),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/hr/jobs/new'),
              icon: const Icon(Icons.add),
              label: const Text('New job'),
            )
          : null,
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: SearchFilterBar(
              hintText: 'Search jobs',
              filters: const <String>['draft', 'published', 'closed'],
              selectedFilter: _statusFilter?.name,
              onSearchChanged: (q) {
                _search = q;
                _load();
              },
              onFilterSelected: (val) {
                setState(() {
                  _statusFilter = val == null
                      ? null
                      : JobStatus.values.byName(val);
                });
                _load();
              },
            ),
          ),
          Expanded(
            child: AsyncStateView<List<Job>>(
              isLoading: _loading,
              data: _jobs,
              errorMessage: _error,
              onRetry: _load,
              isEmpty: (list) => list.isEmpty,
              emptyTitle: 'No matching jobs',
              emptySubtitle: 'Create a draft job or adjust your filter.',
              builder: (context, jobs) => RefreshIndicator(
                onRefresh: _load,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    96,
                  ),
                  itemCount: jobs.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, idx) {
                    final job = jobs[idx];
                    final tone = switch (job.status) {
                      JobStatus.published => StatusTone.success,
                      JobStatus.draft => StatusTone.warning,
                      JobStatus.closed => StatusTone.neutral,
                    };
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    job.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                ),
                                StatusChip(label: job.status.name, tone: tone),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '${job.category.name.toUpperCase()} • v${job.version} • '
                              'Deadline ${job.applicationDeadlineUtc.toLocal().toString().substring(0, 16)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed: () => context.push(
                                    '/hr/jobs/${job.jobId}/applications',
                                  ),
                                  icon: const Icon(
                                    Icons.people_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Applicants'),
                                ),
                                if (canWrite && job.status != JobStatus.closed)
                                  OutlinedButton.icon(
                                    onPressed: () => context.push(
                                      '/hr/jobs/${job.jobId}/edit',
                                    ),
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Edit'),
                                  ),
                                if (job.status == JobStatus.published)
                                  OutlinedButton.icon(
                                    onPressed: () =>
                                        showShareJobSheet(context, job),
                                    icon: const Icon(
                                      Icons.share_outlined,
                                      size: 18,
                                    ),
                                    label: const Text('Share'),
                                  ),
                                if (canWrite && job.status == JobStatus.draft)
                                  FilledButton(
                                    onPressed: () => _publishJob(job),
                                    child: const Text('Publish'),
                                  ),
                                if (canWrite &&
                                    job.status == JobStatus.published)
                                  TextButton(
                                    onPressed: () => _closeJob(job),
                                    child: const Text('Close'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
