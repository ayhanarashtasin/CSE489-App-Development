import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/config/app_config.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/core/ids/id_generator.dart';
import 'package:hr_recruitment/core/storage/demo_authority.dart';
import 'package:hr_recruitment/core/storage/demo_database.dart';
import 'package:hr_recruitment/core/time/clock.dart';
import 'package:hr_recruitment/features/assessments/domain/assessment_rules.dart';
import 'package:hr_recruitment/features/exam_attempt/application/exam_attempt_controller.dart';
import 'package:hr_recruitment/features/proctoring/data/simulated_proctoring_port.dart';
import 'package:hr_recruitment/shared/domain/assessment_models.dart';
import 'package:hr_recruitment/shared/domain/auth_models.dart';
import 'package:hr_recruitment/shared/domain/proctoring_models.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';
import 'package:hr_recruitment/shared/domain/repositories.dart';

void main() {
  final hr = UserSession(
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
  late SimulatedProctoringPort port;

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
    port = SimulatedProctoringPort();
  });

  tearDown(() async {
    await port.dispose();
    await db.close();
  });

  Future<ExamInvitation> prepareApprovedInvitation({
    int extraTimeMs = 0,
  }) async {
    await authority.decide(
      hr,
      'app_demo_01',
      const DecisionInput(
        action: DecisionAction.approve,
        reasonCode: DecisionReasonCode.requirementsMet,
      ),
      expectedVersion: 1,
      requestId: ids.nextRequestId(),
    );
    final invRes = await authority.issueInvitation(
      hr,
      applicationId: 'app_demo_01',
      assessmentId: 'asm_demo_tech_01',
      opensAtUtc: clock.nowUtc().subtract(const Duration(minutes: 1)),
      closesAtUtc: clock.nowUtc().add(const Duration(hours: 2)),
      accommodationExtraTimeMs: extraTimeMs,
      requestId: ids.nextRequestId(),
    );
    final inv = invRes.valueOrNull!;
    await authority.acknowledgePolicy(
      candMaya,
      inv.invitationId,
      policyVersion: 1,
    );
    return inv;
  }

  group(
    'Assessment builder validation & immutable version pinning (A015-A016)',
    () {
      test('rejects invalid questions/blueprints and pins v1 snapshot when editing v2', () async {
        final badQuestion = QuestionDraft(
          questionId: 'q_bad',
          category: AssessmentMode.technical,
          section: 'DSA',
          difficulty: QuestionDifficulty.easy,
          prompt: 'Hi',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: 'Only one option'),
          ],
          correctOptionId: 'o9',
          pointsUnits: 0,
          penaltyUnits: 10,
        );
        final qErrors = AssessmentRules.validateQuestion(badQuestion);
        expect(
          qErrors.keys,
          containsAll(<String>['prompt', 'options', 'pointsUnits']),
        );

        final inv = await prepareApprovedInvitation();
        expect(inv.assessmentVersion, 1);

        // HR edits published asm_demo_tech_01 -> becomes draft v2 without mutating v1!
        final asmV1 = (await authority.getAssessment(
          hr,
          'asm_demo_tech_01',
        )).valueOrNull!;
        final savedV2 = (await authority.saveAssessmentDraft(
          hr,
          asmV1.copyWith(
            title: 'Updated v2 Title',
            questionIds: const <String>['q_tech_01', 'q_tech_02'],
          ),
          requestId: ids.nextRequestId(),
        )).valueOrNull!;
        expect(savedV2.version, 2);
        expect(savedV2.publishedState, PublishState.draft);

        // Maya starts her v1 invitation -> still receives all 5 pinned v1 questions!
        final startRes = await authority.startAttempt(
          candMaya,
          inv.invitationId,
          requestId: ids.nextRequestId(),
        );
        expect(startRes.isSuccess, isTrue);
        expect(startRes.valueOrNull!.attempt.assessmentVersion, 1);
        expect(startRes.valueOrNull!.attempt.totalQuestions, 5);
      });
    },
  );

  group('ExamAttemptController timing, races, offline recovery & lifecycle (A018-A023)', () {
    test('double-tap start is idempotent and resume preserves exact pinned question order', () async {
      final inv = await prepareApprovedInvitation();
      final r1 = await authority.startAttempt(
        candMaya,
        inv.invitationId,
        requestId: 'req_start_1',
      );
      final r2 = await authority.startAttempt(
        candMaya,
        inv.invitationId,
        requestId: 'req_start_2',
      );
      expect(
        r1.valueOrNull!.attempt.attemptId,
        r2.valueOrNull!.attempt.attemptId,
      );
      expect(
        r1.valueOrNull!.currentQuestion!.questionId,
        r2.valueOrNull!.currentQuestion!.questionId,
      );
      expect(
        r1.valueOrNull!.currentQuestion!.shuffledOptions,
        r2.valueOrNull!.currentQuestion!.shuffledOptions,
      );
    });

    test('wall-clock rewind cannot reset live timer; simultaneous expiry+Next advances once', () async {
      final inv = await prepareApprovedInvitation();
      final startSnap = (await authority.startAttempt(
        candMaya,
        inv.invitationId,
        requestId: ids.nextRequestId(),
      )).valueOrNull!;

      final controller = ExamAttemptController(
        attemptId: startSnap.attempt.attemptId,
        session: candMaya,
        examRepository: authority,
        incidentRepository: authority,
        proctoringPort: port,
        clock: clock,
        ids: ids,
        tickInterval: const Duration(hours: 1),
      );
      addTearDown(controller.dispose);

      await controller.initialize();
      expect(port.secureWindowEnabled, isTrue);
      expect(controller.state.snapshot!.attempt.currentPosition, 1);
      final initialRemQ = controller.state.remainingQuestionMs;
      expect(initialRemQ, greaterThan(0));

      // Candidate rewinds wall clock by 3 hours -> monotonic timer unaffected!
      clock.jumpWallClock(const Duration(hours: -3));
      controller.tickNow();
      expect(controller.state.remainingQuestionMs, initialRemQ);

      // Select option -> saved receipt confirmed.
      final firstOpt =
          controller.state.snapshot!.currentQuestion!.shuffledOptions.first.id;
      await controller.selectOption(firstOpt);
      expect(controller.state.saveStatus, AnswerSyncStatus.saved);

      // Simultaneous Next + timeout race: fire two advances concurrently -> advances ONCE (pos 1 -> 2)!
      await Future.wait(<Future<void>>[
        controller.advanceToNext(),
        controller.advanceToNext(timedOut: true),
      ]);
      expect(controller.state.snapshot!.attempt.currentPosition, 2);
      expect(controller.state.snapshot!.attempt.revision, 2);
    });

    test('offline outage reconciles expired question without granting extra overall time', () async {
      final inv = await prepareApprovedInvitation();
      final startSnap = (await authority.startAttempt(
        candMaya,
        inv.invitationId,
        requestId: ids.nextRequestId(),
      )).valueOrNull!;

      final controller = ExamAttemptController(
        attemptId: startSnap.attempt.attemptId,
        session: candMaya,
        examRepository: authority,
        incidentRepository: authority,
        proctoringPort: port,
        clock: clock,
        ids: ids,
        tickInterval: const Duration(hours: 1),
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      // Simulate offline & advance clock 90 seconds (past 45s/60s Q1 timer, within 15m overall).
      authority.updateFaultSettings(
        const DemoFaultSettings(simulateOffline: true),
      );
      await controller.selectOption(
        controller.state.snapshot!.currentQuestion!.shuffledOptions.first.id,
      );
      expect(controller.state.saveStatus, AnswerSyncStatus.offline);

      clock.advance(const Duration(seconds: 90));

      // Reconnect -> reconciles Q1 timeout and moves to Q2 with original examDeadlineUtc!
      authority.updateFaultSettings(const DemoFaultSettings());
      await controller.reconcileAndRetryPending();
      expect(controller.state.snapshot!.attempt.currentPosition, 2);
      expect(
        controller.state.snapshot!.attempt.examDeadlineUtc,
        startSnap.attempt.examDeadlineUtc,
      );
    });

    test('backgrounding stops capture and records non-punitive lifecycle event; submit releases secure window', () async {
      final inv = await prepareApprovedInvitation();
      final startSnap = (await authority.startAttempt(
        candMaya,
        inv.invitationId,
        requestId: ids.nextRequestId(),
      )).valueOrNull!;

      final controller = ExamAttemptController(
        attemptId: startSnap.attempt.attemptId,
        session: candMaya,
        examRepository: authority,
        incidentRepository: authority,
        proctoringPort: port,
        clock: clock,
        ids: ids,
        tickInterval: const Duration(hours: 1),
      );
      addTearDown(controller.dispose);
      await controller.initialize();

      // Background for 4s then resume -> records appBackgrounded event with ~4000ms duration.
      await controller.onAppBackgrounded();
      expect(port.activeSessionId, isNull);
      clock.advance(const Duration(seconds: 4));
      await controller.onAppResumed();

      final events = (await authority.listEventsForAttempt(
        hr,
        startSnap.attempt.attemptId,
      )).valueOrNull!;
      expect(
        events.any(
          (e) =>
              e.type == IntegrityEventType.appBackgrounded &&
              e.durationMs == 4000,
        ),
        isTrue,
      );

      // Submit exam -> clears FLAG_SECURE and transitions application to resultsReady.
      final receipt = await controller.submitExam();
      expect(receipt, isNotNull);
      expect(port.secureWindowEnabled, isFalse);

      // HR releases result, shortlists Maya, schedules interview, Maya acknowledges!
      final pubRes = await authority.publishResults(
        hr,
        'asm_demo_tech_01',
        <String>[startSnap.attempt.attemptId],
        requestId: ids.nextRequestId(),
      );
      expect(pubRes.isSuccess, isTrue);

      await authority.shortlistCandidates(
        hr,
        'asm_demo_tech_01',
        <String>['app_demo_01'],
        reason: 'Strong technical profile and completed screening.',
        requestId: ids.nextRequestId(),
      );
      final itvRes = await authority.scheduleInterview(
        hr,
        applicationId: 'app_demo_01',
        scheduledAtUtc: clock.nowUtc().add(const Duration(days: 2)),
        locationOrLink: 'https://example.invalid/panel',
        instructions: 'Prepare to discuss your Android project.',
        requestId: ids.nextRequestId(),
      );
      expect(itvRes.isSuccess, isTrue);

      final ackRes = await authority.acknowledgeInterview(
        candMaya,
        itvRes.valueOrNull!.interviewId,
      );
      expect(ackRes.valueOrNull!.candidateAcknowledgedAt, isNotNull);

      // Verify candidate cannot read results of another candidate (forbidden).
      final otherCand = UserSession(
        userId: 'usr_cand_01',
        displayName: 'Sam',
        email: 'sam@demo.invalid',
        role: UserRole.candidate,
        demoMode: true,
      );
      final crossAccess = await authority.getResultForCandidate(
        otherCand,
        startSnap.attempt.attemptId,
      );
      expect(crossAccess.failureOrNull?.code, FailureCode.forbidden);
    });
  });
}
