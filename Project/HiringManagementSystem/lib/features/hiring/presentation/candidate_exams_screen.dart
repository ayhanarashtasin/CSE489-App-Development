import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/native/native_secure_exam_port.dart';
import '../../../core/ui/async_state_view.dart';
import '../../../core/ui/estely_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/proctoring_models.dart';
import '../../../shared/domain/repositories.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';
import 'connected_exam_preflight_screen.dart';
import 'live_proctor_status.dart';
import 'public_jobs_screen.dart' show formatDateTime;

/// Overridable native proctoring port for connected exam screens and tests.
final connectedProctoringPortProvider = Provider<ProctoringPort>(
  (_) => NativeSecureExamPort(),
);

final myExamsProvider = FutureProvider.autoDispose<List<MyExam>>((ref) async {
  final api = await ref.watch(hiringApiProvider.future);
  return api.listMyExams();
}, retry: (_, _) => null);

String _errorText(Object? error) => error is AppFailure
    ? error.message
    : 'Something went wrong. Check your connection and try again.';

/// Candidate's invitations, exam status and released results.
class MyExamsView extends ConsumerWidget {
  const MyExamsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exams = ref.watch(myExamsProvider);
    return AsyncStateView<List<MyExam>>(
      isLoading: exams.isLoading,
      data: exams.asData?.value,
      errorMessage: exams.hasError ? _errorText(exams.error) : null,
      onRetry: () => ref.invalidate(myExamsProvider),
      isEmpty: (items) => items.isEmpty,
      emptyTitle: 'No exam invitations',
      emptySubtitle: 'Exams you are invited to appear here.',
      emptyActionLabel: 'Refresh',
      onEmptyAction: () => ref.invalidate(myExamsProvider),
      builder: (context, items) => RefreshIndicator(
        onRefresh: () async => ref.invalidate(myExamsProvider),
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.space20,
            AppSpacing.xs,
            AppSpacing.space20,
            112,
          ),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) => _ExamCard(exam: items[index]),
        ),
      ),
    );
  }
}

class _ExamCard extends ConsumerWidget {
  const _ExamCard({required this.exam});

