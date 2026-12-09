import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../../shared/domain/repositories.dart';
import '../../applications/presentation/candidate_applications_screen.dart';
import '../../auth/application/session_controller.dart';

/// H06 HR Candidate Review & Human Decision screen (screens.md section 6).
///
/// Renders source-cited CV findings, highlights, unknowns, failed/stale CV
/// fallbacks, and an explicit confirmed decision form keeping Candidate Message
/// separate from Private HR Note. Never renders opaque AI fit scores.
class HrCandidateReviewScreen extends ConsumerStatefulWidget {
  const HrCandidateReviewScreen({required this.applicationId, super.key});

  final String applicationId;

  @override
  ConsumerState<HrCandidateReviewScreen> createState() =>
      _HrCandidateReviewScreenState();
}

class _HrCandidateReviewScreenState
    extends ConsumerState<HrCandidateReviewScreen> {
  bool _loading = true;
  bool _deciding = false;
  String? _error;

  Application? _app;
  Job? _job;
  CvDocument? _cv;
  CvInsight? _insight;
  List<RecruitmentDecision> _decisions = const <RecruitmentDecision>[];

  DecisionReasonCode _reasonCode = DecisionReasonCode.requirementsMet;
  final _reasonDetailCtrl = TextEditingController();
  final _candidateMsgCtrl = TextEditingController();
  final _privateNoteCtrl = TextEditingController();
  bool _manualOriginalCvReviewed = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    _reasonDetailCtrl.dispose();
    _candidateMsgCtrl.dispose();
    _privateNoteCtrl.dispose();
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
    final insRes = await repo.getCvInsight(session, app.applicationId);
    final decRes = await repo.listDecisions(session, app.applicationId);

    if (!mounted) return;
    setState(() {
      _loading = false;
      _app = app;
      _job = jobRes.valueOrNull;
      _cv = cvRes.valueOrNull;
      _insight = insRes.valueOrNull;
      _decisions = decRes.valueOrNull ?? const <RecruitmentDecision>[];
    });
  }

  Future<void> _recordDecision(DecisionAction action) async {
    final session = ref.read(sessionControllerProvider).session;
    final app = _app;
    if (session == null || app == null || _deciding) return;

    if (_reasonCode == DecisionReasonCode.other &&
        _reasonDetailCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Provide a written explanation when reason is Other.'),
        ),
      );
      return;
    }

    final consequence = switch (action) {
      DecisionAction.approve =>
        'Candidate becomes eligible for an assessment invitation.',
      DecisionAction.requestClarification => 'Candidate is notified to submit clarification and re-enter pending review.',
      DecisionAction.decline =>
        'Application moves to terminal declined status and notifies candidate.',
      DecisionAction.markSelected =>
        'Application moves to terminal selected status.',
      DecisionAction.markNotSelected =>
        'Application moves to terminal notSelected status.',
      DecisionAction.shortlistForInterview =>
        'Candidate moves to interviewShortlisted.',
    };

    final confirmed = await showConfirmationDialog(
      context,
      title: 'Confirm ${action.name} for ${app.candidateName}?',
      message:
          'Role: ${_job?.title ?? app.jobId}\n'
          'Reason: ${_reasonCode.name}\n'
          'Consequence: $consequence\n'
          'Candidate message: ${_candidateMsgCtrl.text.trim().isEmpty ? '(default template)' : _candidateMsgCtrl.text.trim()}',
      confirmLabel: 'Confirm ${action.name}',
      destructive:
          action == DecisionAction.decline ||
          action == DecisionAction.markNotSelected,
    );
    if (!confirmed || !mounted) return;

    setState(() => _deciding = true);
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .decide(
          session,
          app.applicationId,
          DecisionInput(
            action: action,
            reasonCode: _reasonCode,
            reasonDetail: _reasonDetailCtrl.text.trim(),
            candidateMessage: _candidateMsgCtrl.text.trim(),
            privateNote: _privateNoteCtrl.text.trim(),
            manualOriginalCvReviewed: _manualOriginalCvReviewed,
          ),
          expectedVersion: app.version,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    setState(() => _deciding = false);

    switch (res) {
      case Success<Application>():
        _candidateMsgCtrl.clear();
        _privateNoteCtrl.clear();
        _reasonDetailCtrl.clear();
        ref.read(dataRevisionProvider.notifier).bump();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Decision recorded: ${action.name}.')),
        );
        await _load();
      case Failure<Application>(:final failure):
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure.message)));
        if (failure.code == FailureCode.conflict) {
          await _load();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(dataRevisionProvider, (_, _) => _load());
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Candidate Review')),
      body: AsyncStateView<Application>(
        isLoading: _loading,
        data: _app,
        errorMessage: _error,
        onRetry: _load,
        builder: (context, app) {
          final cvNeedsManual =
              _cv != null && _cv!.processingState != CvProcessingState.ready;
          final isStaleInsight =
              _cv != null &&
              _insight != null &&
              _insight!.cvVersion != _cv!.version;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: <Widget>[
              Text(app.candidateName, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Role: ${_job?.title ?? app.jobId} • ID: ${app.applicationId} (v${app.version})',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  StatusChip(
                    label: app.status.name,
                    tone: statusToneForApplication(app.status),
                  ),
                  if (_cv != null)
                    StatusChip(
                      label:
                          'CV: ${_cv!.processingState.name} (v${_cv!.version})',
                      tone: _cv!.processingState == CvProcessingState.ready
                          ? StatusTone.success
                          : StatusTone.warning,
                    ),
                  if (_insight != null)
                    StatusChip(
                      label: _insight!.source == InsightSource.mock
                          ? 'Mock Evidence'
                          : 'Groq Evidence (${_insight!.modelVersion ?? 'remote'})',
                      tone: StatusTone.info,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              if (cvNeedsManual) ...<Widget>[
                const InfoBanner(
                  title:
                      'CV Extraction Pending / Failed — Manual Review Required',
                  message:
                      'Automated extraction did not succeed. Never reject '
                      'automatically; inspect the original PDF below and '
                      'confirm manual review before approving.',
                  tone: StatusTone.warning,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (isStaleInsight) ...<Widget>[
                const InfoBanner(
                  title: 'Stale Evidence Summary',
                  message:
                      'The CV has been updated since this summary was generated. '
                      'Inspect the latest original PDF directly.',
                  tone: StatusTone.warning,
                ),
                const SizedBox(height: AppSpacing.md),
              ],

              // Application form responses
              if (app.formResponses.isNotEmpty) ...<Widget>[
                Text('Submitted Responses', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: app.formResponses.entries
                          .map((e) => KeyValueRow(label: e.key, value: e.value))
                          .toList(),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Evidence-based requirement findings
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Requirement Evidence',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(
                      '/hr/applications/${app.applicationId}/cv?page=1',
                    ),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Original PDF'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_insight == null)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(AppSpacing.lg),
                    child: Text(
                      'No automated CV summary available. Use "Original PDF" '
                      'above to complete manual review.',
                    ),
                  ),
                )
              else ...<Widget>[
                ..._insight!.requirementFindings.map((finding) {
                  final tone = switch (finding.status) {
                    FindingStatus.evidenced => StatusTone.success,
                    FindingStatus.mentioned => StatusTone.info,
                    FindingStatus.notFound => StatusTone.neutral,
                    FindingStatus.needsReview => StatusTone.warning,
                  };
                  return Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  finding.requirementLabel,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              StatusChip(
                                label: finding.status.name,
                                tone: tone,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            finding.explanation,
                            style: theme.textTheme.bodyMedium,
                          ),
                          ...finding.evidence.map(
                            (ev) => Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Container(
                                padding: const EdgeInsets.all(AppSpacing.sm),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        '"${ev.excerpt}" (CV v${ev.cvVersion}, p.${ev.pageNumber})',
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => context.push(
                                        '/hr/applications/${app.applicationId}/cv?page=${ev.pageNumber}',
                                      ),
                                      child: Text('View p.${ev.pageNumber}'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                if (_insight!.highlights.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Project Highlights',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  ..._insight!.highlights.map(
                    (h) => Card(
                      margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: ListTile(
                        title: Text(h.title),
                        subtitle: Text('${h.summary} (p.${h.pageNumber})'),
                        trailing: TextButton(
                          onPressed: () => context.push(
                            '/hr/applications/${app.applicationId}/cv?page=${h.pageNumber}',
                          ),
                          child: const Text('Open'),
                        ),
                      ),
                    ),
                  ),
                ],
                if (_insight!.unknowns.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  InfoBanner(
                    title: 'Unknowns & Limitations',
                    message: _insight!.unknowns.join('\n'),
                    tone: StatusTone.neutral,
                  ),
                ],
              ],

              const SizedBox(height: AppSpacing.xl),

              // HR Decision Section
              if (app.status == ApplicationStatus.pendingReview ||
                  app.status ==
                      ApplicationStatus.interviewCompleted) ...<Widget>[
                Text(
                  'Record Human Decision',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        DropdownButtonFormField<DecisionReasonCode>(
                          initialValue: _reasonCode,
                          decoration: const InputDecoration(
                            labelText: 'Decision Reason Code',
                          ),
                          items: DecisionReasonCode.values
                              .map(
                                (r) => DropdownMenuItem<DecisionReasonCode>(
                                  value: r,
                                  child: Text(r.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _reasonCode = v);
                          },
                        ),
                        if (_reasonCode ==
                            DecisionReasonCode.other) ...<Widget>[
                          const SizedBox(height: AppSpacing.md),
                          TextField(
                            controller: _reasonDetailCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Explanation (required for Other)',
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        TextField(
                          key: const ValueKey<String>(
                            'hr_candidate_message_input',
                          ),
                          controller: _candidateMsgCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Candidate-visible message (shared with applicant)',
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        TextField(
                          key: const ValueKey<String>('hr_private_note_input'),
                          controller: _privateNoteCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Private HR note (INTERNAL ONLY — hidden from candidate)',
                          ),
                        ),
                        if (cvNeedsManual) ...<Widget>[
                          const SizedBox(height: AppSpacing.sm),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _manualOriginalCvReviewed,
                            onChanged: (v) => setState(
                              () => _manualOriginalCvReviewed = v ?? false,
                            ),
                            title: const Text(
                              'I manually reviewed the original PDF CV.',
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        if (app.status == ApplicationStatus.pendingReview)
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: <Widget>[
                              AppPrimaryButton(
                                key: const ValueKey<String>('hr_approve_btn'),
                                label: 'Approve',
                                busy: _deciding,
                                onPressed: () =>
                                    _recordDecision(DecisionAction.approve),
                              ),
                              OutlinedButton(
                                key: const ValueKey<String>('hr_clarify_btn'),
                                onPressed: _deciding
                                    ? null
                                    : () => _recordDecision(
                                        DecisionAction.requestClarification,
                                      ),
                                child: const Text('Request Clarification'),
                              ),
                              AppPrimaryButton(
                                key: const ValueKey<String>('hr_decline_btn'),
                                label: 'Decline',
                                destructive: true,
                                busy: _deciding,
                                onPressed: () =>
                                    _recordDecision(DecisionAction.decline),
                              ),
                            ],
                          )
                        else
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: <Widget>[
                              AppPrimaryButton(
                                label: 'Mark Selected',
                                busy: _deciding,
                                onPressed: () => _recordDecision(
                                  DecisionAction.markSelected,
                                ),
                              ),
                              AppPrimaryButton(
                                label: 'Not Selected',
                                destructive: true,
                                busy: _deciding,
                                onPressed: () => _recordDecision(
                                  DecisionAction.markNotSelected,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],

              // Next step shortcuts
              if (app.status == ApplicationStatus.approved) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                InfoBanner(
                  title: 'Approved — Ready for Assessment Invitation',
                  message:
                      'Approved status does not automatically issue an exam. '
                      'Open Assessments to issue an invitation for a published assessment.',
                  tone: StatusTone.success,
                  actionLabel: 'Go to Assessments',
                  onAction: () => context.go('/hr/assessments'),
                ),
              ],
              if (app.status == ApplicationStatus.interviewShortlisted ||
                  app.status == ApplicationStatus.interviewInvited) ...<Widget>[
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Manage Interview Schedule',
                  icon: Icons.event_outlined,
                  onPressed: () => context.push(
                    '/hr/applications/${app.applicationId}/interview',
                  ),
                ),
              ],

              if (_decisions.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSpacing.xl),
                Text(
                  'Decision History (HR View)',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                ..._decisions.map(
                  (d) => Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${d.action.name} • ${d.reasonCode.name}',
                            style: theme.textTheme.titleMedium,
                          ),
                          if (d.candidateMessage != null &&
                              d.candidateMessage!.isNotEmpty)
                            Text('Candidate message: ${d.candidateMessage}'),
                          if (d.privateNote != null &&
                              d.privateNote!.isNotEmpty)
                            Text(
                              'Private HR note: ${d.privateNote}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: context.semanticColors.warning,
                              ),
                            ),
                          Text(
                            'By ${d.actorId} at ${d.createdAt.toLocal().toString().substring(0, 16)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
