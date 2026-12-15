import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/estely_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../data/hiring_api.dart';
import '../domain/form_models.dart';
import '../domain/hiring_models.dart';
import 'cv_pdf_viewer_screen.dart';
import 'form_builder_screen.dart' show applicationFormProvider;
import 'hr_proctoring_verify_screen.dart';
import 'job_exams_screen.dart';
import 'screening_panel.dart';
import 'public_jobs_screen.dart' show formatDateTime;

final jobApplicantsProvider = FutureProvider.autoDispose
    .family<List<Applicant>, String>((ref, jobId) async {
      final api = await ref.watch(hiringApiProvider.future);
      return api.listApplicants(jobId);
    }, retry: (_, _) => null);

String _errorText(Object? error) => error is AppFailure
    ? error.message
    : 'Something went wrong. Check your connection and try again.';

/// HR portal pipeline for one job: review CVs, shortlist, invite, results.
class JobApplicantsScreen extends ConsumerStatefulWidget {
  const JobApplicantsScreen({
    required this.job,
    required this.canManageExams,
    super.key,
  });

  final Job job;
  final bool canManageExams;

  @override
  ConsumerState<JobApplicantsScreen> createState() =>
      _JobApplicantsScreenState();
}

class _JobApplicantsScreenState extends ConsumerState<JobApplicantsScreen> {
  final _selected = <String>{};
  bool _autoScreened = false;
  bool _screening = false;

  void _refresh() {
    _selected.clear();
    ref.invalidate(jobApplicantsProvider(widget.job.jobId));
  }

  /// Screens waiting applications with the HR user's own login. Runs once
  /// automatically when the list loads (covers lost background triggers) and
  /// on demand from the app bar.
  Future<void> _runScreening({required bool auto}) async {
    if (_screening) return;
    setState(() => _screening = true);
    try {
      final api = await ref.read(hiringApiProvider.future);
      final done = await api.runScreening(widget.job.jobId, retry: !auto);
      if (!mounted) return;
      if (done > 0 || !auto) {
        ref.invalidate(jobApplicantsProvider(widget.job.jobId));
      }
      if (!auto) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              done == 0
                  ? 'Nothing needed screening.'
                  : 'Screened $done application${done == 1 ? '' : 's'}.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted && !auto) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_errorText(error))));
      }
    } finally {
      if (mounted) setState(() => _screening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final applicants = ref.watch(jobApplicantsProvider(widget.job.jobId));
    final all = applicants.asData?.value ?? const <Applicant>[];
    final pendingScreening = all.any((a) => a.screeningPending);
    if (pendingScreening && !_autoScreened && !_screening) {
      _autoScreened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _runScreening(auto: true);
      });
    }
    int count(ApplicantStage stage) =>
        all.where((a) => a.stage == stage).length;

