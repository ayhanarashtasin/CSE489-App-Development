import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../data/hiring_api.dart';
import '../domain/form_models.dart';

final applicationFormProvider = FutureProvider.autoDispose
    .family<ApplicationForm?, String>((ref, jobId) async {
      final api = await ref.watch(hiringApiProvider.future);
      return api.getForm(jobId);
    }, retry: (_, _) => null);

String _errorText(Object? error) => error is AppFailure
    ? error.message
    : 'Something went wrong. Check your connection and try again.';

/// "Create link": HR builds the application form for a job, sets the screening
/// rules, and shares one public link (D024-D027).
class FormBuilderScreen extends ConsumerStatefulWidget {
  const FormBuilderScreen({
    required this.job,
    this.existing,
    this.baseUrl = FormLink.base,
    super.key,
  });

  final Job job;
  final ApplicationForm? existing;

  /// Public address of the form site; injectable for tests.
  final String baseUrl;

  @override
  ConsumerState<FormBuilderScreen> createState() => _FormBuilderScreenState();
}

class _FormBuilderScreenState extends ConsumerState<FormBuilderScreen> {
  late final _title = TextEditingController(
    text: widget.existing?.title ?? '${widget.job.title} application',
  );
  late final _intro = TextEditingController(
    text:
        widget.existing?.intro ??
        'Tell us a little about yourself and attach your CV.',
  );
  final _minCgpa = TextEditingController();
  final _university = TextEditingController();
  late List<FormFieldDef> _fields = [
    ...(widget.existing?.fields ??
        [
          FormFieldDef.preset(FieldSemantic.university),
          FormFieldDef.preset(FieldSemantic.cgpa),
          FormFieldDef.preset(FieldSemantic.degree),
          FormFieldDef.preset(FieldSemantic.linkedin),
        ]),
  ];
  late ScreeningRules _rules =
      widget.existing?.screening ?? const ScreeningRules();
  ApplicationForm? _saved;
  bool _saving = false;
  bool _toggling = false;
  bool _dirty = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _saved = widget.existing;
    _minCgpa.text = _rules.minCgpa == null ? '' : _trim(_rules.minCgpa!);
  }

  @override
  void dispose() {
    _title.dispose();
    _intro.dispose();
    _minCgpa.dispose();
    _university.dispose();
    super.dispose();
  }

  static String _trim(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : '$value';

  FormFieldDef? _field(FieldSemantic semantic) {
    for (final field in _fields) {
      if (field.semantic == semantic) return field;
    }
    return null;
  }

  void _touch(VoidCallback change) => setState(() {
    change();
    _dirty = true;
    _error = null;
  });

  String? get _link {
    final slug = _saved?.slug;
    return slug == null ? null : FormLink.url(slug, baseUrl: widget.baseUrl);
  }

  Future<void> _save() async {
    if (_saving) return;
    final cgpa = _field(FieldSemantic.cgpa);
    double? minCgpa;
    if (_minCgpa.text.trim().isNotEmpty) {
      minCgpa = double.tryParse(_minCgpa.text.trim());
      if (minCgpa == null ||
          minCgpa < 0 ||
          (cgpa?.max != null && minCgpa > cgpa!.max!)) {
        setState(
          () => _error =
              'Minimum CGPA must be a number between 0 and ${_trim(cgpa?.max ?? 4)}.',
        );
        return;
      }
    }
    if (_title.text.trim().length < 3) {
      setState(
        () => _error = 'Give the form a title of at least 3 characters.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      final saved = await api.saveForm(
        jobId: widget.job.jobId,
        title: _title.text.trim(),
        intro: _intro.text.trim(),
        fields: _fields,
        screening: minCgpa == null
            ? _rules.copyWith(clearMinCgpa: true)
            : _rules.copyWith(minCgpa: minCgpa),
      );
      ref.invalidate(applicationFormProvider(widget.job.jobId));
      if (!mounted) return;
      setState(() {
        _saved = saved;
        _dirty = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Form saved.')));
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleOpen(bool open) async {
    if (_saved == null || _toggling) return;
    setState(() => _toggling = true);
    try {
      final api = await ref.read(hiringApiProvider.future);
      final updated = await api.setFormOpen(widget.job.jobId, open: open);
      ref.invalidate(applicationFormProvider(widget.job.jobId));
      if (mounted) setState(() => _saved = updated);
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _copy(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Link copied.')));
  }

  Future<void> _share(String link) => SharePlus.instance.share(
    ShareParams(
      text: 'We are hiring: ${widget.job.title}. Apply here (CV as PDF): $link',
      subject: widget.job.title,
    ),
  );

  Future<void> _addQuestion() async {
    final choice = await showModalBottomSheet<_NewQuestion>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _AddQuestionSheet(
        used: {for (final f in _fields) ?f.semantic},
        full: _fields.length >= 30,
      ),
    );
    if (choice == null || !mounted) return;
    final base = choice.semantic != null
        ? FormFieldDef.preset(choice.semantic!)
        : FormFieldDef(
            fieldId: _newId(),
            kind: choice.kind!,
            label: switch (choice.kind!) {
              FieldKind.select => 'Choose one',
              FieldKind.yesNo => 'Yes or no question',
              FieldKind.number => 'Number',
              FieldKind.longText => 'Long answer',
              FieldKind.url => 'Link',
              FieldKind.email => 'Email',
              _ => 'Question',
            },
            options: choice.kind == FieldKind.select
                ? const ['Option 1', 'Option 2']
                : const [],
          );
    final edited = await _editQuestion(base);
    if (edited != null) _touch(() => _fields = [..._fields, edited]);
  }

  String _newId() {
    final id = ref.read(idGeneratorProvider).nextRequestId().split('_').last;
    return 'q${id.substring(0, 8)}';
  }

  Future<FormFieldDef?> _editQuestion(FormFieldDef field) =>
      showModalBottomSheet<FormFieldDef>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => _EditQuestionSheet(field: field),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final link = _link;
    final published = widget.job.status == JobStatus.published;
    final cgpa = _field(FieldSemantic.cgpa);
    final university = _field(FieldSemantic.university);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create link'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Text(widget.job.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            if (!published)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.md),
                child: InfoBanner(
                  title: 'Publish the job first',
                  message: 'This job is not published, so the link cannot accept applications yet. Publish it in the Jobs tab.',
                  tone: StatusTone.warning,
                ),
              ),
            if (_saved != null) _linkCard(theme, link, published),
            _section('Form details'),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Form title'),
              maxLength: 120,
              onChanged: (_) => _touch(() {}),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _intro,
              decoration: const InputDecoration(
                labelText: 'Introduction (optional)',
                alignLabelWithHint: true,
              ),
              minLines: 2,
              maxLines: 5,
              maxLength: 2000,
              onChanged: (_) => _touch(() {}),
            ),
            _section('Questions'),
            Text(
              'Every applicant always gives their name, email, phone (optional) and a PDF CV. Add what else you need.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final builtIn in const [
              ('Full name', 'Required'),
              ('Email', 'Required · exam login is sent here'),
              ('Phone', 'Optional'),
              ('CV (PDF, up to 10 MB)', 'Required'),
            ])
              ListTile(
                dense: true,
                leading: const Icon(Icons.lock_outline, size: 20),
                title: Text(builtIn.$1),
                subtitle: Text(builtIn.$2),
              ),
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: (from, to) => _touch(() {
                final item = _fields.removeAt(from);
                _fields.insert(to, item);
                _fields = [..._fields];
              }),
              children: [
                for (final (index, field) in _fields.indexed)
                  Card(
                    key: ValueKey(field.fieldId),
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: index,
                        child: const Icon(Icons.drag_indicator),
                      ),
                      title: Text(field.label),
                      subtitle: Text(
                        [
                          field.kind.label,
                          field.required ? 'Required' : 'Optional',
                          if (field.semantic != null)
                            'Used for ${field.semantic!.label}',
                        ].join(' · '),
                      ),
                      onTap: () async {
                        final edited = await _editQuestion(field);
                        if (edited != null) {
                          _touch(() {
                            _fields = [
                              for (final f in _fields)
                                f.fieldId == field.fieldId ? edited : f,
                            ];
                            if (field.semantic == FieldSemantic.cgpa &&
                                _rules.minCgpa != null &&
                                edited.max != null &&
                                _rules.minCgpa! > edited.max!) {
                              _minCgpa.clear();
                            }
                          });
                        }
                      },
                      trailing: IconButton(
                        tooltip: 'Remove ${field.label}',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _touch(() {
                          _fields = [
                            for (final f in _fields)
                              if (f.fieldId != field.fieldId) f,
                          ];
                          if (field.semantic == FieldSemantic.cgpa) {
                            _minCgpa.clear();
                          }
                          if (field.semantic == FieldSemantic.university) {
                            _rules = _rules.copyWith(universities: const []);
                          }
                        }),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _addQuestion,
              icon: const Icon(Icons.add),
              label: const Text('Add question'),
            ),
            _section('AI screening'),
            _screeningCard(theme, cgpa, university),
            if (_error case final message?) ...[
              const SizedBox(height: AppSpacing.md),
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
              onPressed: _saving ? null : _save,
              child: Text(
                _saving
                    ? 'Saving…'
                    : _saved == null
                    ? 'Save and create link'
                    : _dirty
                    ? 'Save changes'
                    : 'Saved',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String text) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _linkCard(ThemeData theme, String? link, bool published) => Container(
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          EstelyPalette.brandGroundTop,
          EstelyPalette.brandGroundBottom,
        ],
      ),
      borderRadius: BorderRadius.circular(AppSpacing.featureRadius),
    ),
    padding: const EdgeInsets.all(AppSpacing.space20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: EstelyPalette.nightGlass,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: EstelyPalette.nightGlassLine),
              ),
              child: const Icon(
                Icons.link,
                size: 18,
                color: EstelyPalette.brandGroundInk,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Text(
              'Application link',
              style: theme.textTheme.titleMedium?.copyWith(
                color: EstelyPalette.brandGroundInk,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (link != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: EstelyPalette.nightGlass,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: EstelyPalette.nightGlassLine),
            ),
            child: SelectableText(
              link,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: EstelyPalette.brandGroundInk,
              ),
            ),
          )
        else
          Text(
            'The link address is not configured in this build (PUBLIC_FORM_URL). Link code: ${_saved!.slug}',
            style: const TextStyle(color: EstelyPalette.brandGroundMuted),
          ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: EstelyPalette.nightGlass,
                foregroundColor: EstelyPalette.brandGroundInk,
                side: const BorderSide(color: EstelyPalette.nightGlassLine),
              ),
              onPressed: link == null ? null : () => _copy(link),
              icon: const Icon(Icons.copy),
              label: const Text('Copy link'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: EstelyPalette.brandGroundAccent,
                foregroundColor: EstelyPalette.brandGroundBottom,
              ),
              onPressed: link == null ? null : () => _share(link),
              icon: const Icon(Icons.share),
              label: const Text('Share'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: EstelyPalette.brandGroundBottom,
          activeTrackColor: EstelyPalette.brandGroundAccent,
          title: const Text(
            'Accepting applications',
            style: TextStyle(
              color: EstelyPalette.brandGroundInk,
              fontWeight: FontWeight.w700,
            ),
          ),
          subtitle: Text(
            _saved!.isOpen
                ? (published
                      ? 'Anyone with the link can apply.'
                      : 'Open, but the job is not published yet.')
                : 'Closed. Turn on to start collecting CVs.',
            style: const TextStyle(color: EstelyPalette.brandGroundMuted),
          ),
          value: _saved!.isOpen,
          onChanged: _toggling ? null : _toggleOpen,
        ),
        if (_dirty)
          const Text(
            'You have unsaved changes. Save them so applicants see the latest form.',
            style: TextStyle(color: EstelyPalette.brandGroundAccent),
          ),
      ],
    ),
  );

  Widget _screeningCard(
    ThemeData theme,
    FormFieldDef? cgpa,
    FormFieldDef? university,
  ) {
    final requirements = widget.job.requirements;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              requirements.isEmpty
                  ? 'This job has no requirements yet. Add some in the Jobs tab so the AI has something to compare each CV with.'
                  : 'Each CV is compared with the job requirements: ${requirements.map((r) => r.label).join(', ')}.',
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Pass mark: ${_rules.passScore}',
              style: theme.textTheme.titleSmall,
            ),
            Slider(
              value: _rules.passScore.toDouble(),
              max: 100,
              divisions: 20,
              label: '${_rules.passScore}',
              semanticFormatterCallback: (v) => 'Pass mark ${v.round()}',
              onChanged: (value) => _touch(
                () => _rules = _rules.copyWith(passScore: value.round()),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Shortlist matches automatically'),
              subtitle: const Text(
                'Applicants at or above the pass mark move to Shortlisted so you can review them. The AI never rejects anyone, and nobody is contacted until you invite them.',
              ),
              value: _rules.autoShortlist,
              onChanged: (value) =>
                  _touch(() => _rules = _rules.copyWith(autoShortlist: value)),
            ),
            if (cgpa != null) ...[
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _minCgpa,
                decoration: InputDecoration(
                  labelText: 'Minimum CGPA (optional)',
                  suffixText: 'out of ${_trim(cgpa.max ?? 4)}',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => _touch(() {}),
              ),
            ],
            if (university != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text('Universities', style: theme.textTheme.titleSmall),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final name in _rules.universities)
                    InputChip(
                      label: Text(name),
                      onDeleted: () => _touch(
                        () => _rules = _rules.copyWith(
                          universities: [
                            for (final u in _rules.universities)
                              if (u != name) u,
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              TextField(
                controller: _university,
                decoration: InputDecoration(
                  labelText: 'Add a university',
                  suffixIcon: IconButton(
                    tooltip: 'Add university',
                    icon: const Icon(Icons.add),
                    onPressed: _addUniversity,
                  ),
                ),
                onSubmitted: (_) => _addUniversity(),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_rules.universities.isNotEmpty)
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Preferred')),
                    ButtonSegment(value: true, label: Text('Required')),
                  ],
                  selected: {_rules.universityRequired},
                  onSelectionChanged: (value) => _touch(
                    () => _rules = _rules.copyWith(
                      universityRequired: value.first,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  void _addUniversity() {
    final name = _university.text.trim();
    if (name.length < 2) return;
    if (_rules.universities.any((u) => u.toLowerCase() == name.toLowerCase())) {
      _university.clear();
      return;
    }
    _touch(() {
      _rules = _rules.copyWith(universities: [..._rules.universities, name]);
      _university.clear();
    });
  }
}

class _NewQuestion {
  const _NewQuestion({this.semantic, this.kind});
  final FieldSemantic? semantic;
  final FieldKind? kind;
}

class _AddQuestionSheet extends StatelessWidget {
  const _AddQuestionSheet({required this.used, required this.full});

  final Set<FieldSemantic> used;
  final bool full;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        children: [
          Text('Add a question', style: theme.textTheme.titleLarge),
          if (full)
            const Padding(
              padding: EdgeInsets.only(top: AppSpacing.sm),
              child: Text('A form can have up to 30 questions.'),
            ),
          const SizedBox(height: AppSpacing.md),
          Text('Common questions', style: theme.textTheme.titleSmall),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final semantic in FieldSemantic.values)
                ActionChip(
                  label: Text(semantic.label),
                  onPressed: full || used.contains(semantic)
                      ? null
                      : () => Navigator.pop(
                          context,
                          _NewQuestion(semantic: semantic),
                        ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Your own question', style: theme.textTheme.titleSmall),
          for (final kind in FieldKind.values)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(switch (kind) {
                FieldKind.text => Icons.short_text,
                FieldKind.longText => Icons.notes,
                FieldKind.email => Icons.alternate_email,
                FieldKind.number => Icons.pin_outlined,
                FieldKind.select => Icons.arrow_drop_down_circle_outlined,
                FieldKind.yesNo => Icons.toggle_on_outlined,
                FieldKind.url => Icons.link,
              }),
              title: Text(kind.label),
              enabled: !full,
              onTap: () => Navigator.pop(context, _NewQuestion(kind: kind)),
            ),
        ],
      ),
    );
  }
}

class _EditQuestionSheet extends StatefulWidget {
  const _EditQuestionSheet({required this.field});

  final FormFieldDef field;

  @override
  State<_EditQuestionSheet> createState() => _EditQuestionSheetState();
}

class _EditQuestionSheetState extends State<_EditQuestionSheet> {
  late final _label = TextEditingController(text: widget.field.label);
  late final _help = TextEditingController(text: widget.field.help ?? '');
  late final _options = TextEditingController(
    text: widget.field.options.join('\n'),
  );
  late final _min = TextEditingController(
    text: widget.field.min == null ? '' : _fmt(widget.field.min!),
  );
  late final _max = TextEditingController(
    text: widget.field.max == null ? '' : _fmt(widget.field.max!),
  );
  late bool _required = widget.field.required;
  late double _scale = widget.field.max ?? 4;
  String? _error;

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : '$v';

  @override
  void dispose() {
    _label.dispose();
    _help.dispose();
    _options.dispose();
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _save() {
    final label = _label.text.trim();
    if (label.isEmpty || label.length > 120) {
      setState(() => _error = 'Write the question (up to 120 characters).');
      return;
    }
    var field = widget.field.copyWith(
      label: label,
      required: _required,
      help: _help.text.trim(),
      clearHelp: _help.text.trim().isEmpty,
    );
    if (field.kind == FieldKind.select) {
      final options = _options.text
          .split('\n')
          .map((o) => o.trim())
          .where((o) => o.isNotEmpty)
          .toSet()
          .toList();
      if (options.length < 2 || options.length > 30) {
        setState(() => _error = 'Add 2 to 30 different options, one per line.');
        return;
      }
      field = field.copyWith(options: options);
    }
    if (field.kind == FieldKind.number) {
      if (field.semantic == FieldSemantic.cgpa) {
        field = field.copyWith(min: 0, max: _scale);
      } else {
        final min = double.tryParse(_min.text.trim());
        final max = double.tryParse(_max.text.trim());
        if ((_min.text.trim().isNotEmpty && min == null) ||
            (_max.text.trim().isNotEmpty && max == null) ||
            (min != null && max != null && min >= max)) {
          setState(() => _error = 'The minimum must be below the maximum.');
          return;
        }
        field = FormFieldDef(
          fieldId: field.fieldId,
          kind: field.kind,
          label: field.label,
          required: field.required,
          min: min,
          max: max,
          semantic: field.semantic,
          help: field.help,
        );
      }
    }
    Navigator.pop(context, field);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final field = widget.field;
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.lg,
        right: AppSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Edit question · ${field.kind.label}',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _label,
              decoration: const InputDecoration(labelText: 'Question'),
              maxLength: 120,
            ),
            TextField(
              controller: _help,
              decoration: const InputDecoration(
                labelText: 'Help text (optional)',
              ),
              maxLength: 200,
            ),
            if (field.kind == FieldKind.select)
              TextField(
                controller: _options,
                decoration: const InputDecoration(
                  labelText: 'Options (one per line)',
                  alignLabelWithHint: true,
                ),
                minLines: 3,
                maxLines: 8,
              ),
            if (field.kind == FieldKind.number &&
                field.semantic == FieldSemantic.cgpa) ...[
              const SizedBox(height: AppSpacing.sm),
              Text('CGPA scale', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 4, label: Text('Out of 4')),
                  ButtonSegment(value: 5, label: Text('Out of 5')),
                  ButtonSegment(value: 10, label: Text('Out of 10')),
                ],
                selected: {_scale},
                onSelectionChanged: (value) =>
                    setState(() => _scale = value.first),
              ),
            ] else if (field.kind == FieldKind.number)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _min,
                      decoration: const InputDecoration(
                        labelText: 'Minimum (optional)',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: TextField(
                      controller: _max,
                      decoration: const InputDecoration(
                        labelText: 'Maximum (optional)',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                    ),
                  ),
                ],
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Required'),
              value: _required,
              onChanged: (value) => setState(() => _required = value),
            ),
            if (_error case final message?)
              Text(message, style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: AppSpacing.md),
            FilledButton(onPressed: _save, child: const Text('Done')),
          ],
        ),
      ),
    );
  }
}
