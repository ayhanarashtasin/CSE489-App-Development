import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/providers/repository_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/errors/result.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';
import '../../../shared/domain/auth_models.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/data/mock_auth_repository.dart';

/// S17 Candidate Profile & Settings screen.
class CandidateProfileScreen extends ConsumerStatefulWidget {
  const CandidateProfileScreen({super.key});

  @override
  ConsumerState<CandidateProfileScreen> createState() =>
      _CandidateProfileScreenState();
}

class _CandidateProfileScreenState
    extends ConsumerState<CandidateProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _eduCtrl = TextEditingController();
  final _skillsCtrl = TextEditingController();
  final _portfolioCtrl = TextEditingController();

  CandidateProfile? _loaded;
  bool _loading = true;
  bool _saving = false;
  Map<String, String> _fieldErrors = const <String, String>{};
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadProfile);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _eduCtrl.dispose();
    _skillsCtrl.dispose();
    _portfolioCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final session = ref.read(sessionControllerProvider).session;
    if (session == null) return;
    final res = await ref
        .read(authRepositoryProvider)
        .getCandidateProfile(session);
    if (!mounted) return;
    if (res is Success<CandidateProfile>) {
      final p = res.value;
      _loaded = p;
      _nameCtrl.text = p.displayName;
      _emailCtrl.text = p.email;
      _phoneCtrl.text = p.phone ?? '';
      _eduCtrl.text = p.education ?? '';
      _skillsCtrl.text = p.skills.join(', ');
      _portfolioCtrl.text = p.portfolioUrls.join(', ');
    }
    setState(() => _loading = false);
  }

  Future<void> _saveProfile() async {
    final session = ref.read(sessionControllerProvider).session;
    final base = _loaded;
    if (session == null || base == null || _saving) return;

    setState(() {
      _saving = true;
      _fieldErrors = const <String, String>{};
      _statusMessage = null;
    });

    final skills = _skillsCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final urls = _portfolioCtrl.text
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final res = await ref
        .read(authRepositoryProvider)
        .updateCandidateProfile(
          session,
          base.copyWith(
            displayName: _nameCtrl.text,
            email: _emailCtrl.text,
            phone: _phoneCtrl.text.trim(),
            clearPhone: _phoneCtrl.text.trim().isEmpty,
            education: _eduCtrl.text.trim(),
            clearEducation: _eduCtrl.text.trim().isEmpty,
            skills: skills,
            portfolioUrls: urls,
          ),
        );
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (res is Success<CandidateProfile>) {
        _loaded = res.value;
        _statusMessage = 'Profile updated.';
      } else if (res is Failure<CandidateProfile>) {
        _fieldErrors = res.failure.fieldErrors;
        _statusMessage = res.failure.message;
      }
    });
  }

  Future<void> _confirmResetDemo() async {
    final ok = await showConfirmationDialog(
      context,
      title: 'Reset demo workspace?',
      message:
          'This removes all local demo applications, attempts, notifications, '
          'and reseeds clean synthetic fixtures.',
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
    await _loadProfile();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Demo workspace reset to synthetic seed.')),
    );
  }

  Future<void> _confirmSignOut() async {
    final ok = await showConfirmationDialog(
      context,
      title: 'Sign out?',
      message:
          'You will return to demo role selection. Local database records remain '
          'available until reset.',
      confirmLabel: 'Sign out',
    );
    if (!ok || !mounted) return;
    await ref.read(sessionControllerProvider.notifier).signOut();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final themeMode = ref.watch(themeModeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Candidate Profile'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push('/notifications'),
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: <Widget>[
                Text('Profile Details', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Display Name',
                    errorText: _fieldErrors['displayName'],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    errorText: _fieldErrors['email'],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone (optional)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _eduCtrl,
                  decoration: const InputDecoration(labelText: 'Education'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _skillsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Skills (comma-separated)',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _portfolioCtrl,
                  decoration: InputDecoration(
                    labelText: 'Portfolio HTTPS URLs (comma-separated)',
                    errorText: _fieldErrors['portfolioUrls'],
                  ),
                ),
                if (_statusMessage != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _statusMessage!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: _fieldErrors.isEmpty
                          ? context.semanticColors.success
                          : context.semanticColors.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                AppPrimaryButton(
                  label: 'Save profile',
                  icon: Icons.save_outlined,
                  busy: _saving,
                  onPressed: _saveProfile,
                ),
                const SizedBox(height: AppSpacing.xl),
                Text('Appearance', style: theme.textTheme.titleLarge),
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
                  onSelectionChanged: (set) => ref
                      .read(themeModeProvider.notifier)
                      .setThemeMode(set.first),
                ),
                const SizedBox(height: AppSpacing.xl),
                Card(
                  child: Column(
                    children: <Widget>[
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
                if (config.isDemo) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  const InfoBanner(
                    title: 'Demo Controls',
                    message:
                        'Reset clears local SQLite state and reseeds fictional '
                        'jobs and applications.',
                    tone: StatusTone.neutral,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton.icon(
                    onPressed: _confirmResetDemo,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Reset Demo Data'),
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
