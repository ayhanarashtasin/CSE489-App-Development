import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/estely_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';
import 'public_jobs_screen.dart' show formatDateTime;

/// Connected 3-tier HR Cheating Verification Dashboard (inspired by
/// D:\cuet_Hackathon CheatingVerify.jsx, D029-D032):
///   - Tier 1: Overview stats & status filter chips
///   - Tier 2: Per-candidate integrity cards (score separated from flags)
///   - Tier 3: Candidate Evidence Dossier (snapshot lightbox + voice transcripts
///             + app-switch logs + Dismiss / Confirm Cheating actions)
class HrProctoringVerifyScreen extends ConsumerStatefulWidget {
  const HrProctoringVerifyScreen({required this.job, super.key});

  final Job job;

  @override
  ConsumerState<HrProctoringVerifyScreen> createState() =>
      _HrProctoringVerifyScreenState();
}

class _HrProctoringVerifyScreenState
    extends ConsumerState<HrProctoringVerifyScreen> {
  String _filter = 'all';
  String _search = '';
  bool _loading = true;
  String? _error;
  List<ProctoringCandidateSummary> _items = const [];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      final rows = await api.listJobProctoringSummary(widget.job.jobId);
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
            : 'Could not load proctoring records.';
      });
    }
  }

  List<ProctoringCandidateSummary> get _filtered => _items.where((c) {
    if (_filter != 'all' && c.integrityStatus != _filter) return false;
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      if (!c.applicantName.toLowerCase().contains(q) &&
          !c.applicantEmail.toLowerCase().contains(q)) {
        return false;
      }
    }
    return true;
  }).toList();

  @override
  Widget build(BuildContext context) {
    final reviewCount = _items
        .where((c) => c.integrityStatus == 'review_required')
        .length;
    final confirmedCount = _items
        .where((c) => c.integrityStatus == 'confirmed_cheating')
        .length;
    final cleanCount = _items
        .where(
          (c) => c.integrityStatus == 'clean' || c.integrityStatus == 'cleared',
        )
        .length;

    return Scaffold(
      appBar: AppBar(
        title: Text('Integrity Verify · ${widget.job.title}'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Tier 1 overview metrics
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _statBox('Total', '${_items.length}', StatusTone.neutral),
                      const SizedBox(width: AppSpacing.sm),
                      _statBox('To review', '$reviewCount', StatusTone.warning),
                      const SizedBox(width: AppSpacing.sm),
                      _statBox('Cheating', '$confirmedCount', StatusTone.error),
                      const SizedBox(width: AppSpacing.sm),
                      _statBox('Clean', '$cleanCount', StatusTone.success),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Search candidate name or email…',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.pillRadius,
                        ),
                        borderSide: BorderSide(color: context.estely.line),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          AppSpacing.pillRadius,
                        ),
                        borderSide: BorderSide(color: context.estely.line),
                      ),
                    ),
                    onChanged: (v) => setState(() => _search = v.trim()),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const [
                          ('all', 'All'),
                          ('review_required', 'Needs review'),
                          ('confirmed_cheating', 'Cheating confirmed'),
                          ('cleared', 'Cleared'),
                          ('clean', 'Clean'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(
                              right: AppSpacing.xs,
                            ),
                            child: FilterChip(
                              label: Text(entry.$2),
                              selected: _filter == entry.$1,
                              onSelected: (_) =>
                                  setState(() => _filter = entry.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Tier 2 candidate list
            Expanded(
              child: AsyncStateView<List<ProctoringCandidateSummary>>(
                isLoading: _loading,
                data: _filtered,
                errorMessage: _error,
                onRetry: _load,
                isEmpty: (rows) => rows.isEmpty,
                emptyTitle: _items.isEmpty
                    ? 'No exam attempts yet'
                    : 'No candidates match this filter',
                emptySubtitle: _items.isEmpty
                    ? 'Completed and in-progress candidate exams will appear here with snapshots, transcripts, and app-leave logs.'
                    : 'Clear the search or select All.',
                builder: (context, rows) => RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) =>
                        _candidateCard(rows[index]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statBox(String label, String value, StatusTone tone) {
    final semantic = context.semanticColors;
    final accent = switch (tone) {
      StatusTone.success => semantic.success,
      StatusTone.warning => semantic.warning,
      StatusTone.error => semantic.error,
      StatusTone.info => semantic.info,
      StatusTone.neutral => context.estely.ink,
    };
    return Expanded(
      child: EstelyMetricTile(label: label, value: value, valueColor: accent),
    );
  }

  Widget _candidateCard(ProctoringCandidateSummary c) {
    final (statusLabel, statusTone) = switch (c.integrityStatus) {
      'confirmed_cheating' => ('Cheating confirmed', StatusTone.error),
      'review_required' => ('Needs review', StatusTone.warning),
      'cleared' => ('Cleared by HR', StatusTone.success),
      _ => ('Clean', StatusTone.success),
    };
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final changed = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (_) => CandidateProctorDossierScreen(summary: c),
            ),
          );
          if (changed == true && mounted) await _load();
        },
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.applicantName,
                          style: Theme.of(context).textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          c.applicantEmail,
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  StatusChip(label: statusLabel, tone: statusTone),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  if (c.scorePercent case final pct?)
                    StatusChip(
                      label: 'Exam $pct%',
                      tone: c.passed == true
                          ? StatusTone.success
                          : StatusTone.neutral,
                    ),
                  if (c.terminationReason == 'app_switch_limit')
                    const StatusChip(
                      label: 'Auto-ended (left app)',
                      tone: StatusTone.error,
                      icon: Icons.exit_to_app,
                    ),
                  if (c.phoneCount > 0)
                    StatusChip(
                      label: 'Phone ×${c.phoneCount}',
                      tone: StatusTone.error,
                      icon: Icons.smartphone,
                    ),
                  if (c.personCount > 0)
                    StatusChip(
                      label: 'Human ×${c.personCount}',
                      tone: StatusTone.warning,
                      icon: Icons.groups_outlined,
                    ),
                  if (c.speechCount > 0)
                    StatusChip(
                      label: 'Voice ×${c.speechCount}',
                      tone: StatusTone.warning,
                      icon: Icons.record_voice_over_outlined,
                    ),
                  if (c.appSwitchCount > 0)
                    StatusChip(
                      label: 'Left app ×${c.appSwitchCount}',
                      tone: StatusTone.warning,
                      icon: Icons.tab_unselected,
                    ),
                  if (c.screenshotCount > 0)
                    StatusChip(
                      label: 'Screenshot ×${c.screenshotCount}',
                      tone: StatusTone.error,
                      icon: Icons.screenshot_outlined,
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

/// Tier 3: Full evidence dossier for one candidate's exam attempt.
class CandidateProctorDossierScreen extends ConsumerStatefulWidget {
  const CandidateProctorDossierScreen({required this.summary, super.key});

  final ProctoringCandidateSummary summary;

  @override
  ConsumerState<CandidateProctorDossierScreen> createState() =>
      _CandidateProctorDossierScreenState();
}

class _CandidateProctorDossierScreenState
    extends ConsumerState<CandidateProctorDossierScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _changed = false;
  String? _error;
  List<ProctorEventRecord> _events = const [];
  final _imageCache = <String, Uint8List>{};

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      final rows = await api.listAttemptProctorEvents(widget.summary.attemptId);
      if (!mounted) return;
      setState(() {
        _events = rows;
        _loading = false;
      });
      // Lazily fetch violation snapshots from private Storage.
      for (final ev in rows) {
        final path = ev.evidenceStoragePath;
        if (path != null && !_imageCache.containsKey(path)) {
          _fetchSnapshot(path).ignore();
        }
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is AppFailure
            ? error.message
            : 'Could not load proctoring timeline.';
      });
    }
  }

  Future<void> _fetchSnapshot(String path) async {
    try {
      final api = await ref.read(hiringApiProvider.future);
      final bytes = await api.downloadProctorEvidence(path);
      if (mounted && bytes.isNotEmpty) {
        setState(() => _imageCache[path] = bytes);
      }
    } catch (_) {}
  }

  Future<String?> _askReason({
    required String title,
    required String hint,
    required String confirmLabel,
  }) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => _ReviewReasonDialog(
        title: title,
        hint: hint,
        confirmLabel: confirmLabel,
      ),
    );
    if (reason == null) return null;
    if (reason.length < 3) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Please write a short reason (at least 3 characters).',
            ),
          ),
        );
      }
      return null;
    }
    return reason;
  }

  Future<void> _reviewAll(String outcome) async {
    final confirm = outcome == 'confirmedPolicyIssue';
    final reason = await _askReason(
      title: confirm
          ? 'Confirm cheating & disqualify?'
          : 'Clear candidate (mark clean)?',
      hint: confirm
          ? 'e.g. Mobile phone clearly visible in snapshots at 04:12 and 06:05'
          : 'e.g. False alarm — family member walked behind camera briefly',
      confirmLabel: confirm ? 'Confirm cheating' : 'Mark clean',
    );
    if (reason == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.reviewCandidateProctoring(
        attemptId: widget.summary.attemptId,
        outcome: outcome,
        reason: reason,
      );
      _changed = true;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              confirm
                  ? 'Cheating confirmed and candidate disqualified.'
                  : 'Candidate cleared.',
            ),
          ),
        );
        await _load();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppFailure ? error.message : 'Could not save review.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reviewSingle(ProctorEventRecord ev, String outcome) async {
    final confirm = outcome == 'confirmedPolicyIssue';
    final reason = await _askReason(
      title: confirm ? 'Confirm this violation?' : 'Dismiss as false positive?',
      hint: confirm
          ? 'State what you verified in the snapshot/transcript.'
          : 'Explain why this observation is benign.',
      confirmLabel: confirm ? 'Confirm' : 'Dismiss',
    );
    if (reason == null || !mounted) return;
    setState(() => _saving = true);
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.reviewProctorEvent(
        eventId: ev.eventId,
        outcome: outcome,
        reason: reason,
      );
      _changed = true;
      if (mounted) await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is AppFailure ? error.message : 'Could not save review.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openLightbox(Uint8List bytes, String title) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(title),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  String _formatElapsed(int ms) {
    final totalSec = ms ~/ 1000;
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _eventTitle(String type) => switch (type) {
    'phoneVisible' => 'Mobile Phone Detected',
    'additionalPersonVisible' => 'Multiple Humans Detected',
    'personNotVisible' => 'Candidate Left Camera View',
    'cameraPossiblyObstructed' => 'Camera Blocked / Low Light',
    'speechActivity' => 'Voice / Speech Detected',
    'appBackgrounded' => 'Left / Minimized Exam App',
    'multiWindowDetected' => 'Split-Screen / Multi-Window',
    'screenshotAttempted' => 'Screenshot Attempt Detected',
    'cameraUnavailable' => 'Camera Unavailable',
    'microphoneUnavailable' => 'Microphone Unavailable',
    _ => type,
  };

  @override
  Widget build(BuildContext context) {
    final s = widget.summary;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(title: Text(s.applicantName)),
        body: SafeArea(
          child: AsyncStateView<List<ProctorEventRecord>>(
            isLoading: _loading,
            data: _events,
            errorMessage: _error,
            onRetry: _load,
            builder: (context, events) => ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                110,
              ),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.assessmentTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(s.applicantEmail),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            if (s.scorePercent case final pct?)
                              StatusChip(
                                label:
                                    'MCQ Score: ${s.earnedUnits}/${s.maxUnits} ($pct%)',
                                tone: s.passed == true
                                    ? StatusTone.success
                                    : StatusTone.neutral,
                              ),
                            StatusChip(
                              label: 'Flags: ${s.totalViolations}',
                              tone: s.totalViolations > 0
                                  ? StatusTone.warning
                                  : StatusTone.success,
                            ),
                            if (s.terminationReason == 'app_switch_limit')
                              const StatusChip(
                                label: 'Ended automatically (app leave)',
                                tone: StatusTone.error,
                              ),
                          ],
                        ),
                        if (s.submittedAt case final at?) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Submitted ${formatDateTime(context, at)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Integrity Evidence Timeline (${events.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (events.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: Text(
                        'No proctoring alerts were recorded during this exam.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  for (final ev in events) _eventCard(ev),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _saving ? null : () => _reviewAll('dismissed'),
                    icon: const Icon(Icons.verified_user_outlined),
                    label: const Text('Mark clean'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                      foregroundColor: Theme.of(context).colorScheme.onError,
                    ),
                    onPressed: _saving
                        ? null
                        : () => _reviewAll('confirmedPolicyIssue'),
                    icon: const Icon(Icons.gpp_bad_outlined),
                    label: const Text('Confirm cheating'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _eventCard(ProctorEventRecord ev) {
    final theme = Theme.of(context);
    final imgBytes = ev.evidenceStoragePath != null
        ? _imageCache[ev.evidenceStoragePath!]
        : null;
    final (outcomeLabel, outcomeTone) = switch (ev.reviewOutcome) {
      'confirmedPolicyIssue' => ('Confirmed', StatusTone.error),
      'dismissed' => ('Dismissed', StatusTone.success),
      'needsClarification' => ('Clarify', StatusTone.warning),
      _ => ('Pending review', StatusTone.warning),
    };

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _eventTitle(ev.type),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                StatusChip(label: outcomeLabel, tone: outcomeTone),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'At ${_formatElapsed(ev.elapsedMs)}'
              '${ev.questionIndex != null ? ' · Q${ev.questionIndex}' : ''}'
              '${ev.durationMs != null ? ' · ${(ev.durationMs! / 1000).toStringAsFixed(1)}s' : ''}'
              '${ev.confidence != null ? ' · ${(ev.confidence! * 100).round()}% confidence' : ''}',
              style: theme.textTheme.bodySmall,
            ),
            if (ev.detail != null && ev.detail!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(ev.detail!),
            ],
            if (ev.transcript != null && ev.transcript!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.record_voice_over_outlined, size: 18),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Voice Transcript (Groq Whisper)',
                            style: theme.textTheme.labelSmall,
                          ),
                          const SizedBox(height: 2),
                          Text('"${ev.transcript}"'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (ev.evidenceStoragePath != null) ...[
              const SizedBox(height: AppSpacing.sm),
              if (imgBytes != null)
                GestureDetector(
                  onTap: () => _openLightbox(
                    imgBytes,
                    '${_eventTitle(ev.type)} · ${_formatElapsed(ev.elapsedMs)}',
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      children: [
                        Image.memory(
                          imgBytes,
                          height: 180,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Tap to zoom',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const LinearProgressIndicator(),
            ],
            if (ev.reviewReason != null && ev.reviewReason!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'HR note: ${ev.reviewReason}',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => _reviewSingle(ev, 'dismissed'),
                  child: const Text('Dismiss'),
                ),
                const SizedBox(width: AppSpacing.xs),
                FilledButton.tonal(
                  onPressed: _saving
                      ? null
                      : () => _reviewSingle(ev, 'confirmedPolicyIssue'),
                  child: const Text('Confirm violation'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewReasonDialog extends StatefulWidget {
  const _ReviewReasonDialog({
    required this.title,
    required this.hint,
    required this.confirmLabel,
  });

  final String title;
  final String hint;
  final String confirmLabel;

  @override
  State<_ReviewReasonDialog> createState() => _ReviewReasonDialogState();
}

class _ReviewReasonDialogState extends State<_ReviewReasonDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _ctrl,
      minLines: 2,
      maxLines: 4,
      decoration: InputDecoration(
        labelText: 'HR review note',
        hintText: widget.hint,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _ctrl.text.trim()),
        child: Text(widget.confirmLabel),
      ),
    ],
  );
}