    return DefaultTabController(
      length: ApplicantStage.values.length,
      child: Builder(
        builder: (context) {
          final tabs = DefaultTabController.of(context);
          return AnimatedBuilder(
            animation: tabs,
            builder: (context, _) {
              final stage = ApplicantStage.values[tabs.index];
              final selectable =
                  stage == ApplicantStage.shortlisted ||
                  stage == ApplicantStage.invited ||
                  stage == ApplicantStage.completed;
              final selectedHere = all
                  .where(
                    (a) =>
                        a.stage == stage && _selected.contains(a.applicationId),
                  )
                  .toList();
              return Scaffold(
                appBar: AppBar(
                  title: Text(widget.job.title),
                  actions: [
                    IconButton(
                      tooltip: 'Verify exam integrity',
                      icon: const Icon(Icons.shield_outlined),
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                HrProctoringVerifyScreen(job: widget.job),
                          ),
                        );
                        if (mounted) _refresh();
                      },
                    ),
                    IconButton(
                      tooltip: 'Exams for this job',
                      icon: const Icon(Icons.quiz_outlined),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => JobExamsScreen(
                            job: widget.job,
                            canCreate: widget.canManageExams,
                          ),
                        ),
                      ),
                    ),
                    if (pendingScreening || _screening)
                      IconButton(
                        tooltip: _screening ? 'Screening…' : 'Run AI screening',
                        icon: _screening
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.auto_awesome),
                        onPressed: _screening
                            ? null
                            : () => _runScreening(auto: false),
                      ),
                    IconButton(
                      tooltip: 'Refresh',
                      icon: const Icon(Icons.refresh),
                      onPressed: _refresh,
                    ),
                  ],
                  bottom: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    onTap: (_) => setState(_selected.clear),
                    tabs: [
                      for (final item in ApplicantStage.values)
                        Tab(text: '${item.label} (${count(item)})'),
                    ],
                  ),
                ),
                body: SafeArea(
                  child: AsyncStateView<List<Applicant>>(
                    isLoading: applicants.isLoading,
                    data: applicants.asData?.value,
                    errorMessage: applicants.hasError
                        ? _errorText(applicants.error)
                        : null,
                    onRetry: _refresh,
                    builder: (context, items) => TabBarView(
                      children: [
                        for (final item in ApplicantStage.values)
                          _StageList(
                            stage: item,
                            applicants: items
                                .where((a) => a.stage == item)
                                .toList(),
                            selectable:
                                item == ApplicantStage.shortlisted ||
                                item == ApplicantStage.invited ||
                                item == ApplicantStage.completed,
                            selected: _selected,
                            onToggle: (id) => setState(() {
                              if (!_selected.remove(id)) _selected.add(id);
                            }),
                            onOpen: _openApplicant,
                            onRefresh: () async => _refresh(),
                          ),
                      ],
                    ),
                  ),
                ),
                floatingActionButton: !selectable || selectedHere.isEmpty
                    ? null
                    : switch (stage) {
                        ApplicantStage.completed =>
                          FloatingActionButton.extended(
                            onPressed: () => _release(selectedHere),
                            icon: const Icon(Icons.campaign_outlined),
                            label: Text(
                              'Release results (${selectedHere.length})',
                            ),
                          ),
                        _ => FloatingActionButton.extended(
                          onPressed: () => _invite(selectedHere),
                          icon: const Icon(Icons.send_outlined),
                          label: Text(
                            stage == ApplicantStage.invited
                                ? 'Resend invite (${selectedHere.length})'
                                : 'Invite to exam (${selectedHere.length})',
                          ),
                        ),
                      },
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _openApplicant(Applicant applicant) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ApplicantDetailScreen(
          job: widget.job,
          applicant: applicant,
          formFields:
              ref
                  .read(applicationFormProvider(widget.job.jobId))
                  .asData
                  ?.value
                  ?.fields ??
              const [],
        ),
      ),
    );
    if (changed == true && mounted) _refresh();
  }

  Future<void> _invite(List<Applicant> applicants) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => InviteSheet(
        job: widget.job,
        applicants: applicants,
        canCreateExam: widget.canManageExams,
      ),
    );
    if (sent == true && mounted) setState(_refresh);
  }

  Future<void> _release(List<Applicant> applicants) async {
    final withResult = applicants.where(
      (a) => a.hasResult && !a.resultReleased,
    );
    if (withResult.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No unreleased results in the selection.'),
        ),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Release results?'),
        content: Text(
          '${withResult.length} candidate(s) will see their score in the app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Release'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final api = await ref.read(hiringApiProvider.future);
      final released = await api.releaseResults(
        withResult.map((a) => a.applicationId).toList(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Released $released result(s).')));
      setState(_refresh);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_errorText(error))));
    }
  }
}

class _StageList extends StatelessWidget {
  const _StageList({
    required this.stage,
    required this.applicants,
    required this.selectable,
    required this.selected,
    required this.onToggle,
    required this.onOpen,
    required this.onRefresh,
  });

