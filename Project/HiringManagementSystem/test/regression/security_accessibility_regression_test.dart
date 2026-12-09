import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/theme/app_theme.dart';
import 'package:hr_recruitment/features/auth/presentation/login_role_screen.dart';
import 'package:hr_recruitment/features/auth/presentation/onboarding_screen.dart';
import 'package:hr_recruitment/features/cv_review/domain/groq_evidence_validator.dart';
import 'package:hr_recruitment/features/exam_attempt/presentation/submission_confirmation_screen.dart';
import 'package:hr_recruitment/features/settings/presentation/privacy_help_screens.dart';
import 'package:hr_recruitment/shared/domain/assessment_models.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';

void main() {
  group('Security, privacy & copy hygiene static audit (A036)', () {
    test('lib/ contains zero forbidden AI/punitive phrases and zero raw print() calls', () {
      final libDir = Directory('lib');
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
          );

      final forbiddenPhrases = <String>[
        'ai caught cheating',
        'ai rejected',
        'cheater',
      ];
      final rawPrint = RegExp(r'(^|[^a-zA-Z0-9_])print\s*\(');
      final secretLiteral = RegExp(r'\b(sb_secret_|gsk_)[A-Za-z0-9_-]{8,}');

      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        // Strip single-line comments so doc comments documenting prohibitions
        // do not false-positive on rendered UI copy checks.
        final codeOnly = content
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');
        final lower = codeOnly.toLowerCase();
        for (final phrase in forbiddenPhrases) {
          expect(
            lower.contains(phrase),
            isFalse,
            reason: '${file.path} must not render "$phrase"',
          );
        }
        expect(
          rawPrint.hasMatch(codeOnly),
          isFalse,
          reason: '${file.path} must not use raw print()',
        );
        expect(
          secretLiteral.hasMatch(content),
          isFalse,
          reason:
              '${file.path} must not contain hardcoded Supabase/Groq secrets',
        );
      }
    });

    test('pubspec.yaml does not bundle .env and AndroidManifest enforces minimal permissions + allowBackup=false', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('.env'), isFalse);

      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest.contains('android:allowBackup="false"'), isTrue);

      const forbiddenPerms = <String>[
        'MANAGE_EXTERNAL_STORAGE',
        'READ_EXTERNAL_STORAGE',
        'WRITE_EXTERNAL_STORAGE',
        'SYSTEM_ALERT_WINDOW',
        'ACCESS_FINE_LOCATION',
        'ACCESS_BACKGROUND_LOCATION',
        'READ_CONTACTS',
        'READ_SMS',
        'BIND_DEVICE_ADMIN',
        'BIND_ACCESSIBILITY_SERVICE',
      ];
      for (final perm in forbiddenPerms) {
        expect(
          manifest.contains(perm),
          isFalse,
          reason: 'AndroidManifest must not request $perm',
        );
      }
    });
  });

  group('Groq CV evidence citation & version validator (A045 contract)', () {
    const pages = <int, String>{
      1: 'Sam Rivera. Built an Android Flutter application using Riverpod and SQLite.',
      2: 'Technical Skills: Dart, SQL, unit testing.',
    };
    final now = DateTime.utc(2027, 1, 10, 10, 0, 0);

    test(
      'accepts schema-valid response whose excerpts match cited pages verbatim',
      () {
        final insight = GroqEvidenceValidator.validateAndBuild(
          rawResponse: <String, Object?>{
            'cvVersion': 1,
            'requirementFindings': <Object?>[
              <String, Object?>{
                'requirementId': 'req_flutter',
                'requirementLabel': 'Flutter',
                'status': 'evidenced',
                'explanation': 'Built an Android Flutter app.',
                'evidence': <Object?>[
                  <String, Object?>{
                    'pageNumber': 1,
                    'excerpt': 'Android Flutter application using Riverpod',
                  },
                ],
              },
              <String, Object?>{
                'requirementId': 'req_docker',
                'requirementLabel': 'Docker',
                'status': 'notFound',
                'explanation': 'Not located in CV.',
                'evidence': const <Object?>[],
              },
            ],
            'unknowns': const <String>['Production scale not stated.'],
          },
          expectedApplicationId: 'app_1',
          expectedDocumentId: 'doc_1',
          expectedCvVersion: 1,
          sourcePagesByNumber: pages,
          modelVersion: 'groq-staging-test',
          generatedAtUtc: now,
          insightId: 'ins_1',
        );
        expect(insight, isNotNull);
        expect(insight!.source, InsightSource.remote);
        expect(insight.requirementFindings, hasLength(2));
      },
    );

    test('rejects hallucinated excerpts, wrong page numbers, stale CV versions, and uncited claims', () {
      // Stale cvVersion (1 != 2) -> discarded!
      expect(
        GroqEvidenceValidator.validateAndBuild(
          rawResponse: <String, Object?>{
            'cvVersion': 1,
            'requirementFindings': <Object?>[
              <String, Object?>{
                'requirementId': 'req_flutter',
                'status': 'notFound',
                'explanation': 'None',
                'evidence': const <Object?>[],
              },
            ],
          },
          expectedApplicationId: 'app_1',
          expectedDocumentId: 'doc_1',
          expectedCvVersion: 2,
          sourcePagesByNumber: pages,
          modelVersion: 'groq-test',
          generatedAtUtc: now,
          insightId: 'ins_stale',
        ),
        isNull,
      );

      // Fabricated excerpt not on page 2 -> rejected!
      expect(
        GroqEvidenceValidator.validateAndBuild(
          rawResponse: <String, Object?>{
            'cvVersion': 1,
            'requirementFindings': <Object?>[
              <String, Object?>{
                'requirementId': 'req_flutter',
                'status': 'evidenced',
                'explanation': 'Claimed Kubernetes expert.',
                'evidence': <Object?>[
                  <String, Object?>{
                    'pageNumber': 2,
                    'excerpt': '10 years of Kubernetes production ops',
                  },
                ],
              },
            ],
          },
          expectedApplicationId: 'app_1',
          expectedDocumentId: 'doc_1',
          expectedCvVersion: 1,
          sourcePagesByNumber: pages,
          modelVersion: 'groq-test',
          generatedAtUtc: now,
          insightId: 'ins_fake',
        ),
        isNull,
      );

      // Evidenced status with empty citation list -> rejected!
      expect(
        GroqEvidenceValidator.validateAndBuild(
          rawResponse: <String, Object?>{
            'cvVersion': 1,
            'requirementFindings': <Object?>[
              <String, Object?>{
                'requirementId': 'req_flutter',
                'status': 'evidenced',
                'explanation': 'Strong Flutter developer',
                'evidence': const <Object?>[],
              },
            ],
          },
          expectedApplicationId: 'app_1',
          expectedDocumentId: 'doc_1',
          expectedCvVersion: 1,
          sourcePagesByNumber: pages,
          modelVersion: 'groq-test',
          generatedAtUtc: now,
          insightId: 'ins_uncited',
        ),
        isNull,
      );
    });
  });

  group(
    'Accessibility & responsive layout at 360dp, dark mode, 200% text (A036)',
    () {
      Future<void> pumpAtCompactDark200(
        WidgetTester tester,
        Widget child,
      ) async {
        tester.view.physicalSize = const Size(360, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: ThemeMode.dark,
              builder: (context, w) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2.0)),
                child: w!,
              ),
              home: child,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      testWidgets(
        'Onboarding, Login, Privacy, Help, and SubmissionConfirmation render cleanly without overflow',
        (tester) async {
          await pumpAtCompactDark200(tester, const OnboardingScreen());
          await pumpAtCompactDark200(tester, const LoginRoleScreen());
          await pumpAtCompactDark200(tester, const PrivacyScreen());
          await pumpAtCompactDark200(tester, const HelpScreen());
          await pumpAtCompactDark200(
            tester,
            SubmissionConfirmationScreen(
              attemptId: 'att_demo_99',
              receipt: SubmissionReceipt(
                receiptId: 'rcpt_att_demo_99',
                attemptId: 'att_demo_99',
                finalState: AttemptState.submitted,
                submittedAtUtc: DateTime.utc(2027, 1, 10, 10, 15),
                answeredCount: 5,
                totalQuestions: 5,
              ),
            ),
          );
        },
      );
    },
  );
}
