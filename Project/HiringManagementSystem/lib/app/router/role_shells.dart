import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/estely_components.dart';
import '../../features/auth/application/session_controller.dart';
import '../providers/core_providers.dart';
import '../theme/app_theme.dart';

/// Persistent demo indicator banner shown whenever [AppConfig.isDemo] is true.
class DemoModeBanner extends ConsumerWidget {
  const DemoModeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final session = ref.watch(sessionControllerProvider).session;
    if (!config.isDemo) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final estely = context.estely;

    return Material(
      color: estely.sage,
      child: Semantics(
        label: 'Offline demo mode active',
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: <Widget>[
              Icon(Icons.science_outlined, size: 16, color: estely.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  session == null
                      ? 'DEMO MODE • Synthetic data only'
                      : 'DEMO • ${session.displayName} (${session.role.name})',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: estely.ink,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Guarded Candidate bottom-navigation shell (Home, Jobs, Applications, Profile).
class CandidateShell extends StatelessWidget {
  const CandidateShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Column(
        children: <Widget>[
          const SafeArea(bottom: false, child: DemoModeBanner()),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: EstelyFloatingNavBar(
        selectedIndex: navigationShell.currentIndex,
        onSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        items: const <EstelyNavItem>[
          EstelyNavItem(
            icon: Icons.home_outlined,
            selectedIcon: Icons.home_rounded,
            label: 'Home',
          ),
          EstelyNavItem(
            icon: Icons.work_outline_rounded,
            selectedIcon: Icons.work_rounded,
            label: 'Jobs',
          ),
          EstelyNavItem(
            icon: Icons.assignment_outlined,
            selectedIcon: Icons.assignment_rounded,
            label: 'Applications',
          ),
          EstelyNavItem(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// Guarded HR bottom-navigation shell (Overview, Jobs, Assessments, More).
class HrShell extends StatelessWidget {
  const HrShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Column(
        children: <Widget>[
          const SafeArea(bottom: false, child: DemoModeBanner()),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: EstelyFloatingNavBar(
        selectedIndex: navigationShell.currentIndex,
        onSelected: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        items: const <EstelyNavItem>[
          EstelyNavItem(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard_rounded,
            label: 'Overview',
          ),
          EstelyNavItem(
            icon: Icons.business_center_outlined,
            selectedIcon: Icons.business_center_rounded,
            label: 'Jobs',
          ),
          EstelyNavItem(
            icon: Icons.quiz_outlined,
            selectedIcon: Icons.quiz_rounded,
            label: 'Assessments',
          ),
          EstelyNavItem(
            icon: Icons.tune_outlined,
            selectedIcon: Icons.tune_rounded,
            label: 'More',
          ),
        ],
      ),
    );
  }
}

/// Safe fallback for malformed or unavailable routes.
class RouteErrorScreen extends ConsumerWidget {
  const RouteErrorScreen({this.message, super.key});

  final String? message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider).session;
    final homeRoute = session == null
        ? '/login'
        : (session.role.isHr ? '/hr/home' : '/candidate/home');

    return Scaffold(
      appBar: AppBar(title: const Text('Page unavailable')),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: context.semanticColors.errorContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.link_off_rounded,
                    size: 34,
                    color: context.semanticColors.error,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  message ?? 'The requested link is invalid or unavailable.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.go(homeRoute),
                  child: const Text('Return to safe screen'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Temporary shell placeholder replaced feature-by-feature in M1–M4.
class FeaturePlaceholderScreen extends ConsumerWidget {
  const FeaturePlaceholderScreen({
    required this.title,
    required this.subtitle,
    this.showSignOut = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final bool showSignOut;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionControllerProvider).session;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: <Widget>[
          if (showSignOut && session != null)
            IconButton(
              tooltip: 'Sign out',
              onPressed: () =>
                  ref.read(sessionControllerProvider.notifier).signOut(),
              icon: const Icon(Icons.logout),
            ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(subtitle, style: Theme.of(context).textTheme.bodyLarge),
              if (session != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  'Signed in as ${session.displayName} (${session.role.name})',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
