import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/native/native_secure_exam_port.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';
import 'public_jobs_screen.dart' show formatDateTime;

final myExamsProvider = FutureProvider.autoDispose<List<MyExam>>((ref) async {
  final api = await ref.watch(hiringApiProvider.future);
  return api.listMyExams();
}, retry: (_, _) => null);

String _errorText(Object? error) => error is AppFailure
    ? error.message
    : 'Something went wrong. Check your connection and try again.';

/// Candidate's invitations, exam status and released results.
class MyExamsView extends ConsumerWidget {
  const MyExamsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(myExamsProvider);
    return AsyncStateView<List<MyExam>>(
      isLoading: exams.isLoading,
      data: exams.asData?.value,
      errorMessage: exams.hasError ? _errorText(exams.error) : null,
      onRetry: () => ref.invalidate(myExamsProvider),
      isEmpty: (items) => items.isEmpty,
      emptyTitle: 'No exam invitations',
      emptySubtitle: 'Exams you are invited to appear here.',
      emptyActionLabel: 'Refresh',
      onEmptyAction: () => ref.invalidate(myExamsProvider),
      builder: (context, items) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(myExamsProvider),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.lg),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) => _ExamCard(exam: items[index]),
        ),
      ),
    );
  }
}

class _ExamCard extends ConsumerWidget {
  const _ExamCard({required this.exam});

