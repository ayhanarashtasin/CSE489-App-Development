import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../../shared/domain/repositories.dart';

/// H03 HR Job Editor (create/edit draft, requirements, custom fields, publish).
class JobEditorScreen extends ConsumerStatefulWidget {
  const JobEditorScreen({
    required this.repository,
    required this.session,
    required this.onSaved,
    this.jobId,
    this.initialRequirements = const [],
    super.key,
  });

  final JobAuthoringRepository repository;
  final UserSession? session;
  final VoidCallback onSaved;
  final String? jobId;
  final List<JobRequirement> initialRequirements;

  @override
  ConsumerState<JobEditorScreen> createState() => _JobEditorScreenState();
}

class _JobEditorScreenState extends ConsumerState<JobEditorScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _instrCtrl = TextEditingController();

  Job? _existing;
  JobCategory _category = JobCategory.technical;
  DateTime _deadlineUtc = DateTime.now().toUtc().add(const Duration(days: 30));
  final List<JobRequirement> _requirements = <JobRequirement>[];
  final List<JobFormField> _formFields = <JobFormField>[];

  bool _loading = false;
  bool _saving = false;
  Map<String, String> _fieldErrors = const <String, String>{};
  String? _bannerError;
  Future<void> Function()? _retryUnconfirmed;

  @override
  void initState() {
    super.initState();
    final now = ref.read(clockProvider).nowUtc();
    _deadlineUtc = now.add(const Duration(days: 30));
    if (widget.jobId != null) {
      _loading = true;
      Future<void>.microtask(_loadJob);
    } else {
      _requirements.addAll(widget.initialRequirements);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _instrCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadJob() async {
    final res = await widget.repository.getJob(widget.session, widget.jobId!);
    if (!mounted) return;
    if (res is Success<Job>) {
      final j = res.value;
      _existing = j;
      _titleCtrl.text = j.title;
      _descCtrl.text = j.description;
      _instrCtrl.text = j.instructions ?? '';
      _category = j.category;
      _deadlineUtc = j.applicationDeadlineUtc;
      _requirements
        ..clear()
        ..addAll(j.requirements);
      _formFields
        ..clear()
        ..addAll(j.formFields);
    } else if (res is Failure<Job>) {
      _bannerError = res.failure.message;
    }
    setState(() => _loading = false);
  }

  Future<void> _addRequirementDialog() async {
    final labelCtrl = TextEditingController();
    final rubricCtrl = TextEditingController();
    var reqType = RequirementType.required;

    final added = await showDialog<JobRequirement>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Requirement'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: labelCtrl,
                  decoration: const InputDecoration(labelText: 'Skill / Label'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: rubricCtrl,
                  decoration: const InputDecoration(labelText: 'Rubric'),
                  maxLines: 2,
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<RequirementType>(
                  initialValue: reqType,
                  decoration: const InputDecoration(labelText: 'Priority'),
                  items: RequirementType.values
                      .map(
                        (t) => DropdownMenuItem<RequirementType>(
                          value: t,
                          child: Text(t.name),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => reqType = v);
                  },
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (labelCtrl.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(
                  JobRequirement(
                    requirementId: ref.read(idGeneratorProvider).nextId('req'),
                    label: labelCtrl.text.trim(),
                    type: reqType,
                    rubric: rubricCtrl.text.trim().isEmpty
                        ? 'Verify evidence in CV or project summary.'
                        : rubricCtrl.text.trim(),
                    order: _requirements.length + 1,
                  ),
                );
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    labelCtrl.dispose();
    rubricCtrl.dispose();
    if (added != null && mounted) {
      setState(() => _requirements.add(added));
    }
  }

  Future<void> _addFormFieldDialog() async {
    final promptCtrl = TextEditingController();
    final optsCtrl = TextEditingController();
    var fieldType = FormFieldType.shortText;
    var isRequired = true;

    final added = await showDialog<JobFormField>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Custom Question'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: promptCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Question prompt',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<FormFieldType>(
                  initialValue: fieldType,
                  decoration: const InputDecoration(labelText: 'Answer type'),
                  items: FormFieldType.values
                      .map(
                        (t) => DropdownMenuItem<FormFieldType>(
                          value: t,
                          child: Text(t.name),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => fieldType = v);
                  },
                ),
                if (fieldType == FormFieldType.singleSelect) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: optsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Options (comma-separated, min 2)',
                    ),
                  ),
                ],
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Required'),
                  value: isRequired,
                  onChanged: (v) =>
                      setDialogState(() => isRequired = v ?? true),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (promptCtrl.text.trim().isEmpty) return;
                final options = optsCtrl.text
                    .split(',')
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList();
                Navigator.of(ctx).pop(
                  JobFormField(
                    fieldId: ref.read(idGeneratorProvider).nextId('fld'),
                    prompt: promptCtrl.text.trim(),
                    type: fieldType,
                    required: isRequired,
                    options: options,
                  ),
                );
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
    promptCtrl.dispose();
    optsCtrl.dispose();
    if (added != null && mounted) {
      setState(() => _formFields.add(added));
    }
  }

  Future<void> _save({required bool publishAfter}) async {
    final session = widget.session;
    if (session == null || _saving) return;
    final ids = ref.read(idGeneratorProvider);
    final repo = widget.repository;
    final input = JobDraftInput(
      jobId: _existing?.jobId,
      title: _titleCtrl.text,
      description: _descCtrl.text,
      category: _category,
      requirements: List.unmodifiable(_requirements),
      formFields: List.unmodifiable(_formFields),
      instructions: _instrCtrl.text,
      applicationDeadlineUtc: _deadlineUtc,
    );
    final expected = _existing?.version;
    final saveRequestId = ids.nextRequestId();
    final publishRequestId = ids.nextRequestId();

    Future<void> publish(Job job) async {
      _beginSave();
      final result = await repo.publishJob(
        session,
        job.jobId,
        expectedVersion: job.version,
        requestId: publishRequestId,
      );
      if (!mounted) return;
      switch (result) {
        case Failure<Job>(:final failure):
          _showSaveFailure(failure, () => publish(job));
        case Success<Job>():
          _finishSave(published: true);
      }
    }

    Future<void> save() async {
      _beginSave();
      final result = await repo.saveJobDraft(
        session,
        input,
        expectedVersion: expected,
        requestId: saveRequestId,
      );
      if (!mounted) return;
      switch (result) {
        case Failure<Job>(:final failure):
          _showSaveFailure(failure, save);
        case Success<Job>(:final value):
          _existing = value;
          if (publishAfter && value.status == JobStatus.draft) {
            await publish(value);
          } else {
            _finishSave(published: publishAfter);
          }
      }
    }

    await save();
  }

  void _beginSave() {
    setState(() {
      _saving = true;
      _fieldErrors = const <String, String>{};
      _bannerError = null;
    });
  }

  void _showSaveFailure(AppFailure failure, Future<void> Function() retry) {
    setState(() {
      _saving = false;
      _fieldErrors = failure.fieldErrors;
      _bannerError = failure.message;
      _retryUnconfirmed =
          widget.session?.demoMode == false &&
              failure.code == FailureCode.uncertainOutcome
          ? retry
          : null;
    });
  }

  void _finishSave({required bool published}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(published ? 'Job published.' : 'Draft saved.')),
    );
    widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.jobId == null ? 'New Job' : 'Edit Job'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _retryUnconfirmed != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_bannerError ?? 'Checking the job change…'),
                    const SizedBox(height: AppSpacing.md),
                    FilledButton(
                      onPressed: _saving ? null : _retryUnconfirmed,
                      child: const Text('Retry previous change'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: <Widget>[
                if (_bannerError != null) ...<Widget>[
                  InfoBanner(
                    title: 'Validation Notice',
                    message: _bannerError!,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                TextField(
                  controller: _titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'Job Title (3–100 chars)',
                    errorText: _fieldErrors['title'],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButtonFormField<JobCategory>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: JobCategory.values
                      .map(
                        (c) => DropdownMenuItem<JobCategory>(
                          value: c,
                          child: Text(c.name.toUpperCase()),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _descCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: 'Description',
                    errorText: _fieldErrors['description'],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _instrCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Candidate Instructions (optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Application Deadline (UTC)'),
                  subtitle: Text(
                    _deadlineUtc.toUtc().toIso8601String().substring(0, 16),
                  ),
                  trailing: OutlinedButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _deadlineUtc.toLocal(),
                        firstDate: DateTime(2025),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setState(() {
                          _deadlineUtc = DateTime.utc(
                            picked.year,
                            picked.month,
                            picked.day,
                            23,
                            59,
                          );
                        });
                      }
                    },
                    child: const Text('Change'),
                  ),
                ),
                if (_fieldErrors['applicationDeadlineUtc'] != null)
                  Text(
                    _fieldErrors['applicationDeadlineUtc']!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Requirements (${_requirements.length})',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addRequirementDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                if (_fieldErrors['requirements'] != null)
                  Text(
                    _fieldErrors['requirements']!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ..._requirements.asMap().entries.map(
                  (entry) => Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: ListTile(
                      title: Text(
                        '${entry.value.label} (${entry.value.type.name})',
                      ),
                      subtitle: Text(entry.value.rubric),
                      trailing: IconButton(
                        tooltip: 'Remove requirement',
                        onPressed: () =>
                            setState(() => _requirements.removeAt(entry.key)),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Custom Application Fields (${_formFields.length})',
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addFormFieldDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                if (_fieldErrors['formFields'] != null)
                  Text(
                    _fieldErrors['formFields']!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ..._formFields.asMap().entries.map(
                  (entry) => Card(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: ListTile(
                      title: Text(entry.value.prompt),
                      subtitle: Text(
                        '${entry.value.type.name} • '
                        '${entry.value.required ? 'Required' : 'Optional'}',
                      ),
                      trailing: IconButton(
                        tooltip: 'Remove field',
                        onPressed: () =>
                            setState(() => _formFields.removeAt(entry.key)),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => _save(publishAfter: false),
                        child: const Text('Save Draft'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: AppPrimaryButton(
                        label: _existing?.status == JobStatus.published
                            ? 'Save Changes'
                            : 'Save & Publish',
                        busy: _saving,
                        onPressed: () => _save(publishAfter: true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
