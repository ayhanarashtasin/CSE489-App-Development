import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/ui/estely_components.dart';

/// Signed-out home of the connected app (D019, D026) styled after Estely's
/// asymmetric onboarding hero, horizontal bar indicators, grouped feature
/// panel, and full-width forest pill CTAs.
class LandingScreen extends StatefulWidget {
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
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final PageController _slides = PageController();
  int _slideIndex = 0;

  @override
  void dispose() {
    _slides.dispose();
    super.dispose();
  }

  void _goToSlide(int index) {
    setState(() => _slideIndex = index);
    if (_slides.hasClients) {
      _slides.animateToPage(
        index,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : EstelyMotion.snap,
        curve: EstelyMotion.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final estely = context.estely;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
              children: <Widget>[
                // Top Estely-style brand pill + translucent Sign in pill
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.space20,
                    AppSpacing.md,
                    AppSpacing.space20,
                    AppSpacing.md,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: estely.surface,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.pillRadius,
                            ),
                            border: Border.all(color: estely.line),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.work_rounded,
                                size: 18,
                                color: estely.brand,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: Text(
                                  'GradGate',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      FilledButton.tonal(
                        onPressed: widget.onSignIn,
                        style: FilledButton.styleFrom(
                          backgroundColor: estely.surface,
                          foregroundColor: estely.ink,
                          side: BorderSide(color: estely.line),
                          minimumSize: const Size(48, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        child: const Text('Sign in'),
                      ),
                    ],
                  ),
                ),
                if (widget.notice case final message?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.space20,
                      0,
                      AppSpacing.space20,
                      AppSpacing.md,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: estely.sage,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: estely.line),
                        ),
                        child: Text(
                          message,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: estely.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                // Asymmetric Estely onboarding hero visual (40dp bottom-left radius)
                Padding(
                  padding: const EdgeInsets.only(left: 28),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      bottomLeft: Radius.circular(40),
                    ),
                    child: SizedBox(
                      height: 180,
                      child: PageView(
                        controller: _slides,
                        onPageChanged: (i) => setState(() => _slideIndex = i),
                        children: const <Widget>[
                          _HeroSlideCard(
                            badge: '01 · Shareable link',
                            title: 'One public link.\nZero app install.',
                            metric: '12-field form · PDF CV ready',
                            icon: Icons.link_rounded,
                          ),
                          _HeroSlideCard(
                            badge: '02 · AI screening',
                            title: 'Evidence-cited\nCV matches.',
                            metric: 'Match 92% · Quotes verified',
                            icon: Icons.auto_awesome_outlined,
                          ),
                          _HeroSlideCard(
                            badge: '03 · Timed exams',
                            title: 'Fair mobile MCQ\nassessments.',
                            metric: 'One-tap invites · HR releases scores',
                            icon: Icons.quiz_outlined,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                // Estely's 3 horizontal bar indicators
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.space20,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      for (var i = 0; i < 3; i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 8),
                        Semantics(
                          button: true,
                          selected: _slideIndex == i,
                          label: 'Slide ${i + 1} of 3',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _goToSlide(i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: AnimatedContainer(
                                duration:
                                    MediaQuery.disableAnimationsOf(context)
                                    ? Duration.zero
                                    : EstelyMotion.glide,
                                curve: EstelyMotion.easeOut,
                                width: _slideIndex == i ? 36 : 24,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: _slideIndex == i
                                      ? estely.brand
                                      : estely.line,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                // Hero headline + subtitle + primary pill CTA
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.space20,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      EstelyRise(
                        index: 0,
                        child: Text(
                          'Collect CVs with one link. Shortlist with confidence.',
                          style: theme.textTheme.displaySmall,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      EstelyRise(
                        index: 1,
                        child: Text(
                          'Build an application form, share its link anywhere, '
                          'and let AI line up the best matches. Then invite your '
                          'shortlist to an exam, all from your phone.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: estely.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      FilledButton.icon(
                        onPressed: widget.onCreateCompany,
                        icon: const Icon(Icons.add_business_outlined),
                        label: const Text('Create company account'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(
                            double.infinity,
                            AppSpacing.buttonHeight,
                          ),
                        ),
                      ),
                      if (widget.onBrowseJobs != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        TextButton(
                          onPressed: widget.onBrowseJobs,
                          child: const Text('Browse open jobs'),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.xxl),
                      Text(
                        'How hiring works here',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const EstelyGroupedPanel(
                        children: <Widget>[
                          _StepRow(
                            icon: Icons.dynamic_form_outlined,
                            title: 'Build your form and share one link',
                            body:
                                'Pick the questions you need (name, university, '
                                'CGPA, CV and more), then post the link on '
                                'LinkedIn, Facebook, X, Instagram or anywhere.',
                          ),
                          _StepRow(
                            icon: Icons.auto_awesome,
                            title: 'AI lines up the best matches',
                            body:
                                'Each CV is read and compared with your '
                                'requirements. You see a match score with '
                                'evidence from the CV. You make every decision.',
                          ),
                          _StepRow(
                            icon: Icons.quiz_outlined,
                            title: 'Invite your shortlist to an exam',
                            body:
                                'One tap emails each shortlisted student an '
                                'exam login. They take the timed exam in this '
                                'app and you release the results.',
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.space20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  const EstelyIconBadge(
                                    icon: Icons.school_outlined,
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Text(
                                      'Applying for a job?',
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.md),
                              Text(
                                'Open the application link the company shared '
                                'and fill in the form in your browser. You do '
                                'not need this app to apply. If you are '
                                'shortlisted, you receive an email with an exam '
                                'login for this app.',
                                style: theme.textTheme.bodyMedium,
                              ),
                              const SizedBox(height: AppSpacing.lg),
                              OutlinedButton.icon(
                                onPressed: widget.onSignIn,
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
                        children: <Widget>[
                          Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: estely.muted,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'CVs are stored privately and shared only with '
                              'the company they were sent to. AI helps compare '
                              'CVs; people make hiring decisions.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: AppSpacing.sm,
                        children: <Widget>[
                          TextButton(
                            onPressed: () =>
                                _showInfo(context, 'Privacy', _privacyText),
                            child: const Text('Privacy'),
                          ),
                          TextButton(
                            onPressed: () =>
                                _showInfo(context, 'Help', _helpText),
                            child: const Text('Help'),
                          ),
                        ],
                      ),
                    ],
                  ),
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
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class _HeroSlideCard extends StatelessWidget {
  const _HeroSlideCard({
    required this.badge,
    required this.title,
    required this.metric,
    required this.icon,
  });

  final String badge;
  final String title;
  final String metric;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: EstelyMotion.chromeMaxTextScale);
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: scaler),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              EstelyPalette.brandGroundTop,
              EstelyPalette.brandGroundBottom,
            ],
          ),
        ),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: EstelyPalette.nightGlass,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.pillRadius,
                      ),
                      border: Border.all(color: EstelyPalette.nightGlassLine),
                    ),
                    child: Text(
                      badge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: EstelyPalette.brandGroundInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: EstelyPalette.nightGlass,
                    shape: BoxShape.circle,
                    border: Border.all(color: EstelyPalette.nightGlassLine),
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: EstelyPalette.brandGroundInk,
                  ),
                ),
              ],
            ),
            const Spacer(),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: EstelyPalette.brandGroundInk,
                fontSize: 19,
                height: 1.18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              height: 1,
              color: EstelyPalette.brandGroundAccent.withValues(alpha: 0.2),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              metric,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: EstelyPalette.brandGroundMuted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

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
                Text(body, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
