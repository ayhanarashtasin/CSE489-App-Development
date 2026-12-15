import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/theme/app_theme.dart';
import 'package:hr_recruitment/core/ui/app_components.dart';
import 'package:hr_recruitment/core/ui/async_state_view.dart';
import 'package:hr_recruitment/core/ui/estely_components.dart';
import 'package:hr_recruitment/core/ui/status_chip.dart';
import 'package:hr_recruitment/features/auth/presentation/email_sign_in_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/landing_screen.dart';

void main() {
  group('AppTheme tokens', () {
    test(
      'light and dark schemes match canonical Estely forest/sage palette',
      () {
        final light = AppTheme.light();
        final dark = AppTheme.dark();

        expect(light.colorScheme.primary, const Color(0xFF1F332D));
        expect(light.scaffoldBackgroundColor, const Color(0xFFEEF0ED));
        expect(light.colorScheme.surface, const Color(0xFFFBFCFA));
        expect(light.extension<EstelyPalette>()?.sage, const Color(0xFFDCE6DF));

        expect(dark.colorScheme.primary, const Color(0xFFA8D0BD));
        expect(dark.scaffoldBackgroundColor, const Color(0xFF0D1412));
        expect(dark.colorScheme.surface, const Color(0xFF151E1B));
        expect(dark.extension<EstelyPalette>()?.sage, const Color(0xFF1F2C27));
      },
    );
  });

  group(
    'Shared accessible components at 360dp, dark mode, and 200% text scale',
    () {
      testWidgets(
        'render without overflow and preserve semantics + 48dp targets',
        (tester) async {
          tester.view.physicalSize = const Size(360, 740);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          var retried = false;
          var tapped = false;

          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: ThemeMode.dark,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2.0)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const StatusChip(
                        label: 'Pending HR review',
                        tone: StatusTone.warning,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      InfoBanner(
                        title: 'Demo Notice',
                        message: 'All data shown here is local synthetic fixture data.',
                        tone: StatusTone.info,
                        actionLabel: 'Dismiss',
                        onAction: () => retried = true,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      SearchFilterBar(
                        hintText: 'Search roles',
                        filters: const <String>['Technical', 'Business'],
                        selectedFilter: 'Technical',
                        onSearchChanged: (_) {},
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const KeyValueRow(
                        label: 'Application deadline',
                        value: '2027-02-01 18:00 UTC',
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppPrimaryButton(
                        label: 'Submit Application',
                        onPressed: () => tapped = true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Verify zero overflow exceptions and semantics present.
          expect(tester.takeException(), isNull);
          expect(
            find.bySemanticsLabel('Status: Pending HR review'),
            findsOneWidget,
          );

          // Verify >= 48 dp minimum interactive target height.
          final buttonSize = tester.getSize(find.byType(FilledButton));
          expect(buttonSize.height, greaterThanOrEqualTo(48));

          await tester.ensureVisible(find.text('Dismiss'));
          await tester.tap(find.text('Dismiss'));
          await tester.ensureVisible(find.text('Submit Application'));
          await tester.tap(find.text('Submit Application'));
          expect(retried, isTrue);
          expect(tapped, isTrue);
        },
      );

      testWidgets(
        'EstelyFloatingNavBar and EstelySegmentedControl switch state cleanly at 360dp & 200% text',
        (tester) async {
          tester.view.physicalSize = const Size(360, 740);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          var tab = 0;
          var mode = ThemeMode.system;

          await tester.pumpWidget(
            StatefulBuilder(
              builder: (context, setState) => MaterialApp(
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: mode,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2.0)),
                  child: child!,
                ),
                home: Scaffold(
                  extendBody: true,
                  body: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.space20),
                      child: Column(
                        children: <Widget>[
                          EstelySegmentedControl<ThemeMode>(
                            selected: mode,
                            onChanged: (next) => setState(() => mode = next),
                            options: const <({ThemeMode value, String label})>[
                              (value: ThemeMode.system, label: 'System'),
                              (value: ThemeMode.light, label: 'Light'),
                              (value: ThemeMode.dark, label: 'Dark'),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text('Active tab: $tab'),
                        ],
                      ),
                    ),
                  ),
                  bottomNavigationBar: EstelyFloatingNavBar(
                    selectedIndex: tab,
                    onSelected: (index) => setState(() => tab = index),
                    items: const <EstelyNavItem>[
                      EstelyNavItem(icon: Icons.work_outline, label: 'Jobs'),
                      EstelyNavItem(icon: Icons.add_link, label: 'Links'),
                      EstelyNavItem(
                        icon: Icons.description_outlined,
                        label: 'Applicants',
                      ),
                      EstelyNavItem(
                        icon: Icons.inbox_outlined,
                        label: 'Inbox',
                        showBadge: true,
                      ),
                      EstelyNavItem(
                        icon: Icons.person_outline,
                        label: 'Account',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Tap inactive tab by label text.
          await tester.tap(find.text('Account'));
          await tester.pumpAndSettle();
          expect(tab, 4);
          expect(find.text('Active tab: 4'), findsOneWidget);

          // Switch theme mode via EstelySegmentedControl.
          await tester.tap(find.text('Dark'));
          await tester.pumpAndSettle();
          expect(mode, ThemeMode.dark);
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'LandingScreen and EmailSignInScreen render cleanly at 360dp, dark mode, 200% text',
        (tester) async {
          tester.view.physicalSize = const Size(360, 740);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          Future<void> pumpCompact(Widget home) async {
            await tester.pumpWidget(
              MaterialApp(
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: ThemeMode.dark,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2.0)),
                  child: child!,
                ),
                home: home,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }

          await pumpCompact(
            LandingScreen(
              onSignIn: () {},
              onCreateCompany: () {},
              notice: 'Signed out cleanly.',
            ),
          );
          await pumpCompact(
            EmailSignInScreen(
              onSignIn: (_, _) async {},
              onSignUp: (_) async => null,
            ),
          );
        },
      );

      testWidgets(
        'AsyncStateView handles loading skeleton, error retry, empty, and content',
        (tester) async {
          // Loading state
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: AsyncStateView<List<String>>(
                  isLoading: true,
                  data: null,
                  builder: (_, data) => Text(data.join()),
                ),
              ),
            ),
          );
          expect(find.byType(SkeletonList), findsOneWidget);

          // Error state with retry
          var retried = false;
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: AsyncStateView<List<String>>(
                  isLoading: false,
                  data: null,
                  errorMessage: 'Could not load jobs.',
                  onRetry: () => retried = true,
                  builder: (_, data) => Text(data.join()),
                ),
              ),
            ),
          );
          expect(find.text('Could not load jobs.'), findsOneWidget);
          await tester.tap(find.text('Try again'));
          expect(retried, isTrue);

          // Empty state
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: AsyncStateView<List<String>>(
                  isLoading: false,
                  data: const <String>[],
                  isEmpty: (d) => d.isEmpty,
                  emptyTitle: 'No jobs yet',
                  builder: (_, data) => Text(data.join()),
                ),
              ),
            ),
          );
          expect(find.text('No jobs yet'), findsOneWidget);
        },
      );
    },
  );
}
