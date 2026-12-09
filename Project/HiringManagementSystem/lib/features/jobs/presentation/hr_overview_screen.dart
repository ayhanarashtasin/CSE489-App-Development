import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/assessment_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';

/// H01 HR Overview dashboard displaying repository-derived live counts (never static fakes).
class HrOverviewScreen extends ConsumerStatefulWidget {
  const HrOverviewScreen({super.key});

  @override
  ConsumerState<HrOverviewScreen> createState() => _HrOverviewScreenState();
}

class _HrOverviewScreenState extends ConsumerState<HrOverviewScreen> {
  bool _loading = true;
  String? _error;
  List<Job> _jobs = const <Job>[];
  List<Application> _apps = const <Application>[];
  List<Assessment> _assessments = const <Assessment>[];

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
    final jobsRes = await ref
        .read(recruitmentRepositoryProvider)
        .listJobs(session);
    final appsRes = await ref
        .read(recruitmentRepositoryProvider)
        .listApplications(session);
    final asmsRes = await ref
        .read(assessmentRepositoryProvider)
        .listAssessments(session);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (jobsRes is Failure<List<Job>>) {
        _error = jobsRes.failure.message;
        return;
      }
      _jobs = jobsRes.valueOrNull ?? const <Job>[];
      _apps = appsRes.valueOrNull ?? const <Application>[];
      _assessments = asmsRes.valueOrNull ?? const <Assessment>[];
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final session = ref.watch(sessionControllerProvider).session;
    final theme = Theme.of(context);

    final publishedJobs = _jobs
        .where((j) => j.status == JobStatus.published)
        .length;
    final pendingApps = _apps
        .where((a) => a.status == ApplicationStatus.pendingReview)
        .toList();
    final approvedApps = _apps
        .where((a) => a.status == ApplicationStatus.approved)
        .length;
    final resultsReady = _apps
        .where((a) => a.status == ApplicationStatus.resultsReady)
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('HR Overview'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Notifications & Simulated Outbox',
            onPressed: () => context.push('/notifications'),
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: AsyncStateView<List<Job>>(
        isLoading: _loading,
        data: _jobs,
        errorMessage: _error,
        onRetry: _load,
        builder: (context, jobs) => RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: <Widget>[
              Text(
                session?.organizationName ?? 'HR Workspace',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: <Widget>[
                  _MetricCard(
                    label: 'Published Jobs',
                    value: '$publishedJobs',
                    icon: Icons.work_outline,
                  ),
                  _MetricCard(
                    label: 'Pending Review',
                    value: '${pendingApps.length}',
                    icon: Icons.rate_review_outlined,
                  ),
                  _MetricCard(
                    label: 'Approved',
                    value: '$approvedApps',
                    icon: Icons.check_circle_outline,
                  ),
                  _MetricCard(
                    label: 'Results Ready',
                    value: '$resultsReady',
                    icon: Icons.assessment_outlined,
                  ),
                  _MetricCard(
                    label: 'Assessments',
                    value: '${_assessments.length}',
                    icon: Icons.quiz_outlined,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Text(
                'Pending CV Review Queue (${pendingApps.length})',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (pendingApps.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'All submitted applications have been reviewed.',
                    ),
                  ),
                )
              else
                ...pendingApps.map(
                  (app) => Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: ListTile(
                      title: Text(app.candidateName),
                      subtitle: Text(
                        'Job: ${app.jobId} • ${app.applicationId}',
                      ),
                      trailing: const StatusChip(
                        label: 'Review',
                        tone: StatusTone.warning,
                      ),
                      onTap: () =>
                          context.push('/hr/applications/${app.applicationId}'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 156,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, color: theme.colorScheme.primary, size: 22),
              const SizedBox(height: AppSpacing.sm),
              Text(value, style: theme.textTheme.headlineSmall),
              Text(label, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