  final ApplicantStage stage;
  final List<Applicant> applicants;
  final bool selectable;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final ValueChanged<Applicant> onOpen;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (applicants.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            const SizedBox(height: AppSpacing.xxl),
            Icon(
              Icons.inbox_outlined,
              size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(switch (stage) {
              ApplicantStage.newApplicants => 'No new applications yet.',
              ApplicantStage.shortlisted =>
                'Shortlist applicants after reviewing their CV.',
              ApplicantStage.invited => 'No exam invitations yet.',
              ApplicantStage.completed => 'No finished exams yet.',
              ApplicantStage.rejected => 'No rejected applicants.',
            }, textAlign: TextAlign.center),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.space20,
          AppSpacing.md,
          AppSpacing.space20,
          96,
        ),
        itemCount: applicants.length + (selectable ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (context, index) {
          if (selectable && index == 0) {
            final allSelected = applicants.every(
              (a) => selected.contains(a.applicationId),
            );
            return Card(
              child: CheckboxListTile(
                value: allSelected,
                title: const Text('Select all'),
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (_) {
                  for (final applicant in applicants) {
                    if (allSelected ==
                        selected.contains(applicant.applicationId)) {
                      onToggle(applicant.applicationId);
                    }
                  }
                },
              ),
            );
          }
          final applicant = applicants[index - (selectable ? 1 : 0)];
          return _ApplicantTile(
            applicant: applicant,
            selectable: selectable,
            selected: selected.contains(applicant.applicationId),
            onToggle: () => onToggle(applicant.applicationId),
            onOpen: () => onOpen(applicant),
          );
        },
      ),
    );
  }
}

class _ApplicantTile extends StatelessWidget {
  const _ApplicantTile({
    required this.applicant,
    required this.selectable,
    required this.selected,
    required this.onToggle,
    required this.onOpen,
  });

  final Applicant applicant;
  final bool selectable;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final chips = <Widget>[
      if (applicant.shortlistSource == 'ai')
        const StatusChip(
          label: 'AI shortlisted',
          tone: StatusTone.info,
          icon: Icons.auto_awesome,
        ),
      if (applicant.matchScore case final match?)
        StatusChip(
          label: 'Match $match%',
          tone: applicant.recommendation == 'shortlist'
              ? StatusTone.success
              : StatusTone.neutral,
        )
      else if (applicant.screeningStatus == 'unreadable')
        const StatusChip(
          label: 'CV unreadable · review manually',
          tone: StatusTone.warning,
        )
      else if (applicant.screeningStatus == 'failed')
        const StatusChip(label: 'Screening failed', tone: StatusTone.error)
      else if (applicant.screeningStatus == 'queued' ||
          applicant.screeningStatus == 'processing')
        const StatusChip(label: 'Screening…', tone: StatusTone.neutral),
      if (applicant.stage == ApplicantStage.invited) ...[
        StatusChip(
          label: applicant.attemptState == 'inProgress'
              ? 'Taking exam'
              : 'Invited',
          tone: StatusTone.info,
        ),
        _emailChip(applicant.emailState),
      ],
      if (applicant.scorePercent case final percent?)
        StatusChip(
          label:
              '$percent% · ${applicant.passed == true ? 'Passed' : 'Below pass mark'}',
          tone: applicant.passed == true
              ? StatusTone.success
              : StatusTone.warning,
        ),
      if (applicant.hasResult)
        StatusChip(
          label: applicant.resultReleased ? 'Result released' : 'Not released',
          tone: StatusTone.neutral,
        ),
      if (applicant.disqualified ||
          applicant.integrityStatus == 'confirmed_cheating')
        const StatusChip(
          label: 'Cheating confirmed',
          tone: StatusTone.error,
          icon: Icons.gpp_bad_outlined,
        )
      else if (applicant.integrityStatus == 'cleared')
        const StatusChip(
          label: 'Integrity cleared',
          tone: StatusTone.success,
          icon: Icons.verified_user_outlined,
        )
      else if (applicant.violationCount > 0 ||
          applicant.integrityStatus == 'review_required')
        StatusChip(
          label: '${applicant.violationCount} flag(s) · Review',
          tone: StatusTone.warning,
          icon: Icons.shield_outlined,
        ),
    ];
    final estely = context.estely;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        leading: selectable
            ? Checkbox(value: selected, onChanged: (_) => onToggle())
            : CircleAvatar(
                backgroundColor: estely.sage,
                foregroundColor: estely.brand,
                child: Text(
                  _initials(applicant.name),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
        title: Text(
          applicant.name,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(applicant.email),
            if (chips.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: chips,
              ),
            ],
          ],
        ),
        isThreeLine: chips.isNotEmpty,
        trailing: Icon(Icons.chevron_right_rounded, color: estely.muted),
        onTap: onOpen,
      ),
    );
  }

  static Widget _emailChip(String? state) => switch (state) {
    'sent' => const StatusChip(label: 'Email sent', tone: StatusTone.success),
    'failed' => const StatusChip(label: 'Email failed', tone: StatusTone.error),
    'notConfigured' => const StatusChip(
      label: 'Login shared manually',
      tone: StatusTone.warning,
    ),
    _ => const StatusChip(label: 'Email queued', tone: StatusTone.neutral),
  };

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}

