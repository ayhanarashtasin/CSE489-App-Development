import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/app/providers/core_providers.dart';
import 'package:hr_recruitment/core/time/clock.dart';
import 'package:hr_recruitment/features/hiring/data/hiring_api.dart';
import 'package:hr_recruitment/features/hiring/domain/hiring_models.dart';
import 'package:hr_recruitment/features/hiring/domain/mcq_csv_parser.dart';
import 'package:hr_recruitment/features/hiring/presentation/candidate_exams_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/connected_exam_preflight_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/hr_proctoring_verify_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/job_applicants_screen.dart';
import 'package:hr_recruitment/shared/domain/proctoring_models.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';
import 'package:hr_recruitment/shared/domain/repositories.dart';

import 'support/fake_hiring_api.dart';

class _ControllableProctoringPort implements ProctoringPort {
  final controller = StreamController<NativeEvent>.broadcast();
  PermissionGrantState camState = PermissionGrantState.denied;
  PermissionGrantState micState = PermissionGrantState.denied;
  String? startedSessionId;
  bool secureWindowEnabled = false;
  bool monitoringStopped = false;
  int? previewTextureId;

  @override
  Stream<NativeEvent> get events => controller.stream;

  @override
  Future<CapabilityReport> getCapabilities() async => const CapabilityReport(
    androidSdkInt: 34,
    hasFrontCamera: true,
    hasMicrophone: true,
    multiWindowSupported: true,
    secureWindowSupported: true,
    modelStatus: 'ready',
    playIntegrityStatus: 'notConfigured',
    simulated: false,
  );

  @override
  Future<PermissionStatusMap> checkPermissions({
    required bool cameraRequired,
    required bool micRequired,
  }) async => PermissionStatusMap(camera: camState, microphone: micState);

  @override
  Future<PermissionStatusMap> requestPermissions({
    required bool cameraRequired,
    required bool micRequired,
  }) async {
    camState = PermissionGrantState.granted;
    micState = PermissionGrantState.granted;
    return PermissionStatusMap(camera: camState, microphone: micState);
  }

  @override
  Future<bool> setSecureWindow({
    required bool enabled,
    required String sessionId,
  }) async {
    secureWindowEnabled = enabled;
    return enabled;
  }

  @override
  Future<NativeHealthSnapshot> startPreflight({
    required String sessionId,
    required int policyVersion,
    required bool cameraRequired,
    required bool micRequired,
  }) async => NativeHealthSnapshot(
    sessionId: sessionId,
    state: 'preflight',
    cameraActive: true,
    micActive: true,
    secureWindowActive: false,
    inMultiWindow: false,
    inferenceStatus: 'ready',
    queuedEvents: 0,
    droppedEvents: 0,
    simulated: false,
  );

  @override
  Future<void> stopPreflight(String sessionId) async {}

  @override
  Future<NativeHealthSnapshot> startMonitoring(
    ProctoringSessionConfig config,
  ) async {
    startedSessionId = config.sessionId;
    return NativeHealthSnapshot(
      sessionId: config.sessionId,
      state: 'active',
      cameraActive: true,
      micActive: true,
      secureWindowActive: true,
      inMultiWindow: false,
      inferenceStatus: 'ready',
      queuedEvents: 0,
      droppedEvents: 0,
      simulated: false,
      textureId: previewTextureId,
    );
  }

  @override
  Future<NativeHealthSnapshot> getHealth(String sessionId) async =>
      NativeHealthSnapshot(
        sessionId: sessionId,
        state: 'active',
        cameraActive: true,
        micActive: true,
        secureWindowActive: true,
        inMultiWindow: false,
        inferenceStatus: 'ready',
        queuedEvents: 0,
        droppedEvents: 0,
        simulated: false,
      );

  @override
  Future<void> stopMonitoring(String sessionId) async {
    monitoringStopped = true;
  }

  void dispose() => controller.close();
}

Job _sampleJob() => Job(
  jobId: 'job_1',
  organizationId: 'org_1',
  organizationName: 'Acme Corp',
  title: 'Junior Software Engineer',
  description: 'Build Flutter apps',
  category: JobCategory.technical,
  applicationDeadlineUtc: DateTime.utc(2099, 1, 1),
  status: JobStatus.published,
  version: 1,
  updatedAt: DateTime.utc(2026, 12, 1),
);

