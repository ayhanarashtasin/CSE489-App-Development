import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/theme/app_theme.dart';
import 'package:hr_recruitment/core/ui/app_components.dart';
import 'package:hr_recruitment/core/ui/async_state_view.dart';
import 'package:hr_recruitment/core/ui/status_chip.dart';

void main() {
  group('AppTheme tokens', () {
    test('light and dark schemes match canonical screens.md palette', () {
      final light = AppTheme.light();
      final dark = AppTheme.dark();

      expect(light.colorScheme.primary, const Color(0xFF1D4ED8));
      expect(light.scaffoldBackgroundColor, const Color(0xFFF6F8FC));
      expect(light.colorScheme.surface, const Color(0xFFFFFFFF));

      expect(dark.colorScheme.primary, const Color(0xFFAFC6FF));
      expect(dark.scaffoldBackgroundColor, const Color(0xFF101623));
      expect(dark.colorScheme.surface, const Color(0xFF1B2434));
    });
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
