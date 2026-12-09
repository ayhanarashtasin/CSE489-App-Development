import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/core/errors/failure.dart';
import 'package:hr_recruitment/features/hiring/domain/form_models.dart';
import 'package:hr_recruitment/features/hiring/domain/hiring_models.dart';
import 'package:hr_recruitment/features/hiring/presentation/form_builder_screen.dart';
import 'package:hr_recruitment/features/hiring/presentation/form_link_tile.dart';
import 'package:hr_recruitment/features/hiring/presentation/job_applicants_screen.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';

import 'support/fake_hiring_api.dart';

Job _job({JobStatus status = JobStatus.published}) => Job(
  jobId: 'job_1',
  organizationId: 'org_1',
  organizationName: 'Acme Test',
  title: 'Data Analyst',
  description: 'Analyse data.',
  category: JobCategory.technical,
  requirements: const [
    JobRequirement(
      requirementId: 'r1',
      label: 'SQL',
      type: RequirementType.required,
      rubric: 'Uses SQL',
      order: 1,
    ),
    JobRequirement(
      requirementId: 'r2',
      label: 'Power BI',
      type: RequirementType.preferred,
      rubric: 'Builds dashboards',
      order: 2,
    ),
  ],
  formFields: const [],
  applicationDeadlineUtc: DateTime.utc(2099),
  status: status,
  version: 2,
  updatedAt: DateTime.utc(2026),
);

