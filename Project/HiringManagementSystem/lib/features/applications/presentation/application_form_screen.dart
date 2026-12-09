import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/auth_models.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../../shared/domain/repositories.dart';
import '../../auth/application/session_controller.dart';
import '../data/cv_attachment_service.dart';

/// S07 + S08 Candidate Application Form, Synthetic Draft Restore, and PDF CV Attachment.
class ApplicationFormScreen extends ConsumerStatefulWidget {
  const ApplicationFormScreen({required this.jobId, super.key});

  final String jobId;

  @override
  ConsumerState<ApplicationFormScreen> createState() =>
      _ApplicationFormScreenState();
}

class _ApplicationFormScreenState extends ConsumerState<ApplicationFormScreen> {
  bool _loading = true;
  bool _submitting = false;
  bool _consentChecked = false;
  String? _loadError;
  String? _submitError;
  Map<String, String> _fieldErrors = const <String, String>{};

  Job? _job;
  CandidateProfile? _profile;
  final Map<String, String> _responses = <String, String>{};
  final Map<String, TextEditingController> _textCtrls =
      <String, TextEditingController>{};
  PickedPdfAttachment? _attachment;
  String? _pendingSubmitRequestId;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });

    final repo = ref.read(recruitmentRepositoryProvider);
    final jobRes = await repo.getJob(session, widget.jobId);
    final profileRes = await ref
        .read(authRepositoryProvider)
        .getCandidateProfile(session);
    final draftRes = await repo.loadApplicationDraft(session, widget.jobId);

    if (!mounted) return;
    if (jobRes is Failure<Job>) {
      setState(() {
        _loading = false;
        _loadError = jobRes.failure.message;
      });
      return;
    }

    final job = (jobRes as Success<Job>).value;
    final draft = draftRes.valueOrNull;

    _responses.clear();
    if (draft != null) {
      _responses.addAll(draft.formResponses);
      if (draft.cvFilename != null) {
        _attachment = PickedPdfAttachment(
          filename: draft.cvFilename!,
          sizeBytes: draft.cvSizeBytes ?? 0,
          pageCount: draft.cvPageCount,
          sha256: draft.cvSha256 ?? '',
          tempPath: draft.cvLocalPath,
        );
      }
    }

    for (final field in job.formFields) {
      if (field.type == FormFieldType.shortText ||
          field.type == FormFieldType.longText) {
        _textCtrls.putIfAbsent(
          field.fieldId,
          () => TextEditingController(text: _responses[field.fieldId] ?? ''),
        );
      }
    }

    setState(() {
      _loading = false;
      _job = job;
      _profile = profileRes.valueOrNull;
    });
  }

  ApplicationDraftInput _currentDraft() {
    for (final entry in _textCtrls.entries) {
      _responses[entry.key] = entry.value.text;
    }
    return ApplicationDraftInput(
      jobId: widget.jobId,
      formResponses: Map<String, String>.of(_responses),
      cvFilename: _attachment?.filename,
      cvSizeBytes: _attachment?.sizeBytes,
      cvSha256: _attachment?.sha256,
      cvLocalPath: _attachment?.tempPath,
      cvPageCount: _attachment?.pageCount ?? 1,
    );
  }

  Future<void> _saveDraft({bool showFeedback = true}) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    await ref
        .read(recruitmentRepositoryProvider)
        .saveApplicationDraft(session, _currentDraft());
    if (showFeedback && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Draft saved locally.')));
    }
  }

  Future<void> _pickPdf() async {
    final res = await ref.read(cvAttachmentServiceProvider).pickPdfFromDevice();
    if (!mounted) return;
    switch (res) {
      case Success<PickedPdfAttachment?>(:final value):
        if (value == null) return; // Picker canceled — preserve current state.
        await ref
            .read(cvAttachmentServiceProvider)
            .removeTempFile(_attachment?.tempPath);
        setState(() {
          _attachment = value;
          _fieldErrors = Map<String, String>.of(_fieldErrors)..remove('cv');
        });
        await _saveDraft(showFeedback: false);
      case Failure<PickedPdfAttachment?>(:final failure):
        setState(() => _submitError = failure.message);
    }
  }

  Future<void> _attachSyntheticDemoPdf() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final res = await ref
        .read(cvAttachmentServiceProvider)
        .generateSyntheticDemoPdf(
          candidateName: _profile?.displayName ?? session.displayName,
          email: _profile?.email ?? session.email,
        );
    if (!mounted) return;
    switch (res) {
      case Success<PickedPdfAttachment>(:final value):
        await ref
            .read(cvAttachmentServiceProvider)
            .removeTempFile(_attachment?.tempPath);
        setState(() {
          _attachment = value;
          _submitError = null;
          _fieldErrors = Map<String, String>.of(_fieldErrors)..remove('cv');
        });
        await _saveDraft(showFeedback: false);
      case Failure<PickedPdfAttachment>(:final failure):
        setState(() => _submitError = failure.message);
    }
  }

  Future<void> _removeAttachment() async {
    final oldPath = _attachment?.tempPath;
    setState(() => _attachment = null);
    await ref.read(cvAttachmentServiceProvider).removeTempFile(oldPath);
    await _saveDraft(showFeedback: false);
  }

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null || _submitting) return;
    if (!_consentChecked) {
      setState(() {
        _submitError =
            'Please acknowledge the CV processing and demo data notice first.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _submitError = null;
      _fieldErrors = const <String, String>{};
    });

    // Reuse the same requestId across transient retries so submission stays idempotent.
    _pendingSubmitRequestId ??= ref.read(idGeneratorProvider).nextRequestId();
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .submitApplication(
          session,
          _currentDraft(),
          requestId: _pendingSubmitRequestId!,
        );
    if (!mounted) return;

    setState(() => _submitting = false);
    switch (res) {
      case Success<Application>(:final value):
        _pendingSubmitRequestId = null;
        ref.read(dataRevisionProvider.notifier).bump();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Application submitted!')));
        context.go('/candidate/applications/${value.applicationId}');
      case Failure<Application>(:final failure):
        if (!failure.isRetryable) {
          _pendingSubmitRequestId = null;
        }
        setState(() {
          _fieldErrors = failure.fieldErrors;
          _submitError = failure.message;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Apply for Role'),
        actions: <Widget>[
          TextButton(
            onPressed: _loading ? null : () => _saveDraft(),
            child: const Text('Save Draft'),
          ),
        ],
      ),
      body: AsyncStateView<Job>(
        isLoading: _loading,
        data: _job,
        errorMessage: _loadError,
        onRetry: _load,
        builder: (context, job) => ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            Text(job.title, style: theme.textTheme.titleLarge),
            Text(job.organizationName, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
            if (_profile != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Prefilled Candidate Profile',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      KeyValueRow(label: 'Name', value: _profile!.displayName),
                      KeyValueRow(label: 'Email', value: _profile!.email),
                      if (_profile!.education != null)
                        KeyValueRow(
                          label: 'Education',
                          value: _profile!.education!,
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            if (job.formFields.isNotEmpty) ...<Widget>[
              Text('Application Questions', style: theme.textTheme.titleLarge),
              const SizedBox(height: AppSpacing.md),
              ...job.formFields.map(_buildField),
              const SizedBox(height: AppSpacing.lg),
            ],
            Text(
              'CV Attachment (PDF, max 10 MiB)',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (_attachment != null) ...<Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(Icons.picture_as_pdf_outlined),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  _attachment!.filename,
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(
                                  '${(_attachment!.sizeBytes / 1024).toStringAsFixed(1)} KB • '
                                  '${_attachment!.pageCount} page(s)',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove CV',
                            onPressed: _removeAttachment,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ] else ...<Widget>[
                      Text(
                        'No PDF attached yet. Pick a readable PDF from Android '
                        'storage or generate a synthetic demo PDF.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    if (_fieldErrors['cv'] != null) ...<Widget>[
                      Text(
                        _fieldErrors['cv']!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: _pickPdf,
                          icon: const Icon(Icons.upload_file_outlined),
                          label: Text(
                            _attachment == null ? 'Choose PDF' : 'Replace PDF',
                          ),
                        ),
                        FilledButton.tonalIcon(
                          key: const ValueKey<String>(
                            'attach_synthetic_pdf_btn',
                          ),
                          onPressed: _attachSyntheticDemoPdf,
                          icon: const Icon(Icons.auto_awesome_outlined),
                          label: const Text('Attach Synthetic Demo PDF'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            CheckboxListTile(
              key: const ValueKey<String>('application_consent_checkbox'),
              contentPadding: EdgeInsets.zero,
              value: _consentChecked,
              onChanged: (v) => setState(() => _consentChecked = v ?? false),
              title: const Text(
                'I understand my CV is reviewed by HR with source-cited '
                'evidence summaries and this demo uses synthetic data only.',
              ),
            ),
            if (_submitError != null) ...<Widget>[
              const SizedBox(height: AppSpacing.sm),
              InfoBanner(
                title: 'Cannot submit yet',
                message: _submitError!,
                tone: StatusTone.error,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            AppPrimaryButton(
              key: const ValueKey<String>('submit_application_btn'),
              label: 'Submit Application',
              icon: Icons.send_outlined,
              busy: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(JobFormField field) {
    final err = _fieldErrors[field.fieldId];
    final label = field.required ? '${field.prompt} *' : field.prompt;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: switch (field.type) {
        FormFieldType.shortText => TextField(
          key: ValueKey<String>('field_${field.fieldId}'),
          controller: _textCtrls[field.fieldId],
          decoration: InputDecoration(labelText: label, errorText: err),
        ),
        FormFieldType.longText => TextField(
          key: ValueKey<String>('field_${field.fieldId}'),
          controller: _textCtrls[field.fieldId],
          maxLines: 3,
          decoration: InputDecoration(labelText: label, errorText: err),
        ),
        FormFieldType.singleSelect => DropdownButtonFormField<String>(
          key: ValueKey<String>('field_${field.fieldId}'),
          initialValue: field.options.contains(_responses[field.fieldId])
              ? _responses[field.fieldId]
              : null,
          decoration: InputDecoration(labelText: label, errorText: err),
          items: field.options
              .map((o) => DropdownMenuItem<String>(value: o, child: Text(o)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => _responses[field.fieldId] = v);
          },
        ),
        FormFieldType.boolean => SwitchListTile(
          key: ValueKey<String>('field_${field.fieldId}'),
          contentPadding: EdgeInsets.zero,
          title: Text(label),
          value: _responses[field.fieldId] == 'true',
          onChanged: (v) =>
              setState(() => _responses[field.fieldId] = v ? 'true' : 'false'),
        ),
      },
    );
  }
}
