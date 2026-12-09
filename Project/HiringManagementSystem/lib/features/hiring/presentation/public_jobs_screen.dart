import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/async_state_view.dart';
import '../../applications/data/cv_attachment_service.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';

final publicJobsProvider = FutureProvider.autoDispose<List<PublicJob>>((
  ref,
) async {
  final api = await ref.watch(hiringApiProvider.future);
  return api.listPublicJobs(0);
}, retry: (_, _) => null);

String formatDate(BuildContext context, DateTime utc) =>
    MaterialLocalizations.of(context).formatMediumDate(utc.toLocal());

String formatDateTime(BuildContext context, DateTime utc) {
  final local = utc.toLocal();
  final localizations = MaterialLocalizations.of(context);
  return '${localizations.formatMediumDate(local)}, '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

/// Public job board: anyone can browse and apply without an account.
class PublicJobsScreen extends ConsumerWidget {
  const PublicJobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final jobs = ref.watch(publicJobsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Open jobs')),
      body: SafeArea(
        child: AsyncStateView<List<PublicJob>>(
          isLoading: jobs.isLoading,
          data: jobs.asData?.value,
          errorMessage: jobs.hasError ? _message(jobs.error) : null,
          onRetry: () => ref.invalidate(publicJobsProvider),
          isEmpty: (items) => items.isEmpty,
          emptyTitle: 'No open jobs right now',
          emptySubtitle: 'Check back soon for new roles.',
          emptyActionLabel: 'Refresh',
          onEmptyAction: () => ref.invalidate(publicJobsProvider),
          builder: (context, items) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(publicJobsProvider),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) => _JobCard(job: items[index]),
            ),
          ),
        ),
      ),
    );
  }
}

