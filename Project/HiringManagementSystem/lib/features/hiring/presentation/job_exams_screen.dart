import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';
import '../domain/mcq_csv_parser.dart';
import 'hr_question_bank_screen.dart';
import 'public_jobs_screen.dart' show formatDateTime;

final jobExamsProvider = FutureProvider.autoDispose
    .family<List<AssessmentSummary>, String>((ref, jobId) async {
      final api = await ref.watch(hiringApiProvider.future);
      return api.listAssessments(jobId);
    }, retry: (_, _) => null);

/// Lists a job's exams. HR managers can create new multiple-choice exams and
/// manage the company's reusable Question Bank.
class JobExamsScreen extends ConsumerWidget {
  const JobExamsScreen({required this.job, required this.canCreate, super.key});

  final Job job;
  final bool canCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(jobExamsProvider(job.jobId));
    return Scaffold(
      appBar: AppBar(
        title: Text('Exams · ${job.title}'),
        actions: [
          IconButton(
            tooltip: 'Question Bank',
            icon: const Icon(Icons.library_books_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => HrConnectedQuestionBankScreen(job: job),
              ),
            ),
          ),
        ],
      ),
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
              ? 'Create a proctored MCQ exam to invite shortlisted candidates.'
              : 'Your HR manager creates exams for this job.',
          builder: (context, items) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              96,
            ),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
            itemBuilder: (context, index) {
              final exam = items[index];
              final proc = exam.proctoringConfig;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.quiz_outlined),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              exam.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${exam.questionCount} questions · ${exam.totalPoints} points · '
                        '${exam.durationMinutes} min · pass at ${exam.passPercent}%'
                        '${exam.negativeMarkingUnits > 0 ? ' · -${exam.negativeMarkingUnits} penalty' : ''}',
                      ),
                      if (exam.opensAt != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Opens ${formatDateTime(context, exam.opensAt!)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          if (proc.cameraRequired)
                            const StatusChip(
                              label: 'AI Camera + Snapshots',
                              tone: StatusTone.info,
                              icon: Icons.videocam_outlined,
                            ),
                          if (proc.micRequired)
                            StatusChip(
                              label: proc.voiceTranscription
                                  ? 'Voice + Transcript'
                                  : 'Voice Activity',
                              tone: StatusTone.info,
                              icon: Icons.mic_none_outlined,
                            ),
                          if (proc.autoSubmitOnViolation)
                            StatusChip(
                              label: proc.maxAppSwitches == 0
                                  ? 'Instant auto-end on leave'
                                  : 'Auto-end after ${proc.maxAppSwitches} warnings',
                              tone: StatusTone.warning,
                              icon: Icons.shield_outlined,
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
  _QuestionDraft({
    String promptText = '',
    List<String>? optionTexts,
    int correctIndex = 0,
    int pointsValue = 1,
    String sectionText = 'General',
    this.difficulty = 'medium',
    String explanationText = '',
  }) : prompt = TextEditingController(text: promptText),
       options = (optionTexts != null && optionTexts.length >= 2)
           ? optionTexts.map((t) => TextEditingController(text: t)).toList()
           : [
               TextEditingController(),
               TextEditingController(),
               TextEditingController(),
               TextEditingController(),
             ],
       points = TextEditingController(text: '$pointsValue'),
       section = TextEditingController(text: sectionText),
       explanation = TextEditingController(text: explanationText),
       correct = correctIndex;

  final TextEditingController prompt;
  final List<TextEditingController> options;
  final TextEditingController points;
  final TextEditingController section;
  final TextEditingController explanation;
  String difficulty;
  int correct;

  void dispose() {
    prompt.dispose();
    points.dispose();
    section.dispose();
    explanation.dispose();
    for (final option in options) {
      option.dispose();
    }
  }

  QuestionInput toInput() => QuestionInput(
    prompt: prompt.text.trim(),
    options: options.map((o) => o.text.trim()).toList(),
    correctIndex: correct.clamp(0, options.length - 1),
    points: int.tryParse(points.text.trim()) ?? 1,
    section: section.text.trim().isEmpty ? 'General' : section.text.trim(),
    difficulty: difficulty,
    explanation: explanation.text.trim(),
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
        'Answer every question carefully. Your answers are saved automatically. '
        'Screenshots, copying, leaving the app, mobile phones, additional people, '
        'and unauthorized speech are monitored for HR verification.',
  );
  final _duration = TextEditingController(text: '30');
  final _pass = TextEditingController(text: '60');
  final _negativePenalty = TextEditingController(text: '0');
  final _questionSeconds = TextEditingController(text: '45');

  bool _scheduleContest = false;
  DateTime _opensAt = DateTime.now().add(const Duration(hours: 2));
  DateTime _closesAt = DateTime.now().add(const Duration(days: 3));
  ProctoringConfig _proctoring = const ProctoringConfig();

  final _bankSelected = <BankQuestion>[];
  final _questions = <_QuestionDraft>[_QuestionDraft()];
  late final String _requestId = ref.read(idGeneratorProvider).nextRequestId();
  bool _saving = false;
  bool _importing = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _instructions.dispose();
    _duration.dispose();
    _pass.dispose();
    _negativePenalty.dispose();
    _questionSeconds.dispose();
    for (final question in _questions) {
      question.dispose();
    }
    super.dispose();
  }

  int get _totalQuestionCount => _bankSelected.length + _questions.length;

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? initial.hour,
      time?.minute ?? initial.minute,
    );
  }

  Future<void> _pickFromQuestionBank() async {
    final picked = await Navigator.of(context).push<List<BankQuestion>>(
      MaterialPageRoute(
        builder: (_) => HrConnectedQuestionBankScreen(
          job: widget.job,
          pickerMode: true,
          alreadySelectedIds: _bankSelected.map((q) => q.questionId).toSet(),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _bankSelected
        ..clear()
        ..addAll(picked);
      if (_bankSelected.isNotEmpty &&
          _questions.length == 1 &&
          _questions.first.prompt.text.trim().isEmpty) {
        _questions.removeLast().dispose();
      }
    });
  }

  Future<Uint8List> _readByteStream(
    Stream<List<int>> stream, {
    required int maxBytes,
    required String limitLabel,
  }) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      builder.add(chunk);
      if (builder.length > maxBytes) {
        throw FormatException('File exceeds the $limitLabel size limit.');
      }
    }
    return builder.takeBytes();
  }

  Future<void> _importBulkFile() async {
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      // Use FileType.any because Android's system file picker often hides .csv/.json
      // files when custom MIME filters are enforced on Downloads.
      final picked = await FilePicker.pickFile(type: FileType.any);
      if (picked == null) return;
      final lowerName = picked.name.toLowerCase();
      if (lowerName.contains('.') &&
          !lowerName.endsWith('.csv') &&
          !lowerName.endsWith('.json') &&
          !lowerName.endsWith('.txt')) {
        throw const FormatException('Choose a .csv, .json, or .txt MCQ file.');
      }
      final bytes = await _readByteStream(
        picked.readAsByteStream(),
        maxBytes: 2 * 1024 * 1024,
        limitLabel: '2 MB',
      );
      final parsed = McqBulkParser.parse(
        utf8.decode(bytes, allowMalformed: true),
      );
      if (!mounted) return;
      _appendDrafts(parsed);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Imported ${parsed.length} MCQ question(s) — ready to save.',
          ),
        ),
      );
    } on FormatException catch (err) {
      if (mounted) setState(() => _error = err.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not import that file. Check its format.',
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _extractFromPhotoOrText() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Extract MCQs from a photo / screenshot'),
              subtitle: const Text(
                'Upload a question sheet image (JPEG/PNG <= 4 MB); AI drafts editable MCQs.',
              ),
              onTap: () => Navigator.pop(ctx, 'image'),
            ),
            ListTile(
              leading: const Icon(Icons.notes_outlined),
              title: const Text('Extract MCQs from pasted text'),
              subtitle: const Text(
                'Paste raw exam questions and options; AI structures them into MCQ cards.',
              ),
              onTap: () => Navigator.pop(ctx, 'text'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice == 'image') {
      final picked = await FilePicker.pickFile(type: FileType.image);
      if (picked == null || !mounted) return;
      final lowerName = picked.name.toLowerCase();
      final mime = lowerName.endsWith('.png')
          ? 'image/png'
          : lowerName.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
      setState(() {
        _importing = true;
        _error = null;
      });
      try {
        final bytes = await _readByteStream(
          picked.readAsByteStream(),
          maxBytes: 4 * 1024 * 1024,
          limitLabel: '4 MB',
        );
        final api = await ref.read(hiringApiProvider.future);
        final drafts = await api.extractMcqQuestions(
          imageBytes: bytes,
          mimeType: mime,
        );
        if (!mounted) return;
        _appendDrafts(drafts);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Extracted ${drafts.length} draft question(s). Review before saving.',
            ),
          ),
        );
      } on FormatException catch (err) {
        if (mounted) setState(() => _error = err.message);
      } catch (error) {
        if (mounted) {
          setState(
            () => _error = error is AppFailure
                ? error.message
                : 'Could not extract questions from the image.',
          );
        }
      } finally {
        if (mounted) setState(() => _importing = false);
      }
      return;
    }

    // Raw text modal
    final raw = await showDialog<String>(
      context: context,
      builder: (_) => const _PasteMcqTextDialog(),
    );
    if (raw == null || raw.isEmpty || !mounted) return;
    setState(() {
      _importing = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      final drafts = await api.extractMcqQuestions(rawText: raw);
      if (!mounted) return;
      _appendDrafts(drafts);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Extracted ${drafts.length} draft question(s). Review before saving.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is AppFailure
              ? error.message
              : 'Could not extract questions from text.',
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  void _appendDrafts(List<QuestionInput> items) {
    setState(() {
      if (_questions.length == 1 &&
          _questions.first.prompt.text.trim().isEmpty) {
        _questions.removeLast().dispose();
      }
      for (final item in items) {
        if (_totalQuestionCount >= 100) break;
        _questions.add(
          _QuestionDraft(
            promptText: item.prompt,
            optionTexts: item.options,
            correctIndex: item.correctIndex,
            pointsValue: item.points,
            sectionText: item.section,
            difficulty: item.difficulty,
            explanationText: item.explanation,
          ),
        );
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_totalQuestionCount == 0) {
      setState(
        () =>
            _error = 'Add at least 1 question or pick from the Question Bank.',
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;
    if (_scheduleContest && !_closesAt.isAfter(_opensAt)) {
      setState(
        () => _error = 'Contest closing time must be after opening time.',
      );
      return;
    }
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
        opensAt: _scheduleContest ? _opensAt : null,
        closesAt: _scheduleContest ? _closesAt : null,
        negativeMarkingUnits: int.tryParse(_negativePenalty.text.trim()) ?? 0,
        proctoringConfig: _proctoring.copyWith(
          questionSeconds: int.tryParse(_questionSeconds.text.trim()) ?? 45,
        ),
        bankQuestionIds: _bankSelected.map((q) => q.questionId).toList(),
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
                  const SizedBox(width: AppSpacing.sm),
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
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: TextFormField(
                      controller: _negativePenalty,
                      decoration: const InputDecoration(
                        labelText: 'Wrong penalty',
                        suffixText: 'pt',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => _range(v, 0, 100, 'Penalty'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _questionSeconds,
                decoration: const InputDecoration(
                  labelText: 'Per-question timer',
                  suffixText: 'sec',
                  helperText: '0 = off, or 10-300 seconds (auto-advances when time is up).',
                ),
                keyboardType: TextInputType.number,
                validator: (v) {
                  final n = int.tryParse(v?.trim() ?? '');
                  if (n == null || (n != 0 && (n < 10 || n > 300))) {
                    return 'Enter 0 (off) or 10-300 seconds.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _scheduleContest,
                        onChanged: (v) => setState(() => _scheduleContest = v),
                        title: const Text('Contest schedule window'),
                        subtitle: const Text(
                          'Lock exam start until a scheduled date and time.',
                        ),
                      ),
                      if (_scheduleContest) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.play_circle_outline),
                          title: const Text('Opens at'),
                          subtitle: Text(
                            formatDateTime(context, _opensAt.toUtc()),
                          ),
                          trailing: TextButton(
                            onPressed: () async {
                              final picked = await _pickDateTime(_opensAt);
                              if (picked != null) {
                                setState(() => _opensAt = picked);
                              }
                            },
                            child: const Text('Change'),
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.event_outlined),
                          title: const Text('Closes at'),
                          subtitle: Text(
                            formatDateTime(context, _closesAt.toUtc()),
                          ),
                          trailing: TextButton(
                            onPressed: () async {
                              final picked = await _pickDateTime(_closesAt);
                              if (picked != null) {
                                setState(() => _closesAt = picked);
                              }
                            },
                            child: const Text('Change'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.shield_outlined),
                          const SizedBox(width: AppSpacing.sm),
                          Text(
                            'AI Proctoring & Anti-Cheat Policy',
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _proctoring.cameraRequired,
                        onChanged: (v) => setState(
                          () => _proctoring = _proctoring.copyWith(
                            cameraRequired: v,
                            snapshotOnViolation: v,
                          ),
                        ),
                        title: const Text('Live camera AI (phone + humans)'),
                        subtitle: const Text(
                          'Auto-captures snapshots with bounding box on phone or multiple/no human detection.',
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _proctoring.micRequired,
                        onChanged: (v) => setState(
                          () => _proctoring = _proctoring.copyWith(
                            micRequired: v,
                            voiceTranscription: v
                                ? _proctoring.voiceTranscription
                                : false,
                          ),
                        ),
                        title: const Text('Voice activity monitoring'),
                        subtitle: const Text(
                          'Detects sustained speaking via on-device Silero VAD.',
                        ),
                      ),
                      if (_proctoring.micRequired)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _proctoring.voiceTranscription,
                          onChanged: (v) => setState(
                            () => _proctoring = _proctoring.copyWith(
                              voiceTranscription: v,
                            ),
                          ),
                          title: const Text('Transcribe detected speech'),
                          subtitle: const Text(
                            'Groq Whisper transcribes speech clips for HR review; raw audio is discarded.',
                          ),
                        ),
                      const SizedBox(height: AppSpacing.xs),
                      DropdownButtonFormField<int>(
                        initialValue: _proctoring.autoSubmitOnViolation
                            ? _proctoring.maxAppSwitches
                            : -1,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Minimize / app-switch rule',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 2,
                            child: Text(
                              '2 warnings, then auto-end (Recommended)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 1,
                            child: Text(
                              '1 warning, then auto-end',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 0,
                            child: Text(
                              'End exam immediately on 1st leave',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: -1,
                            child: Text(
                              'Log only for HR (never auto-end)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            if (v < 0) {
                              _proctoring = _proctoring.copyWith(
                                autoSubmitOnViolation: false,
                              );
                            } else {
                              _proctoring = _proctoring.copyWith(
                                autoSubmitOnViolation: true,
                                maxAppSwitches: v,
                              );
                            }
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Questions ($_totalQuestionCount / 100)',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  if (_importing)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    onPressed: _importing ? null : _pickFromQuestionBank,
                    icon: const Icon(Icons.library_add_outlined),
                    label: Text(
                      _bankSelected.isEmpty
                          ? 'Pick from QBank'
                          : 'QBank (${_bankSelected.length})',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _importing ? null : _importBulkFile,
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('Import CSV/JSON'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _importing ? null : _extractFromPhotoOrText,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('AI Photo/Text'),
                  ),
                ],
              ),
              if (_bankSelected.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Selected from Question Bank (${_bankSelected.length})',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final q in _bankSelected)
                  Card(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.bookmark_outline),
                      title: Text(
                        q.prompt,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${q.section} · ${q.difficulty} · ${q.points} pt',
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove from exam',
                        icon: const Icon(Icons.close),
                        onPressed: () =>
                            setState(() => _bankSelected.remove(q)),
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: AppSpacing.md),
              for (final (index, question) in _questions.indexed)
                _questionCard(index, question),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _totalQuestionCount >= 100
                    ? null
                    : () => setState(() => _questions.add(_QuestionDraft())),
                icon: const Icon(Icons.add),
                label: const Text('Add question manually'),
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
                'Exams are immutable once saved so every candidate takes the '
                'same version. New questions are automatically added to your '
                'company Question Bank.',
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
                  'New Question ${index + 1}',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              SizedBox(
                width: 80,
                child: TextFormField(
                  controller: question.points,
                  decoration: const InputDecoration(labelText: 'Points'),
                  keyboardType: TextInputType.number,
                  validator: (v) => _range(v, 1, 100, 'Points'),
                ),
              ),
              if (_totalQuestionCount > 1)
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
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: question.section,
                  decoration: const InputDecoration(
                    labelText: 'Topic / Section',
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              SizedBox(
                width: 120,
                child: DropdownButtonFormField<String>(
                  initialValue: question.difficulty,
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
                    if (v != null) setState(() => question.difficulty = v);
                  },
                ),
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
                            labelText:
                                'Option ${String.fromCharCode(65 + optionIndex)}',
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

class _PasteMcqTextDialog extends StatefulWidget {
  const _PasteMcqTextDialog();

  @override
  State<_PasteMcqTextDialog> createState() => _PasteMcqTextDialogState();
}

class _PasteMcqTextDialogState extends State<_PasteMcqTextDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Paste MCQ text'),
    content: TextField(
      controller: _ctrl,
      minLines: 5,
      maxLines: 12,
      decoration: const InputDecoration(
        hintText: '1. What is SQL?\nA) ...\nB) ...\nAnswer: A',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
        child: const Text('Extract'),
      ),
    ],
  );
}
