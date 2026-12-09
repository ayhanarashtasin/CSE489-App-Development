import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

/// Signed-out home of the connected app (D019, D026).
///
/// Employers create a company account here. Applicants never need the app to
/// apply: they use the link a company shares. Shortlisted candidates come back
/// here to sign in with their exam login.
class LandingScreen extends StatelessWidget {
  const LandingScreen({
    required this.onSignIn,
    required this.onCreateCompany,
    this.onBrowseJobs,
    this.notice,
    super.key,
  });

  final VoidCallback onSignIn;
  final VoidCallback onCreateCompany;

  /// Optional in-app job board. Hidden unless provided (D026).
  final VoidCallback? onBrowseJobs;

  /// Shown once, e.g. after an exam login expired or a sign-out.
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.work_rounded, color: scheme.primary),
            const SizedBox(width: AppSpacing.sm),
            const Flexible(
              child: Text('GradGate', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: onSignIn, child: const Text('Sign in')),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.lg,
                AppSpacing.xl,
                AppSpacing.xxl,
              ),
              children: [
                if (notice case final message?) ...[
                  Semantics(
                    liveRegion: true,
                    child: Card(
                      color: scheme.secondaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Text(
                          message,
                          style: TextStyle(color: scheme.onSecondaryContainer),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                _Hero(
                  onCreateCompany: onCreateCompany,
                  onSignIn: onSignIn,
                  onBrowseJobs: onBrowseJobs,
                ),
                const SizedBox(height: AppSpacing.xxl),
                Text(
                  'How hiring works here',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.md),
                const _Step(
                  icon: Icons.dynamic_form_outlined,
                  title: 'Build your form and share one link',
                  body: 'Pick the questions you need (name, university, CGPA, CV and more), then post the link on LinkedIn, Facebook, X, Instagram or anywhere.',
                ),
                const _Step(
                  icon: Icons.auto_awesome,
                  title: 'AI lines up the best matches',
                  body: 'Each CV is read and compared with your requirements. You see a match score with evidence from the CV. You make every decision.',
                ),
                const _Step(
                  icon: Icons.quiz_outlined,
                  title: 'Invite your shortlist to an exam',
                  body: 'One tap emails each shortlisted student an exam login. They take the timed exam in this app and you release the results.',
                ),
                const SizedBox(height: AppSpacing.xl),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.school_outlined, color: scheme.primary),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Applying for a job?',
                                style: theme.textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Open the application link the company shared and fill in the form in your browser. You do not need this app to apply. If you are shortlisted, you receive an email with an exam login for this app.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        OutlinedButton.icon(
                          onPressed: onSignIn,
                          icon: const Icon(Icons.vpn_key_outlined),
                          label: const Text('I have an exam login'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'CVs are stored privately and shared only with the company they were sent to. AI helps compare CVs; people make hiring decisions.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: AppSpacing.sm,
                  children: [
                    TextButton(
                      onPressed: () =>
                          _showInfo(context, 'Privacy', _privacyText),
                      child: const Text('Privacy'),
                    ),
                    TextButton(
                      onPressed: () => _showInfo(context, 'Help', _helpText),
                      child: const Text('Help'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _privacyText =
      'When someone applies, the company receives their name, email, phone '
      'number, answers and CV. They are stored privately and used only for '
      'that recruitment. The CV text, with names, emails, phone numbers and '
      'links removed, is analysed by an AI service to compare it with the job '
      'requirements. Exam answers are graded automatically on the server and '
      'results are shared when the company releases them.';

  static const _helpText =
      'Employers: create a company account, add a job, then use the Links tab '
      'to build the application form and share its link.\n\n'
      'Applicants: use the link the company shared; no account is needed. If '
      'you are shortlisted, your exam login arrives by email and works for 3 '
      'sign-ins.';

  static Future<void> _showInfo(
    BuildContext context,
    String title,
    String body,
  ) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.onCreateCompany,
    required this.onSignIn,
    this.onBrowseJobs,
  });

  final VoidCallback onCreateCompany;
  final VoidCallback onSignIn;
  final VoidCallback? onBrowseJobs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius * 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Collect CVs with one link. Shortlist with confidence.',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: scheme.onPrimaryContainer,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Build an application form, share its link anywhere, and let AI '
            'line up the best matches. Then invite your shortlist to an exam, '
            'all from your phone.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              FilledButton.icon(
                onPressed: onCreateCompany,
                icon: const Icon(Icons.add_business_outlined),
                label: const Text('Create company account'),
              ),
              OutlinedButton(onPressed: onSignIn, child: const Text('Sign in')),
              if (onBrowseJobs != null)
                TextButton(
                  onPressed: onBrowseJobs,
                  child: const Text('Browse open jobs'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: scheme.secondaryContainer,
            foregroundColor: scheme.onSecondaryContainer,
            child: Icon(icon, size: 20),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  body,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
