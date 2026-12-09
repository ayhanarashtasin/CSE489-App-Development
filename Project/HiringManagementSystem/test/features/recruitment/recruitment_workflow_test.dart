import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/app.dart';
import 'package:hr_recruitment/app/config/app_config.dart';
import 'package:hr_recruitment/app/providers/core_providers.dart';
import 'package:hr_recruitment/app/providers/repository_providers.dart';
import 'package:hr_recruitment/app/router/app_router.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/core/errors/result.dart';
import 'package:hr_recruitment/core/ids/id_generator.dart';
import 'package:hr_recruitment/core/security/redaction.dart';
import 'package:hr_recruitment/core/storage/demo_database.dart';
import 'package:hr_recruitment/core/storage/secure_store.dart';
import 'package:hr_recruitment/core/storage/synthetic_pdf_builder.dart';
import 'package:hr_recruitment/core/time/clock.dart';
import 'package:hr_recruitment/features/applications/data/cv_attachment_service.dart';
import 'package:hr_recruitment/features/auth/application/session_controller.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';
import 'package:hr_recruitment/shared/domain/repositories.dart';

/// Pure in-memory CvAttachmentService for FakeAsync widget tests.
class _InMemoryCvAttachmentService implements CvAttachmentService {
  @override
  Future<Result<PickedPdfAttachment?>> pickPdfFromDevice() async =>
      const Success<PickedPdfAttachment?>(null);

  @override
  Future<Result<PickedPdfAttachment>> generateSyntheticDemoPdf({
    required String candidateName,
    required String email,
  }) async {
    final bytes = SyntheticPdfBuilder.buildPdf(
      SyntheticPdfBuilder.demoCandidateCvPages(
        candidateName: candidateName,
        email: email,
      ),
    );
    return validateAndStageBytes(
      rawFilename: 'sam_rivera_demo_cv.pdf',
      bytes: bytes,
    );
  }

  @override
  Future<Result<PickedPdfAttachment>> validateAndStageBytes({
    required String rawFilename,
    required Uint8List bytes,
  }) async {
    final v = SyntheticPdfBuilder.validatePdfBytes(bytes);
    if (!v.isValid) {
      return Failure<PickedPdfAttachment>(
        AppFailure(
          code: FailureCode.validation,
          message: v.errorMessage ?? 'Invalid PDF.',
        ),
      );
    }
    return Success<PickedPdfAttachment>(
      PickedPdfAttachment(
        filename: Redactor.sanitizeFilename(rawFilename),
        sizeBytes: v.sizeBytes,
        pageCount: v.pageCount,
        sha256: v.sha256Hex!,
      ),
    );
  }

  @override
  Future<void> removeTempFile(String? tempPath) async {}

  @override
  Future<void> cleanupAllTempFiles() async {}
}

