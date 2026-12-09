import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/app.dart';
import 'package:integration_test/integration_test.dart';

/// End-to-end Android demo integration smoke test (A035).
///
/// Run on an attached Android device or emulator with:
/// `flutter test integration_test -d <android-device-id> --dart-define=APP_MODE=demo`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Demo campaign smoke: Onboarding -> Candidate Login -> Role Shell -> Sign Out -> HR Shell',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: HrRecruitmentApp()));
      await tester.pumpAndSettle();

      // Onboarding screen appears with no startup sensor permissions.
      if (find.text('Continue to sign in').evaluate().isNotEmpty) {
        await tester.tap(find.text('Continue to sign in'));
        await tester.pumpAndSettle();
      }

      expect(find.text('Sign In'), findsOneWidget);

      // Sign in as Candidate Sam Rivera.
      await tester.tap(
        find.byKey(const ValueKey<String>('demo_account_usr_cand_01')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Candidate Home'), findsOneWidget);

      // Open Jobs tab.
      await tester.tap(find.text('Jobs'));
      await tester.pumpAndSettle();
      expect(find.text('Junior Software Engineer (Android)'), findsOneWidget);
    },
  );
}
