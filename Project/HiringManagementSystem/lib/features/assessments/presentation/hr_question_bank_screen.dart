import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/assessment_models.dart';
import '../../auth/application/session_controller.dart';

/// H10 HR-Only Question Bank & Editor (answer keys never exposed to candidate routes).
class HrQuestionBankScreen extends ConsumerStatefulWidget {
  const HrQuestionBankScreen({super.key});

  @override
  ConsumerState<HrQuestionBankScreen> createState() =>
      _HrQuestionBankScreenState();
}

class _HrQuestionBankScreenState extends ConsumerState<HrQuestionBankScreen> {
  AssessmentMode? _filter;
  bool _loading = true;
  String? _error;
  List<QuestionDraft> _questions = const <QuestionDraft>[];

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
        .read(assessmentRepositoryProvider)
        .listQuestions(session, category: _filter);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (res is Success<List<QuestionDraft>>) {
        _questions = res.value;
      } else if (res is Failure<List<QuestionDraft>>) {
        _error = res.failure.message;
      }
    });
  }

  Future<void> _openEditor([QuestionDraft? existing]) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;

    final promptCtrl = TextEditingController(text: existing?.prompt ?? '');
    final sectionCtrl = TextEditingController(text: existing?.section ?? 'DSA');
    final optACtrl = TextEditingController(
      text: existing != null && existing.options.isNotEmpty
          ? existing.options[0].text
          : '',
    );
    final optBCtrl = TextEditingController(
      text: existing != null && existing.options.length > 1
          ? existing.options[1].text
          : '',
    );
    final optCCtrl = TextEditingController(
      text: existing != null && existing.options.length > 2
          ? existing.options[2].text
          : '',
    );
    final optDCtrl = TextEditingController(
      text: existing != null && existing.options.length > 3
          ? existing.options[3].text
          : '',
    );
    var mode = existing?.category ?? AssessmentMode.technical;
    var difficulty = existing?.difficulty ?? QuestionDifficulty.medium;
    var correctId = existing?.correctOptionId ?? 'o1';
    final pointsCtrl = TextEditingController(
      text: '${existing?.pointsUnits ?? 100}',
    );
    final penaltyCtrl = TextEditingController(
      text: '${existing?.penaltyUnits ?? 25}',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'New MCQ Question' : 'Edit Question'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                DropdownButtonFormField<AssessmentMode>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: AssessmentMode.values
                      .map(
                        (m) => DropdownMenuItem<AssessmentMode>(
                          value: m,
                          child: Text(m.name),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => mode = v);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: sectionCtrl,
                  decoration: const InputDecoration(labelText: 'Section'),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<QuestionDifficulty>(
                  initialValue: difficulty,
                  decoration: const InputDecoration(labelText: 'Difficulty'),
                  items: QuestionDifficulty.values
                      .map(
                        (d) => DropdownMenuItem<QuestionDifficulty>(
                          value: d,
                          child: Text(d.name),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => difficulty = v);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: promptCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Prompt'),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: optACtrl,
                  decoration: const InputDecoration(labelText: 'Option o1'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: optBCtrl,
                  decoration: const InputDecoration(labelText: 'Option o2'),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: optCCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Option o3 (optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                TextField(
                  controller: optDCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Option o4 (optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                DropdownButtonFormField<String>(
                  initialValue: correctId,
                  decoration: const InputDecoration(
                    labelText: 'Correct Option (HR only)',
                  ),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'o1', child: Text('o1')),
                    DropdownMenuItem<String>(value: 'o2', child: Text('o2')),
                    DropdownMenuItem<String>(value: 'o3', child: Text('o3')),
                    DropdownMenuItem<String>(value: 'o4', child: Text('o4')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => correctId = v);
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: pointsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Points (hundredths)',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextField(
                        controller: penaltyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Penalty'),
                      ),
                    ),
                  ],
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
              onPressed: () async {
                final opts = <QuestionOption>[
                  if (optACtrl.text.trim().isNotEmpty)
                    QuestionOption(id: 'o1', text: optACtrl.text.trim()),
                  if (optBCtrl.text.trim().isNotEmpty)
                    QuestionOption(id: 'o2', text: optBCtrl.text.trim()),
                  if (optCCtrl.text.trim().isNotEmpty)
                    QuestionOption(id: 'o3', text: optCCtrl.text.trim()),
                  if (optDCtrl.text.trim().isNotEmpty)
                    QuestionOption(id: 'o4', text: optDCtrl.text.trim()),
                ];
                final draft = QuestionDraft(
                  questionId: existing?.questionId ?? '',
                  category: mode,
                  section: sectionCtrl.text.trim(),
                  difficulty: difficulty,
                  prompt: promptCtrl.text.trim(),
                  options: opts,
                  correctOptionId: correctId,
                  pointsUnits: int.tryParse(pointsCtrl.text.trim()) ?? 100,
                  penaltyUnits: int.tryParse(penaltyCtrl.text.trim()) ?? 0,
                  timeLimitMs: 45000,
                );
                final res = await ref
                    .read(assessmentRepositoryProvider)
                    .saveQuestion(
                      session,
                      draft,
                      requestId: ref.read(idGeneratorProvider).nextRequestId(),
                    );
                if (!ctx.mounted) return;
                if (res is Success<QuestionDraft>) {
                  Navigator.of(ctx).pop(true);
                } else if (res is Failure<QuestionDraft>) {
                  ScaffoldMessenger.of(
                    ctx,
                  ).showSnackBar(SnackBar(content: Text(res.failure.message)));
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    promptCtrl.dispose();
    sectionCtrl.dispose();
    optACtrl.dispose();
    optBCtrl.dispose();
    optCCtrl.dispose();
    optDCtrl.dispose();
    pointsCtrl.dispose();
    penaltyCtrl.dispose();

    if (saved == true && mounted) {
      ref.read(dataRevisionProvider.notifier).bump();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canWrite =
        ref
            .watch(sessionControllerProvider)
            .session
            ?.hasPermission('assessments:write') ??
        false;

    return Scaffold(
      appBar: AppBar(title: const Text('Question Bank (HR Only)')),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add),
              label: const Text('Add question'),
            )
          : null,
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SegmentedButton<AssessmentMode?>(
              segments: const <ButtonSegment<AssessmentMode?>>[
                ButtonSegment<AssessmentMode?>(value: null, label: Text('All')),
                ButtonSegment<AssessmentMode?>(
                  value: AssessmentMode.technical,
                  label: Text('Technical'),
                ),
                ButtonSegment<AssessmentMode?>(
                  value: AssessmentMode.business,
                  label: Text('Business'),
                ),
              ],
              selected: <AssessmentMode?>{_filter},
              onSelectionChanged: (s) {
                setState(() => _filter = s.first);
                _load();
              },
            ),
          ),
          Expanded(
            child: AsyncStateView<List<QuestionDraft>>(
              isLoading: _loading,
              data: _questions,
              errorMessage: _error,
              onRetry: _load,
              isEmpty: (l) => l.isEmpty,
              emptyTitle: 'No questions in bank',
              builder: (context, list) => ListView.separated(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  96,
                ),
                itemCount: list.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, idx) {
                  final q = list[idx];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(AppSpacing.md),
                      title: Text(q.prompt),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: 4,
                          children: <Widget>[
                            StatusChip(
                              label: '${q.category.name} / ${q.section}',
                              tone: StatusTone.info,
                            ),
                            StatusChip(
                              label: 'Key: ${q.correctOptionId}',
                              tone: StatusTone.success,
                            ),
                          ],
                        ),
                      ),
                      onTap: canWrite ? () => _openEditor(q) : null,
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
