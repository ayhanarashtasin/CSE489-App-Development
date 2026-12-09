import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/config/app_config.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/core/ids/id_generator.dart';
import 'package:hr_recruitment/core/native/native_secure_exam_port.dart';
import 'package:hr_recruitment/core/storage/demo_authority.dart';
import 'package:hr_recruitment/core/storage/demo_database.dart';
import 'package:hr_recruitment/core/time/clock.dart';
import 'package:hr_recruitment/shared/domain/auth_models.dart';
import 'package:hr_recruitment/shared/domain/proctoring_models.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';
import 'package:hr_recruitment/shared/domain/repositories.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NativeSecureExamPort MethodChannel contract (A024-A027)', () {
    const channel = MethodChannel('hr_recruitment/secure_exam/v1');
    final recordedCalls = <MethodCall>[];

    setUp(() {
      recordedCalls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            recordedCalls.add(call);
            switch (call.method) {
              case 'getCapabilities':
                return <String, Object?>{
                  'androidSdkInt': 36,
                  'hasFrontCamera': true,
                  'hasMicrophone': true,
                  'multiWindowSupported': true,
                  'secureWindowSupported': true,
                  'modelStatus': 'unapproved_not_bundled',
                  'playIntegrityStatus': 'notConfigured',
                  'simulated': false,
                };
              case 'checkPermissions':
              case 'requestPermissions':
                return <String, Object?>{
                  'camera': 'granted',
                  'microphone': 'denied',
                };
              case 'setSecureWindow':
                return call.arguments['enabled'] as bool;
              case 'startMonitoring':
                return <String, Object?>{
                  'sessionId': call.arguments['sessionId'],
                  'state': 'degraded',
                  'cameraActive': true,
                  'micActive': false,
                  'secureWindowActive': true,
                  'inMultiWindow': false,
                  'inferenceStatus': 'model_unapproved_metadata_only',
                  'queuedEvents': 0,
                  'droppedEvents': 0,
                  'simulated': false,
                };
              case 'stopMonitoring':
                return null;
              default:
                return null;
            }
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('parses native capabilities, permissions, secure window, and degraded monitoring health', () async {
      final port = NativeSecureExamPort();

      final caps = await port.getCapabilities();
      expect(caps.androidSdkInt, 36);
      expect(caps.modelStatus, 'unapproved_not_bundled');
      expect(caps.playIntegrityStatus, 'notConfigured');
      expect(caps.simulated, isFalse);

      final perms = await port.requestPermissions(
        cameraRequired: true,
        micRequired: true,
      );
      expect(perms.camera, PermissionGrantState.granted);
      expect(perms.microphone, PermissionGrantState.denied);

      expect(
        await port.setSecureWindow(enabled: true, sessionId: 'sess_1'),
        isTrue,
      );
      final health = await port.startMonitoring(
        const ProctoringSessionConfig(
          sessionId: 'sess_1',
          attemptId: 'att_1',
          policy: MonitoringPolicy(
            policyId: 'pol_1',
            version: 1,
            cameraRequired: true,
            micRequired: true,
            visionEnabled: true,
            vadEnabled: true,
          ),
        ),
      );
      expect(health.state, 'degraded');
      expect(health.cameraActive, isTrue);
      expect(health.micActive, isFalse);

      await port.stopMonitoring('sess_1');
      expect(
        recordedCalls.map((c) => c.method),
        containsAll(<String>[
          'getCapabilities',
          'requestPermissions',
          'setSecureWindow',
          'startMonitoring',
          'stopMonitoring',
        ]),
      );
    });
  });

  group('HR Incident Review workflow & marks separation (A034)', () {
    test('records review outcomes with version checks, candidate explanation, and audit trail', () async {
      final db = DemoDatabase(NativeDatabase.memory());
      final clock = FakeClock();
      final ids = DeterministicIdGenerator();
      final authority = DemoAuthority(
        db: db,
        config: const AppConfig(mode: AppMode.demo),
        clock: clock,
        ids: ids,
      );
      addTearDown(db.close);

      final hr = UserSession(
        userId: 'usr_hr_02',
        displayName: 'Jordan Patel',
        email: 'jordan@demo.invalid',
        role: UserRole.hrReviewer,
        organizationId: 'org_demo_01',
        permissions: const <String>['applications:review', 'incidents:review'],
        demoMode: true,
      );
      final cand = UserSession(
        userId: 'usr_cand_02',
        displayName: 'Maya Chen',
        email: 'maya@demo.invalid',
        role: UserRole.candidate,
        demoMode: true,
      );

      // Start an attempt so ownership check passes for candidate explanation.
      final hrMgr = hr.copyWith(
        role: UserRole.hrManager,
        permissions: const <String>[
          'applications:review',
          'assessments:write',
          'incidents:review',
        ],
      );
      await authority.decide(
        hrMgr,
        'app_demo_01',
        const DecisionInput(
          action: DecisionAction.approve,
          reasonCode: DecisionReasonCode.requirementsMet,
        ),
        expectedVersion: 1,
        requestId: ids.nextRequestId(),
      );
      final inv = (await authority.issueInvitation(
        hrMgr,
        applicationId: 'app_demo_01',
        assessmentId: 'asm_demo_tech_01',
        opensAtUtc: clock.nowUtc().subtract(const Duration(minutes: 1)),
        closesAtUtc: clock.nowUtc().add(const Duration(hours: 2)),
        requestId: ids.nextRequestId(),
      )).valueOrNull!;
      await authority.acknowledgePolicy(
        cand,
        inv.invitationId,
        policyVersion: 1,
      );
      final attemptId = (await authority.startAttempt(
        cand,
        inv.invitationId,
        requestId: ids.nextRequestId(),
      )).valueOrNull!.attempt.attemptId;

      const evt = IntegrityEvent(
        eventId: 'evt_review_1',
        sessionId: 'sess_r1',
        attemptId: '',
        sequence: 1,
        type: IntegrityEventType.appBackgrounded,
        elapsedMs: 15000,
        durationMs: 2000,
        policyVersion: 1,
        source: EventSource.simulated,
      );
      final linkedEvt = IntegrityEvent(
        eventId: evt.eventId,
        sessionId: evt.sessionId,
        attemptId: attemptId,
        sequence: 1,
        type: evt.type,
        elapsedMs: evt.elapsedMs,
        durationMs: evt.durationMs,
        policyVersion: 1,
        source: evt.source,
      );
      await authority.recordEvents(cand, <IntegrityEvent>[linkedEvt]);

      // Candidate submits contextual explanation.
      final expRes = await authority.submitCandidateExplanation(
        cand,
        eventId: 'evt_review_1',
        explanation: 'OS battery saver dialog popped up briefly.',
      );
      expect(expRes.isSuccess, isTrue);
      expect(expRes.valueOrNull!.reviewVersion, 2);

      // Stale reviewVersion (1) rejected with conflict.
      final stale = await authority.reviewIncident(
        hr,
        eventId: 'evt_review_1',
        outcome: IncidentReviewOutcome.dismissed,
        reason: 'Benign OS dialog.',
        expectedReviewVersion: 1,
        requestId: ids.nextRequestId(),
      );
      expect(stale.failureOrNull?.code, FailureCode.conflict);

      // Current reviewVersion (2) succeeds and records audit trail!
      final dismissed = await authority.reviewIncident(
        hr,
        eventId: 'evt_review_1',
        outcome: IncidentReviewOutcome.dismissed,
        reason: 'Benign OS dialog confirmed by candidate explanation.',
        expectedReviewVersion: 2,
        requestId: ids.nextRequestId(),
      );
      expect(dismissed.isSuccess, isTrue);
      expect(dismissed.valueOrNull!.outcome, IncidentReviewOutcome.dismissed);

      final audits = (await authority.listAuditEvents(hr)).valueOrNull!;
      expect(
        audits.any((a) => a.action == 'incident.review.dismissed'),
        isTrue,
      );
    });
  });
}
