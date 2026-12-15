import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers/core_providers.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/ui/estely_components.dart';
import '../application/session_controller.dart';

/// S02 Onboarding screen (Estely-styled asymmetric hero & grouped benefits).
///
/// Explains candidate & HR workflows and demo disclosure. Never requests
/// camera, microphone, or notification permissions on startup.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final theme = Theme.of(context);
    final estely = context.estely;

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
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.space20,
            AppSpacing.sm,
            AppSpacing.space20,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      EstelyPalette.brandGroundTop,
                      EstelyPalette.brandGroundBottom,
                    ],
                  ),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                    bottomLeft: Radius.circular(40),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Structured hiring & reliable mobile exams',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: EstelyPalette.brandGroundInk,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'One Android workspace for candidates applying to roles '
                      'and HR teams reviewing evidence-linked CVs, timed '
                      'assessments, and interview shortlists.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: EstelyPalette.brandGroundMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              const EstelyGroupedPanel(
                children: <Widget>[
                  _OnboardingTile(
                    icon: Icons.description_outlined,
                    title: 'Evidence-linked CV review',
                    subtitle:
                        'HR sees source-cited CV findings alongside the '
                        'original PDF. Humans always make hiring decisions.',
                  ),
                  _OnboardingTile(
                    icon: Icons.timer_outlined,
                    title: 'Resilient timed assessments',
                    subtitle:
                        'Clear deadlines, durable answer receipts, and safe '
                        'recovery if your connection drops.',
                  ),
                  _OnboardingTile(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Disclosed permissions only',
                    subtitle:
                        'No camera or microphone permissions are requested '
                        'here. Sensors only run during disclosed exam '
                        'preflight or active attempts.',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (config.isDemo)
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: estely.sage,
                    borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                    border: Border.all(color: estely.line),
                  ),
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
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: () => context.push('/privacy'),
                icon: const Icon(Icons.shield_outlined),
                label: const Text('Read Privacy & Fairness Notice'),
              ),
              const SizedBox(height: AppSpacing.md),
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
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          EstelyIconBadge(icon: icon),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(subtitle, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