String _message(Object? error) => error is AppFailure
    ? error.message
    : 'Could not load jobs. Check your connection and try again.';

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job});

  final PublicJob job;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PublicJobDetailScreen(job: job),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(job.title, style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(job.organizationName, style: theme.textTheme.bodyMedium),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  Chip(
                    label: Text(
                      job.category == 'technical' ? 'Technical' : 'Business',
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  Chip(
                    avatar: const Icon(Icons.event_outlined, size: 18),
                    label: Text(
                      'Apply by ${formatDate(context, job.deadline)}',
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PublicJobDetailScreen extends StatelessWidget {
  const PublicJobDetailScreen({required this.job, super.key});

  final PublicJob job;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(job.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Text(job.title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(job.organizationName, style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text('Apply by ${formatDate(context, job.deadline)}'),
            const SizedBox(height: AppSpacing.xl),
            Text('About the role', style: theme.textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(job.description),
            if (job.requirements.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              Text('What we look for', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              for (final requirement in job.requirements)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    requirement.required
                        ? Icons.check_circle_outline
                        : Icons.add_circle_outline,
                  ),
                  title: Text(requirement.label),
                  subtitle: Text(
                    requirement.required ? 'Required' : 'Preferred',
                  ),
                ),
            ],
            if (job.instructions case final instructions?
                when instructions.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('How to apply', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(instructions),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => ApplyScreen(job: job)),
            ),
            child: const Text('Apply now'),
          ),
        ),
      ),
    );
  }
}

class ApplyScreen extends ConsumerStatefulWidget {
  const ApplyScreen({required this.job, super.key});

  final PublicJob job;

  @override
  ConsumerState<ApplyScreen> createState() => _ApplyScreenState();
}

class _ApplyScreenState extends ConsumerState<ApplyScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _text = <String, TextEditingController>{};
  final _choices = <String, Object>{};
  late final CvAttachmentService _cvService = ref.read(
    cvAttachmentServiceProvider,
  );
  PickedPdfAttachment? _cv;
  bool _consent = false;
  bool _submitting = false;
  bool _picking = false;
  String? _error;
  String? _cvError;

  @override
  void initState() {
    super.initState();
    _cvService;
    for (final field in widget.job.formFields) {
      if (field.type == 'shortText' || field.type == 'longText') {
        _text[field.fieldId] = TextEditingController();
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    for (final controller in _text.values) {
      controller.dispose();
    }
    _cvService.removeTempFile(_cv?.tempPath);
    super.dispose();
  }

  Future<void> _pickCv() async {
    setState(() {
      _picking = true;
      _cvError = null;
    });
    final service = _cvService;
    final result = await service.pickPdfFromDevice();
    if (!mounted) return;
    setState(() {
      _picking = false;
      switch (result) {
        case Success(:final value):
          if (value != null) {
            service.removeTempFile(_cv?.tempPath);
            _cv = value;
          }
        case Failure(:final failure):
          _cvError = failure.message;
      }
    });
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() {
      _cvError = _cv == null ? 'Attach your CV as a PDF.' : null;
      _error = !_consent ? 'Agree to the data notice to apply.' : null;
    });
    if (!valid || _cv == null || !_consent || _submitting) return;

    setState(() => _submitting = true);
    try {
      final bytes = await File(_cv!.tempPath!).readAsBytes();
      final answers = <String, Object>{
        for (final entry in _text.entries)
          if (entry.value.text.trim().isNotEmpty)
            entry.key: entry.value.text.trim(),
        ..._choices,
      };
      final api = await ref.read(hiringApiProvider.future);
      await api.submitApplication(
        ApplicationDraft(
          jobId: widget.job.jobId,
          fullName: _name.text.trim(),
          email: _email.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          answers: answers,
          cvFileName: _cv!.filename,
          cvBytes: bytes,
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => _ApplicationSentScreen(
            job: widget.job,
            email: _email.text.trim(),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is AppFailure
            ? error.message
            : 'Could not send your application. Try again.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Apply')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            children: [
              Text(widget.job.title, style: theme.textTheme.titleLarge),
              Text(widget.job.organizationName),
              const SizedBox(height: AppSpacing.xl),
              Text('Your details', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _name,
                readOnly: _submitting,
                decoration: const InputDecoration(labelText: 'Full name'),
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                textInputAction: TextInputAction.next,
                validator: (value) => (value?.trim().length ?? 0) < 2
                    ? 'Enter your full name.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _email,
                readOnly: _submitting,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  helperText:
                      'If you are shortlisted, your exam login is sent here.',
                ),
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                textInputAction: TextInputAction.next,
                validator: (value) => validEmail(value?.trim() ?? '')
                    ? null
                    : 'Enter a valid email address.',
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _phone,
                readOnly: _submitting,
                decoration: const InputDecoration(
                  labelText: 'Phone (optional)',
                ),
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                validator: (value) {
                  final text = value?.trim() ?? '';
                  return text.isEmpty ||
                          RegExp(r'^[0-9+() -]{6,30}$').hasMatch(text)
                      ? null
                      : 'Enter a valid phone number.';
                },
              ),
              if (widget.job.formFields.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                Text('Questions', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                for (final field in widget.job.formFields) ...[
                  _fieldInput(field),
                  const SizedBox(height: AppSpacing.md),
                ],
              ],
              const SizedBox(height: AppSpacing.lg),
              Text('CV', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(_cv?.filename ?? 'No file selected'),
                  subtitle: Text(
                    _cv == null
                        ? 'PDF, up to 10 MB'
                        : '${(_cv!.sizeBytes / 1024).ceil()} KB · ${_cv!.pageCount} page(s)',
                  ),
                  trailing: TextButton(
                    onPressed: _submitting || _picking ? null : _pickCv,
                    child: Text(_cv == null ? 'Choose PDF' : 'Change'),
                  ),
                ),
              ),
              if (_cvError case final message?)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    message,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              CheckboxListTile(
                value: _consent,
                onChanged: _submitting
                    ? null
                    : (value) => setState(() => _consent = value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  'I agree that ${widget.job.organizationName} may store and '
                  'review my details, answers and CV for this recruitment.',
                ),
              ),
              if (_error case final message?) ...[
                const SizedBox(height: AppSpacing.sm),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: _submitting ? null : _submit,
                child: Text(_submitting ? 'Sending…' : 'Send application'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fieldInput(PublicFormField field) {
    final label = field.required ? field.prompt : '${field.prompt} (optional)';
    switch (field.type) {
      case 'singleSelect':
        return DropdownButtonFormField<String>(
          initialValue: _choices[field.fieldId] as String?,
          decoration: InputDecoration(labelText: label),
          isExpanded: true,
          items: [
            for (final option in field.options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: _submitting
              ? null
              : (value) => setState(() {
                  if (value == null) {
                    _choices.remove(field.fieldId);
                  } else {
                    _choices[field.fieldId] = value;
                  }
                }),
          validator: (value) =>
              field.required && value == null ? 'Choose an option.' : null,
        );
      case 'boolean':
        return FormField<bool>(
          initialValue: _choices[field.fieldId] as bool?,
          validator: (value) =>
              field.required && value == null ? 'Choose Yes or No.' : null,
          builder: (state) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<bool>(
                emptySelectionAllowed: true,
                segments: const [
                  ButtonSegment(value: true, label: Text('Yes')),
                  ButtonSegment(value: false, label: Text('No')),
                ],
                selected: {?state.value},
                onSelectionChanged: _submitting
                    ? null
                    : (selection) {
                        final value = selection.isEmpty
                            ? null
                            : selection.first;
                        state.didChange(value);
                        setState(() {
                          if (value == null) {
                            _choices.remove(field.fieldId);
                          } else {
                            _choices[field.fieldId] = value;
                          }
                        });
                      },
              ),
              if (state.errorText case final error?)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        );
      default:
        final long = field.type == 'longText';
        return TextFormField(
          controller: _text[field.fieldId],
          readOnly: _submitting,
          decoration: InputDecoration(
            labelText: label,
            alignLabelWithHint: long,
          ),
          minLines: long ? 3 : 1,
          maxLines: long ? 6 : 1,
          maxLength: long ? 2000 : 300,
          validator: (value) =>
              field.required && (value?.trim().isEmpty ?? true)
              ? 'This question is required.'
              : null,
        );
    }
  }
}

bool validEmail(String value) =>
    value.length <= 254 &&
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);

class _ApplicationSentScreen extends StatelessWidget {
  const _ApplicationSentScreen({required this.job, required this.email});

  final PublicJob job;
  final String email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Application sent')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Icon(
              Icons.mark_email_read_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Thanks for applying to ${job.title}',
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              '${job.organizationName} will review your CV. If you are '
              'shortlisted, you will get an email at $email with your exam '
              'login and temporary password.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