class ApplicantDetailScreen extends ConsumerStatefulWidget {
  const ApplicantDetailScreen({
    required this.job,
    required this.applicant,
    this.formFields = const [],
    super.key,
  });

  final Job job;
  final Applicant applicant;

  /// Questions of the application form, for readable answers.
  final List<FormFieldDef> formFields;

  @override
  ConsumerState<ApplicantDetailScreen> createState() =>
      _ApplicantDetailScreenState();
}

class _ApplicantDetailScreenState extends ConsumerState<ApplicantDetailScreen> {
  bool _busy = false;

  Applicant get _applicant => widget.applicant;

  Future<void> _decide(String action) async {
    final note = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          action == 'shortlist'
              ? 'Shortlist for the exam?'
              : 'Reject this applicant?',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              action == 'shortlist'
                  ? '${_applicant.name} moves to Shortlisted. You can then invite them to an exam.'
                  : '${_applicant.name} will not continue in this recruitment.',
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: note,
              decoration: const InputDecoration(
                labelText: 'Private note (optional)',
                helperText: 'Visible to your HR team only.',
              ),
              maxLines: 3,
              maxLength: 2000,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action == 'shortlist' ? 'Shortlist' : 'Reject'),
          ),
        ],
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.decide(_applicant, action, note: text.isEmpty ? null : text);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_errorText(error))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canDecide =
        _applicant.status == 'submitted' ||
        _applicant.status == 'pendingReview';
    final canReject = canDecide || _applicant.status == 'approved';
    return Scaffold(
      appBar: AppBar(title: Text(_applicant.name)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Text(_applicant.name, style: theme.textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                StatusChip(
                  label: _applicant.stage.label,
                  tone: StatusTone.info,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            _row(Icons.email_outlined, _applicant.email),
            if (_applicant.phone case final phone?)
              _row(Icons.phone_outlined, phone),
            if (_applicant.submittedAt case final at?)
              _row(Icons.schedule, 'Applied ${formatDateTime(context, at)}'),
            const SizedBox(height: AppSpacing.lg),
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.sm,
                ),
                leading: const EstelyIconBadge(
                  icon: Icons.picture_as_pdf_outlined,
                ),
                title: Text(_applicant.cvFileName ?? 'CV'),
                subtitle: Text(
                  _applicant.cvSizeBytes == null
                      ? 'PDF'
                      : 'PDF · ${(_applicant.cvSizeBytes! / 1024).ceil()} KB',
                ),
                trailing: const Icon(Icons.open_in_new),
                onTap: _applicant.cvPath == null
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CvPdfViewerScreen(
                            title: '${_applicant.name} · CV',
                            loadBytes: () async =>
                                (await ref.read(hiringApiProvider.future))
                                    .downloadCv(_applicant.cvPath!),
                          ),
                        ),
                      ),
              ),
            ),
            if (_applicant.screeningStatus != null) ...[
              const SizedBox(height: AppSpacing.lg),
              ScreeningPanel(
                applicationId: _applicant.applicationId,
                jobId: widget.job.jobId,
                onChanged: () =>
                    ref.invalidate(jobApplicantsProvider(widget.job.jobId)),
              ),
            ],
            if (widget.formFields.isNotEmpty ||
                widget.job.formFields.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Answers', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              for (final field in widget.formFields)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(field.label),
                  subtitle: Text(_answer(_applicant.answers[field.fieldId])),
                ),
              if (widget.formFields.isEmpty)
                for (final field in widget.job.formFields)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(field.prompt),
                    subtitle: Text(_answer(_applicant.answers[field.fieldId])),
                  ),
            ],
            if (_applicant.hasResult) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Exam result', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${_applicant.earnedUnits} / ${_applicant.maxUnits} points '
                '(${_applicant.scorePercent}%) · '
                '${_applicant.passed == true ? 'Passed' : 'Below pass mark'}',
              ),
            ],
            if (_applicant.invitationClosesAt case final closes?
                when _applicant.stage == ApplicantStage.invited) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Exam closes ${formatDateTime(context, closes)}'),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Decisions are yours. Review the CV and answers before shortlisting.',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
      bottomNavigationBar: canReject
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _decide('reject'),
                        child: const Text('Reject'),
                      ),
                    ),
                    if (canDecide) ...[
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: FilledButton(
                          onPressed: _busy ? null : () => _decide('shortlist'),
                          child: const Text('Shortlist'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _row(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: SelectableText(text)),
      ],
    ),
  );

  static String _answer(Object? value) => switch (value) {
    null => 'No answer',
    true => 'Yes',
    false => 'No',
    final String text when text.trim().isEmpty => 'No answer',
    _ => '$value',
  };
}

