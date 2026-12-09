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

    return MaterialApp(
      key: ValueKey(session.asData?.value),
      title: 'GradGate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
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
        AsyncError(:final error) => Scaffold(
          appBar: AppBar(title: const Text('GradGate')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Text(
                  error is AppFailure ? error.message : 'Could not verify your session. Check your connection and try again.',
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: controller.retry,
                  child: const Text('Retry'),
                ),
                if (ref.watch(supabaseAuthRepositoryProvider).hasValue)
                  TextButton(
                    onPressed: controller.signOut,
                    child: const Text('Sign out'),
                  ),
              ],
            ),
          ),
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
