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
import '../../../shared/domain/assessment_models.dart';
import '../../../shared/domain/proctoring_models.dart';
import '../../auth/application/session_controller.dart';

/// S10 Exam Invitation & Rules Instructions screen.
///
/// Exam clock does NOT start here. Candidate must acknowledge rules and
/// monitoring disclosure before proceeding to device preflight (S11).
class ExamInstructionsScreen extends ConsumerStatefulWidget {
  const ExamInstructionsScreen({required this.invitationId, super.key});

  final String invitationId;

  @override
  ConsumerState<ExamInstructionsScreen> createState() =>
      _ExamInstructionsScreenState();
}

class _ExamInstructionsScreenState
    extends ConsumerState<ExamInstructionsScreen> {
  bool _loading = true;
  bool _acknowledged = false;
  bool _saving = false;
  String? _error;

  ExamInvitation? _invitation;
  Assessment? _assessment;
  MonitoringPolicy? _policy;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_load);
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(assessmentRepositoryProvider);
    final invRes = await repo.getInvitation(session, widget.invitationId);
    if (!mounted) return;
    if (invRes is Failure<ExamInvitation>) {
      setState(() {
        _loading = false;
        _error = invRes.failure.message;
      });
      return;
    }
    final inv = (invRes as Success<ExamInvitation>).value;
    final asmRes = await repo.getAssessment(session, inv.assessmentId);
    final asm = asmRes.valueOrNull;
    final polRes = asm != null
        ? await repo.getMonitoringPolicy(asm.proctoringPolicyId)
        : null;
    if (!mounted) return;
    setState(() {
      _loading = false;
      _invitation = inv;
      _assessment = asm;
      _policy = polRes?.valueOrNull;
      _acknowledged = inv.policyAcknowledgedVersion != null;
    });
  }

  Future<void> _proceedToPreflight() async {
    final session = ref.read(sessionControllerProvider).session;
    final inv = _invitation;
    if (session == null || inv == null || _saving) return;
    setState(() => _saving = true);
    final res = await ref
        .read(assessmentRepositoryProvider)
        .acknowledgePolicy(
          session,
          inv.invitationId,
          policyVersion: _policy?.version ?? 1,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res is Success<ExamInvitation>) {
      await context.push('/exam/${inv.invitationId}/preflight');
    } else if (res is Failure<ExamInvitation>) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(res.failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nowUtc = ref.watch(clockProvider).nowUtc();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Assessment Instructions')),
      body: AsyncStateView<ExamInvitation>(
        isLoading: _loading,
        data: _invitation,
        errorMessage: _error,
        onRetry: _load,
        builder: (context, inv) {
          final isOpen =
              (inv.status == InvitationStatus.issued ||
                  inv.status == InvitationStatus.active) &&
              !nowUtc.isBefore(inv.opensAtUtc) &&
              inv.closesAtUtc.isAfter(nowUtc) &&
              inv.usedAttempts < inv.allowedAttempts;

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: <Widget>[
              Text(
                _assessment?.title ?? 'Timed Assessment',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: <Widget>[
                  StatusChip(
                    label: inv.status.name,
                    tone: isOpen ? StatusTone.success : StatusTone.warning,
                  ),
                  StatusChip(
                    label: 'Version v${inv.assessmentVersion}',
                    tone: StatusTone.info,
                  ),
                  if (inv.monitoringExempt)
                    const StatusChip(
                      label: 'Monitoring Accommodation',
                      tone: StatusTone.info,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      KeyValueRow(
                        label: 'Questions',
                        value: '${_assessment?.questionsCount ?? '-'} MCQs',
                      ),
                      KeyValueRow(
                        label: 'Overall duration',
                        value:
                            '${((_assessment?.durationMs ?? 0) + inv.accommodationExtraTimeMs) ~/ 60000} minutes',
                      ),
                      KeyValueRow(
                        label: 'Per-question timer',
                        value: _assessment?.perQuestionTimerEnabled == true
                            ? 'Enabled (auto-advances when time reaches zero)'
                            : 'Overall timer only',
                      ),
                      const KeyValueRow(
                        label: 'Navigation',
                        value: 'Sequential — no backtracking to previous questions',
                      ),
                      KeyValueRow(
                        label: 'Allowed resources',
                        value: _assessment?.allowedResources ?? '-',
                      ),
                      KeyValueRow(
                        label: 'Window closes',
                        value: inv.closesAtUtc.toLocal().toString().substring(
                          0,
                          16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              if (_assessment?.instructions.isNotEmpty == true) ...<Widget>[
                Text('Instructions', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(_assessment!.instructions),
                const SizedBox(height: AppSpacing.md),
              ],
              InfoBanner(
                title: 'Foreground Monitoring & Fairness Notice',
                message:
                    '${_policy?.disclosureSummary ?? 'Disclosed foreground checks only.'}\n'
                    '• The exam clock does NOT start until you pass preflight and tap Start Assessment.\n'
                    '• No raw audio is recorded and AI flags never change your score.\n'
                    '• Refusing permissions or technical interruptions are never auto-treated as misconduct.',
                tone: StatusTone.info,
                actionLabel: 'Accommodations & Help',
                onAction: () => context.push('/help'),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (!isOpen)
                InfoBanner(
                  title: 'Assessment unavailable (${inv.status.name})',
                  message:
                      'This invitation is expired, revoked, not yet open, or '
                      'already completed. Contact HR for support.',
                  tone: StatusTone.warning,
                )
              else ...<Widget>[
                CheckboxListTile(
                  key: const ValueKey<String>('ack_exam_rules_checkbox'),
                  contentPadding: EdgeInsets.zero,
                  value: _acknowledged,
                  onChanged: (v) => setState(() => _acknowledged = v ?? false),
                  title: const Text(
                    'I understand the timing rules, no-backtracking policy, and '
                    'foreground monitoring disclosure.',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  key: const ValueKey<String>('continue_preflight_btn'),
                  label: 'Continue to Device Preflight',
                  busy: _saving,
                  onPressed: _acknowledged ? _proceedToPreflight : null,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
