import 'dart:async';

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
import '../../../shared/domain/proctoring_models.dart';
import '../../auth/application/session_controller.dart';

/// S11 Device & Permission Preflight screen.
///
/// Requests camera/mic permissions ONLY after explicit candidate tap and
/// disclosure. Clearly distinguishes simulated demo checks from native hardware
/// and explicitly reports unapproved models or unconfigured Play Integrity.
class ExamPreflightScreen extends ConsumerStatefulWidget {
  const ExamPreflightScreen({required this.invitationId, super.key});

  final String invitationId;

  @override
  ConsumerState<ExamPreflightScreen> createState() =>
      _ExamPreflightScreenState();
}

class _ExamPreflightScreenState extends ConsumerState<ExamPreflightScreen> {
  late final String _preflightSessionId;
  bool _loading = true;
  bool _starting = false;
  String? _error;

  ExamInvitation? _invitation;
  MonitoringPolicy? _policy;
  CapabilityReport? _capabilities;
  PermissionStatusMap? _permissions;
  NativeHealthSnapshot? _health;

  @override
  void initState() {
    super.initState();
    _preflightSessionId = ref.read(idGeneratorProvider).nextId('pre');
    Future<void>.microtask(_runChecks);
  }

  @override
  void dispose() {
    unawaited(
      ref.read(proctoringPortProvider).stopPreflight(_preflightSessionId),
    );
    super.dispose();
  }

  Future<void> _runChecks({bool requestPermissions = false}) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final asmRepo = ref.read(assessmentRepositoryProvider);
    final invRes = await asmRepo.getInvitation(session, widget.invitationId);
    if (!mounted) return;
    if (invRes is Failure<ExamInvitation>) {
      setState(() {
        _loading = false;
        _error = invRes.failure.message;
      });
      return;
    }
    final inv = (invRes as Success<ExamInvitation>).value;
    final asm = (await asmRepo.getAssessment(
      session,
      inv.assessmentId,
    )).valueOrNull;
    final policy = asm != null
        ? (await asmRepo.getMonitoringPolicy(asm.proctoringPolicyId))
              .valueOrNull
        : null;

    final needCam = !inv.monitoringExempt && (policy?.cameraRequired ?? false);
    final needMic = !inv.monitoringExempt && (policy?.micRequired ?? false);

