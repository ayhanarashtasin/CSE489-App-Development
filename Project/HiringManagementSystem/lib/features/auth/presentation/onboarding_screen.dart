import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../application/session_controller.dart';

/// S02 Onboarding screen.
///
/// Explains candidate & HR workflows and demo disclosure. Never requests
/// camera, microphone, or notification permissions on startup.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final theme = Theme.of(context);

    Future<void> proceed() async {
      await ref.read(sessionControllerProvider.notifier).completeOnboarding();
      if (context.mounted) {
        context.go('/login');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Welcome'),
        actions: <Widget>[
          TextButton(onPressed: proceed, child: const Text('Skip')),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Structured hiring & reliable mobile exams',
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                'One Android workspace for candidates applying to roles and '
                'HR teams reviewing evidence-linked CVs, timed assessments, '
                'and interview shortlists.',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 20),
              const _OnboardingTile(
                icon: Icons.description_outlined,
                title: 'Evidence-linked CV review',
                subtitle:
                    'HR sees source-cited CV findings alongside the original '
                    'PDF. Humans always make hiring decisions.',
              ),
              const SizedBox(height: 12),
              const _OnboardingTile(
                icon: Icons.timer_outlined,
                title: 'Resilient timed assessments',
                subtitle:
                    'Clear deadlines, durable answer receipts, and safe '
                    'recovery if your connection drops.',
              ),
              const SizedBox(height: 12),
              const _OnboardingTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Disclosed permissions only',
                subtitle:
                    'No camera or microphone permissions are requested here. '
                    'Sensors only run during disclosed exam preflight or active attempts.',
              ),
              const SizedBox(height: 20),
              if (config.isDemo)
                Card(
                  color: theme.colorScheme.secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Offline Demo Disclosure',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'This build runs in offline demo mode using synthetic '
                          'fixtures only. Do not upload real personal CVs or '
                          'sensitive information.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => context.push('/privacy'),
                icon: const Icon(Icons.shield_outlined),
                label: const Text('Read Privacy & Fairness Notice'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: proceed,
                child: const Text('Continue to sign in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingTile extends StatelessWidget {
  const _OnboardingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: Icon(icon, color: theme.colorScheme.primary),
        title: Text(title, style: theme.textTheme.titleMedium),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(subtitle, style: theme.textTheme.bodyMedium),
        ),
      ),
    );
  }
}
