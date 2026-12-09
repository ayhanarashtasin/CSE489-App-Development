import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/features/hiring/data/hiring_api.dart';
import 'package:hr_recruitment/features/hiring/domain/hiring_models.dart';
import 'package:hr_recruitment/features/hiring/presentation/candidate_exams_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/company_setup_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/job_applicants_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/landing_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/public_jobs_screen.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

import 'support/fake_hiring_api.dart';

final _job = PublicJob(
  jobId: 'job_1',
  title: 'Junior Analyst',
  description: 'Analyse data.',
  category: 'business',
  organizationName: 'Acme Test',
  deadline: DateTime.utc(2099),
  requirements: const [PublicRequirement(label: 'SQL', required: true)],
  formFields: const [
    PublicFormField(
      fieldId: 'f1',
      prompt: 'Why us?',
      type: 'shortText',
      required: true,
    ),
  ],
);

Applicant _applicant(String id, String status, {String? email}) => Applicant(
  applicationId: id,
  status: status,
  version: 1,
  name: 'Applicant $id',
  email: email ?? '$id@test.invalid',
  cvPath: 'applications/$id/cv.pdf',
  cvFileName: 'cv.pdf',
);

void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.views.first.physicalSize = const Size(
      1080,
      2400,
    );
    binding.platformDispatcher.views.first.devicePixelRatio = 2.5;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });

  testWidgets('landing sells the link-and-AI flow, no job board', (
    tester,
  ) async {
    var signIn = 0, company = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: LandingScreen(
          onSignIn: () => signIn++,
          onCreateCompany: () => company++,
          notice: 'Signed out.',
        ),
      ),
    );
    expect(find.text('GradGate'), findsOneWidget);
    expect(find.text('Signed out.'), findsOneWidget);
    expect(find.text('How hiring works here'), findsOneWidget);
    expect(find.text('Build your form and share one link'), findsOneWidget);
    expect(find.text('Browse open jobs'), findsNothing);
    await tester.tap(find.text('Create company account'));
    await tester.scrollUntilVisible(
      find.text('I have an exam login'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('I have an exam login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I have an exam login'));
    expect((signIn, company), (1, 1));
  });

  testWidgets('public job board opens a job and validates the application', (
    tester,
  ) async {
    final api = FakeHiringApi()..jobs = [_job];
    await tester.pumpWidget(fakeApp(api, const PublicJobsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Junior Analyst'), findsOneWidget);
    expect(find.text('Acme Test'), findsOneWidget);

    await tester.tap(find.text('Junior Analyst'));
    await tester.pumpAndSettle();
    expect(find.text('SQL'), findsOneWidget);
    await tester.tap(find.text('Apply now'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Send application'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Send application'));
    await tester.pumpAndSettle();
    expect(find.text('Attach your CV as a PDF.'), findsOneWidget);
    expect(find.text('Agree to the data notice to apply.'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Enter your full name.'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Enter your full name.'), findsOneWidget);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('This question is required.'), findsOneWidget);
  });

  testWidgets('HR pipeline groups applicants and sends one-click invites', (
    tester,
  ) async {
    final api = FakeHiringApi()
      ..applicants = [
        _applicant('a1', 'submitted'),
        _applicant('a2', 'approved'),
        _applicant('a3', 'approved'),
        _applicant('a4', 'declined'),
      ]
      ..exams = const [
        AssessmentSummary(
          assessmentId: 'asm_1',
          title: 'Screening',
          durationMinutes: 20,
          passPercent: 60,
          questionCount: 10,
          totalPoints: 10,
        ),
      ]
      ..inviteResults = const [
        InviteOutcome(applicationId: 'a2', ok: true, emailState: 'sent'),
        InviteOutcome(
          applicationId: 'a3',
          ok: true,
          emailState: 'notConfigured',
          login: 'a3@test.invalid',
          temporaryPassword: 'Abcd-Efgh-Jkmn',
        ),
      ];
    final job = Job(
      jobId: 'job_1',
      organizationId: 'org_1',
      organizationName: 'Acme Test',
      title: 'Junior Analyst',
      description: 'Analyse data.',
      category: JobCategory.business,
      requirements: const [],
      formFields: const [],
      applicationDeadlineUtc: DateTime.utc(2099),
      status: JobStatus.published,
      version: 2,
      updatedAt: DateTime.utc(2026),
    );
    await tester.pumpWidget(
      fakeApp(api, JobApplicantsScreen(job: job, canManageExams: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('New (1)'), findsOneWidget);
    expect(find.text('Shortlisted (2)'), findsOneWidget);
    expect(find.text('Rejected (1)'), findsOneWidget);

    await tester.tap(find.text('Shortlisted (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invite to exam (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Invite to exam'), findsOneWidget);
    expect(find.text('2 candidates'), findsOneWidget);

    await tester.tap(find.text('Send invitation'));
    await tester.pumpAndSettle();
    expect(find.text('Choose an exam.'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Screening').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send invitation'));
    await tester.pumpAndSettle();

    expect(api.invites, [
      ['a2', 'a3'],
    ]);
    expect(find.text('Invitation emailed.'), findsOneWidget);
    expect(find.textContaining('Abcd-Efgh-Jkmn'), findsOneWidget);
    expect(find.textContaining('shown only once'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
  });

  testWidgets('applicant detail shortlists after confirmation', (tester) async {
    final api = FakeHiringApi();
    final job = Job(
      jobId: 'job_1',
      organizationId: 'org_1',
      organizationName: 'Acme Test',
      title: 'Junior Analyst',
      description: 'Analyse data.',
      category: JobCategory.business,
      requirements: const [],
      formFields: [
        JobFormField(
          fieldId: 'f1',
          prompt: 'Why us?',
          type: FormFieldType.shortText,
          required: true,
        ),
      ],
      applicationDeadlineUtc: DateTime.utc(2099),
      status: JobStatus.published,
      version: 2,
      updatedAt: DateTime.utc(2026),
    );
    const applicant = Applicant(
      applicationId: 'a1',
      status: 'submitted',
      version: 1,
      name: 'Stu Dent',
      email: 'stu@test.invalid',
      answers: {'f1': 'Great team'},
      cvPath: 'applications/a1/cv.pdf',
      cvFileName: 'stu.pdf',
    );
    await tester.pumpWidget(
      fakeApp(api, ApplicantDetailScreen(job: job, applicant: applicant)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Great team'), findsOneWidget);
    expect(find.text('stu.pdf'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Shortlist'));
    await tester.pumpAndSettle();
    expect(find.text('Shortlist for the exam?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Shortlist').last);
    await tester.pumpAndSettle();
    expect(api.decisions, [('a1', 'shortlist')]);
  });

  testWidgets('candidate answers questions and submits the exam', (
    tester,
  ) async {
    final api = FakeHiringApi();
    final now = DateTime.now().toUtc();
    final session = ExamSession(
      attemptId: 'att_1',
      title: 'Screening',
      deadlineAt: now.add(const Duration(minutes: 10)),
      serverNow: now,
      answers: const {},
      questions: const [
        ExamQuestion(
          questionId: 'q1',
          prompt: '2 + 2 = ?',
          points: 2,
          options: [
            ExamOption(id: 'o1', text: '3'),
            ExamOption(id: 'o2', text: '4'),
          ],
        ),
        ExamQuestion(
          questionId: 'q2',
          prompt: 'SQL stands for?',
          points: 1,
          options: [
            ExamOption(id: 'o1', text: 'Structured Query Language'),
            ExamOption(id: 'o2', text: 'Simple Query List'),
          ],
        ),
      ],
    );
    await tester.pumpWidget(fakeApp(api, ExamScreen(session: session)));
    await tester.pump();
    expect(find.text('Question 1 of 2 · 2 points'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'^(09|10):[0-5][0-9]$')),
      findsOneWidget,
    );

    await tester.tap(find.text('4'));
    await tester.pump();
    await tester.pump();
    expect(api.saved, [('q1', 'o2')]);
    expect(find.text('Saved'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(find.text('Submit exam'));
    await tester.pump();
    expect(
      find.textContaining('1 of 2 questions are unanswered'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Submit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(api.submits, 1);
    expect(find.text('Your answers were submitted.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('company setup validates and registers', (tester) async {
    String? company;
    await tester.pumpWidget(
      MaterialApp(
        home: CompanySetupScreen(
          email: 'hr@test.invalid',
          initialName: 'hr@test.invalid',
          onRegister: ({required companyName, required fullName}) async {
            company = '$companyName/$fullName';
          },
          onSignOut: () {},
        ),
      ),
    );
    await tester.tap(find.text('Create company'));
    await tester.pump();
    expect(find.text('Enter your full name.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), 'Test Recruiter');
    await tester.enterText(find.byType(TextFormField).at(1), 'Acme Test');
    await tester.tap(find.text('Create company'));
    await tester.pump();
    expect(company, 'Acme Test/Test Recruiter');
  });

  test('RPC errors map to user-facing failures', () {
    final own = failureFromPostgrest(
      const PostgrestException(
        message: 'You have already applied for this job with this email.',
        code: 'PT409',
      ),
    );
    expect(own.code, FailureCode.conflict);
    expect(own.message, contains('already applied'));

    final internal = failureFromPostgrest(
      const PostgrestException(
        message: 'relation x does not exist',
        code: '42P01',
      ),
    );
    expect(internal.code, FailureCode.server);
    expect(internal.message, isNot(contains('relation')));

    expect(
      failureFromPostgrest(
        const PostgrestException(message: 'Used 3 times', code: 'PT403'),
      ).code,
      FailureCode.expired,
    );
  });

  test('applicant stages and exam availability', () {
    expect(ApplicantStage.forStatus('approved'), ApplicantStage.shortlisted);
    expect(ApplicantStage.forStatus('examInProgress'), ApplicantStage.invited);
    expect(ApplicantStage.forStatus('resultsReady'), ApplicantStage.completed);
    expect(ApplicantStage.forStatus('declined'), ApplicantStage.rejected);
    expect(ApplicantStage.forStatus('submitted'), ApplicantStage.newApplicants);

    final exam = MyExam.fromJson({
      'invitation_id': 'inv_1',
      'closes_at': '2030-01-01T00:00:00Z',
      'invitation_status': 'issued',
    });
    expect(exam.canStart(DateTime.utc(2029)), isTrue);
    expect(exam.canStart(DateTime.utc(2031)), isFalse);
    final done = MyExam.fromJson({
      'invitation_id': 'inv_1',
      'closes_at': '2030-01-01T00:00:00Z',
      'attempt_state': 'submitted',
    });
    expect(done.canStart(DateTime.utc(2029)), isFalse);
  });
}
