import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/assessment_models.dart';
import '../../auth/application/session_controller.dart';
import '../application/exam_attempt_controller.dart';

/// S12 + S13 Active Timed MCQ Screen & Exit/Reconnect Confirmation Sheet.
///
/// Follows screens.md section 5 wireframe:
/// - No bottom navigation bar, no backtracking, no answer keys.
/// - Displays monotonic-derived question & exam countdowns (rounded up).
/// - Disables text selection on exam prompt while preserving TalkBack access.
/// - Allows candidate to exit via PopScope confirmation (never coercive lock).
class ExamAttemptScreen extends ConsumerStatefulWidget {
  const ExamAttemptScreen({required this.attemptId, super.key});

  final String attemptId;

  @override
  ConsumerState<ExamAttemptScreen> createState() => _ExamAttemptScreenState();
}

class _ExamAttemptScreenState extends ConsumerState<ExamAttemptScreen> {
  ExamAttemptController? _controller;
  AppLifecycleListener? _lifecycleListener;
  bool _navigatedToReceipt = false;

  @override
  void initState() {
    super.initState();
    final session = ref.read(sessionControllerProvider).session;
    if (session != null) {
      final ctrl = ExamAttemptController(
        attemptId: widget.attemptId,
        session: session,
        examRepository: ref.read(examRepositoryProvider),
        incidentRepository: ref.read(incidentRepositoryProvider),
        proctoringPort: ref.read(proctoringPortProvider),
        clock: ref.read(clockProvider),
        ids: ref.read(idGeneratorProvider),
      );
      ctrl.addListener(_onControllerUpdate);
      _controller = ctrl;
      unawaited(ctrl.initialize());

      _lifecycleListener = AppLifecycleListener(
        onPause: () => unawaited(ctrl.onAppBackgrounded()),
        onResume: () => unawaited(ctrl.onAppResumed()),
      );
    }
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    _controller?.removeListener(_onControllerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    final ctrl = _controller;
    if (ctrl == null) return;
    final st = ctrl.state;
    if (st.submissionReceipt != null && !_navigatedToReceipt) {
      _navigatedToReceipt = true;
      ref.read(sessionControllerProvider.notifier).setActiveAttemptId(null);
      ref.read(dataRevisionProvider.notifier).bump();
      final rcpt = st.submissionReceipt!;
      context.go('/attempt/${rcpt.attemptId}/submitted', extra: rcpt);
      return;
    }
    setState(() {});
  }

  String _formatCountdown(int ms) {
    final totalSeconds = ms <= 0 ? 0 : ((ms + 999) ~/ 1000);
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  Future<void> _showExitSheet() async {
    final ctrl = _controller;
    if (ctrl == null) return;
    final st = ctrl.state;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Assessment Session Options',
              style: Theme.of(ctx).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Exam time remaining: ${_formatCountdown(st.remainingExamMs)}. '
              'Leaving does not pause the official exam deadline.',
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            AppPrimaryButton(
              label: 'Resume Assessment',
              onPressed: () => Navigator.of(ctx).pop('resume'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop('sync'),
              child: const Text('Reconnect & Sync State'),
            ),
            const SizedBox(height: AppSpacing.sm),
            AppPrimaryButton(
              label: 'Submit & Finish Now',
              destructive: true,
              onPressed: () => Navigator.of(ctx).pop('submit'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('leave'),
              child: const Text('Leave screen (timer continues)'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'sync') {
      await ctrl.reconcileAndRetryPending();
    } else if (choice == 'submit') {
      await ctrl.submitExam();
    } else if (choice == 'leave') {
      ref.read(sessionControllerProvider.notifier).setActiveAttemptId(null);
      context.go('/candidate/applications');
    }
  }

  Future<void> _onPrimaryAction(CandidateQuestion q) async {
    final ctrl = _controller;
    if (ctrl == null) return;
    final isFinal = q.position >= q.totalQuestions;
    if (isFinal) {
      final ok = await showConfirmationDialog(
        context,
        title: 'Submit assessment now?',
        message:
            'You are on the final question (${q.position} of ${q.totalQuestions}). '
            'Once submitted, answers cannot be edited.',
        confirmLabel: 'Submit Assessment',
      );
      if (!ok || !mounted) return;
      await ctrl.advanceToNext();
    } else {
      await ctrl.advanceToNext();
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = _controller?.state ?? const ExamAttemptUiState();
    final snap = st.snapshot;
    final q = snap?.currentQuestion;
    final theme = Theme.of(context);

    final (String saveLabel, StatusTone saveTone) = switch (st.saveStatus) {
      AnswerSyncStatus.saved => ('Answer saved', StatusTone.success),
      AnswerSyncStatus.saving => ('Saving...', StatusTone.info),
      AnswerSyncStatus.offline => ('Offline — not synced', StatusTone.warning),
      AnswerSyncStatus.unconfirmed => ('Not yet confirmed', StatusTone.warning),
      AnswerSyncStatus.idle => ('Select an option', StatusTone.neutral),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          unawaited(_showExitSheet());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            q == null
                ? 'Timed Assessment'
                : 'Assessment  •  Q ${q.position} / ${q.totalQuestions}',
          ),
          actions: <Widget>[
            IconButton(
              tooltip: 'Exit or sync options',
              onPressed: _showExitSheet,
              icon: const Icon(Icons.more_vert),
            ),
          ],
        ),
        body: st.loading
            ? const Center(child: CircularProgressIndicator())
            : q == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        st.errorMessage ?? 'Unable to load active question.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppPrimaryButton(
                        label: 'Reconnect & Refresh',
                        onPressed: () =>
                            _controller?.reconcileAndRetryPending(),
                      ),
                    ],
                  ),
                ),
              )
            : SafeArea(
                child: Column(
                  children: <Widget>[
                    // Countdown & health header
                    Container(
                      width: double.infinity,
                      color: theme.colorScheme.surfaceContainerLow,
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Wrap(
                            spacing: AppSpacing.md,
                            runSpacing: AppSpacing.xs,
                            alignment: WrapAlignment.spaceBetween,
                            children: <Widget>[
                              Semantics(
                                label:
                                    'Question time remaining ${_formatCountdown(st.remainingQuestionMs)}',
                                child: Text(
                                  'Question ${_formatCountdown(st.remainingQuestionMs)}',
                                  key: const ValueKey<String>(
                                    'question_timer_text',
                                  ),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: st.remainingQuestionMs <= 10000
                                        ? context.semanticColors.error
                                        : null,
                                  ),
                                ),
                              ),
                              Semantics(
                                label:
                                    'Exam time remaining ${_formatCountdown(st.remainingExamMs)}',
                                child: Text(
                                  'Exam ${_formatCountdown(st.remainingExamMs)}',
                                  key: const ValueKey<String>(
                                    'exam_timer_text',
                                  ),
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          LinearProgressIndicator(
                            value: q.totalQuestions > 0
                                ? q.position / q.totalQuestions
                                : 0,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: <Widget>[
                              StatusChip(label: saveLabel, tone: saveTone),
                              StatusChip(
                                label: st.healthSnapshot?.cameraActive == true
                                    ? 'Camera active'
                                    : (st.healthSnapshot?.simulated == true
                                          ? 'Monitoring simulated'
                                          : 'Monitoring inactive'),
                                tone: st.healthSnapshot?.state == 'degraded'
                                    ? StatusTone.warning
                                    : StatusTone.neutral,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    if (st.isOffline || st.uncertainSubmit)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          0,
                        ),
                        child: InfoBanner(
                          title: st.uncertainSubmit
                              ? 'Submission Pending Confirmation'
                              : 'Connection Interrupted',
                          message:
                              st.errorMessage ??
                              'Exam deadline continues. Tap retry to confirm '
                                  'your state without duplicating answers.',
                          tone: StatusTone.warning,
                          actionLabel: 'Retry Sync',
                          onAction: () =>
                              _controller?.reconcileAndRetryPending(),
                        ),
                      ),

                    if (st.monitoringPausedReason != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.sm,
                          AppSpacing.lg,
                          0,
                        ),
                        child: InfoBanner(
                          title: 'Monitoring Recovery Needed',
                          message: st.monitoringPausedReason!,
                          tone: StatusTone.warning,
                          actionLabel: 'Retry Check',
                          onAction: () => _controller?.onAppResumed(),
                        ),
                      ),

                    // Scrollable non-copyable question body + options
                    Expanded(
                      child: SelectionContainer.disabled(
                        child: ListView(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          children: <Widget>[
                            Text(
                              q.section,
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              q.prompt,
                              key: const ValueKey<String>(
                                'exam_question_prompt',
                              ),
                              style: theme.textTheme.titleLarge,
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            ...q.shuffledOptions.map((opt) {
                              final selected = st.selectedOptionId == opt.id;
                              return Card(
                                margin: const EdgeInsets.only(
                                  bottom: AppSpacing.sm,
                                ),
                                color: selected
                                    ? theme.colorScheme.primaryContainer
                                    : null,
                                child: InkWell(
                                  key: ValueKey<String>('option_${opt.id}'),
                                  borderRadius: BorderRadius.circular(
                                    AppSpacing.cardRadius,
                                  ),
                                  onTap: st.inputEnabled
                                      ? () => _controller?.selectOption(opt.id)
                                      : null,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: AppSpacing.minTapTarget,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(
                                        AppSpacing.md,
                                      ),
                                      child: Row(
                                        children: <Widget>[
                                          Icon(
                                            selected
                                                ? Icons.radio_button_checked
                                                : Icons.radio_button_unchecked,
                                            color: selected
                                                ? theme.colorScheme.primary
                                                : theme.colorScheme.outline,
                                          ),
                                          const SizedBox(width: AppSpacing.md),
                                          Expanded(
                                            child: Text(
                                              opt.text,
                                              style: theme.textTheme.bodyLarge,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),

                    // Primary bottom action bar
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: SizedBox(
                        width: double.infinity,
                        child: AppPrimaryButton(
                          key: const ValueKey<String>(
                            'exam_next_or_submit_btn',
                          ),
                          label: q.position >= q.totalQuestions
                              ? 'Submit Assessment'
                              : 'Next Question',
                          busy: st.inFlightAdvance,
                          onPressed: st.inputEnabled
                              ? () => _onPrimaryAction(q)
                              : null,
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
