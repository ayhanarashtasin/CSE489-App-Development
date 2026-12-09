import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../core/errors/result.dart';
import '../../../shared/domain/auth_models.dart';
import '../application/session_controller.dart';

/// S03 Login / Demo role selection screen.
///
/// Demo mode presents labeled synthetic accounts with zero real credentials.
/// Connected mode omits demo role switching and requires real authentication.
class LoginRoleScreen extends ConsumerStatefulWidget {
  const LoginRoleScreen({super.key});

  @override
  ConsumerState<LoginRoleScreen> createState() => _LoginRoleScreenState();
}

class _LoginRoleScreenState extends ConsumerState<LoginRoleScreen> {
  String? _errorText;
  bool _signingIn = false;

  Future<void> _signInDemo(String userId) async {
    if (_signingIn) return;
    setState(() {
      _signingIn = true;
      _errorText = null;
    });
    final res = await ref
        .read(sessionControllerProvider.notifier)
        .signInDemo(userId);
    if (!mounted) return;
    setState(() => _signingIn = false);
    if (res is Failure<UserSession>) {
      setState(() => _errorText = res.failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final accounts = ref.watch(authRepositoryProvider).listDemoAccounts();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sign In'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Privacy notice',
            onPressed: () => context.push('/privacy'),
            icon: const Icon(Icons.shield_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (config.isDemo) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.science_outlined,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'DEMO MODE — Select a synthetic account. Both roles '
                          'share the same local mock database.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_errorText != null) ...<Widget>[
                  Text(
                    _errorText!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Text('Candidate Accounts', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                ...accounts
                    .where((a) => a.role.isCandidate)
                    .map(
                      (account) => _DemoAccountCard(
                        account: account,
                        busy: _signingIn,
                        onSelect: () => _signInDemo(account.userId),
                      ),
                    ),
                const SizedBox(height: 16),
                Text('HR Team Accounts', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                ...accounts
                    .where((a) => a.role.isHr)
                    .map(
                      (account) => _DemoAccountCard(
                        account: account,
                        busy: _signingIn,
                        onSelect: () => _signInDemo(account.userId),
                      ),
                    ),
              ] else ...<Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Connected Sign-In Required',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Demo role switching is disabled in connected builds. '
                          'Supabase Auth integration is configured in A041.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoAccountCard extends StatelessWidget {
  const _DemoAccountCard({
    required this.account,
    required this.busy,
    required this.onSelect,
  });

  final UserSession account;
  final bool busy;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final roleLabel = switch (account.role) {
      UserRole.candidate => 'Candidate — browse jobs, apply, take exams',
      UserRole.hrManager =>
        'HR Manager (${account.organizationName ?? 'Org'}) — full campaign access',
      UserRole.hrReviewer =>
        'HR Reviewer (${account.organizationName ?? 'Org'}) — review CVs & incidents',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        key: ValueKey<String>('demo_account_${account.userId}'),
        minVerticalPadding: 12,
        leading: CircleAvatar(
          child: Icon(
            account.role.isHr ? Icons.badge_outlined : Icons.person_outline,
          ),
        ),
        title: Text(account.displayName),
        subtitle: Text('${account.email}\n$roleLabel'),
        isThreeLine: true,
        trailing: FilledButton.tonal(
          onPressed: busy ? null : onSelect,
          child: const Text('Use'),
        ),
        onTap: busy ? null : onSelect,
      ),
    );
  }
}