  final MyExam exam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.read(clockProvider).nowUtc();
    final (label, tone) = switch (exam) {
      MyExam(resultReleased: true, passed: true) => (
        'Passed',
        StatusTone.success,
      ),
      MyExam(resultReleased: true) => ('Result available', StatusTone.info),
      MyExam(isFinished: true) => ('Submitted', StatusTone.success),
      MyExam(isInProgress: true) => ('In progress', StatusTone.warning),
      _ when !exam.canStart(now) => ('Closed', StatusTone.neutral),
      _ => ('Ready to start', StatusTone.info),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(exam.assessmentTitle, style: theme.textTheme.titleMedium),
            Text('${exam.jobTitle} · ${exam.organizationName}'),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                StatusChip(label: label, tone: tone),
                StatusChip(
                  label:
                      '${exam.questionCount} questions · ${exam.durationMinutes} min',
                  tone: StatusTone.neutral,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (!exam.isFinished)
              Text('Complete before ${formatDateTime(context, exam.closesAt)}'),
            if (exam.resultReleased && exam.maxUnits != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Score: ${exam.earnedUnits} / ${exam.maxUnits} '
                '(${(exam.earnedUnits! * 100 / exam.maxUnits!).round()}%)',
                style: theme.textTheme.titleSmall,
              ),
            ] else if (exam.isFinished) ...[
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Your answers were received. The recruiter will share your result.',
              ),
            ],
            if (exam.canStart(now)) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ExamIntroScreen(exam: exam),
                    ),
                  );
                  ref.invalidate(myExamsProvider);
                },
                child: Text(exam.isInProgress ? 'Continue exam' : 'Start exam'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ExamIntroScreen extends ConsumerStatefulWidget {
  const ExamIntroScreen({required this.exam, super.key});

  final MyExam exam;

  @override
  ConsumerState<ExamIntroScreen> createState() => _ExamIntroScreenState();
}

class _ExamIntroScreenState extends ConsumerState<ExamIntroScreen> {
  bool _starting = false;
  bool _agreed = false;
  String? _error;

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      final session = await api.startExam(widget.exam.invitationId);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => ExamScreen(session: session)),
      );
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exam = widget.exam;
    final resuming = exam.isInProgress;
    return Scaffold(
      appBar: AppBar(title: Text(exam.assessmentTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Text(exam.assessmentTitle, style: theme.textTheme.headlineSmall),
            Text('${exam.jobTitle} · ${exam.organizationName}'),
            const SizedBox(height: AppSpacing.lg),
            _fact(
              Icons.help_outline,
              '${exam.questionCount} multiple-choice questions',
            ),
            _fact(Icons.timer_outlined, '${exam.durationMinutes} minutes'),
            _fact(
              Icons.event_outlined,
              'Closes ${formatDateTime(context, exam.closesAt)}',
            ),
            if (exam.instructions.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Instructions', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(exam.instructions),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('Before you start', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              '• The timer starts when you press Start and keeps running if you leave the app.\n'
              '• Each answer is saved as soon as you choose it.\n'
              '• When time runs out, your saved answers are submitted automatically.\n'
              '• Screenshots and screen recording are blocked during the exam.\n'
              '• Your result is shared when the recruiter releases it.',
            ),
            if (!resuming) ...[
              const SizedBox(height: AppSpacing.md),
              CheckboxListTile(
                value: _agreed,
                onChanged: _starting
                    ? null
                    : (value) => setState(() => _agreed = value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('I understand and I am ready to start.'),
              ),
            ],
            if (_error case final message?) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(message, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FilledButton(
            onPressed: _starting || (!resuming && !_agreed) ? null : _start,
            child: Text(
              _starting
                  ? 'Opening…'
                  : resuming
                  ? 'Continue exam'
                  : 'Start exam',
            ),
          ),
        ),
      ),
    );
  }

  Widget _fact(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class ExamScreen extends ConsumerStatefulWidget {
  const ExamScreen({required this.session, super.key});

  final ExamSession session;

  @override
  ConsumerState<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends ConsumerState<ExamScreen> {
  final _secure = NativeSecureExamPort();
  late final Map<String, String> _answers = {...widget.session.answers};
  final _saving = <String>{};
  final _failed = <String>{};
  late final Duration _clockOffset = widget.session.serverNow.difference(
    ref.read(clockProvider).nowUtc(),
  );
  Timer? _ticker;
  Duration _remaining = Duration.zero;
  int _index = 0;
  bool _submitting = false;

  List<ExamQuestion> get _questions => widget.session.questions;

  @override
  void initState() {
    super.initState();
    _secure
        .setSecureWindow(enabled: true, sessionId: widget.session.attemptId)
        .ignore();
    _tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _secure
        .setSecureWindow(enabled: false, sessionId: widget.session.attemptId)
        .ignore();
    super.dispose();
  }

  void _tick() {
    final now = ref.read(clockProvider).nowUtc().add(_clockOffset);
    final remaining = widget.session.deadlineAt.difference(now);
    if (!mounted) return;
    setState(
      () => _remaining = remaining.isNegative ? Duration.zero : remaining,
    );
    if (remaining <= Duration.zero && !_submitting) {
      _ticker?.cancel();
      _submit(timeUp: true);
    }
  }

  Future<void> _choose(ExamQuestion question, String optionId) async {
    if (_submitting) return;
    final previous = _answers[question.questionId];
    setState(() {
      _answers[question.questionId] = optionId;
      _saving.add(question.questionId);
      _failed.remove(question.questionId);
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.saveAnswer(
        widget.session.attemptId,
        question.questionId,
        optionId,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failed.add(question.questionId);
        if (error is AppFailure && error.code == FailureCode.conflict) {
          if (previous == null) {
            _answers.remove(question.questionId);
          } else {
            _answers[question.questionId] = previous;
          }
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Answer not saved. ${_errorText(error)}')),
      );
      if (error is AppFailure && error.code == FailureCode.conflict) {
        _finish(null, message: error.message);
      }
    } finally {
      if (mounted) setState(() => _saving.remove(question.questionId));
    }
  }

  Future<void> _confirmSubmit() async {
    final unanswered = _questions.length - _answers.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit exam?'),
        content: Text(
          unanswered == 0
              ? 'You answered all ${_questions.length} questions.'
              : '$unanswered of ${_questions.length} questions are unanswered. '
                    'You cannot change answers after submitting.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep working'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _submit();
  }

  Future<void> _submit({bool timeUp = false}) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final api = await ref.read(hiringApiProvider.future);
        final receipt = await api.submitExam(widget.session.attemptId);
        if (mounted) _finish(receipt, timeUp: timeUp);
        return;
      } catch (error) {
        if (error is AppFailure && error.code != FailureCode.network) break;
        await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
      }
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not reach the server. Your saved answers are safe; try Submit again.',
        ),
      ),
    );
  }

  void _finish(ExamReceipt? receipt, {bool timeUp = false, String? message}) {
    _ticker?.cancel();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => _ExamDoneScreen(
          receipt: receipt,
          message:
              message ??
              (timeUp
                  ? 'Time is up. Your saved answers were submitted.'
                  : 'Your answers were submitted.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.session.title)),
        body: const Center(child: Text('This exam has no questions.')),
      );
    }
    final question = _questions[_index];
    final minutes = _remaining.inMinutes;
    final seconds = _remaining.inSeconds % 60;
    final low = _remaining < const Duration(minutes: 1);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Use Submit when you finish. The timer keeps running.',
            ),
          ),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(widget.session.title),
          actions: [
            Semantics(
              liveRegion: low,
              label: 'Time left $minutes minutes $seconds seconds',
              child: Chip(
                avatar: Icon(
                  Icons.timer_outlined,
                  size: 18,
                  color: low ? theme.colorScheme.error : null,
                ),
                label: Text(
                  '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: low ? theme.colorScheme.error : null,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              LinearProgressIndicator(
                value: _answers.length / _questions.length,
                semanticsLabel:
                    'Answered ${_answers.length} of ${_questions.length}',
                semanticsValue:
                    '${(_answers.length * 100 / _questions.length).round()}',
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  children: [
                    Text(
                      'Question ${_index + 1} of ${_questions.length} · '
                      '${question.points} point${question.points == 1 ? '' : 's'}',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(question.prompt, style: theme.textTheme.titleLarge),
                    const SizedBox(height: AppSpacing.lg),
                    RadioGroup<String>(
                      groupValue: _answers[question.questionId],
                      onChanged: (value) {
                        if (value != null) _choose(question, value);
                      },
                      child: Column(
                        children: [
                          for (final option in question.options)
                            Card(
                              child: RadioListTile<String>(
                                value: option.id,
                                enabled: !_submitting,
                                title: Text(option.text),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (_saving.contains(question.questionId))
                      const Text('Saving…')
                    else if (_failed.contains(question.questionId))
                      Text(
                        'Not saved. Choose the answer again.',
                        style: TextStyle(color: theme.colorScheme.error),
                      )
                    else if (_answers.containsKey(question.questionId))
                      const Text('Saved'),
                    const SizedBox(height: AppSpacing.xl),
                    Text('Questions', style: theme.textTheme.labelLarge),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final (i, q) in _questions.indexed)
                          ChoiceChip(
                            label: Text('${i + 1}'),
                            selected: i == _index,
                            avatar: _answers.containsKey(q.questionId)
                                ? const Icon(Icons.check, size: 16)
                                : null,
                            tooltip: _answers.containsKey(q.questionId)
                                ? 'Question ${i + 1}, answered'
                                : 'Question ${i + 1}, not answered',
                            onSelected: (_) => setState(() => _index = i),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    OutlinedButton(
                      onPressed: _index == 0
                          ? null
                          : () => setState(() => _index--),
                      child: const Text('Previous'),
                    ),
                    const Spacer(),
                    if (_index < _questions.length - 1)
                      FilledButton(
                        onPressed: () => setState(() => _index++),
                        child: const Text('Next'),
                      )
                    else
                      FilledButton(
                        onPressed: _submitting || _saving.isNotEmpty
                            ? null
                            : _confirmSubmit,
                        child: Text(
                          _submitting ? 'Submitting…' : 'Submit exam',
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExamDoneScreen extends StatelessWidget {
  const _ExamDoneScreen({required this.receipt, required this.message});

  final ExamReceipt? receipt;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Exam finished')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Icon(Icons.task_alt, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            if (receipt case final r?) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'You answered ${r.answered} of ${r.total} questions.',
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            const Text(
              'The recruiter will share your result in the app when it is ready.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Back to my exams'),
            ),
          ],
        ),
      ),
    );
  }
}
