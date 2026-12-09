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
import '../../assessments/domain/assessment_rules.dart';
import '../../auth/application/session_controller.dart';

/// H12 + H14 HR Results Dashboard, Tied Ranks, Explicit Release & Human Shortlist.
///
/// Marks and integrity incident review status remain strictly separate — flags
/// never alter marks or automatically reject candidates.
class HrResultsScreen extends ConsumerStatefulWidget {
  const HrResultsScreen({required this.assessmentId, super.key});

  final String assessmentId;

  @override
  ConsumerState<HrResultsScreen> createState() => _HrResultsScreenState();
}

class _HrResultsScreenState extends ConsumerState<HrResultsScreen> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  List<RankedExamResult> _ranked = const <RankedExamResult>[];
  Map<String, int> _incidentCounts = const <String, int>{};
  final Set<String> _selectedAttemptIds = <String>{};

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
        .read(examRepositoryProvider)
        .listResultsForAssessment(session, widget.assessmentId);
    if (!mounted) return;
    if (res is Failure<List<ExamResult>>) {
      setState(() {
        _loading = false;
        _error = res.failure.message;
      });
      return;
    }
    final list = (res as Success<List<ExamResult>>).value;
    final counts = <String, int>{};
    for (final r in list) {
      final evRes = await ref
          .read(incidentRepositoryProvider)
          .listEventsForAttempt(session, r.attemptId);
      counts[r.attemptId] = evRes.valueOrNull?.length ?? 0;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _ranked = AssessmentRules.rankResults(list);
      _incidentCounts = counts;
    });
  }

  Future<void> _releaseSelected() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null || _selectedAttemptIds.isEmpty || _busy) return;
    final ok = await showConfirmationDialog(
      context,
      title: 'Release ${_selectedAttemptIds.length} result(s)?',
      message:
          'Selected candidates will be able to view their own released scores '
          'and section breakdown.',
      confirmLabel: 'Release Results',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final res = await ref
        .read(examRepositoryProvider)
        .publishResults(
          session,
          widget.assessmentId,
          _selectedAttemptIds.toList(),
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res is Success<List<ExamResult>>) {
      ref.read(dataRevisionProvider.notifier).bump();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Released ${res.value.length} candidate result(s).'),
        ),
      );
      await _load();
    } else if (res is Failure<List<ExamResult>>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  Future<void> _shortlistSelected() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null || _selectedAttemptIds.isEmpty || _busy) return;

    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Shortlist ${_selectedAttemptIds.length} candidate(s) for interview',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Rank is guidance only. Record a job-related human decision reason.',
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: reasonCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Shortlist reason (required)',
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (reasonCtrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop(reasonCtrl.text.trim());
            },
            child: const Text('Confirm Shortlist'),
          ),
        ],
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || !mounted) return;

    final appIds = _ranked
        .where((r) => _selectedAttemptIds.contains(r.result.attemptId))
        .map((r) => r.result.applicationId)
        .toList();
    setState(() => _busy = true);
    final res = await ref
        .read(examRepositoryProvider)
        .shortlistCandidates(
          session,
          widget.assessmentId,
          appIds,
          reason: reason,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res is Success<void>) {
      _selectedAttemptIds.clear();
      ref.read(dataRevisionProvider.notifier).bump();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Candidates shortlisted for interview.')),
      );
      await _load();
    } else if (res is Failure<void>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final canPublish =
        ref
            .watch(sessionControllerProvider)
            .session
            ?.hasPermission('results:publish') ??
        false;

    return Scaffold(
      appBar: AppBar(title: const Text('Assessment Results & Shortlist')),
      body: Column(
        children: <Widget>[
          if (canPublish && _ranked.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  FilledButton.tonalIcon(
                    onPressed: _selectedAttemptIds.isEmpty || _busy
                        ? null
                        : _releaseSelected,
                    icon: const Icon(Icons.publish_outlined, size: 18),
                    label: Text('Release (${_selectedAttemptIds.length})'),
                  ),
                  AppPrimaryButton(
                    label: 'Shortlist (${_selectedAttemptIds.length})',
                    icon: Icons.how_to_reg_outlined,
                    busy: _busy,
                    onPressed: _selectedAttemptIds.isEmpty
                        ? null
                        : _shortlistSelected,
                  ),
                ],
              ),
            ),
          Expanded(
            child: AsyncStateView<List<RankedExamResult>>(
              isLoading: _loading,
              data: _ranked,
              errorMessage: _error,
              onRetry: _load,
              isEmpty: (list) => list.isEmpty,
              emptyTitle: 'No completed attempts yet',
              emptySubtitle: 'Graded candidate results will appear here once attempts finish.',
              builder: (context, items) => ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, idx) {
                  final entry = items[idx];
                  final r = entry.result;
                  final incidents = _incidentCounts[r.attemptId] ?? 0;
                  final selected = _selectedAttemptIds.contains(r.attemptId);

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              if (canPublish)
                                Checkbox(
                                  value: selected,
                                  onChanged: (v) {
                                    setState(() {
                                      if (v == true) {
                                        _selectedAttemptIds.add(r.attemptId);
                                      } else {
                                        _selectedAttemptIds.remove(r.attemptId);
                                      }
                                    });
                                  },
                                ),
                              Expanded(
                                child: Text(
                                  '#${entry.rank} • ${r.candidateName}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              StatusChip(
                                label:
                                    '${r.displayPercentage.toStringAsFixed(1)}%',
                                tone: r.passed
                                    ? StatusTone.success
                                    : StatusTone.error,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Marks: ${(r.earnedUnits / 100).toStringAsFixed(2)} / '
                            '${(r.maxUnits / 100).toStringAsFixed(2)} • '
                            'Correct ${r.correctCount}, Wrong ${r.wrongCount}, '
                            'Unanswered ${r.unansweredCount}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: <Widget>[
                              StatusChip(
                                label: r.publicationStatus.name,
                                tone:
                                    r.publicationStatus ==
                                        ResultPublicationStatus.released
                                    ? StatusTone.info
                                    : StatusTone.neutral,
                              ),
                              StatusChip(
                                label: incidents == 0
                                    ? 'Events: 0'
                                    : 'Review required ($incidents)',
                                tone: incidents == 0
                                    ? StatusTone.neutral
                                    : StatusTone.warning,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: <Widget>[
                              OutlinedButton.icon(
                                onPressed: () => context.push(
                                  '/hr/attempts/${r.attemptId}/incidents',
                                ),
                                icon: const Icon(
                                  Icons.fact_check_outlined,
                                  size: 18,
                                ),
                                label: const Text('Incident Review'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => context.push(
                                  '/hr/applications/${r.applicationId}/interview',
                                ),
                                icon: const Icon(
                                  Icons.event_outlined,
                                  size: 18,
                                ),
                                label: const Text('Interview'),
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
        ],
      ),
    );
  }
}