void main() {
  setUp(() {
    final view = TestWidgetsFlutterBinding.ensureInitialized()
        .platformDispatcher
        .views
        .first;
    view.physicalSize = const Size(1080, 3200);
    view.devicePixelRatio = 2.5;
  });
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher.views.first
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });

  testWidgets('HR builds a form, sets rules and gets a shareable link', (
    tester,
  ) async {
    final api = FakeHiringApi();
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      fakeApp(
        api,
        FormBuilderScreen(job: _job(), baseUrl: 'https://forms.test'),
      ),
    );
    await tester.pumpAndSettle();

    // A sensible starting template, like a new Google Form.
    expect(find.text('Data Analyst application'), findsOneWidget);
    expect(find.text('University'), findsOneWidget);
    expect(find.text('CGPA'), findsOneWidget);
    expect(find.text('Full name'), findsOneWidget);
    expect(find.text('CV (PDF, up to 10 MB)'), findsOneWidget);
    expect(find.text('Application link'), findsNothing);

    // Add a ready-made question.
    await tester.scrollUntilVisible(
      find.text('Add question'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'GitHub profile'));
    await tester.pumpAndSettle();
    expect(find.text('Edit question · Link'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('GitHub profile'), findsOneWidget);

    // Screening rules.
    await tester.scrollUntilVisible(
      find.text('Minimum CGPA (optional)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('SQL, Power BI'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Minimum CGPA (optional)'),
      '3.0',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Add a university'),
      'Example University',
    );
    await tester.tap(find.byTooltip('Add university'));
    await tester.pump();
    expect(
      find.widgetWithText(InputChip, 'Example University'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('Save and create link'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save and create link'));
    await tester.pumpAndSettle();
    final saved = api.savedForms.single;
    expect(saved['jobId'], 'job_1');
    expect((saved['fields']! as List).length, 5);
    expect(saved['screening'], containsPair('minCgpa', 3.0));
    expect(
      saved['screening'],
      containsPair('universities', ['Example University']),
    );
    expect(saved['screening'], containsPair('passScore', 70));
    expect(saved['screening'], containsPair('autoShortlist', true));

    // The link appears with copy and an open/closed switch.
    await tester.scrollUntilVisible(
      find.text('Application link'),
      -500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('https://forms.test/f/abc123def456'), findsOneWidget);
    await tester.ensureVisible(find.text('Copy link'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy link'));
    await tester.pump();
    expect(copied, 'https://forms.test/f/abc123def456');
    expect(find.textContaining('Closed. Turn on'), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(api.openCalls, [true]);
    expect(find.text('Anyone with the link can apply.'), findsOneWidget);
  });

  testWidgets('invalid minimum CGPA and server errors are shown', (
    tester,
  ) async {
    final api = FakeHiringApi()
      ..saveFormError = const AppFailure(
        code: FailureCode.validation,
        message: 'Add a University question to use the university list.',
      );
    await tester.pumpWidget(
      fakeApp(
        api,
        FormBuilderScreen(job: _job(), baseUrl: 'https://forms.test'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Minimum CGPA (optional)'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Minimum CGPA (optional)'),
      '9',
    );
    await tester.tap(find.text('Save and create link'));
    await tester.pumpAndSettle();
    expect(find.textContaining('between 0 and 4'), findsOneWidget);
    expect(api.savedForms, isEmpty);

    await tester.enterText(
      find.widgetWithText(TextField, 'Minimum CGPA (optional)'),
      '3',
    );
    await tester.tap(find.text('Save and create link'));
    await tester.pumpAndSettle();
    expect(
      find.text('Add a University question to use the university list.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'an unpublished job warns that the link cannot accept applications',
    (tester) async {
      await tester.pumpWidget(
        fakeApp(
          FakeHiringApi(),
          FormBuilderScreen(
            job: _job(status: JobStatus.draft),
            baseUrl: 'https://forms.test',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Publish the job first'), findsOneWidget);
    },
  );

  testWidgets('removing a question deletes it, and presets can be used once', (
    tester,
  ) async {
    await tester.pumpWidget(
      fakeApp(
        FakeHiringApi(),
        FormBuilderScreen(job: _job(), baseUrl: 'https://forms.test'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove Degree / department'));
    await tester.pump();
    expect(find.text('Degree / department'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Add question'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Add question'));
    await tester.pumpAndSettle();
    final university = tester.widget<ActionChip>(
      find.widgetWithText(ActionChip, 'University'),
    );
    final degree = tester.widget<ActionChip>(
      find.widgetWithText(ActionChip, 'Degree / department'),
    );
    expect(university.onPressed, isNull, reason: 'already on the form');
    expect(degree.onPressed, isNotNull);
  });

  testWidgets('the Create link tab shows the state of each job link', (
    tester,
  ) async {
    final api = FakeHiringApi();
    await tester.pumpWidget(
      fakeApp(api, Scaffold(body: FormLinkTile(job: _job(), canEdit: true))),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('No form yet. Tap to build'), findsOneWidget);

    api.form = ApplicationForm(
      formId: 'f',
      jobId: 'job_1',
      slug: 'abc123def456',
      title: 'T',
      intro: '',
      fields: [FormFieldDef.preset(FieldSemantic.cgpa)],
      screening: const ScreeningRules(passScore: 65),
      isOpen: true,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      fakeApp(api, Scaffold(body: FormLinkTile(job: _job(), canEdit: true))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Link open'), findsOneWidget);
    expect(find.textContaining('pass mark 65'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      fakeApp(api, Scaffold(body: FormLinkTile(job: _job(), canEdit: false))),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(find.byType(ListTile)).onTap, isNull);
  });

  testWidgets(
    'applicants show match scores and AI shortlist chips; waiting screenings run automatically',
    (tester) async {
      final api = FakeHiringApi()
        ..applicants = [
          const Applicant(
            applicationId: 'a1',
            status: 'approved',
            version: 2,
            name: 'Rahim Uddin',
            email: 'rahim@test.invalid',
            screeningStatus: 'done',
            matchScore: 92,
            recommendation: 'shortlist',
            shortlistSource: 'ai',
          ),
          const Applicant(
            applicationId: 'a2',
            status: 'submitted',
            version: 1,
            name: 'Scan Ned',
            email: 'ned@test.invalid',
            screeningStatus: 'unreadable',
          ),
          const Applicant(
            applicationId: 'a3',
            status: 'submitted',
            version: 1,
            name: 'Wait Wendy',
            email: 'wendy@test.invalid',
            screeningStatus: 'queued',
          ),
        ];
      await tester.pumpWidget(
        fakeApp(api, JobApplicantsScreen(job: _job(), canManageExams: true)),
      );
      await tester.pumpAndSettle();
      expect(api.screeningRuns, [
        (jobId: 'job_1', retry: false),
      ], reason: 'one automatic run for waiting applications');
      expect(find.text('CV unreadable · review manually'), findsOneWidget);
      expect(find.text('Screening…'), findsOneWidget);
      await tester.tap(find.textContaining('Shortlisted'));
      await tester.pumpAndSettle();
      expect(find.text('Match 92%'), findsOneWidget);
      expect(find.text('AI shortlisted'), findsOneWidget);
      expect(find.byTooltip('Run AI screening'), findsOneWidget);
      await tester.tap(find.byTooltip('Run AI screening'));
      await tester.pumpAndSettle();
      expect(api.screeningRuns.last, (jobId: 'job_1', retry: true));
    },
  );

  testWidgets('the applicant page explains the AI result with evidence', (
    tester,
  ) async {
    final api = FakeHiringApi()
      ..screeningDetail = ScreeningDetail.fromJson({
        'status': 'done',
        'score': 92,
        'recommendation': 'shortlist',
        'shortlist_source': 'ai',
        'profile': {
          'education': [
            {
              'institution': 'Example University',
              'degree': 'BSc',
              'endYear': 2025,
              'gpa': '3.62',
            },
          ],
          'skills': ['SQL', 'Python'],
          'experience': [
            {'title': 'Intern', 'organization': 'Acme', 'months': 3},
          ],
        },
        'findings': [
          {
            'label': 'SQL',
            'type': 'required',
            'status': 'evidenced',
            'explanation': 'Used SQL.',
            'excerpt': 'built SQL dashboards',
            'page': 1,
          },
          {
            'label': 'Kubernetes',
            'type': 'preferred',
            'status': 'notFound',
            'explanation': 'Not mentioned.',
          },
          {
            'label': 'Leadership',
            'type': 'required',
            'status': 'needsReview',
            'explanation': 'Unclear.',
          },
        ],
        'rules': [
          {
            'label': 'CGPA at least 3 (out of 4)',
            'passed': true,
            'value': 3.62,
          },
          {
            'label': 'Preferred university: Example University',
            'passed': false,
            'value': null,
          },
        ],
      });
    const applicant = Applicant(
      applicationId: 'a1',
      status: 'approved',
      version: 2,
      name: 'Rahim Uddin',
      email: 'rahim@test.invalid',
      screeningStatus: 'done',
      matchScore: 92,
      recommendation: 'shortlist',
      shortlistSource: 'ai',
      answers: {'cgpa': 3.62, 'coverNote': 'I like data.'},
    );
    await tester.pumpWidget(
      fakeApp(
        api,
        ApplicantDetailScreen(
          job: _job(),
          applicant: applicant,
          formFields: [
            FormFieldDef.preset(FieldSemantic.cgpa),
            FormFieldDef.preset(FieldSemantic.coverNote),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('AI screening'), findsOneWidget);
    expect(find.text('92%'), findsOneWidget);
    expect(find.text('Recommended'), findsOneWidget);
    expect(find.text('Shortlisted by AI score'), findsOneWidget);
    expect(find.text('Evidence found'), findsOneWidget);
    expect(find.textContaining('built SQL dashboards'), findsOneWidget);
    expect(find.textContaining('page 1'), findsOneWidget);
    expect(find.text('Not found in the CV text'), findsOneWidget);
    expect(find.text('Please check the CV'), findsOneWidget);
    expect(find.text('Kubernetes (preferred)'), findsOneWidget);
    expect(find.text('Applicant answered: 3.62'), findsOneWidget);
    expect(find.text('No answer given'), findsOneWidget);
    expect(find.textContaining('Example University · '), findsWidgets);
    expect(
      find.textContaining('People make the hiring decisions'),
      findsOneWidget,
    );
    // Answers use the form's own question labels.
    await tester.scrollUntilVisible(
      find.text('I like data.'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('CGPA'), findsWidgets);
    expect(find.text('3.62'), findsOneWidget);
  });

  testWidgets('screening states: unreadable, failed and queued', (
    tester,
  ) async {
    var counter = 0;
    Future<void> pumpWith(Map<String, Object?> json) async {
      counter++;
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      final api = FakeHiringApi()
        ..screeningDetail = ScreeningDetail.fromJson(json);
      await tester.pumpWidget(
        fakeApp(
          api,
          ApplicantDetailScreen(
            key: UniqueKey(),
            job: _job(),
            applicant: Applicant(
              applicationId: 'a$counter',
              status: 'submitted',
              version: 1,
              name: 'Test',
              email: 't@test.invalid',
              screeningStatus: 'x',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpWith({'status': 'unreadable', 'rules': []});
    expect(find.text('CV could not be read'), findsOneWidget);
    expect(
      find.textContaining('review the original CV yourself'),
      findsOneWidget,
    );

    await pumpWith({'status': 'failed', 'error': 'AI provider busy (429).'});
    expect(find.text('AI provider busy (429).'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await pumpWith({'status': 'queued'});
    expect(find.text('Waiting to be screened.'), findsOneWidget);
    expect(find.text('Screen now'), findsOneWidget);
  });

  test('form models round-trip and build links', () {
    final field = FormFieldDef.preset(FieldSemantic.cgpa, cgpaScale: 5);
    final json = field.toJson();
    expect(json, containsPair('semantic', 'cgpa'));
    expect(json, containsPair('max', 5.0));
    expect(FormFieldDef.fromJson(json).max, 5.0);
    expect(const ScreeningRules(minCgpa: 3, passScore: 60).toJson(), {
      'minCgpa': 3.0,
      'universities': <String>[],
      'universityRule': 'preferred',
      'passScore': 60,
      'autoShortlist': true,
    });
    expect(ScreeningRules.fromJson(null).passScore, 70);
    expect(
      FormLink.url('abc123def456', baseUrl: 'https://forms.test/'),
      'https://forms.test/f/abc123def456',
    );
    expect(FormLink.url('abc123def456', baseUrl: ''), isNull);
    expect(
      FormFieldDef.fromJson({
        'fieldId': 'q1',
        'kind': 'select',
        'label': 'Pick',
        'options': ['a', 'b'],
      }).toJson(),
      containsPair('options', ['a', 'b']),
    );
  });
}
