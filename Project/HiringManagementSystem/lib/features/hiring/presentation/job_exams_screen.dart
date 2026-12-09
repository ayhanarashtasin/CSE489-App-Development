import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';

final jobExamsProvider = FutureProvider.autoDispose
    .family<List<AssessmentSummary>, String>((ref, jobId) async {
      final api = await ref.watch(hiringApiProvider.future);
      return api.listAssessments(jobId);
    }, retry: (_, _) => null);

/// Lists a job's exams. HR managers can create new multiple-choice exams.
class JobExamsScreen extends ConsumerWidget {
  const JobExamsScreen({required this.job, required this.canCreate, super.key});

  final Job job;
  final bool canCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(jobExamsProvider(job.jobId));
    return Scaffold(
      appBar: AppBar(title: Text('Exams · ${job.title}')),
      body: SafeArea(
        child: AsyncStateView<List<AssessmentSummary>>(
          isLoading: exams.isLoading,
          data: exams.asData?.value,
          errorMessage: exams.hasError
              ? (exams.error is AppFailure
                    ? (exams.error! as AppFailure).message
                    : 'Could not load exams.')
              : null,
          onRetry: () => ref.invalidate(jobExamsProvider(job.jobId)),
          isEmpty: (items) => items.isEmpty,
          emptyTitle: 'No exams yet',
          emptySubtitle: canCreate
              ? 'Create a multiple-choice exam to invite shortlisted candidates.'
              : 'Your HR manager creates exams for this job.',
          builder: (context, items) => ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) {
              final exam = items[index];
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.quiz_outlined),
                  title: Text(exam.title),
                  subtitle: Text(
                    '${exam.questionCount} questions · ${exam.totalPoints} points · '
                    '${exam.durationMinutes} min · pass at ${exam.passPercent}%',
                  ),
                ),
              );
            },
          ),
        ),
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => ExamBuilderScreen(job: job),
                  ),
                );
                if (created == true) {
                  ref.invalidate(jobExamsProvider(job.jobId));
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('New exam'),
            )
          : null,
    );
  }
}

class _QuestionDraft {
  _QuestionDraft()
    : prompt = TextEditingController(),
      options = [TextEditingController(), TextEditingController()],
      points = TextEditingController(text: '1');

  final TextEditingController prompt;
  final List<TextEditingController> options;
  final TextEditingController points;
  int correct = 0;

  void dispose() {
    prompt.dispose();
    points.dispose();
    for (final option in options) {
      option.dispose();
    }
  }

  QuestionInput toInput() => QuestionInput(
    prompt: prompt.text.trim(),
    options: options.map((o) => o.text.trim()).toList(),
    correctIndex: correct,
    points: int.tryParse(points.text.trim()) ?? 1,
  );
}

class ExamBuilderScreen extends ConsumerStatefulWidget {
  const ExamBuilderScreen({required this.job, super.key});

  final Job job;

  @override
  ConsumerState<ExamBuilderScreen> createState() => _ExamBuilderScreenState();
}

class _ExamBuilderScreenState extends ConsumerState<ExamBuilderScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: '${widget.job.title} exam');
  final _instructions = TextEditingController(
    text:
        'Answer every question. Your answers are saved as you go and the exam '
        'submits automatically when time runs out.',
  );
  final _duration = TextEditingController(text: '30');
  final _pass = TextEditingController(text: '60');
  final _questions = <_QuestionDraft>[_QuestionDraft()];
  late final String _requestId = ref.read(idGeneratorProvider).nextRequestId();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _instructions.dispose();
    _duration.dispose();
    _pass.dispose();
    for (final question in _questions) {
      question.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.createAssessment(
        jobId: widget.job.jobId,
        title: _title.text.trim(),
        instructions: _instructions.text.trim(),
        durationMinutes: int.parse(_duration.text.trim()),
        passPercent: int.parse(_pass.text.trim()),
        questions: _questions.map((q) => q.toInput()).toList(),
        requestId: _requestId,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AppFailure
              ? error.message
              : 'Could not save the exam. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _range(String? value, int min, int max, String label) {
    final number = int.tryParse(value?.trim() ?? '');
    return number == null || number < min || number > max
        ? '$label must be $min-$max.'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('New exam'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Exam title'),
                validator: (value) {
                  final length = value?.trim().length ?? 0;
                  return length < 3 || length > 120
                      ? 'Use 3-120 characters.'
                      : null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _instructions,
                decoration: const InputDecoration(
                  labelText: 'Instructions for candidates',
                  alignLabelWithHint: true,
                ),
                minLines: 2,
                maxLines: 5,
                maxLength: 5000,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _duration,
                      decoration: const InputDecoration(
                        labelText: 'Duration',
                        suffixText: 'min',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => _range(v, 5, 120, 'Duration'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: TextFormField(
                      controller: _pass,
                      decoration: const InputDecoration(
                        labelText: 'Pass mark',
                        suffixText: '%',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => _range(v, 0, 100, 'Pass mark'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              Text('Questions', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              for (final (index, question) in _questions.indexed)
                _questionCard(index, question),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _questions.length >= 100
                    ? null
                    : () => setState(() => _questions.add(_QuestionDraft())),
                icon: const Icon(Icons.add),
                label: const Text('Add question'),
              ),
              if (_error case final message?) ...[
                const SizedBox(height: AppSpacing.md),
                Text(message, style: TextStyle(color: theme.colorScheme.error)),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save exam'),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Exams cannot be edited after saving, so every invited candidate '
                'takes the same version.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _questionCard(int index, _QuestionDraft question) => Card(
    margin: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Question ${index + 1}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              SizedBox(
                width: 88,
                child: TextFormField(
                  controller: question.points,
                  decoration: const InputDecoration(labelText: 'Points'),
                  keyboardType: TextInputType.number,
                  validator: (v) => _range(v, 1, 100, 'Points'),
                ),
              ),
              if (_questions.length > 1)
                IconButton(
                  tooltip: 'Remove question ${index + 1}',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => setState(() {
                    _questions.removeAt(index).dispose();
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextFormField(
            controller: question.prompt,
            decoration: const InputDecoration(labelText: 'Question'),
            minLines: 1,
            maxLines: 4,
            validator: (value) =>
                (value?.trim().length ?? 0) < 3 ? 'Write the question.' : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Options (select the correct answer)',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          RadioGroup<int>(
            groupValue: question.correct,
            onChanged: (value) => setState(() => question.correct = value ?? 0),
            child: Column(
              children: [
                for (final (optionIndex, option) in question.options.indexed)
                  Row(
                    children: [
                      Radio<int>(value: optionIndex),
                      Expanded(
                        child: TextFormField(
                          controller: option,
                          decoration: InputDecoration(
                            labelText: 'Option ${optionIndex + 1}',
                          ),
                          validator: (value) => (value?.trim().isEmpty ?? true)
                              ? 'Fill in this option.'
                              : null,
                        ),
                      ),
                      if (question.options.length > 2)
                        IconButton(
                          tooltip: 'Remove option ${optionIndex + 1}',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            question.options.removeAt(optionIndex).dispose();
                            if (question.correct >= question.options.length) {
                              question.correct = 0;
                            }
                          }),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (question.options.length < 6)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(
                  () => question.options.add(TextEditingController()),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add option'),
              ),
            ),
        ],
      ),
    ),
  );
}
