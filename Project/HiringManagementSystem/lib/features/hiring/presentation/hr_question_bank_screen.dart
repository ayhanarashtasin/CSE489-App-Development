import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';

/// Connected Organization Question Bank browser & picker (inspired by
/// D:\cuet_Hackathon MakeContestQuestionChooseQBank.jsx).
///
/// When [pickerMode] is true, returns selected `List<BankQuestion>` on confirm.
class HrConnectedQuestionBankScreen extends ConsumerStatefulWidget {
  const HrConnectedQuestionBankScreen({
    required this.job,
    this.pickerMode = false,
    this.alreadySelectedIds = const <String>{},
    super.key,
  });

  final Job job;
  final bool pickerMode;
  final Set<String> alreadySelectedIds;

  @override
  ConsumerState<HrConnectedQuestionBankScreen> createState() =>
      _HrConnectedQuestionBankScreenState();
}

class _HrConnectedQuestionBankScreenState
    extends ConsumerState<HrConnectedQuestionBankScreen> {
  final _searchCtrl = TextEditingController();
  late final Set<String> _selectedIds = {...widget.alreadySelectedIds};
  String _difficulty = '';
  bool _loading = true;
  String? _error;
  List<BankQuestion> _items = const [];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      final rows = await api.listQuestionBank(
        widget.job.jobId,
        search: _searchCtrl.text.trim().isEmpty
            ? null
            : _searchCtrl.text.trim(),
        difficulty: _difficulty.isEmpty ? null : _difficulty,
      );
      if (!mounted) return;
      setState(() {
        _items = rows;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is AppFailure
            ? error.message
            : 'Could not load question bank.';
      });
    }
  }

  Future<void> _addBankQuestion() async {
    final result = await showDialog<QuestionInput>(
      context: context,
      builder: (_) => const _AddBankQuestionDialog(),
    );
    if (result == null || !mounted) return;
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.saveBankQuestion(jobId: widget.job.jobId, question: result);
      if (mounted) await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is AppFailure
                ? error.message
                : 'Could not save bank question.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pickerMode ? 'Pick from Question Bank' : 'Question Bank',
        ),
        actions: [
          IconButton(
            tooltip: 'Add question to bank',
            icon: const Icon(Icons.add),
            onPressed: _addBankQuestion,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search topic or prompt…',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchCtrl.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _load();
                                },
                              ),
                      ),
                      onSubmitted: (_) => _load(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  DropdownButton<String>(
                    value: _difficulty,
                    items: const [
                      DropdownMenuItem(value: '', child: Text('All')),
                      DropdownMenuItem(value: 'easy', child: Text('Easy')),
                      DropdownMenuItem(value: 'medium', child: Text('Medium')),
                      DropdownMenuItem(value: 'hard', child: Text('Hard')),
                    ],
                    onChanged: (v) {
                      setState(() => _difficulty = v ?? '');
                      _load();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: AsyncStateView<List<BankQuestion>>(
                isLoading: _loading,
                data: _items,
                errorMessage: _error,
                onRetry: _load,
                isEmpty: (rows) => rows.isEmpty,
                emptyTitle: 'No saved questions yet',
                emptySubtitle: 'Add questions here or save an exam—every question is automatically stored in your company Question Bank for reuse.',
                emptyActionLabel: 'Add question',
                onEmptyAction: _addBankQuestion,
                builder: (context, rows) => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.sm,
                    AppSpacing.lg,
                    96,
                  ),
                  itemCount: rows.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final q = rows[index];
                    final selected = _selectedIds.contains(q.questionId);
                    return Card(
                      child: ListTile(
                        leading: widget.pickerMode
                            ? Checkbox(
                                value: selected,
                                onChanged: (_) => setState(() {
                                  if (!_selectedIds.remove(q.questionId)) {
                                    _selectedIds.add(q.questionId);
                                  }
                                }),
                              )
                            : const Icon(Icons.help_outline),
                        title: Text(
                          q.prompt,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              StatusChip(
                                label: q.section,
                                tone: StatusTone.neutral,
                              ),
                              StatusChip(
                                label: q.difficulty,
                                tone: StatusTone.info,
                              ),
                              StatusChip(
                                label:
                                    '${q.options.length} opts · ${q.points} pt',
                                tone: StatusTone.neutral,
                              ),
                            ],
                          ),
                        ),
                        onTap: widget.pickerMode
                            ? () => setState(() {
                                if (!_selectedIds.remove(q.questionId)) {
                                  _selectedIds.add(q.questionId);
                                }
                              })
                            : null,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: widget.pickerMode
          ? FloatingActionButton.extended(
              onPressed: () {
                final picked = _items
                    .where((q) => _selectedIds.contains(q.questionId))
                    .toList();
                Navigator.pop(context, picked);
              },
              icon: const Icon(Icons.check),
              label: Text('Use selected (${_selectedIds.length})'),
            )
          : null,
    );
  }
}

class _AddBankQuestionDialog extends StatefulWidget {
  const _AddBankQuestionDialog();

  @override
  State<_AddBankQuestionDialog> createState() => _AddBankQuestionDialogState();
}

class _AddBankQuestionDialogState extends State<_AddBankQuestionDialog> {
  final _prompt = TextEditingController();
  final _section = TextEditingController(text: 'General');
  final _points = TextEditingController(text: '1');
  final _options = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  String _difficulty = 'medium';
  int _correct = 0;
  String? _error;

  @override
  void dispose() {
    _prompt.dispose();
    _section.dispose();
    _points.dispose();
    for (final c in _options) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    final filled = _options
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final qText = _prompt.text.trim();
    if (qText.length < 3 || filled.length < 2) {
      setState(() => _error = 'Write a question and at least 2 options.');
      return;
    }
    final sec = _section.text.trim();
    Navigator.pop(
      context,
      QuestionInput(
        prompt: qText,
        options: filled,
        correctIndex: _correct.clamp(0, filled.length - 1),
        points: (int.tryParse(_points.text.trim()) ?? 1).clamp(1, 100),
        section: sec.isEmpty ? 'General' : sec,
        difficulty: _difficulty,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Add question to bank'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _prompt,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Question'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _section,
                    decoration: const InputDecoration(
                      labelText: 'Topic / section',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                SizedBox(
                  width: 76,
                  child: TextField(
                    controller: _points,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Pts'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: _difficulty,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Difficulty'),
              items: const [
                DropdownMenuItem(
                  value: 'easy',
                  child: Text('Easy', overflow: TextOverflow.ellipsis),
                ),
                DropdownMenuItem(
                  value: 'medium',
                  child: Text('Medium', overflow: TextOverflow.ellipsis),
                ),
                DropdownMenuItem(
                  value: 'hard',
                  child: Text('Hard', overflow: TextOverflow.ellipsis),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _difficulty = v);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            const Text('Options (tap radio for the right answer):'),
            RadioGroup<int>(
              groupValue: _correct,
              onChanged: (v) => setState(() => _correct = v ?? 0),
              child: Column(
                children: [
                  for (final (i, ctrl) in _options.indexed)
                    Row(
                      children: [
                        Radio<int>(value: i),
                        Expanded(
                          child: TextField(
                            controller: ctrl,
                            decoration: InputDecoration(
                              labelText:
                                  'Option ${String.fromCharCode(65 + i)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (_error case final msg?) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                msg,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Save')),
    ],
  );
}