  final MyExam exam;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = ref.read(clockProvider).nowUtc();
    final scheduledLater = exam.isScheduledLater(now);
    final (label, tone) = switch (exam) {
      MyExam(resultReleased: true, disqualified: true) => (
        'Disqualified',
        StatusTone.error,
      ),
      MyExam(resultReleased: true, passed: true) => (
        'Passed',
        StatusTone.success,
      ),
      MyExam(resultReleased: true) => ('Result available', StatusTone.info),
      MyExam(isFinished: true) => ('Submitted', StatusTone.success),
      MyExam(isInProgress: true) => ('In progress', StatusTone.warning),
      _ when scheduledLater => ('Scheduled', StatusTone.info),
      _ when !exam.canStart(now) => ('Closed', StatusTone.neutral),
      _ => ('Ready to start', StatusTone.info),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const EstelyIconBadge(icon: Icons.quiz_outlined),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exam.assessmentTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        '${exam.jobTitle} · ${exam.organizationName}',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                StatusChip(label: label, tone: tone),
                StatusChip(
                  label:
                      '${exam.questionCount} questions · ${exam.durationMinutes} min',
                  tone: StatusTone.neutral,
                ),
                if (exam.proctoringConfig.anySensorRequired)
                  const StatusChip(
                    label: 'AI Proctored',
                    tone: StatusTone.info,
                    icon: Icons.shield_outlined,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (scheduledLater && exam.opensAt != null)
              Text('Opens ${formatDateTime(context, exam.opensAt!)}'),
            if (!exam.isFinished)
              Text('Complete before ${formatDateTime(context, exam.closesAt)}'),
            if (exam.resultReleased && exam.maxUnits != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Score: ${exam.earnedUnits} / ${exam.maxUnits} '
                '(${(exam.earnedUnits! * 100 / exam.maxUnits!).round()}%)',
                style: theme.textTheme.titleSmall,
              ),
            ] else if (exam.isFinished) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                exam.terminationReason == 'app_switch_limit'
                    ? 'Your exam ended automatically after leaving the app. The recruiter will review and share your result.'
                    : 'Your answers were received. The recruiter will share your result.',
              ),
            ],
            if (exam.canStart(now) || scheduledLater) ...[
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ConnectedExamPreflightScreen(exam: exam),
                    ),
                  );
                  ref.invalidate(myExamsProvider);
                },
                child: Text(
                  scheduledLater
                      ? 'View schedule & test sensors'
                      : exam.isInProgress
                      ? 'Continue exam'
                      : 'Open preflight & start',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kept for backwards compatibility with existing widget tests.
class ExamIntroScreen extends StatelessWidget {
  const ExamIntroScreen({required this.exam, super.key});

  final MyExam exam;

  @override
  Widget build(BuildContext context) =>
      ConnectedExamPreflightScreen(exam: exam);
}

class ExamScreen extends ConsumerStatefulWidget {
  const ExamScreen({required this.session, super.key});

  final ExamSession session;

  @override
  ConsumerState<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends ConsumerState<ExamScreen> {
  late final ProctoringPort _secure = ref.read(connectedProctoringPortProvider);
  late final String _proctorSessionId =
      'sess_${widget.session.attemptId}_${DateTime.now().millisecondsSinceEpoch}';
  late final Map<String, String> _answers = {...widget.session.answers};
  final _saving = <String>{};
  final _failed = <String>{};
  late final Duration _clockOffset = widget.session.serverNow.difference(
    ref.read(clockProvider).nowUtc(),
  );
  Timer? _ticker;
  Timer? _alertClearTimer;
  StreamSubscription<NativeEvent>? _eventSub;
  Duration _remaining = Duration.zero;
  late DateTime _questionStartedAt = ref.read(clockProvider).nowUtc();
  int _questionRemainingSec = 0;
  int _index = 0;
  bool _submitting = false;
  bool _finished = false;
  late int _appSwitchCount = widget.session.appSwitchCount;
  int _violationCount = 0;
  int? _previewTextureId;
  int? _lastLiveSpeechAlertMs;
  final _live = ValueNotifier<LiveProctorStatus>(LiveProctorStatus.clear);
  String? _liveAlertTitle;
  String? _liveAlertDetail;
  IconData _liveAlertIcon = Icons.warning_amber_rounded;
  int _liveAlertCount = 0;
  bool _pendingLeaveWarning = false;
  bool _leaveDialogOpen = false;
  String? _pendingAutoSubmitReason;

  List<ExamQuestion> get _questions => widget.session.questions;
  ProctoringConfig get _cfg => widget.session.proctoringConfig;

  @override
  void initState() {
    super.initState();
    _questionRemainingSec = _cfg.questionSeconds;
    _startSecurityAndProctoring();
    _tick();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _startSecurityAndProctoring() async {
    _secure
        .setSecureWindow(enabled: true, sessionId: _proctorSessionId)
        .ignore();
    _eventSub = _secure.events.listen(_handleNativeEvent);
    try {
      final snap = await _secure.startMonitoring(
        ProctoringSessionConfig(
          sessionId: _proctorSessionId,
          attemptId: widget.session.attemptId,
          policy: MonitoringPolicy(
            policyId: 'proctor-v2',
            version: 2,
            cameraRequired: _cfg.cameraRequired,
            micRequired: _cfg.micRequired,
            visionEnabled: _cfg.cameraRequired,
            vadEnabled: _cfg.micRequired,
          ),
          snapshotOnViolation: _cfg.snapshotOnViolation,
          voiceTranscription: _cfg.voiceTranscription,
        ),
      );
      if (mounted) setState(() => _previewTextureId = snap.textureId);
    } catch (_) {
      // Safe fallback in non-Android test hosts or when permissions were revoked.
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _alertClearTimer?.cancel();
    _eventSub?.cancel().ignore();
    _live.dispose();
    _secure.stopMonitoring(_proctorSessionId).ignore();
    _secure
        .setSecureWindow(enabled: false, sessionId: _proctorSessionId)
        .ignore();
    super.dispose();
  }

  void _showLiveAlert({
    required String title,
    required String detail,
    required IconData icon,
    bool countViolation = true,
  }) {
    if (!mounted) return;
    _alertClearTimer?.cancel();
    setState(() {
      if (countViolation) _violationCount++;
      _liveAlertCount++;
      _liveAlertTitle = title;
      _liveAlertDetail = detail;
      _liveAlertIcon = icon;
    });
    _alertClearTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) {
        setState(() {
          _liveAlertTitle = null;
          _liveAlertDetail = null;
        });
      }
    });
  }

  void _handleNativeEvent(NativeEvent event) {
    if (_finished || event.sessionId != _proctorSessionId) return;
    final payload = event.payload;
    final type = payload['type'] as String? ?? '';
    final seq = (payload['sequence'] as num?)?.toInt() ?? event.sequence;
    final elapsedMs = (payload['elapsedMs'] as num?)?.toInt() ?? 0;
    final durationMs = (payload['durationMs'] as num?)?.toInt();
    final confidence = (payload['confidence'] as num?)?.toDouble();
    final modelVersion = payload['modelVersion'] as String?;
    final detail = payload['detail'] as String?;
    final phase = payload['phase'] as String?;
    final snapshotPath = payload['snapshotPath'] as String?;
    final audioClipPath = payload['audioClipPath'] as String?;
    final count = (payload['count'] as num?)?.toInt();
    final bboxRaw = payload['boundingBox'];
    final bbox = bboxRaw is Map<Object?, Object?>
        ? bboxRaw.map((k, v) => MapEntry(k.toString(), v))
        : null;

    // Live-only signals: shown to the candidate at once, never recorded here.
    if (event.kind == NativeEventKind.health) {
      switch (type) {
        case 'liveStatus':
          // Instant camera badge (D036); not a flag and not uploaded.
          _live.value = _live.value.withVision(payload);
        case 'liveSpeech':
          _live.value = _live.value.withSpeaking(payload['speaking'] == true);
        case 'speechActivity':
          // A transcription clip reached its 2 s minimum; that clip carries the
          // single HR record when it ends.
          _lastLiveSpeechAlertMs = elapsedMs;
          _showLiveAlert(
            title: 'Voice detected',
            detail: 'Sustained speech detected — transcribing for HR review.',
            icon: Icons.mic_rounded,
          );
      }
      return;
    }

    if (type == 'appBackgrounded') {
      if (phase == 'paused') {
        // Sensors stop while away; the badge restarts from the next frame.
        _live.value = LiveProctorStatus.clear;
        _onAppLeaveDetected(
          type: type,
          sequence: seq,
          elapsedMs: elapsedMs,
          detail: detail,
        );
      } else if (phase == 'resumed') {
        // Enrich the same sequence row with exact away duration, then retry
        // pending auto-submit or show the warning dialog in the foreground.
        _uploadProctorMetadata(
          sequence: seq,
          type: type,
          elapsedMs: elapsedMs,
          durationMs: durationMs,
          detail: detail,
        ).ignore();
        if (_pendingAutoSubmitReason case final reason?
            when !_finished && !_submitting) {
          _submit(reason: reason);
        } else if (_pendingLeaveWarning &&
            !_leaveDialogOpen &&
            mounted &&
            !_submitting &&
            !_finished) {
          _pendingLeaveWarning = false;
          _showLeaveWarningDialog();
        }
      }
      return;
    }

    if (type == 'multiWindowDetected') {
      _onAppLeaveDetected(
        type: type,
        sequence: seq,
        elapsedMs: elapsedMs,
        detail: detail,
      );
      if (!_submitting && !_finished && !_leaveDialogOpen && mounted) {
        _pendingLeaveWarning = false;
        _showLeaveWarningDialog();
      }
      return;
    }

    if (type == 'screenshotAttempted') {
      _showLiveAlert(
        title: 'Screenshot detected',
        detail: 'Screenshot attempt blocked and logged for HR review.',
        icon: Icons.screenshot_outlined,
      );
      _uploadProctorMetadata(
        sequence: seq,
        type: type,
        elapsedMs: elapsedMs,
        detail: detail,
      ).ignore();
      if (_cfg.autoSubmitOnViolation && _cfg.maxAppSwitches == 0) {
        _pendingAutoSubmitReason = 'screenshot_violation';
        _submit(reason: 'screenshot_violation');
      }
      return;
    }

    if (audioClipPath != null && audioClipPath.isNotEmpty) {
      // Skip a second alert when the live signal already covered this clip.
      final liveMs = _lastLiveSpeechAlertMs;
      final clipEndMs = elapsedMs + (durationMs ?? 0) + 2000;
      final alreadyAlerted =
          liveMs != null && liveMs >= elapsedMs && liveMs <= clipEndMs;
      if (!alreadyAlerted) {
        _showLiveAlert(
          title: 'Voice detected',
          detail:
              'Sustained speech detected — transcribing for HR verification.',
          icon: Icons.mic_rounded,
        );
      }
      _uploadAudioClipAndDelete(
        filePath: audioClipPath,
        sequence: seq,
        elapsedMs: elapsedMs,
        durationMs: durationMs ?? 2000,
        confidence: confidence,
      ).ignore();
      return;
    }

    // Visual detections & system health events
    final evidenceNote = snapshotPath != null && snapshotPath.isNotEmpty
        ? 'snapshot captured'
        : 'logged for HR review';
    switch (type) {
      case 'phoneVisible':
        final phones = count ?? 1;
        _showLiveAlert(
          title: 'Device detected',
          detail: phones >= 2
              ? '$phones mobile phones spotted in camera view — $evidenceNote.'
              : 'Mobile phone spotted in camera view — $evidenceNote.',
          icon: Icons.smartphone_rounded,
        );
      case 'additionalPersonVisible':
        final people = count ?? 2;
        _showLiveAlert(
          title: 'Multiple humans detected',
          detail: people >= 3
              ? '$people people spotted in camera view — $evidenceNote.'
              : 'Another person spotted in camera view — $evidenceNote.',
          icon: Icons.groups_rounded,
        );
      case 'personNotVisible':
        _showLiveAlert(
          title: 'No human detected',
          detail: 'Stay visible inside the front camera frame.',
          icon: Icons.person_off_outlined,
        );
      case 'cameraPossiblyObstructed':
        _showLiveAlert(
          title: 'Camera obstructed',
          detail: 'Keep your front camera lens uncovered.',
          icon: Icons.videocam_off_outlined,
          countViolation: false,
        );
      case 'speechActivity':
        _showLiveAlert(
          title: 'Voice detected',
          detail: 'Sustained speech detected and logged for HR review.',
          icon: Icons.mic_rounded,
        );
    }

    _uploadSnapshotAndRecord(
      snapshotPath: snapshotPath,
      sequence: seq,
      type: type,
      elapsedMs: elapsedMs,
      durationMs: durationMs,
      confidence: confidence,
      modelVersion: modelVersion,
      detail: detail,
      boundingBox: bbox,
    ).ignore();
  }

  void _onAppLeaveDetected({
    required String type,
    required int sequence,
    required int elapsedMs,
    String? detail,
  }) {
    _appSwitchCount += 1;
    _showLiveAlert(
      title: 'App switch detected',
      detail: 'Leaving or minimizing the exam app is logged for HR.',
      icon: Icons.exit_to_app_rounded,
    );
    _uploadProctorMetadata(
      sequence: sequence,
      type: type,
      elapsedMs: elapsedMs,
      detail: detail,
    ).ignore();

    if (_cfg.autoSubmitOnViolation && _appSwitchCount > _cfg.maxAppSwitches) {
      _pendingAutoSubmitReason = 'app_switch_limit';
      _submit(reason: 'app_switch_limit');
    } else {
      _pendingLeaveWarning = true;
    }
  }

  void _showLeaveWarningDialog() {
    if (_leaveDialogOpen || !mounted || _submitting || _finished) return;
    _leaveDialogOpen = true;
    final remaining = _cfg.maxAppSwitches - _appSwitchCount;
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          icon: Icon(
            Icons.warning_amber_rounded,
            color: Theme.of(ctx).colorScheme.error,
            size: 36,
          ),
          title: Text(
            _cfg.autoSubmitOnViolation
                ? 'Warning $_appSwitchCount / ${_cfg.maxAppSwitches}'
                : 'App switch recorded',
          ),
          content: Text(
            _cfg.autoSubmitOnViolation
                ? (remaining <= 0
                      ? 'You left or minimized the exam app. Leaving one more time will automatically end and submit your exam.'
                      : 'Do not leave or minimize the exam app. You have $remaining warning(s) remaining before automatic submission.')
                : 'Leaving the exam app was logged for HR verification.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
              child: const Text('Return to exam'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      _leaveDialogOpen = false;
    });
  }

  Future<void> _uploadProctorMetadata({
    required int sequence,
    required String type,
    required int elapsedMs,
    int? durationMs,
    double? confidence,
    String? modelVersion,
    String? detail,
    String? evidenceStoragePath,
    Map<String, Object?>? boundingBox,
  }) async {
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.recordProctorEvent(
        attemptId: widget.session.attemptId,
        sessionId: _proctorSessionId,
        sequence: sequence,
        type: type,
        elapsedMs: elapsedMs,
        durationMs: durationMs,
        confidence: confidence,
        modelVersion: modelVersion,
        detail: detail,
        questionIndex: _index + 1,
        evidenceStoragePath: evidenceStoragePath,
        boundingBox: boundingBox,
      );
    } catch (_) {
      // Non-blocking: never interrupt exam answering if telemetry fails transiently.
    }
  }

  Future<void> _uploadSnapshotAndRecord({
    required String? snapshotPath,
    required int sequence,
    required String type,
    required int elapsedMs,
    int? durationMs,
    double? confidence,
    String? modelVersion,
    String? detail,
    Map<String, Object?>? boundingBox,
  }) async {
    String? remotePath;
    if (snapshotPath != null && snapshotPath.isNotEmpty) {
      final file = File(snapshotPath);
      try {
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final api = await ref.read(hiringApiProvider.future);
          remotePath = await api.uploadProctorSnapshot(
            attemptId: widget.session.attemptId,
            eventKey:
                'snap_${sequence}_${DateTime.now().millisecondsSinceEpoch}',
            jpegBytes: bytes,
          );
        }
      } catch (_) {
        // Still record metadata event even if image upload fails.
      } finally {
        try {
          if (await file.exists()) await file.delete();
        } catch (_) {}
      }
    }
    await _uploadProctorMetadata(
      sequence: sequence,
      type: type,
      elapsedMs: elapsedMs,
      durationMs: durationMs,
      confidence: confidence,
      modelVersion: modelVersion,
      detail: detail,
      evidenceStoragePath: remotePath,
      boundingBox: boundingBox,
    );
  }

  Future<void> _uploadAudioClipAndDelete({
    required String filePath,
    required int sequence,
    required int elapsedMs,
    required int durationMs,
    double? confidence,
  }) async {
    final file = File(filePath);
    try {
      if (!await file.exists()) return;
      final bytes = await file.readAsBytes();
      final api = await ref.read(hiringApiProvider.future);
      await api.transcribeProctorAudio(
        attemptId: widget.session.attemptId,
        sessionId: _proctorSessionId,
        sequence: sequence,
        elapsedMs: elapsedMs,
        durationMs: durationMs,
        wavBytes: bytes,
        confidence: confidence,
        questionIndex: _index + 1,
      );
    } catch (_) {
    } finally {
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  }

  void _tick() {
    final nowLocal = ref.read(clockProvider).nowUtc();
    final now = nowLocal.add(_clockOffset);
    final remaining = widget.session.deadlineAt.difference(now);
    final clamped = remaining.isNegative ? Duration.zero : remaining;
    var qRem = _questionRemainingSec;
    if (_cfg.questionSeconds > 0 && !_submitting && !_finished) {
      final elapsedSec = nowLocal.difference(_questionStartedAt).inSeconds;
      qRem = (_cfg.questionSeconds - elapsedSec).clamp(0, _cfg.questionSeconds);
      if (clamped.inSeconds < qRem) qRem = clamped.inSeconds;
    }
    if (!mounted) return;
    setState(() {
      _remaining = clamped;
      _questionRemainingSec = qRem;
    });
    if (remaining <= Duration.zero && !_submitting) {
      _ticker?.cancel();
      _submit(timeUp: true, reason: 'time_expired');
      return;
    }
    if (_cfg.questionSeconds > 0 && qRem <= 0 && !_submitting && !_finished) {
      _advanceOrFinish(autoAdvanced: true);
    }
  }

  void _advanceOrFinish({bool skipped = false, bool autoAdvanced = false}) {
    if (_submitting || _finished) return;
    if (_index < _questions.length - 1) {
      final prev = _index;
      setState(() {
        _index = prev + 1;
        _questionStartedAt = ref.read(clockProvider).nowUtc();
        _questionRemainingSec = _cfg.questionSeconds;
      });
      if (autoAdvanced && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 2),
              content: Text(
                'Time up for Q${prev + 1} — moved to Q${_index + 1}.',
              ),
            ),
          );
      }
    } else if (autoAdvanced) {
      _submit(timeUp: true, reason: 'time_expired');
    } else {
      _confirmSubmit();
    }
  }

  Future<void> _choose(ExamQuestion question, String optionId) async {
    if (_submitting) return;
    final previous = _answers[question.questionId];
    setState(() {
      _answers[question.questionId] = optionId;
      _saving.add(question.questionId);
      _failed.remove(question.questionId);
    });
    try {
      final api = await ref.read(hiringApiProvider.future);
      await api.saveAnswer(
        widget.session.attemptId,
        question.questionId,
        optionId,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failed.add(question.questionId);
        if (error is AppFailure && error.code == FailureCode.conflict) {
          if (previous == null) {
            _answers.remove(question.questionId);
          } else {
            _answers[question.questionId] = previous;
          }
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Answer not saved. ${_errorText(error)}')),
      );
      if (error is AppFailure && error.code == FailureCode.conflict) {
        _finish(null, message: error.message);
      }
    } finally {
      if (mounted) setState(() => _saving.remove(question.questionId));
    }
  }

  Future<void> _confirmSubmit() async {
    final unanswered = _questions.length - _answers.length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit exam?'),
        content: Text(
          unanswered == 0
              ? 'You answered all ${_questions.length} questions.'
              : '$unanswered of ${_questions.length} questions are unanswered. '
                    'You cannot change answers after submitting.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep working'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _submit();
  }

  Future<void> _submit({bool timeUp = false, String reason = 'normal'}) async {
    if (_submitting || _finished) return;
    setState(() => _submitting = true);
    _ticker?.cancel();
    _secure.stopMonitoring(_proctorSessionId).ignore();
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final api = await ref.read(hiringApiProvider.future);
        final receipt = await api.submitExam(
          widget.session.attemptId,
          reason: reason,
        );
        if (mounted) _finish(receipt, timeUp: timeUp, reason: reason);
        return;
      } catch (error) {
        if (error is AppFailure && error.code != FailureCode.network) break;
        await Future<void>.delayed(Duration(seconds: 2 * (attempt + 1)));
      }
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not reach the server. Your saved answers are safe; try Submit again.',
        ),
      ),
    );
  }

  void _finish(
    ExamReceipt? receipt, {
    bool timeUp = false,
    String reason = 'normal',
    String? message,
  }) {
    if (_finished) return;
    _finished = true;
    _pendingAutoSubmitReason = null;
    _ticker?.cancel();
    _alertClearTimer?.cancel();
    _eventSub?.cancel().ignore();
    _secure.stopMonitoring(_proctorSessionId).ignore();
    _secure
        .setSecureWindow(enabled: false, sessionId: _proctorSessionId)
        .ignore();

    if (_leaveDialogOpen) {
      _leaveDialogOpen = false;
      Navigator.of(context, rootNavigator: true).pop();
    }

    final finalMessage =
        message ??
        switch (reason) {
          'app_switch_limit' => 'Exam ended automatically because you left or minimized the app too many times. Your saved answers were submitted.',
          'screenshot_violation' => 'Exam ended automatically due to a screenshot violation. Your saved answers were submitted.',
          _ when timeUp => 'Time is up. Your saved answers were submitted.',
          _ => 'Your answers were submitted.',
        };

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            _ExamDoneScreen(receipt: receipt, message: finalMessage),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.session.title)),
        body: const Center(child: Text('This exam has no questions.')),
      );
    }
    final question = _questions[_index];
    final minutes = _remaining.inMinutes;
    final seconds = _remaining.inSeconds % 60;
    final low = _remaining < const Duration(minutes: 1);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Use Submit when you finish. Leaving the exam is monitored.',
            ),
          ),
        );
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(widget.session.title),
          actions: [
            Semantics(
              liveRegion: low,
              label: 'Time left $minutes minutes $seconds seconds',
              child: Chip(
                avatar: Icon(
                  Icons.timer_outlined,
                  size: 18,
                  color: low ? theme.colorScheme.error : null,
                ),
                label: Text(
                  '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                  style: TextStyle(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: low ? theme.colorScheme.error : null,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              LinearProgressIndicator(
                value: (_index + 1) / _questions.length,
                semanticsLabel:
                    'Question ${_index + 1} of ${_questions.length}',
                semanticsValue:
                    '${((_index + 1) * 100 / _questions.length).round()}',
              ),
              if (_liveAlertTitle case final alertTitle?)
                Material(
                  key: const Key('proctor_live_alert'),
                  color: theme.colorScheme.errorContainer,
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _liveAlertIcon,
                          color: theme.colorScheme.onErrorContainer,
                          size: 22,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$alertTitle (#$_liveAlertCount)',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: theme.colorScheme.onErrorContainer,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (_liveAlertDetail case final detail?)
                                Text(
                                  detail,
                                  style: TextStyle(
                                    color: theme.colorScheme.onErrorContainer,
                                    fontSize: 12.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close,
                            size: 18,
                            color: theme.colorScheme.onErrorContainer,
                          ),
                          onPressed: () {
                            _alertClearTimer?.cancel();
                            setState(() {
                              _liveAlertTitle = null;
                              _liveAlertDetail = null;
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    ListView(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      children: [
                        Padding(
                          padding: EdgeInsets.only(
                            right: _previewTextureId != null ? 96 : 0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: AppSpacing.sm,
                                runSpacing: AppSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Question ${_index + 1} of ${_questions.length} · '
                                    '${question.points} point${question.points == 1 ? '' : 's'}'
                                    '${widget.session.negativeMarkingUnits > 0 ? ' (-${widget.session.negativeMarkingUnits} wrong)' : ''}',
                                    style: theme.textTheme.labelLarge,
                                  ),
                                  if (_cfg.anySensorRequired)
                                    StatusChip(
                                      label: _violationCount == 0
                                          ? 'Monitored'
                                          : '$_violationCount flag(s)',
                                      tone: _violationCount == 0
                                          ? StatusTone.info
                                          : StatusTone.warning,
                                      icon: Icons.shield_outlined,
                                    ),
                                  if (_cfg.anySensorRequired)
                                    ValueListenableBuilder<LiveProctorStatus>(
                                      valueListenable: _live,
                                      builder: (_, live, _) =>
                                          LiveProctorChip(status: live),
                                    ),
                                ],
                              ),
                              if (_cfg.questionSeconds > 0) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Row(
                                  children: [
                                    Chip(
                                      key: const Key('question_timer_chip'),
                                      visualDensity: VisualDensity.compact,
                                      avatar: Icon(
                                        Icons.hourglass_bottom_rounded,
                                        size: 16,
                                        color: _questionRemainingSec <= 10
                                            ? theme.colorScheme.error
                                            : theme.colorScheme.primary,
                                      ),
                                      label: Text(
                                        'Q timer: '
                                        '${(_questionRemainingSec ~/ 60).toString().padLeft(2, '0')}:'
                                        '${(_questionRemainingSec % 60).toString().padLeft(2, '0')}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                          color: _questionRemainingSec <= 10
                                              ? theme.colorScheme.error
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    minHeight: 5,
                                    value:
                                        (_questionRemainingSec /
                                                _cfg.questionSeconds)
                                            .clamp(0.0, 1.0),
                                    color: _questionRemainingSec <= 10
                                        ? theme.colorScheme.error
                                        : null,
                                  ),
                                ),
                              ],
                              const SizedBox(height: AppSpacing.md),
                              // Non-selectable Text prevents copying exam questions.
                              Text(
                                question.prompt,
                                style: theme.textTheme.titleLarge,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        RadioGroup<String>(
                          groupValue: _answers[question.questionId],
                          onChanged: (value) {
                            if (value != null) _choose(question, value);
                          },
                          child: Column(
                            children: [
                              for (final option in question.options) ...[
                                Card(
                                  color:
                                      _answers[question.questionId] == option.id
                                      ? context.estely.sage
                                      : context.estely.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    side: BorderSide(
                                      color:
                                          _answers[question.questionId] ==
                                              option.id
                                          ? context.estely.brand
                                          : context.estely.line,
                                      width:
                                          _answers[question.questionId] ==
                                              option.id
                                          ? 1.8
                                          : 1,
                                    ),
                                  ),
                                  child: RadioListTile<String>(
                                    value: option.id,
                                    enabled: !_submitting,
                                    title: Text(option.text),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (_saving.contains(question.questionId))
                          const Text('Saving…')
                        else if (_failed.contains(question.questionId))
                          Text(
                            'Not saved. Choose the answer again.',
                            style: TextStyle(color: theme.colorScheme.error),
                          )
                        else if (_answers.containsKey(question.questionId))
                          const Text('Saved'),
                        const SizedBox(height: AppSpacing.xl),
                        Text('Progress', style: theme.textTheme.labelLarge),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final (i, q) in _questions.indexed)
                              Chip(
                                label: Text('${i + 1}'),
                                backgroundColor: i == _index
                                    ? context.estely.brand
                                    : _answers.containsKey(q.questionId)
                                    ? context.estely.sage
                                    : null,
                                labelStyle: TextStyle(
                                  color: i == _index
                                      ? context.estely.onBrand
                                      : null,
                                  fontWeight: i == _index
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                                avatar: _answers.containsKey(q.questionId)
                                    ? Icon(
                                        Icons.check,
                                        size: 16,
                                        color: i == _index
                                            ? context.estely.onBrand
                                            : null,
                                      )
                                    : null,
                              ),
                          ],
                        ),
                        const SizedBox(height: 32),
                      ],
                    ),
                    // Live front camera preview pinned to the top-right corner.
                    if (_previewTextureId case final texId?)
                      Positioned(
                        key: const Key('proctor_camera_pip'),
                        right: AppSpacing.md,
                        top: AppSpacing.sm,
                        child: ValueListenableBuilder<LiveProctorStatus>(
                          valueListenable: _live,
                          builder: (context, live, _) {
                            final flagged =
                                _liveAlertTitle != null || live.visualIssue;
                            final headline = live.headline;
                            return Semantics(
                              label: headline == null
                                  ? 'Live front camera proctoring preview'
                                  : 'Live front camera proctoring preview. $headline',
                              child: Container(
                                width: 84,
                                height: 112,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: flagged
                                        ? theme.colorScheme.error
                                        : theme.colorScheme.primary,
                                    width: flagged ? 3 : 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 6,
                                      offset: Offset(0, 2),
                                    ),
                                  ],
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Texture(textureId: texId),
                                    Positioned(
                                      top: 4,
                                      left: 4,
                                      child: Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: flagged
                                              ? Colors.red
                                              : Colors.greenAccent,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: LiveProctorPipStrip(status: live),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    if (_index < _questions.length - 1) ...[
                      OutlinedButton(
                        onPressed: _submitting
                            ? null
                            : () => _advanceOrFinish(skipped: true),
                        child: const Text('Skip'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed:
                            (_submitting ||
                                !_answers.containsKey(question.questionId))
                            ? null
                            : () => _advanceOrFinish(),
                        child: const Text('Next'),
                      ),
                    ] else ...[
                      OutlinedButton(
                        onPressed: _submitting || _saving.isNotEmpty
                            ? null
                            : _confirmSubmit,
                        child: const Text('Skip'),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _submitting || _saving.isNotEmpty
                            ? null
                            : _confirmSubmit,
                        child: Text(
                          _submitting ? 'Submitting…' : 'Submit exam',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExamDoneScreen extends StatelessWidget {
  const _ExamDoneScreen({required this.receipt, required this.message});

  final ExamReceipt? receipt;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Exam finished')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Icon(Icons.task_alt, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.lg),
            Text(
              message,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            if (receipt case final r?) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'You answered ${r.answered} of ${r.total} questions.',
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            const Text(
              'The recruiter will review exam results and integrity logs before sharing your outcome.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: const Text('Back to my exams'),
            ),
          ],
        ),
      ),
    );
  }
}
