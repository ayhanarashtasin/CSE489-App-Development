import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/connected_app.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/features/auth/application/connected_session_controller.dart';
import 'package:hr_recruitment/features/auth/data/supabase_auth_repository.dart';
import 'package:hr_recruitment/features/auth/presentation/email_sign_in_screen.dart';
import 'package:hr_recruitment/features/jobs/data/connected_jobs_repository.dart';
import 'package:hr_recruitment/features/recruitment/application/connected_recruitment_providers.dart';
import 'package:hr_recruitment/shared/domain/auth_models.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _AuthRepository extends Mock implements SupabaseAuthRepository {}

class _JobsRepository extends Mock implements ConnectedJobsRepository {}

class _SupabaseClient extends Mock implements SupabaseClient {}

class _AuthClient extends Mock implements GoTrueClient {}

class _LocalStorage extends Mock implements LocalStorage {}

void main() {
  testWidgets('unconfigured app fails closed without a role picker', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: ConnectedRecruitmentApp()),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Configure the app'), findsOneWidget);
    expect(find.text('Candidate Accounts'), findsNothing);
    expect(find.text('HR Team Accounts'), findsNothing);
  });

  testWidgets('email form validates, blocks repeat submits and shows errors', (
    tester,
  ) async {
    final pending = Completer<void>();
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: EmailSignInScreen(
          onSignIn: (email, password) {
            attempts++;
            expect(email, 'candidate@test.invalid');
            expect(password, ' password with spaces ');
            return pending.future;
          },
        ),
      ),
    );

    expect(find.text('GradGate'), findsOneWidget);
    final submit = find.widgetWithText(FilledButton, 'Sign in');
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Enter your email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), ' candidate@test.invalid ');
    await tester.enterText(fields.at(1), ' password with spaces ');
    await tester.tap(submit);
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(attempts, 1);

    pending.completeError(
      const AppFailure(code: FailureCode.network, message: 'Try again.'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try again.'), findsOneWidget);
    expect(submit, findsOneWidget);
  });

  testWidgets('company sign-up validates and returns to sign-in with notice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final pending = Completer<String?>();
    final signUps = <HrSignUp>[];
    await tester.pumpWidget(
      MaterialApp(
        home: EmailSignInScreen(
          onSignIn: (_, _) async => fail('sign-in should not be called'),
          onSignUp: (details) {
            signUps.add(details);
            return pending.future;
          },
        ),
      ),
    );

    await tester.tap(find.text('Hiring? Create a company account'));
    await tester.pumpAndSettle();
    final create = find.widgetWithText(FilledButton, 'Create company account');
    expect(create, findsOneWidget);
    expect(find.textContaining('HR manager of your company'), findsOneWidget);

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(5));
    await tester.tap(create);
    await tester.pump();
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter your company name.'), findsOneWidget);

    await tester.enterText(fields.at(0), ' Test Recruiter ');
    await tester.enterText(fields.at(1), ' Acme Test ');
    await tester.enterText(fields.at(2), ' hr@test.invalid ');
    await tester.enterText(fields.at(3), 'short');
    await tester.enterText(fields.at(4), 'different');
    await tester.tap(create);
    await tester.pump();
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(signUps, isEmpty);

    await tester.enterText(fields.at(3), 'long enough pass');
    await tester.enterText(fields.at(4), 'long enough pass');
    await tester.tap(create);
    await tester.pump();
    expect(signUps, [
      (
        fullName: 'Test Recruiter',
        companyName: 'Acme Test',
        email: 'hr@test.invalid',
        password: 'long enough pass',
      ),
    ]);
    expect(find.text('Creating account…'), findsOneWidget);

    pending.complete('Check your email to confirm.');
    await tester.pumpAndSettle();
    expect(find.text('Check your email to confirm.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.textContaining('temporary password'), findsOneWidget);
  });

  testWidgets('company sign-up shows server failures', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: EmailSignInScreen(
          onSignIn: (_, _) async {},
          onSignUp: (_) async => throw const AppFailure(
            code: FailureCode.conflict,
            message: 'An account with this email already exists.',
          ),
          startWithSignUp: true,
        ),
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test Recruiter');
    await tester.enterText(fields.at(1), 'Acme Test');
    await tester.enterText(fields.at(2), 'taken@test.invalid');
    await tester.enterText(fields.at(3), 'long enough pass');
    await tester.enterText(fields.at(4), 'long enough pass');
    final create = find.widgetWithText(FilledButton, 'Create company account');
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(
      find.text('An account with this email already exists.'),
      findsOneWidget,
    );
    expect(create, findsOneWidget);
  });

  test('sign-up stores company details and maps results', () async {
    final client = _SupabaseClient();
    final auth = _AuthClient();
    when(() => client.auth).thenReturn(auth);
    final repository = SupabaseAuthRepository(client);
    HrSignUp details(String email) => (
      fullName: 'Test Recruiter',
      companyName: 'Acme Test',
      email: email,
      password: 'password1',
    );
    const data = {'full_name': 'Test Recruiter', 'company_name': 'Acme Test'};

    when(
      () => auth.signUp(
        email: 'a@test.invalid',
        password: 'password1',
        data: data,
      ),
    ).thenAnswer((_) async => AuthResponse());
    expect(await repository.signUp(details('a@test.invalid')), isFalse);

    when(
      () => auth.signUp(
        email: 'b@test.invalid',
        password: 'password1',
        data: data,
      ),
    ).thenAnswer(
      (_) async => AuthResponse(
        session: Session(
          accessToken: 'test-access',
          tokenType: 'bearer',
          user: const User(
            id: 'test-user',
            appMetadata: {},
            userMetadata: {},
            aud: 'authenticated',
            createdAt: '2026-01-01T00:00:00Z',
          ),
        ),
      ),
    );
    expect(await repository.signUp(details('b@test.invalid')), isTrue);

    when(
      () => auth.signUp(
        email: 'c@test.invalid',
        password: 'password1',
        data: data,
      ),
    ).thenThrow(const AuthApiException('exists', code: 'user_already_exists'));
    await expectLater(
      repository.signUp(details('c@test.invalid')),
      throwsA(
        isA<AppFailure>().having((f) => f.code, 'code', FailureCode.conflict),
      ),
    );
  });

  testWidgets('foreground role refresh and unconfirmed remote sign-out', (
    tester,
  ) async {
    final auth = _AuthRepository();
    final changes = StreamController<AuthState>.broadcast();
    addTearDown(changes.close);
    final manager = UserSession(
      userId: 'test-user',
      displayName: 'Test User',
      email: 'test@test.invalid',
      role: UserRole.hrManager,
      organizationId: 'test-organization',
      demoMode: false,
    );
    var current = manager;
    when(() => auth.changes).thenAnswer((_) => changes.stream);
    when(() => auth.hasLocalSession).thenReturn(true);
    when(() => auth.restoreSession()).thenAnswer((_) async => current);
    when(() => auth.signOut()).thenAnswer((_) async => false);
    final container = ProviderContainer(
      overrides: [
        supabaseAuthRepositoryProvider.overrideWith((_) async => auth),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(connectedSessionProvider, (_, _) {});
    addTearDown(subscription.close);

    expect(await container.read(connectedSessionProvider.future), manager);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    current = manager.copyWith(role: UserRole.hrReviewer);
    await tester.pump(const Duration(minutes: 1));
    expect(
      container.read(connectedSessionProvider).value?.role,
      UserRole.hrReviewer,
    );

    final controller = container.read(connectedSessionProvider.notifier);
    await controller.signOut();
    expect(container.read(connectedSessionProvider).value, isNull);
    expect(controller.signOutNotice, contains('Signed out on this device'));
    container.dispose();
  });

  testWidgets('role changes and sign-out clear open recruitment routes', (
    tester,
  ) async {
    final auth = _AuthRepository();
    final jobs = _JobsRepository();
    final authEvents = StreamController<AuthState>.broadcast();
    addTearDown(authEvents.close);
    final manager = UserSession(
      userId: 'test-manager',
      displayName: 'Test Manager',
      email: 'manager@test.invalid',
      role: UserRole.hrManager,
      organizationId: 'test-organization',
      demoMode: false,
    );
    final reviewer = manager.copyWith(role: UserRole.hrReviewer);
    var current = manager;
    when(() => auth.changes).thenAnswer((_) => authEvents.stream);
    when(() => auth.hasLocalSession).thenReturn(true);
    when(() => auth.restoreSession()).thenAnswer((_) async => current);
    when(() => auth.signOut()).thenAnswer((_) async => true);
    when(() => jobs.listJobs(manager, 0)).thenAnswer((_) async => []);
    when(() => jobs.listJobs(reviewer, 0)).thenAnswer((_) async => []);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseAuthRepositoryProvider.overrideWith((_) async => auth),
          connectedJobsRepositoryProvider.overrideWith((_) async => jobs),
        ],
        child: const ConnectedRecruitmentApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New job'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'New Job'), findsOneWidget);

    current = reviewer;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.byTooltip('New job'), findsNothing);
    expect(find.widgetWithText(AppBar, 'New Job'), findsNothing);
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('HR Reviewer'), findsOneWidget);

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Create company account'), findsOneWidget);
    expect(find.text('Recruitment jobs'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('offline sign-out still removes the persisted session', () async {
    final client = _SupabaseClient();
    final auth = _AuthClient();
    final storage = _LocalStorage();
    when(() => client.auth).thenReturn(auth);
    when(() => auth.currentSession).thenReturn(null);
    when(() => auth.signOut(scope: SignOutScope.local))
        .thenThrow(AuthRetryableFetchException());
    when(() => storage.removePersistedSession()).thenAnswer((_) async {});

    expect(await SupabaseAuthRepository(client, storage).signOut(), isFalse);
    verify(() => storage.removePersistedSession()).called(1);
  });

  final publishableKey = Platform.environment['TEST_SUPABASE_PUBLISHABLE_KEY'];
  final serverKey = Platform.environment['TEST_SUPABASE_SECRET_KEY'];
  final hasLocalKeys =
      (publishableKey?.startsWith('sb_publishable_') ?? false) &&
      (serverKey?.startsWith('sb_secret_') ?? false);

  test('local Auth verifies credentials, resolves server roles, and revokes the session', () async {
    const url = 'http://127.0.0.1:54321';
    final previousHttpOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousHttpOverrides);
    final admin = SupabaseClient(url, serverKey!);
    final client = SupabaseClient(url, publishableKey!);
    final repository = SupabaseAuthRepository(client);
    final nonce = DateTime.now().microsecondsSinceEpoch;
    final candidateEmail = 'candidate-$nonce@test.invalid';
    final managerEmail = 'manager-$nonce@test.invalid';
    final password = 'First-local-test-$nonce!';
    final organization = 'test-org-$nonce';
    String? candidateId;
    String? managerId;

    try {
      candidateId = (await admin.auth.admin.createUser(
        AdminUserAttributes(
          email: candidateEmail,
          password: password,
          emailConfirm: true,
          userMetadata: {'role': 'hrManager'},
        ),
      )).user!.id;
      managerId = (await admin.auth.admin.createUser(
        AdminUserAttributes(
          email: managerEmail,
          password: password,
          emailConfirm: true,
        ),
      )).user!.id;
      await admin.from('organizations').insert({
        'organization_id': organization,
        'name': 'Test organization',
      });
      await admin.from('org_memberships').insert({
        'organization_id': organization,
        'user_id': managerId,
        'role': 'hrManager',
        'permissions': ['jobs:write'],
      });

      expect(await repository.restoreSession(), isNull);
      await expectLater(
        repository.signIn(candidateEmail, 'wrong-password'),
        throwsA(
          isA<AppFailure>().having(
            (error) => error.code,
            'code',
            FailureCode.unauthorized,
          ),
        ),
      );
      await repository.signIn(candidateEmail, password);
      final candidate = await repository.restoreSession();
      expect(candidate?.userId, candidateId);
      expect(candidate?.role, UserRole.candidate);
      expect(candidate?.organizationId, isNull);

      final oldRefreshToken = client.auth.currentSession!.refreshToken!;
      expect(await repository.signOut(), isTrue);
      expect(await repository.restoreSession(), isNull);
      await expectLater(
        client.auth.setSession(oldRefreshToken),
        throwsA(isA<AuthException>()),
      );

      await repository.signIn(managerEmail, password);
      final manager = await repository.restoreSession();
      expect(manager?.userId, managerId);
      expect(manager?.role, UserRole.hrManager);
      expect(manager?.organizationId, organization);
      expect(manager?.organizationName, 'Test organization');
      expect(manager?.permissions, ['jobs:write']);

      await admin
          .from('org_memberships')
          .update({
            'role': 'hrReviewer',
            'permissions': ['applications:review'],
          })
          .eq('user_id', managerId);
      final reviewer = await repository.restoreSession();
      expect(reviewer?.role, UserRole.hrReviewer);
      expect(reviewer?.permissions, ['applications:review']);

      await admin.auth.admin.signOut(
        client.auth.currentSession!.accessToken,
        scope: SignOutScope.local,
      );
      expect(await repository.restoreSession(), isNull);
    } finally {
      await client.dispose();
      await admin
          .from('organizations')
          .delete()
          .eq('organization_id', organization);
      if (candidateId != null) await admin.auth.admin.deleteUser(candidateId);
      if (managerId != null) await admin.auth.admin.deleteUser(managerId);
      await admin.dispose();
    }
  }, skip: hasLocalKeys ? false : 'Requires the local Supabase test stack.');
}
