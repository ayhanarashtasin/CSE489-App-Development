import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/security/deep_link_validator.dart';
import '../../features/applications/presentation/application_form_screen.dart';
import '../../features/applications/presentation/candidate_applications_screen.dart';
import '../../features/assessments/presentation/hr_assessment_editor_screen.dart';
import '../../features/assessments/presentation/hr_assessments_screen.dart';
import '../../features/assessments/presentation/hr_question_bank_screen.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/auth/presentation/bootstrap_screen.dart';
import '../../features/auth/presentation/login_role_screen.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/cv_review/presentation/cv_viewer_screen.dart';
import '../../features/cv_review/presentation/hr_applicants_screen.dart';
import '../../features/cv_review/presentation/hr_candidate_review_screen.dart';
import '../../features/exam_attempt/presentation/exam_attempt_screen.dart';
import '../../features/exam_attempt/presentation/exam_instructions_screen.dart';
import '../../features/exam_attempt/presentation/exam_preflight_screen.dart';
import '../../features/exam_attempt/presentation/submission_confirmation_screen.dart';
import '../../features/interviews/presentation/hr_interview_editor_screen.dart';
import '../../features/jobs/presentation/candidate_home_screen.dart';
import '../../features/jobs/presentation/candidate_jobs_screen.dart';
import '../../features/jobs/presentation/hr_job_editor_screen.dart';
import '../../features/jobs/presentation/hr_jobs_screen.dart';
import '../../features/jobs/presentation/hr_overview_screen.dart';
import '../../features/jobs/presentation/job_detail_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/proctoring/presentation/hr_incident_review_screen.dart';
import '../../features/results/presentation/candidate_result_screen.dart';
import '../../features/results/presentation/hr_results_screen.dart';
import '../../features/settings/presentation/candidate_profile_screen.dart';
import '../../features/settings/presentation/hr_more_screen.dart';
import '../../features/settings/presentation/privacy_help_screens.dart';
import '../../shared/domain/assessment_models.dart';
import '../providers/core_providers.dart';
import 'role_shells.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void trigger() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _RouterRefreshNotifier();
  ref.listen<SessionState>(
    sessionControllerProvider,
    (_, _) => refreshNotifier.trigger(),
  );
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (BuildContext context, GoRouterState state) {
      final config = ref.read(appConfigProvider);
      final sessionState = ref.read(sessionControllerProvider);
      final location = state.uri.path;

      if (config.configurationError != null) {
        return location == '/' ? null : '/';
      }

      if (sessionState.status == SessionStatus.bootstrapping ||
          sessionState.status == SessionStatus.error) {
        return location == '/' ? null : '/';
      }

      const publicAlways = <String>{'/privacy', '/help'};
      if (publicAlways.contains(location)) {
        return null;
      }

      if (location.startsWith('/apply/')) {
        final jobId = DeepLinkValidator.parseJobIdFromLink(location);
        if (jobId == null) return '/invalid-link';
        if (sessionState.isAuthenticated) {
          final role = sessionState.session!.role;
          if (role.isCandidate) return '/candidate/jobs/$jobId';
          return '/hr/jobs/$jobId/applications';
        }
        return null;
      }

      final isPublicAuthRoute =
          location == '/' ||
          location == '/onboarding' ||
          location == '/login' ||
          location == '/demo-role';

      if (!sessionState.isAuthenticated) {
        if (location == '/invalid-link') return null;
        if (!isPublicAuthRoute) {
          final safeRedirect = DeepLinkValidator.sanitizeInternalRedirect(
            location,
          );
          if (safeRedirect != null) {
            Future<void>.microtask(
              () => ref
                  .read(sessionControllerProvider.notifier)
                  .setPendingDeepLink(safeRedirect),
            );
          }
          return sessionState.onboardingSeen ? '/login' : '/onboarding';
        }
        if (location == '/') {
          return sessionState.onboardingSeen ? '/login' : '/onboarding';
        }
        if (location == '/demo-role' && config.isConnected) {
          return '/login';
        }
        return null;
      }

      final session = sessionState.session!;
      final defaultHome = session.role.isHr ? '/hr/home' : '/candidate/home';

      final activeAttemptId = sessionState.activeAttemptId;
      if (session.role.isCandidate && activeAttemptId != null) {
        final attemptPath = '/attempt/$activeAttemptId';
        if (location != attemptPath &&
            location != '$attemptPath/submitted' &&
            !publicAlways.contains(location)) {
          return attemptPath;
        }
      }

      if (isPublicAuthRoute) {
        final restored = ref
            .read(sessionControllerProvider.notifier)
            .consumePendingDeepLinkForRole(session.role);
        return restored ?? defaultHome;
      }

      if (session.role.isCandidate && location.startsWith('/hr')) {
        return '/candidate/home';
      }
      if (session.role.isHr &&
          (location.startsWith('/candidate') ||
              location.startsWith('/exam') ||
              location.startsWith('/attempt'))) {
        return '/hr/home';
      }

      return null;
    },
    errorBuilder: (BuildContext context, GoRouterState state) =>
        const RouteErrorScreen(
          message: 'That route or invitation link is invalid or no longer available.',
        ),
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (context, state) => const BootstrapScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginRoleScreen(),
      ),
      GoRoute(
        path: '/demo-role',
        builder: (context, state) => const LoginRoleScreen(),
      ),
      GoRoute(
        path: '/invalid-link',
        builder: (context, state) => const RouteErrorScreen(
          message:
              'Invalid invitation link format. Check the link shared by HR.',
        ),
      ),
      GoRoute(
        path: '/apply/:jobId',
        builder: (context, state) {
          final jobId = state.pathParameters['jobId'] ?? '';
          if (!DeepLinkValidator.isValidOpaqueId(jobId)) {
            return const RouteErrorScreen(
              message: 'Invalid job invitation identifier.',
            );
          }
          return JobDetailScreen(jobId: jobId);
        },
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const PrivacyScreen(),
      ),
      GoRoute(path: '/help', builder: (context, state) => const HelpScreen()),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) {
          final session = ref.read(sessionControllerProvider).session;
          return session?.role.isHr == true
              ? const HrMoreScreen()
              : const CandidateProfileScreen();
        },
      ),

      // Candidate shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            CandidateShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/candidate/home',
                builder: (context, state) => const CandidateHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/candidate/jobs',
                builder: (context, state) => const CandidateJobsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/candidate/applications',
                builder: (context, state) =>
                    const CandidateApplicationsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/candidate/profile',
                builder: (context, state) => const CandidateProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Candidate stack routes
      GoRoute(
        path: '/candidate/jobs/:jobId',
        builder: (context, state) =>
            JobDetailScreen(jobId: state.pathParameters['jobId']!),
      ),
      GoRoute(
        path: '/candidate/apply/:jobId',
        builder: (context, state) =>
            ApplicationFormScreen(jobId: state.pathParameters['jobId']!),
      ),
      GoRoute(
        path: '/candidate/applications/:id',
        builder: (context, state) => CandidateApplicationDetailScreen(
          applicationId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/candidate/results/:id',
        builder: (context, state) =>
            CandidateResultScreen(attemptId: state.pathParameters['id']!),
      ),

      // Dedicated exam flow (M2, no bottom navigation bar)
      GoRoute(
        path: '/exam/:invitationId/instructions',
        builder: (context, state) => ExamInstructionsScreen(
          invitationId: state.pathParameters['invitationId']!,
        ),
      ),
      GoRoute(
        path: '/exam/:invitationId/preflight',
        builder: (context, state) => ExamPreflightScreen(
          invitationId: state.pathParameters['invitationId']!,
        ),
      ),
      GoRoute(
        path: '/attempt/:id',
        builder: (context, state) =>
            ExamAttemptScreen(attemptId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/attempt/:id/submitted',
        builder: (context, state) => SubmissionConfirmationScreen(
          attemptId: state.pathParameters['id']!,
          receipt: state.extra is SubmissionReceipt
              ? state.extra! as SubmissionReceipt
              : null,
        ),
      ),

      // HR shell
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            HrShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/hr/home',
                builder: (context, state) => const HrOverviewScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/hr/jobs',
                builder: (context, state) => const HrJobsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/hr/assessments',
                builder: (context, state) => const HrAssessmentsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/hr/more',
                builder: (context, state) => const HrMoreScreen(),
              ),
            ],
          ),
        ],
      ),

      // HR stack routes
      GoRoute(
        path: '/hr/jobs/new',
        builder: (context, state) => const HrJobEditorScreen(),
      ),
      GoRoute(
        path: '/hr/jobs/:id/edit',
        builder: (context, state) =>
            HrJobEditorScreen(jobId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/hr/jobs/:id/applications',
        builder: (context, state) =>
            HrApplicantsScreen(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/hr/applications/:id',
        builder: (context, state) =>
            HrCandidateReviewScreen(applicationId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/hr/applications/:id/cv',
        builder: (context, state) {
          final page =
              int.tryParse(state.uri.queryParameters['page'] ?? '1') ?? 1;
          return CvViewerScreen(
            applicationId: state.pathParameters['id']!,
            initialPage: page,
          );
        },
      ),
      GoRoute(
        path: '/hr/assessments/:id/edit',
        builder: (context, state) =>
            HrAssessmentEditorScreen(assessmentId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/hr/assessments/:id/questions',
        builder: (context, state) => const HrQuestionBankScreen(),
      ),
      GoRoute(
        path: '/hr/assessments/:id/results',
        builder: (context, state) =>
            HrResultsScreen(assessmentId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/hr/attempts/:id/incidents',
        builder: (context, state) =>
            HrIncidentReviewScreen(attemptId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/hr/applications/:id/interview',
        builder: (context, state) =>
            HrInterviewEditorScreen(applicationId: state.pathParameters['id']!),
      ),
    ],
  );
});