/// One-click exam invitation for one or more shortlisted applicants.
class InviteSheet extends ConsumerStatefulWidget {
  const InviteSheet({
    required this.job,
    required this.applicants,
    required this.canCreateExam,
    super.key,
  });

  final Job job;
  final List<Applicant> applicants;
  final bool canCreateExam;

  @override
  ConsumerState<InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<InviteSheet> {
  late final _message = TextEditingController(
    text:
        'Congratulations! After reviewing your CV, we have shortlisted you for '
        'the ${widget.job.title} role. The next step is an online proctored '
        'exam in the GradGate app. Please complete it within the schedule below.',
  );
  bool _scheduleStart = false;
  late DateTime _opens = DateTime.now().add(const Duration(hours: 1));
  late DateTime _closes = _defaultClose();
  String? _assessmentId;
  bool _sending = false;
  int _sentSoFar = 0;
  String? _error;

  static DateTime _defaultClose() {
    final now = DateTime.now().add(const Duration(days: 3));
    return DateTime(now.year, now.month, now.day, 23, 59);
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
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

  Future<void> _pickDate() async {
    final picked = await _pickDateTime(_closes);
    if (picked != null && mounted) {
      setState(() => _closes = picked);
    }
  }

  Future<void> _pickOpensDate() async {
    final picked = await _pickDateTime(_opens);
    if (picked != null && mounted) {
      setState(() => _opens = picked);
    }
  }

  Future<void> _send() async {
    if (_assessmentId == null) {
      setState(() => _error = 'Choose an exam.');
      return;
    }
    if (_scheduleStart &&
        _closes.isBefore(_opens.add(const Duration(minutes: 30)))) {
      setState(
        () =>
            _error = 'Closing time must be at least 30 minutes after opening.',
      );
      return;
    }
    if (_closes.isBefore(DateTime.now().add(const Duration(minutes: 30)))) {
      setState(
        () => _error = 'Choose a closing time at least 30 minutes away.',
      );
      return;
    }
    if (_message.text.trim().isEmpty) {
      setState(() => _error = 'Write a message for the candidates.');
      return;
    }
    setState(() {
      _sending = true;
      _sentSoFar = 0;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      final results = await api.inviteCandidates(
        applicationIds: widget.applicants.map((a) => a.applicationId).toList(),
        assessmentId: _assessmentId!,
        opensAt: _scheduleStart ? _opens : null,
        closesAt: _closes,
        message: _message.text.trim(),
        onProgress: (done, _) {
          if (mounted) setState(() => _sentSoFar = done);
        },
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _InviteResultsDialog(
          applicants: widget.applicants,
          results: results,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exams = ref.watch(jobExamsProvider(widget.job.jobId));
    return Padding(
      padding: EdgeInsets.only(
        left: AppSpacing.xl,
        right: AppSpacing.xl,
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Invite to exam', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              widget.applicants.length == 1
                  ? widget.applicants.single.name
                  : '${widget.applicants.length} candidates',
            ),
            const SizedBox(height: AppSpacing.lg),
            switch (exams) {
              AsyncData(:final value) when value.isEmpty => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('This job has no exam yet. Create one first.'),
                  if (widget.canCreateExam)
                    TextButton(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ExamBuilderScreen(job: widget.job),
                          ),
                        );
                        ref.invalidate(jobExamsProvider(widget.job.jobId));
                      },
                      child: const Text('Create exam'),
                    ),
                ],
              ),
              AsyncData(:final value) => DropdownButtonFormField<String>(
                initialValue: _assessmentId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Exam'),
                items: [
                  for (final exam in value)
                    DropdownMenuItem(
                      value: exam.assessmentId,
                      child: Text(
                        '${exam.title} · ${exam.questionCount} questions · ${exam.durationMinutes} min',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _sending
                    ? null
                    : (value) => setState(() => _assessmentId = value),
              ),
              AsyncError(:final error) => Text(_errorText(error)),
              _ => const LinearProgressIndicator(),
            },
            const SizedBox(height: AppSpacing.md),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _scheduleStart,
              onChanged: _sending
                  ? null
                  : (v) => setState(() => _scheduleStart = v),
              title: const Text('Schedule start time'),
              subtitle: const Text(
                'Off = candidates can start immediately upon signing in.',
              ),
            ),
            if (_scheduleStart)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.play_circle_outline),
                title: const Text('Exam opens'),
                subtitle: Text(formatDateTime(context, _opens.toUtc())),
                trailing: TextButton(
                  onPressed: _sending ? null : _pickOpensDate,
                  child: const Text('Change'),
                ),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: const Text('Exam closes'),
              subtitle: Text(formatDateTime(context, _closes.toUtc())),
              trailing: TextButton(
                onPressed: _sending ? null : _pickDate,
                child: const Text('Change'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _message,
              readOnly: _sending,
              minLines: 3,
              maxLines: 8,
              maxLength: 3000,
              decoration: const InputDecoration(
                labelText: 'Message',
                alignLabelWithHint: true,
                helperText: 'Each shortlisted candidate receives a unique temporary password (valid for 3 sign-ins) emailed to their registered address.',
                helperMaxLines: 3,
              ),
            ),
            if (_sending && widget.applicants.length > 1) ...[
              const SizedBox(height: AppSpacing.sm),
              LinearProgressIndicator(
                value: widget.applicants.isEmpty
                    ? null
                    : _sentSoFar / widget.applicants.length,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Sending invitations ($_sentSoFar / ${widget.applicants.length})…',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (_error case final message?) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(message, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send_outlined),
              label: Text(_sending ? 'Sending…' : 'Send invitation'),
            ),
          ],
        ),
      ),
    );
  }
}

class _InviteResultsDialog extends StatelessWidget {
  const _InviteResultsDialog({required this.applicants, required this.results});

