import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hr_recruitment/shared/domain/assessment_models.dart';
import 'package:hr_recruitment/shared/domain/auth_models.dart';
import 'package:hr_recruitment/shared/domain/proctoring_models.dart';
import 'package:hr_recruitment/shared/domain/recruitment_models.dart';

void main() {
  final ts = DateTime.utc(2027, 1, 10, 10, 0, 0);

  group('Domain layer architectural purity', () {
    test('lib/shared/domain imports no Flutter, Drift, or Riverpod', () {
      final dir = Directory('lib/shared/domain');
      expect(dir.existsSync(), isTrue);
      final dartFiles = dir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      expect(dartFiles, isNotEmpty);
      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        expect(
          content,
          isNot(contains('package:flutter/')),
          reason: '${file.path} must not import Flutter',
        );
        expect(
          content,
          isNot(contains('package:flutter_riverpod/')),
          reason: '${file.path} must not import Riverpod',
        );
        expect(
          content,
          isNot(contains('package:drift/')),
          reason: '${file.path} must not import Drift',
        );
      }
    });
  });

  group('Canonical domain JSON serialization & invariants', () {
    test('UserSession and CandidateProfile round-trip', () {
      final session = UserSession(
        userId: 'usr_hr_1',
        displayName: 'Alex Reviewer',
        email: 'alex@demo.invalid',
        role: UserRole.hrManager,
        organizationId: 'org_demo_1',
        organizationName: 'Acme Demo Corp',
        permissions: const <String>['jobs:write', 'results:publish'],
        demoMode: true,
      );
      expect(UserSession.fromJson(session.toJson()), equals(session));

      final profile = CandidateProfile(
        candidateId: 'usr_cand_1',
        displayName: 'Sam Applicant',
        email: 'sam@demo.invalid',
        education: 'BSc Computer Science',
        skills: const <String>['Dart', 'SQL'],
        portfolioUrls: const <String>['https://example.invalid/sam'],
        updatedAt: ts,
      );
      expect(CandidateProfile.fromJson(profile.toJson()), equals(profile));
    });

    test('Job, CvInsight, Application, and RecruitmentDecision redaction', () {
      final job = Job(
        jobId: 'job_1',
        organizationId: 'org_1',
        organizationName: 'Demo Org',
        title: 'Junior Software Engineer',
        description: 'Build reliable Android apps.',
        category: JobCategory.technical,
        requirements: const <JobRequirement>[
          JobRequirement(
            requirementId: 'req_dart',
            label: 'Dart / Flutter',
            type: RequirementType.required,
            rubric: 'Demonstrated mobile project experience.',
            order: 1,
          ),
        ],
        formFields: <JobFormField>[
          JobFormField(
            fieldId: 'f_grad',
            prompt: 'Expected graduation year',
            type: FormFieldType.shortText,
            required: true,
          ),
        ],
        applicationDeadlineUtc: ts.add(const Duration(days: 14)),
        status: JobStatus.published,
        version: 1,
        updatedAt: ts,
      );
      expect(Job.fromJson(job.toJson()), equals(job));

      final insight = CvInsight(
        insightId: 'ins_1',
        applicationId: 'app_1',
        cvVersion: 1,
        requirementFindings: <RequirementFinding>[
          RequirementFinding(
            requirementId: 'req_dart',
            requirementLabel: 'Dart / Flutter',
            status: FindingStatus.evidenced,
            explanation: 'Built Android app with Flutter.',
            evidence: const <EvidenceReference>[
              EvidenceReference(
                documentId: 'doc_1',
                cvVersion: 1,
                pageNumber: 1,
                excerpt: 'Developed Android app using Flutter and SQLite.',
              ),
            ],
          ),
        ],
        highlights: const <CvHighlight>[
          CvHighlight(
            title: 'Capstone App',
            summary: 'Offline-first Android project.',
            pageNumber: 1,
          ),
        ],
        unknowns: const <String>[
          'Production deployment experience not stated.',
        ],
        generatedAt: ts,
        source: InsightSource.mock,
      );
      expect(CvInsight.fromJson(insight.toJson()), equals(insight));

      final decision = RecruitmentDecision(
        decisionId: 'dec_1',
        applicationId: 'app_1',
        actorId: 'usr_hr_1',
        action: DecisionAction.approve,
        reasonCode: DecisionReasonCode.requirementsMet,
        privateNote: 'INTERNAL ONLY: strong project evidence',
        candidateMessage: 'Congratulations, you are approved for the exam.',
        manualOriginalCvReviewed: true,
        createdAt: ts,
      );
      expect(RecruitmentDecision.fromJson(decision.toJson()), equals(decision));
      final redacted = decision.redactedForCandidate();
      expect(redacted.privateNote, isNull);
      expect(redacted.candidateMessage, decision.candidateMessage);
    });

    test('CandidateQuestion never serializes answer keys or rationale', () {
      final candidateQuestion = CandidateQuestion(
        questionId: 'q_1',
        attemptQuestionId: 'aq_1',
        position: 1,
        totalQuestions: 10,
        section: 'DSA',
        prompt: 'Which data structure is FIFO?',
        shuffledOptions: const <QuestionOption>[
          QuestionOption(id: 'o1', text: 'Stack'),
          QuestionOption(id: 'o2', text: 'Queue'),
        ],
        deadlineUtc: ts.add(const Duration(seconds: 45)),
        questionVersion: 1,
      );
      final json = candidateQuestion.toJson();
      expect(json.containsKey('correctOptionId'), isFalse);
      expect(json.containsKey('rationale'), isFalse);
      expect(CandidateQuestion.fromJson(json), equals(candidateQuestion));
    });

    test('ExamResult integer ratio comparison and round-trip', () {
      final r1 = ExamResult(
        attemptId: 'att_1',
        applicationId: 'app_1',
        candidateId: 'cand_1',
        candidateName: 'Sam',
        assessmentId: 'asm_1',
        assessmentVersion: 1,
        rawUnits: 175,
        earnedUnits: 175,
        maxUnits: 400,
        passPercent: 60,
        correctCount: 2,
        wrongCount: 1,
        unansweredCount: 1,
        sectionScores: const <SectionScore>[
          SectionScore(
            section: 'DSA',
            rawUnits: 175,
            maxUnits: 400,
            correctCount: 2,
            wrongCount: 1,
            unansweredCount: 1,
          ),
        ],
        passed: false,
        publicationStatus: ResultPublicationStatus.withheld,
        gradedAtUtc: ts,
      );
      expect(ExamResult.fromJson(r1.toJson()), equals(r1));
      expect(r1.displayPercentage, closeTo(43.75, 0.001));

      final r2 = ExamResult(
        attemptId: 'att_2',
        applicationId: 'app_2',
        candidateId: 'cand_2',
        candidateName: 'Pat',
        assessmentId: 'asm_1',
        assessmentVersion: 1,
        rawUnits: 350,
        earnedUnits: 350,
        maxUnits: 800,
        passPercent: 60,
        correctCount: 4,
        wrongCount: 2,
        unansweredCount: 2,
        sectionScores: const <SectionScore>[],
        passed: false,
        publicationStatus: ResultPublicationStatus.released,
        gradedAtUtc: ts,
        releasedAtUtc: ts,
      );
      // 175/400 == 350/800 exactly via integer cross-multiplication!
      expect(r1.compareScoreRatioTo(r2), 0);
    });

    test('IntegrityEvent, MonitoringPolicy, IncidentReview, and AuditEvent round-trip', () {
      const policy = MonitoringPolicy(
        policyId: 'pol_1',
        version: 1,
        cameraRequired: true,
        micRequired: false,
        visionEnabled: true,
        vadEnabled: false,
      );
      expect(MonitoringPolicy.fromJson(policy.toJson()), equals(policy));

      const event = IntegrityEvent(
        eventId: 'evt_1',
        sessionId: 'sess_1',
        attemptId: 'att_1',
        sequence: 1,
        type: IntegrityEventType.appBackgrounded,
        elapsedMs: 12000,
        durationMs: 3200,
        policyVersion: 1,
        source: EventSource.simulated,
      );
      expect(IntegrityEvent.fromJson(event.toJson()), equals(event));

      final review = IncidentReview(
        eventId: 'evt_1',
        reviewerId: 'usr_hr_1',
        outcome: IncidentReviewOutcome.dismissed,
        reason: 'Benign OS permission prompt.',
        reviewedAtUtc: ts,
        candidateExplanation: 'Incoming notification briefly covered screen.',
      );
      expect(IncidentReview.fromJson(review.toJson()), equals(review));

      final audit = AuditEvent(
        auditId: 'aud_1',
        action: 'job.publish',
        targetType: 'job',
        targetId: 'job_1',
        actorId: 'usr_hr_1',
        createdAt: ts,
        previousState: 'draft',
        newState: 'published',
        correlationId: 'req_1',
      );
      expect(AuditEvent.fromJson(audit.toJson()), equals(audit));
    });
  });
}
