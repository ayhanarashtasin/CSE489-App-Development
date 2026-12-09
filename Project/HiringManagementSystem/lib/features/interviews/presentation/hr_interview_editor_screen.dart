import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/recruitment_models.dart';
import '../../auth/application/session_controller.dart';

/// H15 HR Interview Schedule, Reschedule, Cancel & Complete Editor.
class HrInterviewEditorScreen extends ConsumerStatefulWidget {
  const HrInterviewEditorScreen({required this.applicationId, super.key});

  final String applicationId;

  @override
  ConsumerState<HrInterviewEditorScreen> createState() =>
      _HrInterviewEditorScreenState();
}

class _HrInterviewEditorScreenState
    extends ConsumerState<HrInterviewEditorScreen> {
  final _locationCtrl = TextEditingController(
    text: 'https://example.invalid/interview-room',
  );
  final _instrCtrl = TextEditingController(
    text:
        'Join 5 minutes early. Panel discussion covers your submitted project.',
  );

  bool _loading = true;
  bool _saving = false;
  String? _error;
  DateTime _scheduledUtc = DateTime.now().toUtc().add(const Duration(days: 3));
  InterviewInvitation? _existing;

  @override
  void initState() {
    super.initState();
    _scheduledUtc = ref
        .read(clockProvider)
        .nowUtc()
        .add(const Duration(days: 3));
    Future<void>.microtask(_load);
  }

  @override
  void dispose() {
    _locationCtrl.dispose();
    _instrCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final res = await ref
        .read(interviewRepositoryProvider)
        .getForApplication(session, widget.applicationId);
    if (!mounted) return;
    if (res is Success<InterviewInvitation?> && res.value != null) {
      final inv = res.value!;
      _existing = inv;
      _scheduledUtc = inv.scheduledAtUtc;
      _locationCtrl.text = inv.locationOrLink;
      _instrCtrl.text = inv.instructions;
    }
    setState(() => _loading = false);
  }

  Future<void> _save({InterviewStatus? updateStatus}) async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(interviewRepositoryProvider);
    final Result<InterviewInvitation> res;
    if (_existing == null) {
      res = await repo.scheduleInterview(
        session,
        applicationId: widget.applicationId,
        scheduledAtUtc: _scheduledUtc,
        locationOrLink: _locationCtrl.text,
        instructions: _instrCtrl.text,
        requestId: ref.read(idGeneratorProvider).nextRequestId(),
      );
    } else {
      res = await repo.updateInterview(
        session,
        interviewId: _existing!.interviewId,
        scheduledAtUtc: _scheduledUtc,
        locationOrLink: _locationCtrl.text,
        instructions: _instrCtrl.text,
        status: updateStatus ?? InterviewStatus.rescheduled,
        requestId: ref.read(idGeneratorProvider).nextRequestId(),
      );
    }
    if (!mounted) return;
    setState(() => _saving = false);
    switch (res) {
      case Success<InterviewInvitation>(:final value):
        _existing = value;
        ref.read(dataRevisionProvider.notifier).bump();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Interview ${value.status.name} (simulated candidate notice sent).',
            ),
          ),
        );
        if (updateStatus == InterviewStatus.completed) {
          context.pop();
        } else {
          setState(() {});
        }
      case Failure<InterviewInvitation>(:final failure):
        setState(() => _error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Interview Schedule')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: <Widget>[
                if (_existing != null) ...<Widget>[
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: <Widget>[
                      StatusChip(
                        label: _existing!.status.name,
                        tone: _existing!.status == InterviewStatus.cancelled
                            ? StatusTone.error
                            : StatusTone.success,
                      ),
                      StatusChip(
                        label: _existing!.candidateAcknowledgedAt != null
                            ? 'Candidate acknowledged'
                            : 'Awaiting candidate ack',
                        tone: StatusTone.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_error != null) ...<Widget>[
                  InfoBanner(
                    title: 'Cannot save interview',
                    message: _error!,
                    tone: StatusTone.error,
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Scheduled Date & Time (UTC)'),
                  subtitle: Text(
                    _scheduledUtc.toUtc().toIso8601String().substring(0, 16),
                  ),
                  trailing: OutlinedButton(
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _scheduledUtc.toLocal(),
                        firstDate: DateTime(2025),
                        lastDate: DateTime(2035),
                      );
                      if (picked != null) {
                        setState(() {
                          _scheduledUtc = DateTime.utc(
                            picked.year,
                            picked.month,
                            picked.day,
                            14,
                            0,
                          );
                        });
                      }
                    },
                    child: const Text('Pick Date'),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _locationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Location or Validated Meeting Link',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _instrCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Candidate Instructions',
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                AppPrimaryButton(
                  label: _existing == null
                      ? 'Schedule Interview'
                      : 'Save / Reschedule Interview',
                  busy: _saving,
                  onPressed: () => _save(),
                ),
                if (_existing != null &&
                    _existing!.status != InterviewStatus.completed) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _saving
                              ? null
                              : () => _save(
                                  updateStatus: InterviewStatus.completed,
                                ),
                          child: const Text('Mark Completed'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _saving
                              ? null
                              : () => _save(
                                  updateStatus: InterviewStatus.cancelled,
                                ),
                          child: const Text('Cancel Interview'),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}