void main() {
  group('CvAttachmentService staging and cleanup', () {
    test(
      'stages valid synthetic PDF into temp directory and deletes on cleanup',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp('hr_cv_test_');
        addTearDown(() async {
          if (await tempRoot.exists()) {
            await tempRoot.delete(recursive: true);
          }
        });

        final service = LocalCvAttachmentService(
          tempDirProvider: () async => tempRoot,
        );
        final res = await service.generateSyntheticDemoPdf(
          candidateName: 'Sam Rivera',
          email: 'sam.rivera@demo.invalid',
        );
        expect(res.isSuccess, isTrue);
        final picked = res.valueOrNull!;
        expect(picked.pageCount, 2);
        expect(picked.tempPath, isNotNull);
        expect(await File(picked.tempPath!).exists(), isTrue);

        await service.removeTempFile(picked.tempPath);
        expect(await File(picked.tempPath!).exists(), isFalse);
      },
    );
  });

  group('End-to-end M1 recruitment workflow across Candidate & HR roles', () {
    testWidgets(
      'HR publishes job -> Candidate applies with synthetic PDF -> HR requests clarification -> '
      'Candidate responds without seeing private notes -> HR approves -> Candidate receives notification',
      (tester) async {
        final db = DemoDatabase(NativeDatabase.memory());
        final clock = FakeClock(
          initialUtc: DateTime.utc(2027, 1, 10, 10, 0, 0),
        );
        final store = InMemorySecureStore();
        await store.write('demo_onboarding_seen', 'true');

        final container = ProviderContainer(
          overrides: [
            appConfigProvider.overrideWithValue(
              const AppConfig(mode: AppMode.demo),
            ),
            demoDatabaseProvider.overrideWithValue(db),
            clockProvider.overrideWithValue(clock),
            idGeneratorProvider.overrideWithValue(DeterministicIdGenerator()),
            secureStoreProvider.overrideWithValue(store),
            cvAttachmentServiceProvider.overrideWithValue(
              _InMemoryCvAttachmentService(),
            ),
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

        // 1. Sign in as HR Manager and verify live repository counts on H01.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('demo_account_usr_hr_01')),
          200,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('demo_account_usr_hr_01')),
        );
        await tester.pumpAndSettle();
        expect(find.text('HR Overview'), findsOneWidget);
        expect(find.text('Pending CV Review Queue (2)'), findsOneWidget);

        // Invalid job draft cannot publish; valid seeded draft publishes cleanly.
        final hrSession = container.read(sessionControllerProvider).session!;
        final repo = container.read(recruitmentRepositoryProvider);
        final invalidDraft = await repo.saveJobDraft(
          hrSession,
          JobDraftInput(
            title: 'No',
            description: '',
            category: JobCategory.technical,
            requirements: const <JobRequirement>[],
            formFields: const <JobFormField>[],
            applicationDeadlineUtc: clock.nowUtc().subtract(
              const Duration(days: 1),
            ),
          ),
          requestId: 'req_bad_job',
        );
        final badPublish = await repo.publishJob(
          hrSession,
          invalidDraft.valueOrNull!.jobId,
          expectedVersion: 1,
          requestId: 'req_bad_pub',
        );
        expect(badPublish.isFailure, isTrue);

        final pubRes = await repo.publishJob(
          hrSession,
          'job_demo_draft_01',
          expectedVersion: 1,
          requestId: 'req_pub_draft',
        );
        expect(pubRes.isSuccess, isTrue);

        // 2. Switch to Candidate Sam Rivera.
        await container.read(sessionControllerProvider.notifier).signOut();
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('demo_account_usr_cand_01')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Candidate Home'), findsOneWidget);

        final router = container.read(appRouterProvider);
        router.go('/candidate/apply/job_demo_tech_01');
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey<String>('field_grad_year')),
          '2026',
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('field_github_note')),
          'Built a Dart and SQLite demo recruitment app.',
        );
        await tester.tap(find.byKey(const ValueKey<String>('field_work_mode')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hybrid').last);
        await tester.pumpAndSettle();

        Future<void> scrollTo(Finder target) async {
          await tester.scrollUntilVisible(
            target,
            250,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
        }

        // Attach synthetic PDF CV and check consent.
        await scrollTo(
          find.byKey(const ValueKey<String>('attach_synthetic_pdf_btn')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('attach_synthetic_pdf_btn')),
        );
        await tester.pumpAndSettle();

        await scrollTo(
          find.byKey(const ValueKey<String>('application_consent_checkbox')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('application_consent_checkbox')),
        );
        await tester.pumpAndSettle();

        await scrollTo(
          find.byKey(const ValueKey<String>('submit_application_btn')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('submit_application_btn')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Application Tracker'), findsOneWidget);
        final samSession = container.read(sessionControllerProvider).session!;
        final samApps = (await repo.listApplications(samSession)).valueOrNull!;
        expect(samApps, hasLength(1));
        final appId = samApps.first.applicationId;

        // 3. Switch back to HR Manager, review Sam's CV & jump to page 2.
        await container.read(sessionControllerProvider.notifier).signOut();
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('demo_account_usr_hr_01')),
          200,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('demo_account_usr_hr_01')),
        );
        await tester.pumpAndSettle();

        router.go('/hr/applications/$appId');
        await tester.pumpAndSettle();
        expect(find.text('Candidate Review'), findsOneWidget);
        expect(find.text('Mock Evidence'), findsOneWidget);

        await scrollTo(find.text('View p.2'));
        await tester.tap(find.text('View p.2'));
        await tester.pumpAndSettle();
        expect(find.text('Original CV Viewer'), findsOneWidget);
        expect(find.text('Page 2 of 2'), findsOneWidget);

        // Request clarification with a private HR note.
        router.go('/hr/applications/$appId');
        await tester.pumpAndSettle();
        await scrollTo(find.byKey(const ValueKey<String>('hr_clarify_btn')));
        await tester.enterText(
          find.byKey(const ValueKey<String>('hr_candidate_message_input')),
          'Please share your graduation month.',
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('hr_private_note_input')),
          'SECRET_HR_INTERNAL_ONLY',
        );
        await tester.tap(find.byKey(const ValueKey<String>('hr_clarify_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirm requestClarification'));
        await tester.pumpAndSettle();

        // 4. Switch to Sam -> verify clarification prompt visible AND private note hidden!
        await container.read(sessionControllerProvider.notifier).signOut();
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('demo_account_usr_cand_01')),
        );
        await tester.pumpAndSettle();

        router.go('/candidate/applications/$appId');
        await tester.pumpAndSettle();
        expect(find.text('Please share your graduation month.'), findsWidgets);
        expect(find.textContaining('SECRET_HR_INTERNAL_ONLY'), findsNothing);

        await tester.enterText(
          find.byKey(const ValueKey<String>('clarification_input')),
          'Graduating in May 2026.',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('submit_clarification_btn')),
        );
        await tester.pumpAndSettle();
        expect(find.text('pendingReview'), findsOneWidget);

        // 5. HR approves Sam -> Sam receives scoped notification and HR outbox records simulated email!
        final latestApp = (await repo.getApplication(
          hrSession,
          appId,
        )).valueOrNull!;
        final approveRes = await repo.decide(
          hrSession,
          appId,
          const DecisionInput(
            action: DecisionAction.approve,
            reasonCode: DecisionReasonCode.requirementsMet,
            candidateMessage: 'Approved for technical assessment!',
          ),
          expectedVersion: latestApp.version,
          requestId: 'req_hr_approve_sam',
        );
        expect(approveRes.isSuccess, isTrue);

        final samNotifs =
            (await container
                    .read(notificationRepositoryProvider)
                    .listNotifications(samSession))
                .valueOrNull!;
        expect(
          samNotifs.any((n) => n.message.contains('Approved for technical')),
          isTrue,
        );
        final hrOutbox =
            (await container
                    .read(notificationRepositoryProvider)
                    .listSimulatedOutbox(hrSession))
                .valueOrNull!;
        expect(hrOutbox, isNotEmpty);
      },
    );
  });
}
