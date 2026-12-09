import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/config/app_config.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/core/ids/id_generator.dart';
import 'package:hr_recruitment/core/storage/demo_authority.dart';
import 'package:hr_recruitment/core/storage/demo_database.dart';
import 'package:hr_recruitment/core/storage/synthetic_pdf_builder.dart';
import 'package:hr_recruitment/core/time/clock.dart';
import 'package:hr_recruitment/features/assessments/domain/assessment_rules.dart';
import 'package:hr_recruitment/shared/domain/assessment_models.dart';
import 'package:hr_recruitment/shared/domain/auth_models.dart';
import 'package:hr_recruitment/shared/domain/proctoring_models.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';
import 'package:hr_recruitment/shared/domain/repositories.dart';

void main() {
  final hrManager = UserSession(
    userId: 'usr_hr_01',
    displayName: 'Alex Morgan',
    email: 'alex.morgan@demo.invalid',
    role: UserRole.hrManager,
    organizationId: 'org_demo_01',
    organizationName: 'Northstar Labs (Demo)',
    permissions: const <String>[
      'jobs:write',
      'applications:review',
      'assessments:write',
      'results:publish',
      'incidents:review',
      'interviews:write',
    ],
    demoMode: true,
  );

  final candSam = UserSession(
    userId: 'usr_cand_01',
    displayName: 'Sam Rivera (Demo)',
    email: 'sam.rivera@demo.invalid',
    role: UserRole.candidate,
    permissions: const <String>['applications:own', 'exam:own'],
    demoMode: true,
  );

  final candMaya = UserSession(
    userId: 'usr_cand_02',
    displayName: 'Maya Chen (Demo)',
    email: 'maya.chen@demo.invalid',
    role: UserRole.candidate,
    permissions: const <String>['applications:own', 'exam:own'],
    demoMode: true,
  );

  late DemoDatabase db;
  late FakeClock clock;
  late DeterministicIdGenerator ids;
  late DemoAuthority authority;

  setUp(() {
    db = DemoDatabase(NativeDatabase.memory());
    clock = FakeClock(initialUtc: DateTime.utc(2027, 1, 10, 10, 0, 0));
    ids = DeterministicIdGenerator();
    authority = DemoAuthority(
      db: db,
      config: const AppConfig(mode: AppMode.demo),
      clock: clock,
      ids: ids,
    );
  });

  tearDown(() async {
    await db.close();
  });

  group('SyntheticPdfBuilder validation', () {
    test('builds valid 2-page PDF and rejects corrupt, oversize, and encrypted PDFs', () {
      final validBytes = SyntheticPdfBuilder.buildPdf(
        SyntheticPdfBuilder.demoCandidateCvPages(
          candidateName: 'Sam Rivera',
          email: 'sam@demo.invalid',
        ),
      );
      final ok = SyntheticPdfBuilder.validatePdfBytes(validBytes);
      expect(ok.isValid, isTrue);
      expect(ok.pageCount, 2);
      expect(ok.sha256Hex, isNotNull);

      expect(
        SyntheticPdfBuilder.validatePdfBytes(Uint8List(0)).isValid,
        isFalse,
      );
      expect(
        SyntheticPdfBuilder.validatePdfBytes(
          Uint8List.fromList(utf8.encode('not a pdf file at all')),
        ).isValid,
        isFalse,
      );
      expect(
        SyntheticPdfBuilder.validatePdfBytes(
          Uint8List.fromList(utf8.encode('%PDF-1.4\n/Encrypt 1 0 R\n%%EOF')),
        ).isValid,
        isFalse,
      );
      expect(
        SyntheticPdfBuilder.validatePdfBytes(
          Uint8List(SyntheticPdfBuilder.maxPdfSizeBytes + 1),
        ).isValid,
        isFalse,
      );
    });
  });

  group('Drift database, uniqueness, idempotency, and role isolation', () {
    test('migration v1 -> v2 creates DemoMetaTable cleanly', () async {
      final migDb = DemoDatabase(NativeDatabase.memory());
      addTearDown(migDb.close);
      final migrator = migDb.createMigrator();
      await migrator.createAll();
      // Drop demo_meta_table to simulate v1 schema, then run onUpgrade(1 -> 2).
      await migDb.customStatement('DROP TABLE demo_meta_table');
      await migDb.migration.onUpgrade(migrator, 1, 2);
      final rows = await migDb.select(migDb.demoMetaTable).get();
      expect(rows, isEmpty);
    });

    test('connected mode fails closed inside DemoAuthority', () async {
      final connectedAuthority = DemoAuthority(
        db: db,
        config: const AppConfig(
          mode: AppMode.connected,
          supabaseUrl: 'https://proj.supabase.co',
          supabasePublishableKey: 'sb_pub_123',
        ),
        clock: clock,
        ids: ids,
      );
      final res = await connectedAuthority.listJobs(candSam);
      expect(res.isFailure, isTrue);
      expect(res.failureOrNull?.code, FailureCode.unsupported);
    });

    test('enforces atomic (jobId, candidateId) uniqueness and idempotent requestId replay', () async {
      const draft = ApplicationDraftInput(
        jobId: 'job_demo_tech_01',
        formResponses: <String, String>{
          'grad_year': '2026',
          'work_mode': 'Hybrid',
          'github_note': 'Built a Flutter app with Drift.',
        },
        cvFilename: 'sam_cv.pdf',
        cvSizeBytes: 4096,
        cvPageCount: 2,
      );

      final first = await authority.submitApplication(
        candSam,
        draft,
        requestId: 'req_submit_sam_1',
      );
      expect(first.isSuccess, isTrue);
      final firstApp = first.valueOrNull!;

      // Exact retry with SAME requestId returns the original record idempotently!
      final replay = await authority.submitApplication(
        candSam,
        draft,
        requestId: 'req_submit_sam_1',
      );
      expect(replay.isSuccess, isTrue);
      expect(replay.valueOrNull!.applicationId, firstApp.applicationId);

      // Distinct requestId for same (jobId, candidateId) fails with conflict!
      final duplicate = await authority.submitApplication(
        candSam,
        draft,
        requestId: 'req_submit_sam_2',
      );
      expect(duplicate.isFailure, isTrue);
      expect(duplicate.failureOrNull?.code, FailureCode.conflict);
    });

    test(
      'enforces cross-candidate isolation and redacts private HR notes',
      () async {
        // Sam cannot read Maya's seeded application app_demo_01.
        final forbidden = await authority.getApplication(
          candSam,
          'app_demo_01',
        );
        expect(forbidden.isFailure, isTrue);
        expect(forbidden.failureOrNull?.code, FailureCode.forbidden);

        // Candidate cannot access HR-only question bank or CV insights.
        expect(
          (await authority.listQuestions(candSam)).failureOrNull?.code,
          FailureCode.forbidden,
        );
        expect(
          (await authority.getCvInsight(
            candMaya,
            'app_demo_01',
          )).failureOrNull?.code,
          FailureCode.forbidden,
        );

        // HR approves app_demo_01 with a private note.
        final decideRes = await authority.decide(
          hrManager,
          'app_demo_01',
          const DecisionInput(
            action: DecisionAction.approve,
            reasonCode: DecisionReasonCode.requirementsMet,
            privateNote: 'CONFIDENTIAL HR NOTE: top 10% CV',
            candidateMessage: 'Welcome to the technical assessment stage.',
          ),
          expectedVersion: 1,
          requestId: 'req_dec_1',
        );
        expect(decideRes.isSuccess, isTrue);

        // Stale version conflict rejected cleanly.
        final staleRes = await authority.decide(
          hrManager,
          'app_demo_01',
          const DecisionInput(
            action: DecisionAction.decline,
            reasonCode: DecisionReasonCode.other,
            reasonDetail: 'Stale test',
          ),
          expectedVersion: 1,
          requestId: 'req_dec_stale',
        );
        expect(staleRes.failureOrNull?.code, FailureCode.conflict);

        // Maya sees candidateMessage, NEVER privateNote!
        final candDecisions = (await authority.listDecisions(
          candMaya,
          'app_demo_01',
        )).valueOrNull!;
        expect(candDecisions, hasLength(1));
        expect(candDecisions.first.privateNote, isNull);
        expect(
          candDecisions.first.candidateMessage,
          'Welcome to the technical assessment stage.',
        );

        // HR sees the full private note.
        final hrDecisions = (await authority.listDecisions(
          hrManager,
          'app_demo_01',
        )).valueOrNull!;
        expect(
          hrDecisions.first.privateNote,
          'CONFIDENTIAL HR NOTE: top 10% CV',
        );
      },
    );

    test('failed CV extraction requires explicit manual review confirmation before approval', () async {
      // Seeded app_demo_02 has processingState == failed.
      final blocked = await authority.decide(
        hrManager,
        'app_demo_02',
        const DecisionInput(
          action: DecisionAction.approve,
          reasonCode: DecisionReasonCode.requirementsMet,
          manualOriginalCvReviewed: false,
        ),
        expectedVersion: 1,
        requestId: 'req_manual_block',
      );
      expect(blocked.failureOrNull?.code, FailureCode.validation);

      final allowed = await authority.decide(
        hrManager,
        'app_demo_02',
        const DecisionInput(
          action: DecisionAction.approve,
          reasonCode: DecisionReasonCode.requirementsMet,
          manualOriginalCvReviewed: true,
        ),
        expectedVersion: 1,
        requestId: 'req_manual_ok',
      );
      expect(allowed.isSuccess, isTrue);
    });

    test(
      'demo reset clears modified data and reseeds deterministic fixtures',
      () async {
        await authority.submitApplication(
          candSam,
          const ApplicationDraftInput(
            jobId: 'job_demo_tech_01',
            formResponses: <String, String>{
              'grad_year': '2026',
              'work_mode': 'Remote',
              'github_note': 'Android project',
            },
            cvFilename: 'sam.pdf',
          ),
          requestId: 'req_reset_test',
        );
        expect(
          (await authority.listApplications(candSam)).valueOrNull,
          hasLength(1),
        );

        await authority.resetDemoData(reseed: true);
        expect(
          (await authority.listApplications(candSam)).valueOrNull,
          isEmpty,
        );
        expect((await authority.listJobs(candSam)).valueOrNull, hasLength(2));
      },
    );

    test('fault injection simulates offline, lost save ACK, and lost submit response safely', () async {
      // Approve Maya and invite her to asm_demo_tech_01.
      await authority.decide(
        hrManager,
        'app_demo_01',
        const DecisionInput(
          action: DecisionAction.approve,
          reasonCode: DecisionReasonCode.requirementsMet,
        ),
        expectedVersion: 1,
        requestId: 'req_app_maya',
      );
      final invRes = await authority.issueInvitation(
        hrManager,
        applicationId: 'app_demo_01',
        assessmentId: 'asm_demo_tech_01',
        opensAtUtc: clock.nowUtc().subtract(const Duration(minutes: 5)),
        closesAtUtc: clock.nowUtc().add(const Duration(hours: 2)),
        requestId: 'req_inv_maya',
      );
      final inv = invRes.valueOrNull!;
      await authority.acknowledgePolicy(
        candMaya,
        inv.invitationId,
        policyVersion: 1,
      );

      final startRes = await authority.startAttempt(
        candMaya,
        inv.invitationId,
        requestId: 'req_start_maya',
      );
      final snap = startRes.valueOrNull!;
      expect(snap.currentQuestion, isNotNull);

      // Offline simulation blocks request cleanly.
      authority.updateFaultSettings(
        const DemoFaultSettings(simulateOffline: true),
      );
      final offlineRes = await authority.resumeAttempt(
        candMaya,
        snap.attempt.attemptId,
      );
      expect(offlineRes.failureOrNull?.code, FailureCode.network);

      // Drop save ACK after commit -> retry with same requestId confirms saved answer!
      authority.updateFaultSettings(
        const DemoFaultSettings(dropNextSaveAck: true),
      );
      final cmd = AnswerCommand(
        attemptId: snap.attempt.attemptId,
        attemptQuestionId: snap.currentQuestion!.attemptQuestionId,
        optionId: snap.currentQuestion!.shuffledOptions.first.id,
        sequence: 1,
        expectedRevision: snap.attempt.revision,
        requestId: 'req_ans_1',
      );
      final lostAck = await authority.saveAnswer(candMaya, cmd);
      expect(lostAck.failureOrNull?.code, FailureCode.uncertainOutcome);

      final confirmed = await authority.saveAnswer(candMaya, cmd);
      expect(confirmed.isSuccess, isTrue);
      expect(confirmed.valueOrNull!.disposition, AnswerDisposition.accepted);

      // Drop submit response -> retry confirms single submission receipt!
      authority.updateFaultSettings(
        const DemoFaultSettings(dropNextSubmitResponse: true),
      );
      final submitCmd = SubmitCommand(
        attemptId: snap.attempt.attemptId,
        expectedRevision: snap.attempt.revision,
        requestId: 'req_sub_1',
      );
      final lostSubmit = await authority.submitAttempt(candMaya, submitCmd);
      expect(lostSubmit.failureOrNull?.code, FailureCode.uncertainOutcome);

      final confirmedSubmit = await authority.submitAttempt(
        candMaya,
        submitCmd,
      );
      expect(confirmedSubmit.isSuccess, isTrue);
      expect(confirmedSubmit.valueOrNull!.finalState, AttemptState.submitted);

      // Withheld result cannot be viewed by candidate until HR publishes.
      final withheld = await authority.getResultForCandidate(
        candMaya,
        snap.attempt.attemptId,
      );
      expect(withheld.failureOrNull?.code, FailureCode.forbidden);

      // HR publishes -> candidate sees result!
      await authority.publishResults(hrManager, 'asm_demo_tech_01', <String>[
        snap.attempt.attemptId,
      ], requestId: 'req_pub_res');
      final released = await authority.getResultForCandidate(
        candMaya,
        snap.attempt.attemptId,
      );
      expect(released.isSuccess, isTrue);
      expect(
        released.valueOrNull!.publicationStatus,
        ResultPublicationStatus.released,
      );
    });

    test(
      'AssessmentRules exact integer grading, negative floor, and tied ranks',
      () {
        final qs = List<QuestionDraft>.generate(
          4,
          (i) => QuestionDraft(
            questionId: 'q_$i',
            category: AssessmentMode.technical,
            section: i < 2 ? 'DSA' : 'SQL',
            difficulty: QuestionDifficulty.medium,
            prompt: 'Question $i prompt?',
            options: const <QuestionOption>[
              QuestionOption(id: 'a', text: 'Option A'),
              QuestionOption(id: 'b', text: 'Option B'),
            ],
            correctOptionId: 'a',
            pointsUnits: 100,
            penaltyUnits: 25,
          ),
        );

        // Spec example: 2 correct, 1 wrong, 1 unanswered => 175/400 = 43.75%, fails 60%.
        final res1 = AssessmentRules.gradeAttempt(
          attemptId: 'att_1',
          applicationId: 'app_1',
          candidateId: 'c1',
          candidateName: 'C1',
          assessmentId: 'asm_1',
          assessmentVersion: 1,
          passPercent: 60,
          pinnedQuestions: qs,
          acceptedOptionByQuestionId: const <String, String?>{
            'q_0': 'a',
            'q_1': 'a',
            'q_2': 'b',
          },
          gradedAtUtc: clock.nowUtc(),
        );
        expect(res1.rawUnits, 175);
        expect(res1.earnedUnits, 175);
        expect(res1.maxUnits, 400);
        expect(res1.passed, isFalse);

        // All wrong -> rawUnits -100 floored to earnedUnits 0!
        final allWrong = AssessmentRules.gradeAttempt(
          attemptId: 'att_2',
          applicationId: 'app_2',
          candidateId: 'c2',
          candidateName: 'C2',
          assessmentId: 'asm_1',
          assessmentVersion: 1,
          passPercent: 60,
          pinnedQuestions: qs,
          acceptedOptionByQuestionId: const <String, String?>{
            'q_0': 'b',
            'q_1': 'b',
            'q_2': 'b',
            'q_3': 'b',
          },
          gradedAtUtc: clock.nowUtc(),
        );
        expect(allWrong.rawUnits, -100);
        expect(allWrong.earnedUnits, 0);
        expect(allWrong.passed, isFalse);

        // Exact boundary 60%: 3/5 correct = 300/500 = 60% -> passes!
        final qs5 = <QuestionDraft>[
          ...qs,
          QuestionDraft(
            questionId: 'q_4',
            category: AssessmentMode.technical,
            section: 'SQL',
            difficulty: QuestionDifficulty.easy,
            prompt: 'Question 5 prompt?',
            options: const <QuestionOption>[
              QuestionOption(id: 'a', text: 'Option A'),
              QuestionOption(id: 'b', text: 'Option B'),
            ],
            correctOptionId: 'a',
            pointsUnits: 100,
            penaltyUnits: 0,
          ),
        ];
        final exactBoundary = AssessmentRules.gradeAttempt(
          attemptId: 'att_3',
          applicationId: 'app_3',
          candidateId: 'c3',
          candidateName: 'C3',
          assessmentId: 'asm_1',
          assessmentVersion: 1,
          passPercent: 60,
          pinnedQuestions: qs5,
          acceptedOptionByQuestionId: const <String, String?>{
            'q_0': 'a',
            'q_1': 'a',
            'q_2': 'a',
          },
          gradedAtUtc: clock.nowUtc(),
        );
        expect(exactBoundary.earnedUnits, 300);
        expect(exactBoundary.maxUnits, 500);
        expect(exactBoundary.passed, isTrue);

        // Tied competition ranking (1, 1, 3).
        final tieClone = AssessmentRules.gradeAttempt(
          attemptId: 'att_4',
          applicationId: 'app_4',
          candidateId: 'c4',
          candidateName: 'C4',
          assessmentId: 'asm_1',
          assessmentVersion: 1,
          passPercent: 60,
          pinnedQuestions: qs5,
          acceptedOptionByQuestionId: const <String, String?>{
            'q_0': 'a',
            'q_1': 'a',
            'q_2': 'a',
          },
          gradedAtUtc: clock.nowUtc(),
        );
        final ranked = AssessmentRules.rankResults(<ExamResult>[
          allWrong,
          tieClone,
          exactBoundary,
        ]);
        expect(ranked.map((r) => r.rank).toList(), <int>[1, 1, 3]);
      },
    );

    test('IntegrityEvent deduplicates by (sessionId, sequence) without affecting marks', () async {
      const evt = IntegrityEvent(
        eventId: 'evt_1',
        sessionId: 'sess_1',
        attemptId: 'att_99',
        sequence: 1,
        type: IntegrityEventType.appBackgrounded,
        elapsedMs: 10000,
        durationMs: 2500,
        policyVersion: 1,
        source: EventSource.simulated,
      );
      await authority.recordEvents(candMaya, <IntegrityEvent>[evt, evt]);
      final listed = (await authority.listEventsForAttempt(
        hrManager,
        'att_99',
      )).valueOrNull!;
      expect(listed, hasLength(1));
    });
  });
}
