import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/ui/app_components.dart';
import '../../../core/ui/status_chip.dart';

/// Shared Privacy & Responsible Assessment screen (`/privacy`).
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Responsible Use')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            const InfoBanner(
              title: 'Offline Demo Boundaries',
              message:
                  'In demo mode, all candidates, jobs, CVs, notifications, and '
                  'scores are local synthetic fixtures. Never enter real '
                  'personal data or real resumes in demo builds.',
              tone: StatusTone.info,
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Permission Policy', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '• No camera or microphone permissions are requested on startup or onboarding.\n'
                      '• Sensors activate only during disclosed exam preflight or active attempts.\n'
                      '• Capture stops immediately on app backgrounding, completion, revocation, or exit.\n'
                      '• Raw audio and continuous video are never uploaded or stored.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Human-in-the-Loop Guarantee',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  '• AI CV summaries cite source pages and distinguish missing evidence from negative evidence.\n'
                  '• Monitoring events are uncertain contextual observations, never proof of cheating.\n'
                  '• AI flags never deduct exam marks or automatically reject candidates.\n'
                  '• Qualified human HR reviewers make every approval, decline, and shortlist decision.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared Help & Accommodations screen (`/help`).
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Accommodations')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: <Widget>[
            Text(
              'Accessibility Accommodations',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'Candidates needing extra assessment time, camera/microphone '
                  'exemptions, or assistive technology support can request an '
                  'accommodation through HR prior to starting an exam. '
                  'Refusing camera or microphone permission is never treated as misconduct.',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Technical Interruptions', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(AppSpacing.lg),
                child: Text(
                  'If your connection drops or a call interrupts your session, '
                  'committed answers remain preserved. Reopen the app to '
                  'reconcile your attempt snapshot. Contact HR support if a '
                  'material technical outage affected your attempt.',
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const KeyValueRow(
              label: 'Demo support contact',
              value: 'support@demo.invalid (simulated)',
            ),
          ],
        ),
      ),
    );
  }
}
