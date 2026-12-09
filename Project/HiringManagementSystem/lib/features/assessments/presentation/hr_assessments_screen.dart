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

/// H08 + H11 HR Assessments List & Approved-Candidate Invitation Issuance.
class HrAssessmentsScreen extends ConsumerStatefulWidget {
  const HrAssessmentsScreen({super.key});

  @override
  ConsumerState<HrAssessmentsScreen> createState() =>
      _HrAssessmentsScreenState();
}

class _HrAssessmentsScreenState extends ConsumerState<HrAssessmentsScreen> {
  bool _loading = true;
  String? _error;
  List<Assessment> _assessments = const <Assessment>[];
  List<ExamInvitation> _invitations = const <ExamInvitation>[];
  List<Application> _approvedApps = const <Application>[];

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
    final asmRepo = ref.read(assessmentRepositoryProvider);
    final recRepo = ref.read(recruitmentRepositoryProvider);

    final asmRes = await asmRepo.listAssessments(session);
    final invRes = await asmRepo.listInvitations(session);
    final appsRes = await recRepo.listApplications(
      session,
      status: ApplicationStatus.approved,
    );
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (asmRes is Failure<List<Assessment>>) {
        _error = asmRes.failure.message;
        return;
      }
      _assessments = asmRes.valueOrNull ?? const <Assessment>[];
      _invitations = invRes.valueOrNull ?? const <ExamInvitation>[];
      _approvedApps = appsRes.valueOrNull ?? const <Application>[];
    });
  }

  Future<void> _showInviteSheet(Assessment assessment) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final eligible = _approvedApps
        .where((a) => a.jobId == assessment.jobId)
        .toList();
    if (eligible.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No HR-approved candidates awaiting invitation for this job yet.',
          ),
        ),
      );
      return;
    }

    var selectedAppId = eligible.first.applicationId;
    var extraMinutes = 0;
    var monitoringExempt = false;
    var windowHours = 48;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Issue Assessment Invitation (v${assessment.version})',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                initialValue: selectedAppId,
                decoration: const InputDecoration(
                  labelText: 'Approved Candidate',
                ),
                items: eligible
                    .map(
                      (a) => DropdownMenuItem<String>(
                        value: a.applicationId,
                        child: Text('${a.candidateName} (${a.applicationId})'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setSheetState(() => selectedAppId = v);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<int>(
                initialValue: windowHours,
                decoration: const InputDecoration(labelText: 'Open Window'),
                items: const <DropdownMenuItem<int>>[
                  DropdownMenuItem<int>(value: 24, child: Text('24 hours')),
                  DropdownMenuItem<int>(value: 48, child: Text('48 hours')),
                  DropdownMenuItem<int>(value: 168, child: Text('7 days')),
                ],
                onChanged: (v) {
                  if (v != null) setSheetState(() => windowHours = v);
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<int>(
                initialValue: extraMinutes,
                decoration: const InputDecoration(
                  labelText: 'Accommodation Extra Time',
                ),
                items: const <DropdownMenuItem<int>>[
                  DropdownMenuItem<int>(value: 0, child: Text('None')),
                  DropdownMenuItem<int>(value: 10, child: Text('+10 minutes')),
                  DropdownMenuItem<int>(value: 20, child: Text('+20 minutes')),
                ],
                onChanged: (v) {
                  if (v != null) setSheetState(() => extraMinutes = v);
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Camera/Mic Monitoring Accommodation Exempt'),
                value: monitoringExempt,
                onChanged: (v) => setSheetState(() => monitoringExempt = v),
              ),
              const SizedBox(height: AppSpacing.md),
              AppPrimaryButton(
                label: 'Issue Invitation (Simulated Notice)',
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;
    final now = ref.read(clockProvider).nowUtc();
    final res = await ref
        .read(assessmentRepositoryProvider)
        .issueInvitation(
          session,
          applicationId: selectedAppId,
          assessmentId: assessment.assessmentId,
          opensAtUtc: now.subtract(const Duration(minutes: 1)),
          closesAtUtc: now.add(Duration(hours: windowHours)),
          accommodationExtraTimeMs: extraMinutes * 60 * 1000,
          monitoringExempt: monitoringExempt,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    if (res is Success<ExamInvitation>) {
      ref.read(dataRevisionProvider.notifier).bump();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Invitation issued and simulated candidate notice queued.',
          ),
        ),
      );
      await _load();
    } else if (res is Failure<ExamInvitation>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final canWrite =
        ref
            .watch(sessionControllerProvider)
            .session
            ?.hasPermission('assessments:write') ??
        false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assessments'),
        actions: <Widget>[
          TextButton.icon(
            onPressed: () => context.push('/hr/assessments/bank/questions'),
            icon: const Icon(Icons.library_books_outlined),
            label: const Text('Question Bank'),
          ),
        ],
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/hr/assessments/new/edit'),
              icon: const Icon(Icons.add),
              label: const Text('New assessment'),
            )
          : null,
      body: AsyncStateView<List<Assessment>>(
        isLoading: _loading,
        data: _assessments,
        errorMessage: _error,
        onRetry: _load,
        isEmpty: (list) => list.isEmpty,
        emptyTitle: 'No assessments configured',
        emptySubtitle: 'Create a technical or business MCQ assessment.',
        builder: (context, list) => RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              96,
            ),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, idx) {
              final asm = list[idx];
              final invCount = _invitations
                  .where((i) => i.assessmentId == asm.assessmentId)
                  .length;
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
                              asm.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          StatusChip(
                            label: '${asm.publishedState.name} v${asm.version}',
                            tone: asm.publishedState == PublishState.published
                                ? StatusTone.success
                                : StatusTone.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${asm.mode.name.toUpperCase()} • ${asm.questionsCount} questions • '
                        '${asm.durationMs ~/ 60000} min • Pass ${asm.passPercent}% • '
                        '$invCount invitation(s)',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: <Widget>[
                          if (canWrite)
                            OutlinedButton.icon(
                              onPressed: () => context.push(
                                '/hr/assessments/${asm.assessmentId}/edit',
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Configure'),
                            ),
                          if (canWrite &&
                              asm.publishedState == PublishState.published)
                            FilledButton.tonalIcon(
                              onPressed: () => _showInviteSheet(asm),
                              icon: const Icon(Icons.mail_outline, size: 18),
                              label: const Text('Invite'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => context.push(
                              '/hr/assessments/${asm.assessmentId}/results',
                            ),
                            icon: const Icon(
                              Icons.leaderboard_outlined,
                              size: 18,
                            ),
                            label: const Text('Results'),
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
    );
  }
}