void main() {
  group('McqBulkParser', () {
    test('parses CSV with quoted commas, letter and numeric keys', () {
      const csv = '''
prompt,optionA,optionB,optionC,optionD,correct,points,section,difficulty
"What is 2 + 2, in base 10?",3,4,5,6,B,2,Math,easy
Which SQL keyword filters rows?,GROUP BY,ORDER BY,WHERE,JOIN,3,5,SQL,medium
''';
      final items = McqBulkParser.parse(csv);
      expect(items, hasLength(2));
      expect(items[0].prompt, 'What is 2 + 2, in base 10?');
      expect(items[0].correctIndex, 1);
      expect(items[0].points, 2);
      expect(items[0].section, 'Math');
      expect(items[0].difficulty, 'easy');
      expect(items[1].correctIndex, 2);
      expect(items[1].points, 5);
    });

    test('parses JSON array and rejects empty input', () {
      const json = '''
{"questions":[{"prompt":"HTTP 401 means?","options":["OK","Unauthorized","Not Found"],"correct_index":1,"points":2}]}
''';
      final items = McqBulkParser.parse(json);
      expect(items, hasLength(1));
      expect(items.single.correctIndex, 1);
      expect(() => McqBulkParser.parse('   '), throwsFormatException);
    });

    test('handles Excel UTF-8 BOM, reordered CSV headers, semicolons, and alternate JSON keys', () {
      const bomCsv =
          '\uFEFFsection;question;a;b;c;d;answer;marks;difficulty\n'
          'Databases;Which clause filters groups?;WHERE;HAVING;LIMIT;JOIN;HAVING;3;hard\n'
          'Mobile;Android screenshot flag?;FLAG_A;FLAG_SECURE;FLAG_C;FLAG_D;Option B;2;easy\n';
      final csvItems = McqBulkParser.parse(bomCsv);
      expect(csvItems, hasLength(2));
      expect(csvItems[0].prompt, 'Which clause filters groups?');
      expect(csvItems[0].correctIndex, 1);
      expect(csvItems[0].points, 3);
      expect(csvItems[0].section, 'Databases');
      expect(csvItems[0].difficulty, 'hard');
      expect(csvItems[1].correctIndex, 1);

      const altJson = '''
\uFEFF{"mcqs":[
  {"question":"Capital of Japan?","choices":{"A":"Seoul","B":"Tokyo","C":"Osaka"},"answer":"B","marks":2},
  {"title":"HTTP 200 means?","option1":"OK","option2":"Error","answer":"OK","topic":"Web"}
]}
''';
      final jsonItems = McqBulkParser.parse(altJson);
      expect(jsonItems, hasLength(2));
      expect(jsonItems[0].prompt, 'Capital of Japan?');
      expect(jsonItems[0].options, ['Seoul', 'Tokyo', 'Osaka']);
      expect(jsonItems[0].correctIndex, 1);
      expect(jsonItems[0].points, 2);
      expect(jsonItems[1].prompt, 'HTTP 200 means?');
      expect(jsonItems[1].correctIndex, 0);
      expect(jsonItems[1].section, 'Web');
    });
  });

  group('Bulk shortlist invitation (30 candidates)', () {
    testWidgets('Select All invites 30 shortlisted candidates with message', (
      tester,
    ) async {
      final api = FakeHiringApi()
        ..applicants = [
          for (var i = 1; i <= 30; i++)
            Applicant(
              applicationId: 'app_$i',
              status: 'approved',
              version: 1,
              name: 'Student $i',
              email: 'student$i@example.test',
            ),
        ]
        ..exams = [
          const AssessmentSummary(
            assessmentId: 'asm_1',
            title: 'Written Technical MCQ',
            durationMinutes: 30,
            passPercent: 60,
            questionCount: 20,
            totalPoints: 20,
          ),
        ]
        ..inviteResults = [
          for (var i = 1; i <= 30; i++)
            InviteOutcome(
              applicationId: 'app_$i',
              ok: true,
              emailState: 'sent',
            ),
        ];

      await tester.pumpWidget(
        fakeApp(
          api,
          JobApplicantsScreen(job: _sampleJob(), canManageExams: true),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Shortlisted tab
      await tester.tap(find.text('Shortlisted (30)'));
      await tester.pumpAndSettle();

      // Tap Select all
      await tester.tap(find.text('Select all'));
      await tester.pumpAndSettle();

      expect(find.text('Invite to exam (30)'), findsOneWidget);
      await tester.tap(find.text('Invite to exam (30)'));
      await tester.pumpAndSettle();

      // Choose the exam in the dropdown
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Written Technical MCQ').last);
      await tester.pumpAndSettle();

      // Send to all 30 candidates
      final sendBtn = find.text('Send invitation');
      await tester.ensureVisible(sendBtn);
      await tester.tap(sendBtn);
      await tester.pumpAndSettle();

      expect(api.invites, hasLength(1));
      expect(api.invites.single, hasLength(30));
    });
  });

  group('Proctored ExamScreen minimize strike enforcement', () {
    testWidgets(
      'warns twice on minimize then automatically submits exam on 3rd leave',
      (tester) async {
        final api = FakeHiringApi();
        final port = _ControllableProctoringPort();
        addTearDown(port.dispose);

        final session = ExamSession(
          attemptId: 'att_1',
          title: 'Proctored MCQ',
          deadlineAt: DateTime.now().toUtc().add(const Duration(minutes: 30)),
          serverNow: DateTime.now().toUtc(),
          questions: const [
            ExamQuestion(
              questionId: 'q1',
              prompt: 'Which protocol is secure?',
              points: 1,
              options: [
                ExamOption(id: 'o1', text: 'HTTP'),
                ExamOption(id: 'o2', text: 'HTTPS'),
              ],
            ),
          ],
          answers: const {},
          proctoringConfig: const ProctoringConfig(
            maxAppSwitches: 2,
            autoSubmitOnViolation: true,
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              hiringApiProvider.overrideWith((_) async => api),
              connectedProctoringPortProvider.overrideWithValue(port),
            ],
            child: MaterialApp(home: ExamScreen(session: session)),
          ),
        );
        await tester.pumpAndSettle();
        final sid = port.startedSessionId!;
        expect(port.secureWindowEnabled, isTrue);

        // Strike 1: warn, do NOT auto-submit
        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 1,
            kind: NativeEventKind.lifecycle,
            payload: {
              'type': 'appBackgrounded',
              'sequence': 1,
              'elapsedMs': 5000,
              'phase': 'paused',
            },
          ),
        );
        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 2,
            kind: NativeEventKind.lifecycle,
            payload: {
              'type': 'appBackgrounded',
              'sequence': 1,
              'elapsedMs': 7000,
              'durationMs': 2000,
              'phase': 'resumed',
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Warning 1 / 2'), findsOneWidget);
        expect(api.submits, 0);
        await tester.tap(find.text('Return to exam'));
        await tester.pumpAndSettle();

        // Strike 2: warn, do NOT auto-submit
        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 3,
            kind: NativeEventKind.lifecycle,
            payload: {
              'type': 'appBackgrounded',
              'sequence': 2,
              'elapsedMs': 12000,
              'phase': 'paused',
            },
          ),
        );
        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 4,
            kind: NativeEventKind.lifecycle,
            payload: {
              'type': 'appBackgrounded',
              'sequence': 2,
              'elapsedMs': 14000,
              'durationMs': 2000,
              'phase': 'resumed',
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Warning 2 / 2'), findsOneWidget);
        expect(api.submits, 0);
        await tester.tap(find.text('Return to exam'));
        await tester.pumpAndSettle();

        // Strike 3: AUTOMATIC SUBMISSION!
        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 5,
            kind: NativeEventKind.lifecycle,
            payload: {
              'type': 'appBackgrounded',
              'sequence': 3,
              'elapsedMs': 20000,
              'phase': 'paused',
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(api.submits, 1);
        expect(api.lastSubmitReason, 'app_switch_limit');
        expect(port.monitoringStopped, isTrue);
        expect(find.textContaining('ended automatically'), findsOneWidget);
      },
    );

    testWidgets(
      'pins camera preview to top-right and shows Device / Multiple humans / Voice alerts',
      (tester) async {
        final api = FakeHiringApi();
        final port = _ControllableProctoringPort()..previewTextureId = 7;
        addTearDown(port.dispose);

        final session = ExamSession(
          attemptId: 'att_alerts',
          title: 'Alert Test',
          deadlineAt: DateTime.now().toUtc().add(const Duration(minutes: 20)),
          serverNow: DateTime.now().toUtc(),
          questions: const [
            ExamQuestion(
              questionId: 'q1',
              prompt: 'Sample question?',
              points: 2,
              options: [
                ExamOption(id: 'o1', text: 'Yes'),
                ExamOption(id: 'o2', text: 'No'),
              ],
            ),
          ],
          answers: const {},
          proctoringConfig: const ProctoringConfig(questionSeconds: 45),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              hiringApiProvider.overrideWith((_) async => api),
              connectedProctoringPortProvider.overrideWithValue(port),
            ],
            child: MaterialApp(home: ExamScreen(session: session)),
          ),
        );
        await tester.pump();
        await tester.pump();

        // Top-right camera preview placement
        final pip = tester.widget<Positioned>(
          find.byKey(const Key('proctor_camera_pip')),
        );
        expect(pip.top, isNotNull);
        expect(pip.right, isNotNull);
        expect(pip.bottom, isNull);

        final sid = port.startedSessionId!;

        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 1,
            kind: NativeEventKind.incident,
            payload: {
              'type': 'phoneVisible',
              'sequence': 1,
              'elapsedMs': 1000,
              'confidence': 0.82,
            },
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('Device detected'), findsOneWidget);

        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 2,
            kind: NativeEventKind.incident,
            payload: {
              'type': 'additionalPersonVisible',
              'sequence': 2,
              'elapsedMs': 2000,
              'confidence': 0.90,
            },
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('Multiple humans detected'), findsOneWidget);

        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 3,
            kind: NativeEventKind.incident,
            payload: {
              'type': 'speechActivity',
              'sequence': 3,
              'elapsedMs': 3000,
              'confidence': 0.85,
            },
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('Voice detected'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'shows phone and people counts, and a live voice signal is alert-only',
      (tester) async {
        final api = FakeHiringApi();
        final port = _ControllableProctoringPort()..previewTextureId = 9;
        addTearDown(port.dispose);

        final session = ExamSession(
          attemptId: 'att_counts',
          title: 'Count Test',
          deadlineAt: DateTime.now().toUtc().add(const Duration(minutes: 20)),
          serverNow: DateTime.now().toUtc(),
          questions: const [
            ExamQuestion(
              questionId: 'q1',
              prompt: 'Sample question?',
              points: 2,
              options: [
                ExamOption(id: 'o1', text: 'Yes'),
                ExamOption(id: 'o2', text: 'No'),
              ],
            ),
          ],
          answers: const {},
          proctoringConfig: const ProctoringConfig(voiceTranscription: true),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              hiringApiProvider.overrideWith((_) async => api),
              connectedProctoringPortProvider.overrideWithValue(port),
            ],
            child: MaterialApp(home: ExamScreen(session: session)),
          ),
        );
        await tester.pump();
        await tester.pump();
        final sid = port.startedSessionId!;

        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 1,
            kind: NativeEventKind.incident,
            payload: {
              'type': 'phoneVisible',
              'sequence': 1,
              'elapsedMs': 1000,
              'confidence': 0.66,
              'count': 2,
            },
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('2 mobile phones spotted'), findsOneWidget);

        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 2,
            kind: NativeEventKind.incident,
            payload: {
              'type': 'additionalPersonVisible',
              'sequence': 2,
              'elapsedMs': 2000,
              'confidence': 0.71,
              'count': 3,
            },
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('3 people spotted'), findsOneWidget);
        expect(find.text('2 flag(s)'), findsOneWidget);

        // Live speech signal: alert immediately, record nothing.
        final recordedBefore = api.recordedProctorEvents.length;
        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 3,
            kind: NativeEventKind.health,
            payload: {
              'type': 'speechActivity',
              'sequence': 3,
              'elapsedMs': 5000,
              'confidence': 0.9,
              'phase': 'live',
            },
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.textContaining('Voice detected'), findsOneWidget);
        expect(find.text('3 flag(s)'), findsOneWidget);
        expect(
          api.recordedProctorEvents.length,
          recordedBefore,
          reason: 'live signals are never recorded',
        );

        // The clip that covers the live signal does not alert or flag twice.
        port.controller.add(
          NativeEvent(
            sessionId: sid,
            sequence: 4,
            kind: NativeEventKind.incident,
            payload: {
              'type': 'speechActivity',
              'sequence': 4,
              'elapsedMs': 3500,
              'durationMs': 4000,
              'confidence': 0.9,
              'audioClipPath': '/nonexistent/clip.wav',
            },
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('3 flag(s)'), findsOneWidget);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'instant live camera and voice badges never add flags or uploads',
      (tester) async {
        final api = FakeHiringApi();
        final port = _ControllableProctoringPort()..previewTextureId = 11;
        addTearDown(port.dispose);

        final session = ExamSession(
          attemptId: 'att_live',
          title: 'Live Badge Test',
          deadlineAt: DateTime.now().toUtc().add(const Duration(minutes: 20)),
          serverNow: DateTime.now().toUtc(),
          questions: const [
            ExamQuestion(
              questionId: 'q1',
              prompt: 'Sample question?',
              points: 2,
              options: [
                ExamOption(id: 'o1', text: 'Yes'),
                ExamOption(id: 'o2', text: 'No'),
              ],
            ),
          ],
          answers: const {},
          proctoringConfig: const ProctoringConfig(),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              hiringApiProvider.overrideWith((_) async => api),
              connectedProctoringPortProvider.overrideWithValue(port),
            ],
            child: MaterialApp(home: ExamScreen(session: session)),
          ),
        );
        await tester.pump();
        await tester.pump();
        final sid = port.startedSessionId!;

        Future<void> send(int seq, Map<String, Object?> payload) async {
          port.controller.add(
            NativeEvent(
              sessionId: sid,
              sequence: seq,
              kind: NativeEventKind.health,
              payload: payload,
            ),
          );
          await tester.pump();
          await tester.pump();
        }

        await send(1, {
          'type': 'liveStatus',
          'elapsedMs': 400,
          'phones': 2,
          'people': 0,
          'personPresent': true,
          'obstructed': false,
        });
        expect(find.text('2 phones in view'), findsOneWidget);
        expect(find.text('Monitored'), findsOneWidget);
        expect(api.recordedProctorEvents, isEmpty);

        await send(2, {
          'type': 'liveStatus',
          'elapsedMs': 1200,
          'phones': 0,
          'people': 0,
          'personPresent': true,
          'obstructed': false,
        });
        expect(find.text('2 phones in view'), findsNothing);

        await send(3, {
          'type': 'liveSpeech',
          'elapsedMs': 1500,
          'speaking': true,
        });
        expect(find.text('Speaking detected'), findsOneWidget);
        expect(find.text('Monitored'), findsOneWidget);
        expect(api.recordedProctorEvents, isEmpty);

        await send(4, {
          'type': 'liveSpeech',
          'elapsedMs': 2200,
          'speaking': false,
        });
        expect(find.text('Speaking detected'), findsNothing);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'enforces per-question timer auto-advance, Skip and Next without Previous',
      (tester) async {
        final api = FakeHiringApi();
        final port = _ControllableProctoringPort();
        addTearDown(port.dispose);
        final clock = FakeClock(
          initialUtc: DateTime.utc(2026, 12, 13, 10, 0, 0),
        );

        final session = ExamSession(
          attemptId: 'att_timer',
          title: 'Timed MCQ',
          deadlineAt: clock.nowUtc().add(const Duration(minutes: 10)),
          serverNow: clock.nowUtc(),
          questions: const [
            ExamQuestion(
              questionId: 'q1',
              prompt: 'First question?',
              points: 2,
              options: [
                ExamOption(id: 'o1', text: 'A1'),
                ExamOption(id: 'o2', text: 'B1'),
              ],
            ),
            ExamQuestion(
              questionId: 'q2',
              prompt: 'Second question?',
              points: 2,
              options: [
                ExamOption(id: 'o1', text: 'A2'),
                ExamOption(id: 'o2', text: 'B2'),
              ],
            ),
            ExamQuestion(
              questionId: 'q3',
              prompt: 'Third question?',
              points: 2,
              options: [
                ExamOption(id: 'o1', text: 'A3'),
                ExamOption(id: 'o2', text: 'B3'),
              ],
            ),
          ],
          answers: const {},
          proctoringConfig: const ProctoringConfig(questionSeconds: 15),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clockProvider.overrideWithValue(clock),
              hiringApiProvider.overrideWith((_) async => api),
              connectedProctoringPortProvider.overrideWithValue(port),
            ],
            child: MaterialApp(home: ExamScreen(session: session)),
          ),
        );
        await tester.pump();

        expect(find.text('Previous'), findsNothing);
        expect(find.text('Skip'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);
        expect(find.text('Q timer: 00:15'), findsOneWidget);

        // Next is disabled until an answer is chosen; Skip advances immediately.
        final nextDisabled = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Next'),
        );
        expect(nextDisabled.onPressed, isNull);

        await tester.tap(find.text('Skip'));
        await tester.pump();
        expect(find.text('Second question?'), findsOneWidget);

        // Choosing an option enables Next and advances before timer expires.
        await tester.tap(find.text('A2'));
        await tester.pump();
        await tester.pump();
        final nextEnabled = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Next'),
        );
        expect(nextEnabled.onPressed, isNotNull);
        await tester.tap(find.text('Next'));
        await tester.pump();
        expect(find.text('Third question?'), findsOneWidget);

        // Letting the last question's 15s timer expire auto-submits the exam.
        clock.advance(const Duration(seconds: 15));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(api.submits, 1);
        expect(api.lastSubmitReason, 'time_expired');
      },
    );
  });

  group('ConnectedExamPreflightScreen', () {
    testWidgets('requires camera/mic permissions and disclosure consent', (
      tester,
    ) async {
      final api = FakeHiringApi();
      final port = _ControllableProctoringPort();
      addTearDown(port.dispose);

      final exam = MyExam(
        invitationId: 'inv_1',
        jobTitle: 'Junior Dev',
        organizationName: 'Acme',
        assessmentTitle: 'Backend Exam',
        instructions: 'No phones allowed.',
        durationMinutes: 30,
        questionCount: 10,
        closesAt: DateTime.now().toUtc().add(const Duration(days: 2)),
        invitationStatus: 'issued',
        proctoringConfig: const ProctoringConfig(
          cameraRequired: true,
          micRequired: true,
          voiceTranscription: true,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            hiringApiProvider.overrideWith((_) async => api),
            connectedProctoringPortProvider.overrideWithValue(port),
          ],
          child: MaterialApp(home: ConnectedExamPreflightScreen(exam: exam)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Grant required permissions first'), findsOneWidget);

      // Grant permissions (scroll clearly past bottomNavigationBar)
      await tester.drag(find.byType(ListView), const Offset(0, -650));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Grant camera & microphone access'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Grant camera & microphone access'));
      await tester.pumpAndSettle();

      // Still needs checkbox agreement before Start exam is enabled
      expect(find.text('Start exam'), findsOneWidget);
      final buttonBefore = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Start exam'),
      );
      expect(buttonBefore.onPressed, isNull);

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();

      final buttonAfter = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Start exam'),
      );
      expect(buttonAfter.onPressed, isNotNull);
    });
  });

  group('HrProctoringVerifyScreen 3-tier verification', () {
    testWidgets(
      'shows voice transcript and submits HR confirm cheating verdict',
      (tester) async {
        final api = FakeHiringApi()
          ..proctoringSummaries = [
            const ProctoringCandidateSummary(
              attemptId: 'att_99',
              applicationId: 'app_99',
              applicantName: 'Nadia Rahman',
              applicantEmail: 'nadia@example.test',
              assessmentTitle: 'Written MCQ',
              attemptState: 'submitted',
              terminationReason: 'normal',
              earnedUnits: 16,
              maxUnits: 20,
              passed: true,
              integrityStatus: 'review_required',
              totalViolations: 3,
              pendingReviews: 3,
              phoneCount: 2,
              speechCount: 1,
            ),
          ]
          ..proctorEvents = [
            const ProctorEventRecord(
              eventId: 'evt_1',
              type: 'speechActivity',
              elapsedMs: 92000,
              durationMs: 4200,
              confidence: 0.88,
              transcript: 'What is the answer to question three?',
              questionIndex: 3,
            ),
          ];

        await tester.pumpWidget(
          fakeApp(api, HrProctoringVerifyScreen(job: _sampleJob())),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nadia Rahman'), findsOneWidget);
        expect(find.text('Phone ×2'), findsOneWidget);
        expect(find.text('Voice ×1'), findsOneWidget);

        // Open Tier 3 Evidence Dossier
        await tester.tap(find.text('Nadia Rahman'));
        await tester.pumpAndSettle();

        expect(
          find.text('"What is the answer to question three?"'),
          findsOneWidget,
        );

        // Confirm cheating with HR review note
        await tester.tap(find.text('Confirm cheating'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).last,
          'Verified verbal assistance in transcript and phone in camera',
        );
        await tester.tap(find.text('Confirm cheating').last);
        await tester.pumpAndSettle();

        expect(api.reviewedCandidates, hasLength(1));
        expect(api.reviewedCandidates.single.$1, 'att_99');
        expect(api.reviewedCandidates.single.$2, 'confirmedPolicyIssue');
      },
    );
  });
}
