import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/failure.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/proctoring_models.dart';
import '../../../shared/domain/repositories.dart';
import '../data/hiring_api.dart';
import '../domain/hiring_models.dart';
import 'candidate_exams_screen.dart'
    show ExamScreen, connectedProctoringPortProvider;
import 'live_proctor_status.dart';
import 'public_jobs_screen.dart' show formatDateTime;

/// Disclosed hardware, permission, and model readiness preflight before
/// starting a connected proctored exam (FR-09 / D029-D032).
class ConnectedExamPreflightScreen extends ConsumerStatefulWidget {
  const ConnectedExamPreflightScreen({required this.exam, super.key});

  final MyExam exam;

  @override
  ConsumerState<ConnectedExamPreflightScreen> createState() =>
      _ConnectedExamPreflightScreenState();
}

class _ConnectedExamPreflightScreenState
    extends ConsumerState<ConnectedExamPreflightScreen> {
  late final ProctoringPort _port = ref.read(connectedProctoringPortProvider);
  late final String _preflightSessionId =
      'pre_${widget.exam.invitationId}_${DateTime.now().millisecondsSinceEpoch}';
  CapabilityReport? _capabilities;
  PermissionStatusMap? _permissions;
  int? _previewTextureId;
  bool _checking = true;
  bool _starting = false;
  bool _preflightStopped = false;
  bool _agreed = false;
  String? _error;
  Timer? _scheduleTicker;
  StreamSubscription<NativeEvent>? _eventSub;
  final _live = ValueNotifier<LiveProctorStatus>(LiveProctorStatus.clear);
  DateTime _nowUtc = DateTime.now().toUtc();

  ProctoringConfig get _cfg => widget.exam.proctoringConfig;

  @override
  void initState() {
    super.initState();
    _nowUtc = ref.read(clockProvider).nowUtc();
    if (widget.exam.isScheduledLater(_nowUtc)) {
      _scheduleTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _nowUtc = ref.read(clockProvider).nowUtc());
        if (!widget.exam.isScheduledLater(_nowUtc)) {
          _scheduleTicker?.cancel();
        }
      });
    }
    _eventSub = _port.events.listen(_onNativeEvent);
    Future<void>.microtask(_runPreflight);
  }

  @override
  void dispose() {
    _scheduleTicker?.cancel();
    _eventSub?.cancel().ignore();
    _live.dispose();
    if (!_preflightStopped) {
      _port.stopPreflight(_preflightSessionId).ignore();
    }
    super.dispose();
  }

  /// Instant camera status for this preflight session only (never recorded).
  void _onNativeEvent(NativeEvent event) {
    if (event.sessionId != _preflightSessionId ||
        event.kind != NativeEventKind.health ||
        event.payload['type'] != 'liveStatus') {
      return;
    }
    _live.value = _live.value.withVision(event.payload);
  }

  Future<void> _runPreflight() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final caps = await _port.getCapabilities();
      final perms = await _port.checkPermissions(
        cameraRequired: _cfg.cameraRequired,
        micRequired: _cfg.micRequired,
      );
      int? texId;
      if (_cfg.cameraRequired && perms.camera == PermissionGrantState.granted) {
        final snap = await _port.startPreflight(
          sessionId: _preflightSessionId,
          policyVersion: 2,
          cameraRequired: _cfg.cameraRequired,
          micRequired: _cfg.micRequired,
        );
        texId = snap.textureId;
      }
      if (!mounted) return;
      setState(() {
        _capabilities = caps;
        _permissions = perms;
        _previewTextureId = texId;
        _checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Could not check device sensors. Retry before starting.';
      });
    }
  }

  Future<void> _requestPermissions() async {
    try {
      final perms = await _port.requestPermissions(
        cameraRequired: _cfg.cameraRequired,
        micRequired: _cfg.micRequired,
      );
      if (!mounted) return;
      setState(() => _permissions = perms);
      if (_cfg.cameraRequired && perms.camera == PermissionGrantState.granted) {
        final snap = await _port.startPreflight(
          sessionId: _preflightSessionId,
          policyVersion: 2,
          cameraRequired: _cfg.cameraRequired,
          micRequired: _cfg.micRequired,
        );
        if (mounted) setState(() => _previewTextureId = snap.textureId);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Permission prompt could not be completed.');
    }
  }

  bool get _cameraOk =>
      !_cfg.cameraRequired ||
      _permissions?.camera == PermissionGrantState.granted;

  bool get _micOk =>
      !_cfg.micRequired ||
      _permissions?.microphone == PermissionGrantState.granted;

  bool get _permissionsReady => _cameraOk && _micOk;

  Future<void> _start() async {
    if (_starting) return;
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      _preflightStopped = true;
      await _port.stopPreflight(_preflightSessionId);
      final api = await ref.read(hiringApiProvider.future);
      final session = await api.startExam(widget.exam.invitationId);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => ExamScreen(session: session)),
      );
    } catch (error) {
      _preflightStopped = false;
      if (mounted) {
        setState(
          () => _error = error is AppFailure ? error.message : 'Could not start the exam. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exam = widget.exam;
    final resuming = exam.isInProgress;
    final scheduledLater = exam.isScheduledLater(_nowUtc);
    final waitDuration = scheduledLater && exam.opensAt != null
        ? exam.opensAt!.difference(_nowUtc)
        : Duration.zero;
    final canStartNow =
        !_starting &&
        !_checking &&
        !scheduledLater &&
        _permissionsReady &&
        (resuming || _agreed);

    return Scaffold(
      appBar: AppBar(title: Text(exam.assessmentTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            Text(exam.assessmentTitle, style: theme.textTheme.headlineSmall),
            Text('${exam.jobTitle} · ${exam.organizationName}'),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                StatusChip(
                  label: '${exam.questionCount} MCQs',
                  tone: StatusTone.neutral,
                  icon: Icons.help_outline,
                ),
                StatusChip(
                  label: '${exam.durationMinutes} min',
                  tone: StatusTone.info,
                  icon: Icons.timer_outlined,
                ),
                if (scheduledLater)
                  StatusChip(
                    label:
                        'Starts in ${waitDuration.inHours}h ${(waitDuration.inMinutes % 60).toString().padLeft(2, '0')}m ${(waitDuration.inSeconds % 60).toString().padLeft(2, '0')}s',
                    tone: StatusTone.warning,
                    icon: Icons.schedule,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text('Closes ${formatDateTime(context, exam.closesAt)}'),
            if (exam.instructions.trim().isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Instructions', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(exam.instructions),
            ],
            const SizedBox(height: AppSpacing.lg),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.shield_outlined),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          'Proctoring & Exam Rules Disclosure',
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      '• Screenshots, screen recording, and copying question text are blocked.',
                    ),
                    Text(
                      _cfg.autoSubmitOnViolation
                          ? (_cfg.maxAppSwitches == 0
                                ? '• Leaving or minimizing the app immediately ends and submits your exam.'
                                : '• Leaving or minimizing the app is warned ${_cfg.maxAppSwitches} time(s); leaving again automatically submits your exam.')
                          : '• Leaving or minimizing the app is logged with duration for HR review.',
                    ),
                    if (_cfg.cameraRequired)
                      Text(
                        _cfg.snapshotOnViolation
                            ? '• Front camera AI (YOLOX-Nano on-device) checks for visible mobile phones, multiple people, or leaving the frame. Snapshots are uploaded ONLY when an event triggers, for HR verification.'
                            : '• Front camera AI checks for mobile phones and presence (metadata only).',
                      ),
                    if (_cfg.micRequired)
                      Text(
                        _cfg.voiceTranscription
                            ? '• Microphone speech detection (Silero VAD) transcribes sustained speech clips via server transcription for HR review; raw audio is discarded immediately.'
                            : '• Microphone checks for sustained speech activity (no audio recorded).',
                      ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Camera and microphone run only during this preflight and active exam, and stop immediately when you exit. HR reviews all observations—AI never silently deducts marks.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            if (_cfg.anySensorRequired) ...[
              const SizedBox(height: AppSpacing.lg),
              Text('Device & Sensor Check', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              if (_checking)
                const LinearProgressIndicator()
              else ...[
                if (_previewTextureId case final texId?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 180,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Texture(textureId: texId),
                            Positioned(
                              left: 8,
                              top: 8,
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
                                  'Front camera live',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 8,
                              bottom: 8,
                              right: 8,
                              child: Align(
                                alignment: Alignment.bottomLeft,
                                child:
                                    ValueListenableBuilder<LiveProctorStatus>(
                                      valueListenable: _live,
                                      builder: (_, live, _) =>
                                          LiveProctorChip(status: live),
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (_cfg.cameraRequired)
                  _checkRow(
                    Icons.videocam_outlined,
                    'Front camera permission',
                    _cameraOk ? 'Granted' : 'Required before starting',
                    _cameraOk,
                  ),
                if (_cfg.micRequired)
                  _checkRow(
                    Icons.mic_none_outlined,
                    'Microphone permission',
                    _micOk ? 'Granted' : 'Required before starting',
                    _micOk,
                  ),
                _checkRow(
                  Icons.memory_outlined,
                  'On-device AI models',
                  _capabilities?.modelStatus == 'ready'
                      ? 'YOLOX-Nano + Silero VAD ready'
                      : (_capabilities?.simulated == true
                            ? 'Running in non-Android test host'
                            : 'Status: ${_capabilities?.modelStatus ?? 'checking'}'),
                  _capabilities?.modelStatus == 'ready' ||
                      _capabilities?.simulated == true,
                ),
                if (!_permissionsReady) ...[
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton.tonalIcon(
                    onPressed: _requestPermissions,
                    icon: const Icon(Icons.lock_open_outlined),
                    label: const Text('Grant camera & microphone access'),
                  ),
                ],
              ],
            ],
            if (!resuming) ...[
              const SizedBox(height: AppSpacing.md),
              CheckboxListTile(
                value: _agreed,
                onChanged: _starting
                    ? null
                    : (value) => setState(() => _agreed = value ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'I understand the rules and monitoring disclosure and am ready to start.',
                ),
              ),
            ],
            if (_error case final message?) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(message, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: FilledButton(
            onPressed: canStartNow ? _start : null,
            child: Text(
              _starting
                  ? 'Opening…'
                  : scheduledLater
                  ? 'Exam has not opened yet'
                  : !_permissionsReady
                  ? 'Grant required permissions first'
                  : resuming
                  ? 'Continue exam'
                  : 'Start exam',
            ),
          ),
        ),
      ),
    );
  }

  Widget _checkRow(IconData icon, String title, String subtitle, bool ok) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: Icon(
          icon,
          color: ok
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.error,
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Icon(
          ok ? Icons.check_circle_outline : Icons.error_outline,
          color: ok
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.error,
        ),
      );
}
