import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/failure.dart';
import '../features/auth/application/connected_session_controller.dart';
import '../features/auth/presentation/email_sign_in_screen.dart';
import '../features/hiring/presentation/candidate_home_screen.dart';
import '../features/hiring/presentation/company_setup_screen.dart';
import '../features/hiring/presentation/landing_screen.dart';
import '../features/recruitment/presentation/connected_recruitment_workspace.dart';
import 'theme/app_theme.dart';

class ConnectedRecruitmentApp extends ConsumerWidget {
  const ConnectedRecruitmentApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(connectedSessionProvider);
    final controller = ref.read(connectedSessionProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);

    final signedIn = session.asData?.value;
    final appKey = signedIn == null
        ? ValueKey<Object>(session.hasError ? 'error' : 'signed_out')
        : ValueKey<Object>((
            signedIn.userId,
            signedIn.role,
            signedIn.needsCompanySetup,
            signedIn.organizationId,
          ));

    return MaterialApp(
      key: appKey,
      title: 'GradGate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: switch (session) {
        AsyncData(:final value) => switch (value) {
          null => Builder(
            builder: (context) {
              void openSignIn({bool signUp = false}) =>
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EmailSignInScreen(
                        onSignIn: controller.signIn,
                        onSignUp: controller.signUp,
                        notice: controller.signOutNotice,
                        startWithSignUp: signUp,
                      ),
                    ),
                  );
              return LandingScreen(
                notice: controller.signOutNotice,
                onSignIn: openSignIn,
                onCreateCompany: () => openSignIn(signUp: true),
              );
            },
          ),
          final signedIn when signedIn.needsCompanySetup => CompanySetupScreen(
            email: signedIn.email,
            initialName: signedIn.displayName,
            onRegister: controller.registerCompany,
            onSignOut: controller.signOut,
          ),
          final signedIn when signedIn.role.isCandidate => CandidateHomeScreen(
            session: signedIn,
            onSignOut: controller.signOut,
          ),
          final signedIn => ConnectedRecruitmentWorkspace(
            session: signedIn,
            onSignOut: controller.signOut,
          ),
        },
        AsyncError(:final error) => Builder(
          builder: (context) {
            final estely = context.estely;
            final theme = Theme.of(context);
            return Scaffold(
              appBar: AppBar(title: const Text('GradGate')),
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(
                                  child: Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      color: estely.sage,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.cloud_off_outlined,
                                      size: 30,
                                      color: estely.brand,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.lg),
                                Text(
                                  error is AppFailure ? error.message : 'Could not verify your session. Check your connection and try again.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyLarge,
                                ),
                                const SizedBox(height: AppSpacing.xl),
                                FilledButton(
                                  onPressed: controller.retry,
                                  child: const Text('Retry'),
                                ),
                                if (ref
                                    .watch(supabaseAuthRepositoryProvider)
                                    .hasValue) ...[
                                  const SizedBox(height: AppSpacing.sm),
                                  TextButton(
                                    onPressed: controller.signOut,
                                    child: const Text('Sign out'),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        _ => const Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Checking session',
            ),
          ),
        ),
      },
    );
  }
}
