import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/core_providers.dart';
import '../application/session_controller.dart';

/// S01 Bootstrap / Splash screen.
///
/// Restores session state or presents a clear retry / fail-closed configuration
/// message without spinning indefinitely.
class BootstrapScreen extends ConsumerWidget {
  const BootstrapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionState = ref.watch(sessionControllerProvider);
    final config = ref.watch(appConfigProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.work_outline_rounded,
                    size: 56,
                    color: theme.colorScheme.primary,
                    semanticLabel: 'GradGate logo',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'GradGate',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    config.isDemo
                        ? 'Offline Android Demo Mode'
                        : 'Connected Mode',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (sessionState.status == SessionStatus.error) ...<Widget>[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: <Widget>[
                            Icon(
                              Icons.error_outline,
                              color: theme.colorScheme.error,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              sessionState.failure?.message ??
                                  'Unable to initialize application.',
                              style: theme.textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: () => ref
                                    .read(sessionControllerProvider.notifier)
                                    .bootstrap(),
                                child: const Text('Retry'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...<Widget>[
                    const CircularProgressIndicator(),
                    const SizedBox(height: 12),
                    const Text('Restoring workspace...'),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
