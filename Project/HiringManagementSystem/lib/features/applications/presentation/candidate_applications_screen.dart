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
import '../../../shared/domain/assessment_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';

/// Candidate Applications List screen (`/candidate/applications`).
class CandidateApplicationsScreen extends ConsumerStatefulWidget {
  const CandidateApplicationsScreen({super.key});

  @override
  ConsumerState<CandidateApplicationsScreen> createState() =>
      _CandidateApplicationsScreenState();
}

class _CandidateApplicationsScreenState
    extends ConsumerState<CandidateApplicationsScreen> {
  bool _loading = true;
  String? _error;
  List<Application> _apps = const <Application>[];
  Map<String, Job> _jobsById = const <String, Job>{};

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
    final repo = ref.read(recruitmentRepositoryProvider);
    final res = await repo.listApplications(session);
    final jobsRes = await repo.listJobs(session);
    if (!mounted) return;

    final map = <String, Job>{};
    if (jobsRes is Success<List<Job>>) {
      for (final j in jobsRes.value) {
        map[j.jobId] = j;
      }
    }
    setState(() {
      _loading = false;
      _jobsById = map;
      if (res is Success<List<Application>>) {
        _apps = res.value;
      } else if (res is Failure<List<Application>>) {
        _error = res.failure.message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());

    return Scaffold(
      appBar: AppBar(title: const Text('My Applications')),
      body: AsyncStateView<List<Application>>(
        isLoading: _loading,
        data: _apps,
        errorMessage: _error,
        onRetry: _load,
        isEmpty: (list) => list.isEmpty,
        emptyTitle: 'No applications yet',
        emptySubtitle: 'Browse open roles and submit a synthetic application.',
        emptyActionLabel: 'Browse Jobs',
        onEmptyAction: () => context.go('/candidate/jobs'),
        builder: (context, apps) => RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: apps.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, idx) {
              final app = apps[idx];
              final jobTitle = _jobsById[app.jobId]?.title ?? app.jobId;
              return Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(AppSpacing.lg),
                  title: Text(jobTitle),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        StatusChip(
                          label: app.status.name,
                          tone: statusToneForApplication(app.status),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Updated ${app.updatedAt.toLocal().toString().substring(0, 16)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(
                    '/candidate/applications/${app.applicationId}',
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// S09 + S16 Candidate Application Detail, Timeline, Clarification Form & Interview Status.
class CandidateApplicationDetailScreen extends ConsumerStatefulWidget {
  const CandidateApplicationDetailScreen({
    required this.applicationId,
    super.key,
  });

  final String applicationId;

  @override
  ConsumerState<CandidateApplicationDetailScreen> createState() =>
      _CandidateApplicationDetailScreenState();
}

class _CandidateApplicationDetailScreenState
    extends ConsumerState<CandidateApplicationDetailScreen> {
  final _clarificationCtrl = TextEditingController();
  bool _loading = true;
  bool _busy = false;
  String? _error;

  Application? _app;
  Job? _job;
  CvDocument? _cv;
  List<RecruitmentDecision> _decisions = const <RecruitmentDecision>[];
  ExamInvitation? _invitation;
  InterviewInvitation? _interview;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    _clarificationCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final repo = ref.read(recruitmentRepositoryProvider);
    final appRes = await repo.getApplication(session, widget.applicationId);
    if (!mounted) return;
    if (appRes is Failure<Application>) {
      setState(() {
        _loading = false;
        _error = appRes.failure.message;
      });
      return;
    }

    final app = (appRes as Success<Application>).value;
    final jobRes = await repo.getJob(session, app.jobId);
    final cvRes = await repo.getCvDocument(session, app.applicationId);
    final decRes = await repo.listDecisions(session, app.applicationId);
    final invsRes = await ref
        .read(assessmentRepositoryProvider)
        .listInvitations(session);
    final itvRes = await ref
        .read(interviewRepositoryProvider)
        .getForApplication(session, app.applicationId);

    ExamInvitation? matchingInv;
    if (invsRes is Success<List<ExamInvitation>>) {
      for (final i in invsRes.value) {
        if (i.applicationId == app.applicationId) {
          matchingInv = i;
          break;
        }
      }
    }

    if (!mounted) return;
    setState(() {
      _loading = false;
      _app = app;
      _job = jobRes.valueOrNull;
      _cv = cvRes.valueOrNull;
      _decisions = decRes.valueOrNull ?? const <RecruitmentDecision>[];
      _invitation = matchingInv;
      _interview = itvRes.valueOrNull;
    });
  }

  Future<void> _submitClarification() async {
    final session = ref.read(sessionControllerProvider).session;
    final app = _app;
    if (session == null || app == null || _busy) return;
    if (_clarificationCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your clarification response.')),
      );
      return;
    }
    setState(() => _busy = true);
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .submitClarification(
          session,
          app.applicationId,
          updatedResponses: <String, String>{
            'clarification_response': _clarificationCtrl.text.trim(),
          },
          expectedVersion: app.version,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res is Success<Application>) {
      _clarificationCtrl.clear();
      ref.read(dataRevisionProvider.notifier).bump();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Clarification submitted. Status returned to pending review.',
          ),
        ),
      );
      await _load();
    } else if (res is Failure<Application>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  Future<void> _acknowledgeInterview() async {
    final session = ref.read(sessionControllerProvider).session;
    final interview = _interview;
    if (session == null || interview == null || _busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(interviewRepositoryProvider)
        .acknowledgeInterview(session, interview.interviewId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res is Success<InterviewInvitation>) {
      ref.read(dataRevisionProvider.notifier).bump();
      await _load();
    }
  }

  Future<void> _withdraw() async {
    final session = ref.read(sessionControllerProvider).session;
    final app = _app;
    if (session == null || app == null || _busy) return;
    final ok = await showConfirmationDialog(
      context,
      title: 'Withdraw application?',
      message:
          'Withdrawing is permanent and revokes any unused exam invitation for '
          'this role.',
      confirmLabel: 'Withdraw',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .withdrawApplication(
          session,
          app.applicationId,
          expectedVersion: app.version,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res is Success<Application>) {
      ref.read(dataRevisionProvider.notifier).bump();
      await _load();
    } else if (res is Failure<Application>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Application Tracker')),
      body: AsyncStateView<Application>(
        isLoading: _loading,
        data: _app,
        errorMessage: _error,
        onRetry: _load,
        builder: (context, app) => ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            Text(
              _job?.title ?? app.jobId,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                StatusChip(
                  label: app.status.name,
                  tone: statusToneForApplication(app.status),
                ),
                const SizedBox(width: AppSpacing.sm),
                if (_cv != null)
                  StatusChip(
                    label: 'CV: ${_cv!.processingState.name}',
                    tone: _cv!.processingState == CvProcessingState.ready
                        ? StatusTone.success
                        : StatusTone.warning,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            // Exam Invitation Action Card
            if (_invitation != null &&
                (_invitation!.status == InvitationStatus.issued ||
                    _invitation!.status ==
                        InvitationStatus.active)) ...<Widget>[
              InfoBanner(
                title: 'Assessment Invitation Ready',
                message:
                    'Window closes ${_invitation!.closesAtUtc.toLocal().toString().substring(0, 16)}. '
                    'Review instructions and run device preflight before starting.',
                tone: StatusTone.info,
                actionLabel: 'Open Assessment',
                onAction: () => context.push(
                  '/exam/${_invitation!.invitationId}/instructions',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            // Clarification Response Form
            if (app.status ==
                ApplicationStatus.clarificationRequested) ...<Widget>[
              InfoBanner(
                title: 'HR Requested Clarification',
                message:
                    app.clarificationPrompt ??
                    'Please provide the requested details below.',
                tone: StatusTone.warning,
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey<String>('clarification_input'),
                controller: _clarificationCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Clarification response',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppPrimaryButton(
                key: const ValueKey<String>('submit_clarification_btn'),
                label: 'Submit Clarification',
                busy: _busy,
                onPressed: _submitClarification,
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            // S16 Interview Status Card
            if (_interview != null) ...<Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Interview Invitation',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          StatusChip(
                            label: _interview!.status.name,
                            tone:
                                _interview!.status == InterviewStatus.cancelled
                                ? StatusTone.error
                                : StatusTone.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      KeyValueRow(
                        label: 'Scheduled',
                        value: _interview!.scheduledAtUtc
                            .toLocal()
                            .toString()
                            .substring(0, 16),
                      ),
                      KeyValueRow(
                        label: 'Location / Link',
                        value: _interview!.locationOrLink,
                      ),
                      KeyValueRow(
                        label: 'Instructions',
                        value: _interview!.instructions,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (_interview!.candidateAcknowledgedAt != null)
                        const StatusChip(
                          label: 'Acknowledged by you',
                          tone: StatusTone.success,
                        )
                      else if (_interview!.status != InterviewStatus.cancelled)
                        AppPrimaryButton(
                          label: 'Acknowledge Interview',
                          busy: _busy,
                          onPressed: _acknowledgeInterview,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            // Timeline & Candidate-Visible Decisions (NEVER includes privateNote)
            Text('Updates & Timeline', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            if (_decisions.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    'Your application is in queue. HR updates will appear here.',
                  ),
                ),
              )
            else
              ..._decisions.map(
                (d) => Card(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: ListTile(
                    title: Text('Decision: ${d.action.name}'),
                    subtitle: Text(
                      '${d.candidateMessage ?? 'Status updated by HR.'}\n'
                      '${d.createdAt.toLocal().toString().substring(0, 16)}',
                    ),
                    isThreeLine: true,
                  ),
                ),
              ),

            if (app.status.canCandidateWithdraw) ...<Widget>[
              const SizedBox(height: AppSpacing.xl),
              OutlinedButton.icon(
                onPressed: _busy ? null : _withdraw,
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Withdraw Application'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

StatusTone statusToneForApplication(ApplicationStatus status) {
  return switch (status) {
    ApplicationStatus.approved ||
    ApplicationStatus.selected ||
    ApplicationStatus.interviewShortlisted ||
    ApplicationStatus.interviewInvited => StatusTone.success,
    ApplicationStatus.clarificationRequested ||
    ApplicationStatus.pendingReview ||
    ApplicationStatus.examInvited ||
    ApplicationStatus.examInProgress => StatusTone.warning,
    ApplicationStatus.declined ||
    ApplicationStatus.notSelected ||
    ApplicationStatus.withdrawn => StatusTone.error,
    _ => StatusTone.info,
  };
}