  final List<Applicant> applicants;
  final List<InviteOutcome> results;

  @override
  Widget build(BuildContext context) {
    final names = {for (final a in applicants) a.applicationId: a.name};
    final manual = results.where((r) => r.ok && r.temporaryPassword != null);
    return AlertDialog(
      title: const Text('Invitations'),
      content: SizedBox(
        width: 480,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (manual.isNotEmpty) ...[
              const Text(
                'Email is not set up or could not be sent for some candidates. '
                'Share these logins privately. They are shown only once.',
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            for (final result in results)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  result.ok
                      ? (result.emailState == 'sent'
                            ? Icons.mark_email_read_outlined
                            : Icons.key_outlined)
                      : Icons.error_outline,
                ),
                title: Text(
                  names[result.applicationId] ?? result.applicationId,
                ),
                subtitle: Text(switch (result) {
                  InviteOutcome(ok: false, :final reason) =>
                    reason ?? 'Not invited.',
                  InviteOutcome(emailState: 'sent') => 'Invitation emailed.',
                  InviteOutcome(:final login, :final temporaryPassword) =>
                    'Login: $login\nTemporary password: $temporaryPassword',
                }),
                trailing: result.temporaryPassword == null
                    ? null
                    : IconButton(
                        tooltip: 'Copy login',
                        icon: const Icon(Icons.copy),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text:
                                  'Login: ${result.login}\nTemporary password: ${result.temporaryPassword}',
                            ),
                          );
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            const SnackBar(content: Text('Login copied.')),
                          );
                        },
                      ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
