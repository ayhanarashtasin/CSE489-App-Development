import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/proctoring_models.dart';
import '../../auth/application/session_controller.dart';

/// H13 HR Incident Review screen (ai-proctoring.md section 8, A034).
///
/// Presents time-stamped contextual observations separately from exam marks.
/// Never auto-deducts marks or labels a candidate as a cheater. Supports
/// human outcomes (`pending`, `dismissed`, `needsClarification`,
/// `confirmedPolicyIssue`), candidate explanation display, and metadata-only default.
class HrIncidentReviewScreen extends ConsumerStatefulWidget {
  const HrIncidentReviewScreen({required this.attemptId, super.key});

  final String attemptId;

  @override
  ConsumerState<HrIncidentReviewScreen> createState() =>
      _HrIncidentReviewScreenState();
}

class _HrIncidentReviewScreenState
    extends ConsumerState<HrIncidentReviewScreen> {
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<IntegrityEvent> _events = const <IntegrityEvent>[];
  Map<String, IncidentReview> _reviews = const <String, IncidentReview>{};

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
    final repo = ref.read(incidentRepositoryProvider);
    final evRes = await repo.listEventsForAttempt(session, widget.attemptId);
    final revRes = await repo.listReviewsForAttempt(session, widget.attemptId);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (evRes is Failure<List<IntegrityEvent>>) {
        _error = evRes.failure.message;
        return;
      }
      _events = evRes.valueOrNull ?? const <IntegrityEvent>[];
      _reviews = revRes.valueOrNull ?? const <String, IncidentReview>{};
    });
  }

  Future<void> _addSyntheticDemoEvent() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final nextSeq = _events.isEmpty ? 1 : (_events.last.sequence + 1);
    final evt = IntegrityEvent(
      eventId: ref.read(idGeneratorProvider).nextId('evt'),
      sessionId: 'sess_sim_${widget.attemptId}',
      attemptId: widget.attemptId,
      sequence: nextSeq,
      type: nextSeq.isOdd
          ? IntegrityEventType.appBackgrounded
          : IntegrityEventType.phoneVisible,
      elapsedMs: nextSeq * 45000,
      occurredAtUtc: ref.read(clockProvider).nowUtc(),
      durationMs: 2400,
      confidence: nextSeq.isOdd ? null : 0.78,
      modelVersion: nextSeq.isOdd ? null : 'simulated-demo-v0',
      policyVersion: 1,
      source: EventSource.simulated,
      detail: nextSeq.isOdd
          ? 'Simulated lifecycle pause (could be benign notification or call).'
          : 'Simulated phone-like object observation (metadata-only demo).',
    );
    await ref.read(incidentRepositoryProvider).recordEvents(
      session,
      <IntegrityEvent>[evt],
    );
    ref.read(dataRevisionProvider.notifier).bump();
    await _load();
  }

  Future<void> _openReviewDialog(
    IntegrityEvent event,
    IncidentReview current,
  ) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;

    var outcome = current.outcome == IncidentReviewOutcome.pending
        ? IncidentReviewOutcome.dismissed
        : current.outcome;
    final reasonCtrl = TextEditingController(text: current.reason ?? '');

    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Review Event: ${event.type.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  'Human review only. Marks remain strictly separate and '
                  'unaffected by monitoring observations.',
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<IncidentReviewOutcome>(
                  initialValue: outcome,
                  decoration: const InputDecoration(
                    labelText: 'Review Outcome',
                  ),
                  items: const <DropdownMenuItem<IncidentReviewOutcome>>[
                    DropdownMenuItem<IncidentReviewOutcome>(
                      value: IncidentReviewOutcome.dismissed,
                      child: Text('Dismissed (benign / false alarm)'),
                    ),
                    DropdownMenuItem<IncidentReviewOutcome>(
                      value: IncidentReviewOutcome.needsClarification,
                      child: Text('Needs candidate clarification'),
                    ),
                    DropdownMenuItem<IncidentReviewOutcome>(
                      value: IncidentReviewOutcome.confirmedPolicyIssue,
                      child: Text('Confirmed policy issue (human decision)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => outcome = v);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const ValueKey<String>('incident_review_reason_input'),
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Human review reason (required)',
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (reasonCtrl.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Save Outcome'),
            ),
          ],
        ),
      ),
    );

    final reasonText = reasonCtrl.text.trim();
    reasonCtrl.dispose();
    if (submitted != true || !mounted) return;

    setState(() => _saving = true);
    final res = await ref
        .read(incidentRepositoryProvider)
        .reviewIncident(
          session,
          eventId: event.eventId,
          outcome: outcome,
          reason: reasonText,
          expectedReviewVersion: current.reviewVersion,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    switch (res) {
      case Success<IncidentReview>():
        ref.read(dataRevisionProvider.notifier).bump();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Review saved: ${outcome.name}.')),
        );
        await _load();
      case Failure<IncidentReview>(:final failure):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final canReview =
        ref
            .watch(sessionControllerProvider)
            .session
            ?.hasPermission('incidents:review') ??
        false;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Incident Review'),
        actions: <Widget>[
          if (config.isDemo)
            IconButton(
              tooltip: 'Add synthetic demo event',
              onPressed: _addSyntheticDemoEvent,
              icon: const Icon(Icons.add_alert_outlined),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xs,
            ),
            child: InfoBanner(
              title: 'Metadata-Only Review • Marks Strictly Separate',
              message:
                  'Events are uncertain observations, not proof of cheating. '
                  'Confidence reflects raw model output score only. No raw '
                  'audio or video is stored, and flags never alter exam marks.',
              tone: StatusTone.info,
            ),
          ),
          Expanded(
            child: AsyncStateView<List<IntegrityEvent>>(
              isLoading: _loading,
              data: _events,
              errorMessage: _error,
              onRetry: _load,
              isEmpty: (list) => list.isEmpty,
              emptyTitle: 'No monitoring events recorded',
              emptySubtitle:
                  'Attempt ${widget.attemptId} has no logged lifecycle or '
                  'monitoring observations (note: ONNX models remain unapproved '
                  'until A029 owner sign-off).',
              emptyActionLabel: config.isDemo ? 'Simulate Demo Event' : null,
              onEmptyAction: config.isDemo ? _addSyntheticDemoEvent : null,
              builder: (context, events) => ListView.separated(
                padding: const EdgeInsets.all(AppSpacing.lg),
                itemCount: events.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.md),
                itemBuilder: (context, idx) {
                  final evt = events[idx];
                  final review =
                      _reviews[evt.eventId] ??
                      IncidentReview(
                        eventId: evt.eventId,
                        outcome: IncidentReviewOutcome.pending,
                      );
                  final tone = switch (review.outcome) {
                    IncidentReviewOutcome.pending => StatusTone.warning,
                    IncidentReviewOutcome.dismissed => StatusTone.success,
                    IncidentReviewOutcome.needsClarification => StatusTone.info,
                    IncidentReviewOutcome.confirmedPolicyIssue =>
                      StatusTone.error,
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
                                  '#${evt.sequence} • ${evt.type.name}',
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              StatusChip(
                                label: review.outcome.name,
                                tone: tone,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: 4,
                            children: <Widget>[
                              StatusChip(
                                label: 'Source: ${evt.source.name}',
                                tone: StatusTone.neutral,
                              ),
                              StatusChip(
                                label:
                                    'Elapsed: ${(evt.elapsedMs / 1000).toStringAsFixed(1)}s',
                                tone: StatusTone.neutral,
                              ),
                              if (evt.durationMs != null)
                                StatusChip(
                                  label:
                                      'Duration: ${(evt.durationMs! / 1000).toStringAsFixed(1)}s',
                                  tone: StatusTone.neutral,
                                ),
                              if (evt.confidence != null)
                                StatusChip(
                                  label:
                                      'Model score: ${evt.confidence!.toStringAsFixed(2)}',
                                  tone: StatusTone.info,
                                ),
                            ],
                          ),
                          if (evt.detail != null) ...<Widget>[
                            const SizedBox(height: AppSpacing.sm),
                            Text(evt.detail!),
                          ],
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Evidence: metadataOnly (no raw image/audio stored) • '
                            'Policy v${evt.policyVersion}'
                            '${evt.modelVersion != null ? ' • Model ${evt.modelVersion}' : ''}',
                            style: theme.textTheme.bodySmall,
                          ),
                          if (review.candidateExplanation != null &&
                              review
                                  .candidateExplanation!
                                  .isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.sm),
                            KeyValueRow(
                              label: 'Candidate explanation',
                              value: review.candidateExplanation!,
                            ),
                          ],
                          if (review.reason != null &&
                              review.reason!.isNotEmpty) ...<Widget>[
                            const SizedBox(height: AppSpacing.xs),
                            KeyValueRow(
                              label: 'Reviewer reason',
                              value: review.reason!,
                            ),
                          ],
                          if (canReview) ...<Widget>[
                            const SizedBox(height: AppSpacing.md),
                            OutlinedButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () => _openReviewDialog(evt, review),
                              icon: const Icon(
                                Icons.rate_review_outlined,
                                size: 18,
                              ),
                              label: Text(
                                review.outcome == IncidentReviewOutcome.pending
                                    ? 'Record Review Outcome'
                                    : 'Update Outcome',
                              ),
                            ),
                          ],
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
