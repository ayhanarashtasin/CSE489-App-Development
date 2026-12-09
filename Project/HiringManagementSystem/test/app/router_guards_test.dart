import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/app.dart';
import 'package:hr_recruitment/app/config/app_config.dart';
import 'package:hr_recruitment/app/providers/core_providers.dart';
import 'package:hr_recruitment/app/providers/repository_providers.dart';
import 'package:hr_recruitment/app/router/app_router.dart';
import 'package:hr_recruitment/core/security/deep_link_validator.dart';
import 'package:hr_recruitment/core/storage/demo_database.dart';
import 'package:hr_recruitment/core/storage/secure_store.dart';
import 'package:hr_recruitment/core/time/clock.dart';
import 'package:hr_recruitment/features/auth/application/session_controller.dart';

void main() {
  group('DeepLinkValidator', () {
    test(
      'accepts valid demo links and internal paths, rejects unsafe inputs',
      () {
        expect(
          DeepLinkValidator.parseJobIdFromLink('/apply/job_demo_01'),
          'job_demo_01',
        );
        expect(
          DeepLinkValidator.parseJobIdFromLink(
            'https://example.invalid/apply/job_demo_01',
          ),
          'job_demo_01',
        );
        expect(
          DeepLinkValidator.parseJobIdFromLink(
            'https://evil.com/apply/job_demo_01',
          ),
          isNull,
        );
        expect(
          DeepLinkValidator.parseJobIdFromLink('/apply/job_1?role=hrManager'),
          isNull,
        );
        expect(
          DeepLinkValidator.parseJobIdFromLink('/apply/..%2Fsecret'),
          isNull,
        );
        expect(
          DeepLinkValidator.sanitizeInternalRedirect('//evil.com/hr'),
          isNull,
        );
        expect(
          DeepLinkValidator.sanitizeInternalRedirect('/candidate/jobs/job_1'),
          '/candidate/jobs/job_1',
        );
      },
    );
  });

  group('GoRouter role guards, deep links, logout, and fail-closed checks', () {
    Future<ProviderContainer> pumpApp(
      WidgetTester tester, {
      AppConfig config = const AppConfig(mode: AppMode.demo),
      bool onboardingSeen = true,
    }) async {
      final db = DemoDatabase(NativeDatabase.memory());
      final store = InMemorySecureStore();
      if (onboardingSeen) {
        await store.write('demo_onboarding_seen', 'true');
      }
      final container = ProviderContainer(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          demoDatabaseProvider.overrideWithValue(db),
          secureStoreProvider.overrideWithValue(store),
          clockProvider.overrideWithValue(FakeClock()),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const HrRecruitmentApp(),
        ),
      );
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets(
      'unauthenticated user redirected from HR route to login and cannot access HR',
      (tester) async {
        final container = await pumpApp(tester);
        final router = container.read(appRouterProvider);

        router.go('/hr/jobs');
        await tester.pumpAndSettle();

        expect(find.text('Sign In'), findsOneWidget);
        expect(find.text('HR Jobs'), findsNothing);
      },
    );

    testWidgets(
      'candidate cannot access HR routes; HR cannot access candidate or exam routes',
      (tester) async {
        final container = await pumpApp(tester);
        final router = container.read(appRouterProvider);

        // Sign in as Candidate.
        await tester.tap(
          find.byKey(const ValueKey<String>('demo_account_usr_cand_01')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Candidate Home'), findsOneWidget);

        // Attempt HR route escalation -> redirected back to candidate home.
        router.go('/hr/home');
        await tester.pumpAndSettle();
        expect(find.text('Candidate Home'), findsOneWidget);
        expect(find.text('HR Overview'), findsNothing);

        // Sign out -> returns cleanly to login screen.
        await container.read(sessionControllerProvider.notifier).signOut();
        await tester.pumpAndSettle();
        expect(find.text('Sign In'), findsOneWidget);

        // Sign in as HR Manager.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('demo_account_usr_hr_01')),
          200,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('demo_account_usr_hr_01')),
        );
        await tester.pumpAndSettle();
        expect(find.text('HR Overview'), findsOneWidget);

        // HR attempting candidate exam route -> redirected to HR home.
        router.go('/attempt/att_demo_01');
        await tester.pumpAndSettle();
        expect(find.text('HR Overview'), findsOneWidget);
        expect(find.text('Timed Assessment'), findsNothing);
      },
    );

    testWidgets(
      'restores authorized deep link after candidate sign-in and rejects malformed routes',
      (tester) async {
        final container = await pumpApp(tester);
        final router = container.read(appRouterProvider);

        // Unauthenticated deep link to a candidate job detail stores pending redirect.
        router.go('/candidate/jobs/job_demo_tech_01');
        await tester.pumpAndSettle();
        expect(find.text('Sign In'), findsOneWidget);

        // Sign in as Candidate -> restores /candidate/jobs/job_demo_tech_01!
        await tester.tap(
          find.byKey(const ValueKey<String>('demo_account_usr_cand_01')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Job Details'), findsOneWidget);
        expect(find.text('Junior Software Engineer (Android)'), findsOneWidget);

        // Malformed unknown route -> safe fallback screen.
        router.go('/not-a-valid-route/xyz');
        await tester.pumpAndSettle();
        expect(find.text('Page unavailable'), findsOneWidget);

        // Active exam attempt guard keeps candidate on active attempt.
        container
            .read(sessionControllerProvider.notifier)
            .setActiveAttemptId('att_active_01');
        await tester.pumpAndSettle();
        router.go('/candidate/jobs');
        await tester.pumpAndSettle();
        expect(find.text('Timed Assessment'), findsOneWidget);
        expect(
          router.routeInformationProvider.value.uri.path,
          '/attempt/att_active_01',
        );
      },
    );

    testWidgets(
      'connected mode with missing config fails closed with no demo picker',
      (tester) async {
        await pumpApp(tester, config: const AppConfig(mode: AppMode.connected));

        expect(
          find.textContaining('Demo fallback is disabled'),
          findsOneWidget,
        );
        expect(find.text('Candidate Accounts'), findsNothing);
      },
    );
  });
}
