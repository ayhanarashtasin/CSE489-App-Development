import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/assessment_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';
import '../domain/assessment_rules.dart';

/// H09 HR Assessment Configuration, Validation Preview & Immutable Publish.
class HrAssessmentEditorScreen extends ConsumerStatefulWidget {
  const HrAssessmentEditorScreen({required this.assessmentId, super.key});

  final String assessmentId;

  @override
  ConsumerState<HrAssessmentEditorScreen> createState() =>
      _HrAssessmentEditorScreenState();
}

class _HrAssessmentEditorScreenState
    extends ConsumerState<HrAssessmentEditorScreen> {
  final _titleCtrl = TextEditingController();
  final _instrCtrl = TextEditingController();
  final _durationMinCtrl = TextEditingController(text: '15');
  final _questionSecCtrl = TextEditingController(text: '45');
  final _passCtrl = TextEditingController(text: '60');

  bool _loading = true;
  bool _saving = false;
  Assessment? _existing;
  List<Job> _publishedJobs = const <Job>[];
  List<QuestionDraft> _bank = const <QuestionDraft>[];

  String? _selectedJobId;
  AssessmentMode _mode = AssessmentMode.technical;
  bool _perQuestionTimer = true;
  bool _shuffleQuestions = true;
  bool _shuffleOptions = true;
  String _policyId = 'pol_standard_v1';
  final Set<String> _selectedQuestionIds = <String>{};
  String? _errorText;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _instrCtrl.dispose();
    _durationMinCtrl.dispose();
    _questionSecCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final jobsRes = await ref
        .read(recruitmentRepositoryProvider)
        .listJobs(session, status: JobStatus.published);
    final qRes = await ref
        .read(assessmentRepositoryProvider)
        .listQuestions(session);

    Assessment? existing;
    if (widget.assessmentId != 'new') {
      final aRes = await ref
          .read(assessmentRepositoryProvider)
          .getAssessment(session, widget.assessmentId);
      existing = aRes.valueOrNull;
    }

    if (!mounted) return;
    _publishedJobs = jobsRes.valueOrNull ?? const <Job>[];
    _bank = qRes.valueOrNull ?? const <QuestionDraft>[];
    _existing = existing;

    if (existing != null) {
      _titleCtrl.text = existing.title;
      _instrCtrl.text = existing.instructions;
      _durationMinCtrl.text = '${existing.durationMs ~/ 60000}';
      _questionSecCtrl.text =
          '${(existing.defaultQuestionTimeMs ?? 45000) ~/ 1000}';
      _passCtrl.text = '${existing.passPercent}';
      _selectedJobId = existing.jobId;
      _mode = existing.mode;
      _perQuestionTimer = existing.perQuestionTimerEnabled;
      _shuffleQuestions = existing.shuffleQuestions;
      _shuffleOptions = existing.shuffleOptions;
      _policyId = existing.proctoringPolicyId;
      _selectedQuestionIds
        ..clear()
        ..addAll(existing.questionIds);
    } else if (_publishedJobs.isNotEmpty) {
      _selectedJobId = _publishedJobs.first.jobId;
    }

    setState(() => _loading = false);
  }

  Assessment _buildDraft() {
    final durationMin = int.tryParse(_durationMinCtrl.text.trim()) ?? 15;
    final questionSec = int.tryParse(_questionSecCtrl.text.trim()) ?? 45;
    final passPct = int.tryParse(_passCtrl.text.trim()) ?? 60;
    return Assessment(
      assessmentId: _existing?.assessmentId ?? '',
      jobId: _selectedJobId ?? '',
      version: _existing?.version ?? 1,
      title: _titleCtrl.text.trim(),
      instructions: _instrCtrl.text.trim(),
      mode: _mode,
      publishedState: PublishState.draft,
      durationMs: durationMin * 60 * 1000,
      perQuestionTimerEnabled: _perQuestionTimer,
      defaultQuestionTimeMs: _perQuestionTimer ? questionSec * 1000 : null,
      shuffleQuestions: _shuffleQuestions,
      shuffleOptions: _shuffleOptions,
      passPercent: passPct,
      proctoringPolicyId: _policyId,
      questionIds: _selectedQuestionIds.toList(),
      updatedAt: ref.read(clockProvider).nowUtc(),
    );
  }

  Future<void> _save({required bool publish}) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null || _saving) return;
    final draft = _buildDraft();
    final bankById = <String, QuestionDraft>{
      for (final q in _bank) q.questionId: q,
    };

    if (publish) {
      final check = AssessmentRules.validateAssessmentForPublish(
        draft,
        bankById,
      );
      if (check.errors.isNotEmpty) {
        setState(() => _errorText = check.errors.values.first);
        return;
      }
      final warningBlock = check.warnings.isEmpty
          ? ''
          : '\n\nWarnings:\n${check.warnings.join('\n')}';
      final ok = await showConfirmationDialog(
        context,
        title: 'Publish immutable assessment version?',
        message:
            'Title: ${draft.title}\nQuestions: ${draft.questionsCount}\n'
            'Duration: ${draft.durationMs ~/ 60000} min • Pass: ${draft.passPercent}%'
            '$warningBlock',
        confirmLabel: 'Publish version',
      );
      if (!ok || !mounted) return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final repo = ref.read(assessmentRepositoryProvider);
    final savedRes = await repo.saveAssessmentDraft(
      session,
      draft,
      requestId: ref.read(idGeneratorProvider).nextRequestId(),
    );
    if (!mounted) return;
    if (savedRes is Failure<Assessment>) {
      setState(() {
        _saving = false;
        _errorText = savedRes.failure.message;
      });
      return;
    }

    final saved = (savedRes as Success<Assessment>).value;
    _existing = saved;

    if (publish) {
      final pubRes = await repo.publishAssessment(
        session,
        saved.assessmentId,
        expectedVersion: saved.version,
        requestId: ref.read(idGeneratorProvider).nextRequestId(),
      );
      if (!mounted) return;
      if (pubRes is Failure<Assessment>) {
        setState(() {
          _saving = false;
          _errorText = pubRes.failure.message;
        });
        return;
      }
    }

    ref.read(dataRevisionProvider.notifier).bump();
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          publish
              ? 'Published immutable v${saved.version}.'
              : 'Assessment draft saved.',
        ),
      ),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final filteredQuestions = _bank.where((q) => q.category == _mode).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.assessmentId == 'new'
              ? 'New Assessment'
              : 'Configure Assessment',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: <Widget>[
                if (_existing?.publishedState ==
                    PublishState.published) ...<Widget>[
                  InfoBanner(
                    title: 'Published v${_existing!.version} is immutable',
                    message:
                        'Saving edits creates draft v${_existing!.version + 1} '
                        'for future invitations without changing existing attempts.',
                    tone: StatusTone.info,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_errorText != null) ...<Widget>[
                  InfoBanner(
                    title: 'Configuration error',
                    message: _errorText!,
                    tone: StatusTone.error,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assessment Title',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue:
                      _publishedJobs.any((j) => j.jobId == _selectedJobId)
                      ? _selectedJobId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Linked Published Job',
                  ),
                  items: _publishedJobs
                      .map(
                        (j) => DropdownMenuItem<String>(
                          value: j.jobId,
                          child: Text(j.title),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedJobId = v),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<AssessmentMode>(
                  initialValue: _mode,
                  decoration: const InputDecoration(
                    labelText: 'Assessment Mode',
                  ),
                  items: AssessmentMode.values
                      .map(
                        (m) => DropdownMenuItem<AssessmentMode>(
                          value: m,
                          child: Text(m.name.toUpperCase()),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setState(() {
                        _mode = v;
                        _perQuestionTimer = v == AssessmentMode.technical;
                      });
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _instrCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Candidate Instructions',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _durationMinCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Duration (min)',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextField(
                        controller: _passCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Pass % (0-100)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Per-question timer (no backtracking)'),
                  value: _perQuestionTimer,
                  onChanged: (v) => setState(() => _perQuestionTimer = v),
                ),
                if (_perQuestionTimer)
                  TextField(
                    controller: _questionSecCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Default question timer (15–300 sec)',
                    ),
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Shuffle question order (seeded per attempt)',
                  ),
                  value: _shuffleQuestions,
                  onChanged: (v) => setState(() => _shuffleQuestions = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Shuffle answer options'),
                  value: _shuffleOptions,
                  onChanged: (v) => setState(() => _shuffleOptions = v),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _policyId,
                  decoration: const InputDecoration(
                    labelText: 'Monitoring Policy',
                  ),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                      value: 'pol_standard_v1',
                      child: Text('Standard foreground preflight (v1)'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'pol_accommodated_v1',
                      child: Text(
                        'Camera/Mic exempt accommodation policy (v1)',
                      ),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _policyId = v);
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Select Questions (${_selectedQuestionIds.length} chosen)',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                ...filteredQuestions.map(
                  (q) => CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _selectedQuestionIds.contains(q.questionId),
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _selectedQuestionIds.add(q.questionId);
                        } else {
                          _selectedQuestionIds.remove(q.questionId);
                        }
                      });
                    },
                    title: Text(q.prompt),
                    subtitle: Text(
                      '${q.section} • ${q.difficulty.name} • '
                      '+${q.pointsUnits / 100} / -${q.penaltyUnits / 100}',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving ? null : () => _save(publish: false),
                        child: const Text('Save Draft'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: AppPrimaryButton(
                        label: 'Publish Version',
                        busy: _saving,
                        onPressed: () => _save(publish: true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
