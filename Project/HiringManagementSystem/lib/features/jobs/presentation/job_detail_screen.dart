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

/// S06 Job Detail & public `/apply/:jobId` entry screen.
class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  bool _loading = true;
  String? _error;
  Job? _job;
  Application? _existingApp;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(recruitmentRepositoryProvider);
    final res = await repo.getJob(session, widget.jobId);
    Application? existing;
    if (res is Success<Job> && session != null && session.role.isCandidate) {
      final appsRes = await repo.listApplications(session, jobId: widget.jobId);
      if (appsRes is Success<List<Application>> && appsRes.value.isNotEmpty) {
        existing = appsRes.value.first;
      }
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res is Success<Job>) {
        _job = res.value;
        _existingApp = existing;
      } else if (res is Failure<Job>) {
        _error = res.failure.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final session = ref.watch(sessionControllerProvider).session;
    final nowUtc = ref.watch(clockProvider).nowUtc();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Job Details'),
        actions: <Widget>[
          if (_job != null && _job!.status == JobStatus.published)
            IconButton(
              tooltip: 'Share demo link',
              onPressed: () => showShareJobSheet(context, _job!),
              icon: const Icon(Icons.share_outlined),
            ),
        ],
      ),
      body: AsyncStateView<Job>(
        isLoading: _loading,
        data: _job,
        errorMessage: _error,
        onRetry: _load,
        builder: (context, job) {
          final isClosed = job.status != JobStatus.published;
          final isPastDeadline = !job.applicationDeadlineUtc.isAfter(nowUtc);
          final localDeadline = job.applicationDeadlineUtc.toLocal();

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: <Widget>[
              Text(job.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(job.organizationName, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  StatusChip(label: job.category.name, tone: StatusTone.info),
                  StatusChip(
                    label: job.status.name,
                    tone: isClosed ? StatusTone.neutral : StatusTone.success,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              KeyValueRow(
                label: 'Application deadline',
                value:
                    '${localDeadline.toString().substring(0, 16)} (${localDeadline.timeZoneName})',
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Role Summary', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              Text(job.description, style: theme.textTheme.bodyLarge),
              if (job.instructions != null &&
                  job.instructions!.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.lg),
                InfoBanner(
                  title: 'Application Instructions',
                  message: job.instructions!,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Text('Requirements', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.sm),
              ...job.requirements.map(
                (req) => Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: ListTile(
                    title: Text(req.label),
                    subtitle: Text(req.rubric),
                    trailing: StatusChip(
                      label: req.type.name,
                      tone: req.type == RequirementType.required
                          ? StatusTone.info
                          : StatusTone.neutral,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              if (session == null) ...<Widget>[
                const InfoBanner(
                  title: 'Sign in required to apply',
                  message:
                      'Select a synthetic candidate account to complete your '
                      'application for this role.',
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Sign in as Candidate to Apply',
                  onPressed: () {
                    ref
                        .read(sessionControllerProvider.notifier)
                        .setPendingDeepLink('/candidate/jobs/${job.jobId}');
                    context.go('/login');
                  },
                ),
              ] else if (_existingApp != null) ...<Widget>[
                InfoBanner(
                  title: 'Application already submitted',
                  message:
                      'Current status: ${_existingApp!.status.name}. Open your '
                      'tracker to follow review updates or exam invitations.',
                  tone: StatusTone.success,
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'View My Application',
                  onPressed: () => context.push(
                    '/candidate/applications/${_existingApp!.applicationId}',
                  ),
                ),
              ] else if (isClosed || isPastDeadline) ...<Widget>[
                InfoBanner(
                  title: isClosed ? 'Role closed' : 'Deadline passed',
                  message:
                      'This job is no longer accepting new applications. Browse '
                      'other open positions instead.',
                  tone: StatusTone.warning,
                ),
              ] else if (session.role.isCandidate) ...<Widget>[
                AppPrimaryButton(
                  label: 'Apply for this Role',
                  icon: Icons.edit_document,
                  onPressed: () =>
                      context.push('/candidate/apply/${job.jobId}'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