    final port = ref.read(proctoringPortProvider);
    final caps = await port.getCapabilities();
    final perms = requestPermissions
        ? await port.requestPermissions(
            cameraRequired: needCam,
            micRequired: needMic,
          )
        : await port.checkPermissions(
            cameraRequired: needCam,
            micRequired: needMic,
          );
    final health = await port.startPreflight(
      sessionId: _preflightSessionId,
      policyVersion: policy?.version ?? 1,
      cameraRequired: needCam,
      micRequired: needMic,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _invitation = inv;
      _policy = policy;
      _capabilities = caps;
      _permissions = perms;
      _health = health;
    });
  }

  Future<void> _startExam() async {
    final session = ref.read(sessionControllerProvider).session;
    final inv = _invitation;
    if (session == null || inv == null || _starting) return;
    setState(() {
      _starting = true;
      _error = null;
    });

    await ref.read(proctoringPortProvider).stopPreflight(_preflightSessionId);
    final res = await ref
        .read(examRepositoryProvider)
        .startAttempt(
          session,
          inv.invitationId,
          requestId: ref.read(idGeneratorProvider).nextRequestId(),
        );
    if (!mounted) return;
    setState(() => _starting = false);

    switch (res) {
      case Success<AttemptSnapshot>(:final value):
        ref
            .read(sessionControllerProvider.notifier)
            .setActiveAttemptId(value.attempt.attemptId);
        ref.read(dataRevisionProvider.notifier).bump();
        context.go('/attempt/${value.attempt.attemptId}');
      case Failure<AttemptSnapshot>(:final failure):
        setState(() => _error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = _invitation;
    final needCam =
        inv != null &&
        !inv.monitoringExempt &&
        (_policy?.cameraRequired ?? false);
    final needMic =
        inv != null && !inv.monitoringExempt && (_policy?.micRequired ?? false);

    final camReady =
        !needCam || _permissions?.camera == PermissionGrantState.granted;
    final micReady =
        !needMic || _permissions?.microphone == PermissionGrantState.granted;
    final canStart = !_loading && _error == null && camReady && micReady;

    return Scaffold(
      appBar: AppBar(title: const Text('Device Preflight')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: <Widget>[
                if (_capabilities?.simulated == true) ...<Widget>[
                  const InfoBanner(
                    title: 'Simulated Preflight Checks',
                    message:
                        'Hardware sensors are simulated in this test/demo '
                        'environment. Native Android CameraX/AudioRecord checks '
                        'run on supported physical Android hardware.',
                    tone: StatusTone.info,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_error != null) ...<Widget>[
                  InfoBanner(
                    title: 'Preflight Error',
                    message: _error!,
                    tone: StatusTone.error,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Card(
                  child: Column(
                    children: <Widget>[
                      _CheckTile(
                        title: 'Front Camera',
                        subtitle: needCam
                            ? 'Permission: ${_permissions?.camera.name ?? 'unknown'}'
                            : 'Not required by policy / accommodation',
                        ready: camReady,
                      ),
                      const Divider(height: 1),
                      _CheckTile(
                        title: 'Microphone (Speech Activity Only)',
                        subtitle: needMic
                            ? 'Permission: ${_permissions?.microphone.name ?? 'unknown'} (no audio stored)'
                            : 'Not required by policy / accommodation',
                        ready: micReady,
                      ),
                      const Divider(height: 1),
                      _CheckTile(
                        title: 'Secure Window (FLAG_SECURE)',
                        subtitle: _capabilities?.secureWindowSupported == true
                            ? 'Supported when attempt starts'
                            : 'Unavailable on this device',
                        ready: _capabilities?.secureWindowSupported ?? false,
                      ),
                      const Divider(height: 1),
                      _CheckTile(
                        title: 'On-Device AI Models',
                        subtitle:
                            'Status: ${_capabilities?.modelStatus ?? 'unavailable'} '
                            '(exam proceeds safely without unapproved weights)',
                        ready: true,
                      ),
                      const Divider(height: 1),
                      _CheckTile(
                        title: 'Play Integrity',
                        subtitle:
                            'Status: ${_capabilities?.playIntegrityStatus ?? 'notConfigured'} (deferred)',
                        ready: true,
                      ),
                      if (_health != null) ...<Widget>[
                        const Divider(height: 1),
                        ListTile(
                          title: const Text('Preflight Session Health'),
                          subtitle: Text(
                            'State: ${_health!.state} • Inference: ${_health!.inferenceStatus}',
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (!camReady || !micReady) ...<Widget>[
                  const InfoBanner(
                    title: 'Permission Needed for Disclosed Monitoring',
                    message:
                        'Grant the requested sensor permission to proceed, or '
                        'contact HR for an accommodation. Refusing permissions '
                        'is never treated as misconduct.',
                    tone: StatusTone.warning,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: () => _runChecks(requestPermissions: true),
                          child: const Text('Grant Permissions'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => context.push('/help'),
                          child: const Text('Request Accommodation'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppPrimaryButton(
                  key: const ValueKey<String>('start_exam_attempt_btn'),
                  label: 'Start Timed Assessment',
                  icon: Icons.play_arrow_rounded,
                  busy: _starting,
                  onPressed: canStart ? _startExam : null,
                ),
              ],
            ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile({
    required this.title,
    required this.subtitle,
    required this.ready,
  });

  final String title;
  final String subtitle;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: StatusChip(
        label: ready ? 'Ready' : 'Action needed',
        tone: ready ? StatusTone.success : StatusTone.warning,
      ),
    );
  }
}
