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
import '../../auth/data/mock_auth_repository.dart';

/// H16 HR Settings, Organization Context, Fault Injection & Audit viewer.
class HrMoreScreen extends ConsumerStatefulWidget {
  const HrMoreScreen({super.key});

  @override
  ConsumerState<HrMoreScreen> createState() => _HrMoreScreenState();
}

class _HrMoreScreenState extends ConsumerState<HrMoreScreen> {
  Future<void> _showAuditLog() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final res = await ref
        .read(recruitmentRepositoryProvider)
        .listAuditEvents(session);
    if (!mounted) return;
    final events = res is Success<List<AuditEvent>>
        ? res.value
        : const <AuditEvent>[];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, scrollCtrl) => Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Text(
                'Audit Trail (${events.length})',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: events.isEmpty
                  ? const Center(child: Text('No audit events recorded yet.'))
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      itemCount: events.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (_, idx) {
                        final e = events[idx];
                        return Card(
                          child: ListTile(
                            title: Text('${e.action} (${e.targetType})'),
                            subtitle: Text(
                              'Target: ${e.targetId} • Actor: ${e.actorId}\n'
                              '${e.previousState ?? '-'} → ${e.newState ?? '-'}\n'
                              '${e.createdAt.toUtc().toIso8601String()}',
                            ),
                            isThreeLine: true,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmResetDemo() async {
    final ok = await showConfirmationDialog(
      context,
      title: 'Reset demo workspace?',
      message:
          'Clears all local jobs, applications, attempts, results, and reseeds '
          'fictional demo records.',
      confirmLabel: 'Reset demo',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await ref.read(demoAdminProvider).resetDemoData(reseed: true);
    final authRepo = ref.read(authRepositoryProvider);
    if (authRepo is MockAuthRepository) {
      authRepo.resetProfiles();
    }
    ref.read(dataRevisionProvider.notifier).bump();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Demo workspace reset.')));
  }

  Future<void> _confirmSignOut() async {
    final ok = await showConfirmationDialog(
      context,
      title: 'Sign out?',
      message: 'Return to role selection without losing local demo state.',
      confirmLabel: 'Sign out',
    );
    if (!ok || !mounted) return;
    await ref.read(sessionControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final session = ref.watch(sessionControllerProvider).session;
    final themeMode = ref.watch(themeModeProvider);
    final demoAdmin = ref.watch(demoAdminProvider);
    final faults = demoAdmin.faultSettings;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('HR Settings & Tools')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: <Widget>[
          if (session != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      session.displayName,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    KeyValueRow(
                      label: 'Organization',
                      value: session.organizationName ?? 'Demo Organization',
                    ),
                    KeyValueRow(label: 'Role', value: session.role.name),
                    KeyValueRow(
                      label: 'Permissions',
                      value: session.permissions.join(', '),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          Card(
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Notifications & Simulated Email Outbox'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/notifications'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.history),
                  title: const Text('Audit Log'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _showAuditLog,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Privacy & Responsible Use'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/privacy'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.help_outline),
                  title: const Text('Help & Accommodations'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/help'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Appearance', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<ThemeMode>(
            segments: const <ButtonSegment<ThemeMode>>[
              ButtonSegment<ThemeMode>(
                value: ThemeMode.system,
                label: Text('System'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.light,
                label: Text('Light'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.dark,
                label: Text('Dark'),
              ),
            ],
            selected: <ThemeMode>{themeMode},
            onSelectionChanged: (s) =>
                ref.read(themeModeProvider.notifier).setThemeMode(s.first),
          ),
          if (config.isDemo) ...<Widget>[
            const SizedBox(height: AppSpacing.xl),
            const InfoBanner(
              title: 'Demo Fault Injection (QA Only)',
              message:
                  'Toggle transient errors to test offline handling, lost ACKs, '
                  'and version-conflict recovery.',
              tone: StatusTone.warning,
            ),
            const SizedBox(height: AppSpacing.sm),
            Card(
              child: Column(
                children: <Widget>[
                  SwitchListTile(
                    title: const Text('Simulate Offline'),
                    value: faults.simulateOffline,
                    onChanged: (v) {
                      demoAdmin.updateFaultSettings(
                        faults.copyWith(simulateOffline: v),
                      );
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Drop Next Answer Save ACK'),
                    value: faults.dropNextSaveAck,
                    onChanged: (v) {
                      demoAdmin.updateFaultSettings(
                        faults.copyWith(dropNextSaveAck: v),
                      );
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Drop Next Submit Response'),
                    value: faults.dropNextSubmitResponse,
                    onChanged: (v) {
                      demoAdmin.updateFaultSettings(
                        faults.copyWith(dropNextSubmitResponse: v),
                      );
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    title: const Text('Simulate Next Decision Conflict'),
                    value: faults.simulateVersionConflictOnce,
                    onChanged: (v) {
                      demoAdmin.updateFaultSettings(
                        faults.copyWith(simulateVersionConflictOnce: v),
                      );
                      setState(() {});
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: _confirmResetDemo,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reset Demo Workspace'),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: _confirmSignOut,
            icon: const Icon(Icons.logout),
            label: const Text('Switch Role / Sign Out'),
          ),
        ],
      ),
    );
  }
}
