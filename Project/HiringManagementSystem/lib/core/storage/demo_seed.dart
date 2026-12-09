import 'dart:convert';

import 'package:drift/drift.dart';

import '../../shared/domain/assessment_models.dart';
import '../../shared/domain/proctoring_models.dart';
import '../../shared/domain/recruitment_models.dart';
import 'demo_database.dart';
import 'synthetic_pdf_builder.dart';

/// Deterministic synthetic demo dataset.
///
/// Uses fictional `@demo.invalid` / `example.invalid` records only — zero real PII.
abstract final class DemoSeed {
  static Future<void> seedIfEmpty(DemoDatabase db, DateTime nowUtc) async {
    final existing = await (db.select(
      db.demoMetaTable,
    )..where((t) => t.key.equals('seeded_v1'))).getSingleOrNull();
    if (existing != null) return;
    await seedFresh(db, nowUtc);
  }

  static Future<void> seedFresh(DemoDatabase db, DateTime nowUtc) async {
    final utc = nowUtc.toUtc();
    await db.transaction(() async {
      // 1. Monitoring policies
      final policies = <MonitoringPolicy>[
        const MonitoringPolicy(
          policyId: 'pol_standard_v1',
          version: 1,
          cameraRequired: true,
          micRequired: true,
          visionEnabled: true,
          vadEnabled: true,
        ),
        const MonitoringPolicy(
          policyId: 'pol_accommodated_v1',
          version: 1,
          cameraRequired: false,
          micRequired: false,
          visionEnabled: false,
          vadEnabled: false,
          disclosureSummary:
              'Standard secure-window and lifecycle checks only; camera and '
              'microphone monitoring are disabled under this policy.',
        ),
      ];
      for (final p in policies) {
        await db
            .into(db.monitoringPoliciesTable)
            .insertOnConflictUpdate(
              MonitoringPoliciesTableCompanion.insert(
                policyId: p.policyId,
                version: p.version,
                payloadJson: jsonEncode(p.toJson()),
              ),
            );
      }

      // 2. Jobs (2 published + 1 draft)
      final techJob = Job(
        jobId: 'job_demo_tech_01',
        organizationId: 'org_demo_01',
        organizationName: 'Northstar Labs (Demo)',
        title: 'Junior Software Engineer (Android)',
        description:
            'Join our mobile engineering team building reliable, offline-first '
            'Android recruitment and workflow tools with Flutter and Kotlin.',
        category: JobCategory.technical,
        requirements: const <JobRequirement>[
          JobRequirement(
            requirementId: 'req_flutter',
            label: 'Flutter & Dart',
            type: RequirementType.required,
            rubric:
                'Hands-on Flutter or mobile UI project with automated tests.',
            order: 1,
          ),
          JobRequirement(
            requirementId: 'req_sql',
            label: 'SQL & Relational Modeling',
            type: RequirementType.required,
            rubric: 'Experience writing relational schemas, joins, or SQLite.',
            order: 2,
          ),
          JobRequirement(
            requirementId: 'req_docker',
            label: 'Docker / Containers',
            type: RequirementType.preferred,
            rubric: 'Familiarity with containerized local dev environments.',
            order: 3,
          ),
        ],
        formFields: <JobFormField>[
          JobFormField(
            fieldId: 'grad_year',
            prompt: 'Expected or completed graduation year',
            type: FormFieldType.shortText,
            required: true,
          ),
          JobFormField(
            fieldId: 'work_mode',
            prompt: 'Preferred internship/role work arrangement',
            type: FormFieldType.singleSelect,
            required: true,
            options: const <String>['Hybrid', 'On-site', 'Remote'],
          ),
          JobFormField(
            fieldId: 'github_note',
            prompt:
                'Briefly describe one Android or software project you built',
            type: FormFieldType.longText,
            required: true,
          ),
          JobFormField(
            fieldId: 'availability',
            prompt: 'Available to start within 30 days?',
            type: FormFieldType.boolean,
            required: false,
          ),
        ],
        instructions:
            'Upload a readable PDF CV (max 10 MiB). All applications are reviewed '
            'by HR before exam invitations are issued.',
        applicationDeadlineUtc: utc.add(const Duration(days: 30)),
        status: JobStatus.published,
        version: 1,
        updatedAt: utc,
      );

      final bizJob = Job(
        jobId: 'job_demo_biz_01',
        organizationId: 'org_demo_01',
        organizationName: 'Northstar Labs (Demo)',
        title: 'Graduate Business Analyst',
        description:
            'Analyze product funnels, operational metrics, and financial models '
            'to guide cross-functional graduate initiatives.',
        category: JobCategory.business,
        requirements: const <JobRequirement>[
          JobRequirement(
            requirementId: 'req_modeling',
            label: 'Quantitative & Financial Modeling',
            type: RequirementType.required,
            rubric: 'Spreadsheet or analytical modeling coursework/project.',
            order: 1,
          ),
          JobRequirement(
            requirementId: 'req_sql_biz',
            label: 'SQL Reporting',
            type: RequirementType.preferred,
            rubric: 'Ability to query relational datasets for KPI reporting.',
            order: 2,
          ),
        ],
        formFields: <JobFormField>[
          JobFormField(
            fieldId: 'case_summary',
            prompt: 'Share one analytical problem you solved with data',
            type: FormFieldType.longText,
            required: true,
          ),
        ],
        instructions:
            'Attach your PDF resume. Business candidates take a structured '
            'aptitude and case-reasoning MCQ assessment after HR approval.',
        applicationDeadlineUtc: utc.add(const Duration(days: 21)),
        status: JobStatus.published,
        version: 1,
        updatedAt: utc,
      );

      final draftJob = Job(
        jobId: 'job_demo_draft_01',
        organizationId: 'org_demo_01',
        organizationName: 'Northstar Labs (Demo)',
        title: 'QA Automation Intern (Draft)',
        description: 'Draft role for automated Android integration testing and QA pipelines.',
        category: JobCategory.technical,
        requirements: const <JobRequirement>[
          JobRequirement(
            requirementId: 'req_testing',
            label: 'Automated Testing',
            type: RequirementType.required,
            rubric: 'Unit or UI test writing in Dart, Kotlin, or Python.',
            order: 1,
          ),
        ],
        applicationDeadlineUtc: utc.add(const Duration(days: 45)),
        status: JobStatus.draft,
        version: 1,
        updatedAt: utc,
      );

      for (final j in <Job>[techJob, bizJob, draftJob]) {
        await db
            .into(db.jobsTable)
            .insertOnConflictUpdate(
              JobsTableCompanion.insert(
                jobId: j.jobId,
                organizationId: j.organizationId,
                status: j.status.name,
                category: j.category.name,
                version: j.version,
                payloadJson: jsonEncode(j.toJson()),
                updatedAtUtc: j.updatedAt,
              ),
            );
      }

      // 3. Question bank (5 Technical + 5 Business fictional MCQ items)
      final questions = <QuestionDraft>[
        QuestionDraft(
          questionId: 'q_tech_01',
          category: AssessmentMode.technical,
          section: 'DSA',
          difficulty: QuestionDifficulty.easy,
          prompt: 'Which data structure processes items in First-In, First-Out (FIFO) order?',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: 'Stack'),
            QuestionOption(id: 'o2', text: 'Queue'),
            QuestionOption(id: 'o3', text: 'Binary Heap'),
            QuestionOption(id: 'o4', text: 'Hash Set'),
          ],
          correctOptionId: 'o2',
          pointsUnits: 100,
          penaltyUnits: 25,
          timeLimitMs: 45000,
        ),
        QuestionDraft(
          questionId: 'q_tech_02',
          category: AssessmentMode.technical,
          section: 'SQL',
          difficulty: QuestionDifficulty.medium,
          prompt: 'Which SQL clause filters grouped aggregate results after GROUP BY?',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: 'WHERE'),
            QuestionOption(id: 'o2', text: 'HAVING'),
            QuestionOption(id: 'o3', text: 'ORDER BY'),
            QuestionOption(id: 'o4', text: 'DISTINCT'),
          ],
          correctOptionId: 'o2',
          pointsUnits: 100,
          penaltyUnits: 25,
          timeLimitMs: 45000,
        ),
        QuestionDraft(
          questionId: 'q_tech_03',
          category: AssessmentMode.technical,
          section: 'Mobile Engineering',
          difficulty: QuestionDifficulty.medium,
          prompt: 'In Flutter, why should heavy image inference run off the main UI isolate/thread?',
          options: const <QuestionOption>[
            QuestionOption(
              id: 'o1',
              text: 'To prevent frame drops and keep touch input responsive',
            ),
            QuestionOption(
              id: 'o2',
              text: 'Because Dart does not support synchronous arithmetic',
            ),
            QuestionOption(
              id: 'o3',
              text: 'To bypass Android runtime permission prompts',
            ),
            QuestionOption(
              id: 'o4',
              text: 'Because widgets cannot read Riverpod providers',
            ),
          ],
          correctOptionId: 'o1',
          pointsUnits: 100,
          penaltyUnits: 25,
          timeLimitMs: 60000,
        ),
        QuestionDraft(
          questionId: 'q_tech_04',
          category: AssessmentMode.technical,
          section: 'Networking',
          difficulty: QuestionDifficulty.easy,
          prompt: 'Which HTTP status code indicates an optimistic concurrency or version conflict?',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: '200 OK'),
            QuestionOption(id: 'o2', text: '404 Not Found'),
            QuestionOption(id: 'o3', text: '409 Conflict'),
            QuestionOption(id: 'o4', text: '429 Too Many Requests'),
          ],
          correctOptionId: 'o3',
          pointsUnits: 100,
          penaltyUnits: 25,
          timeLimitMs: 45000,
        ),
        QuestionDraft(
          questionId: 'q_tech_05',
          category: AssessmentMode.technical,
          section: 'Security',
          difficulty: QuestionDifficulty.hard,
          prompt: 'Why must exam grading and answer keys reside outside the candidate client in connected mode?',
          options: const <QuestionOption>[
            QuestionOption(
              id: 'o1',
              text: 'Candidate BYOD devices are untrusted and inspectable',
            ),
            QuestionOption(
              id: 'o2',
              text: 'SQLite cannot store string columns on Android',
            ),
            QuestionOption(
              id: 'o3',
              text: 'Flutter cannot compare integers reliably',
            ),
            QuestionOption(
              id: 'o4',
              text: 'HTTPS blocks JSON responses over 1 KB',
            ),
          ],
          correctOptionId: 'o1',
          pointsUnits: 100,
          penaltyUnits: 25,
          timeLimitMs: 60000,
        ),
        QuestionDraft(
          questionId: 'q_biz_01',
          category: AssessmentMode.business,
          section: 'Quantitative Aptitude',
          difficulty: QuestionDifficulty.easy,
          prompt: 'A product increases monthly active users from 800 to 1,000. What is the percentage increase?',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: '20%'),
            QuestionOption(id: 'o2', text: '25%'),
            QuestionOption(id: 'o3', text: '18%'),
            QuestionOption(id: 'o4', text: '30%'),
          ],
          correctOptionId: 'o2',
          pointsUnits: 100,
          penaltyUnits: 0,
          timeLimitMs: 60000,
        ),
        QuestionDraft(
          questionId: 'q_biz_02',
          category: AssessmentMode.business,
          section: 'Finance',
          difficulty: QuestionDifficulty.medium,
          prompt: 'Gross margin is calculated as (Revenue - Cost of Goods Sold) divided by what?',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: 'Operating Expenses'),
            QuestionOption(id: 'o2', text: 'Revenue'),
            QuestionOption(id: 'o3', text: 'Net Income'),
            QuestionOption(id: 'o4', text: 'Total Assets'),
          ],
          correctOptionId: 'o2',
          pointsUnits: 100,
          penaltyUnits: 0,
          timeLimitMs: 60000,
        ),
        QuestionDraft(
          questionId: 'q_biz_03',
          category: AssessmentMode.business,
          section: 'Operations',
          difficulty: QuestionDifficulty.medium,
          prompt: 'In a hiring funnel, 200 applicants apply, 50 pass review, and 10 receive offers. What is the review-to-offer conversion rate?',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: '5%'),
            QuestionOption(id: 'o2', text: '10%'),
            QuestionOption(id: 'o3', text: '20%'),
            QuestionOption(id: 'o4', text: '25%'),
          ],
          correctOptionId: 'o3',
          pointsUnits: 100,
          penaltyUnits: 0,
          timeLimitMs: 60000,
        ),
        QuestionDraft(
          questionId: 'q_biz_04',
          category: AssessmentMode.business,
          section: 'Reasoning',
          difficulty: QuestionDifficulty.easy,
          prompt: 'Which metric best tracks whether new applicants finish submitting after starting an application form?',
          options: const <QuestionOption>[
            QuestionOption(id: 'o1', text: 'Application completion rate'),
            QuestionOption(id: 'o2', text: 'Server CPU temperature'),
            QuestionOption(id: 'o3', text: 'Total office headcount'),
            QuestionOption(id: 'o4', text: 'Annual payroll tax'),
          ],
          correctOptionId: 'o1',
          pointsUnits: 100,
          penaltyUnits: 0,
          timeLimitMs: 60000,
        ),
      ];

      for (final q in questions) {
        await db
            .into(db.questionsTable)
            .insertOnConflictUpdate(
              QuestionsTableCompanion.insert(
                questionId: q.questionId,
                category: q.category.name,
                payloadJson: jsonEncode(q.toJson()),
              ),
            );
      }

      // 4. Published Technical Assessment (v1) + Snapshot + Draft Business Assessment
      final techAssessment = Assessment(
        assessmentId: 'asm_demo_tech_01',
        jobId: 'job_demo_tech_01',
        version: 1,
        title: 'Android & Core CS Technical Screening',
        instructions:
            'Answer one question at a time. No backtracking is allowed. '
            'Each question has an individual timer and an overall 15-minute '
            'limit. Wrong answers deduct 0.25 points; unanswered items score 0.',
        mode: AssessmentMode.technical,
        publishedState: PublishState.published,
        durationMs: 15 * 60 * 1000,
        perQuestionTimerEnabled: true,
        defaultQuestionTimeMs: 45 * 1000,
        shuffleQuestions: true,
        shuffleOptions: true,
        passPercent: 60,
        proctoringPolicyId: 'pol_standard_v1',
        questionIds: const <String>[
          'q_tech_01',
          'q_tech_02',
          'q_tech_03',
          'q_tech_04',
          'q_tech_05',
        ],
        allowedResources: 'Closed book. No external devices or AI assistants.',
        accommodationNotes: 'Contact HR prior to starting for extra time or camera-exempt policy.',
        updatedAt: utc,
      );

      final bizAssessment = Assessment(
        assessmentId: 'asm_demo_biz_01',
        jobId: 'job_demo_biz_01',
        version: 1,
        title: 'Business Aptitude & Case Screening',
        instructions:
            'Sequential business MCQ assessment covering quantitative aptitude, '
            'finance, and operations. No negative marking.',
        mode: AssessmentMode.business,
        publishedState: PublishState.draft,
        durationMs: 20 * 60 * 1000,
        perQuestionTimerEnabled: false,
        defaultQuestionTimeMs: null,
        shuffleQuestions: true,
        shuffleOptions: true,
        passPercent: 60,
        proctoringPolicyId: 'pol_accommodated_v1',
        questionIds: const <String>[
          'q_biz_01',
          'q_biz_02',
          'q_biz_03',
          'q_biz_04',
        ],
        allowedResources: 'Basic scratch paper allowed.',
        updatedAt: utc,
      );

      for (final a in <Assessment>[techAssessment, bizAssessment]) {
        await db
            .into(db.assessmentsTable)
            .insertOnConflictUpdate(
              AssessmentsTableCompanion.insert(
                assessmentId: a.assessmentId,
                jobId: a.jobId,
                version: a.version,
                publishedState: a.publishedState.name,
                payloadJson: jsonEncode(a.toJson()),
              ),
            );
      }

      // Immutable published snapshot for asm_demo_tech_01 v1
      final techQuestions = questions
          .where((q) => techAssessment.questionIds.contains(q.questionId))
          .map((q) => q.toJson())
          .toList();
      await db
          .into(db.assessmentSnapshotsTable)
          .insertOnConflictUpdate(
            AssessmentSnapshotsTableCompanion.insert(
              assessmentId: techAssessment.assessmentId,
              version: techAssessment.version,
              assessmentJson: jsonEncode(techAssessment.toJson()),
              questionsJson: jsonEncode(techQuestions),
            ),
          );

      // 5. Existing synthetic applications for Maya Chen (usr_cand_02)
      //    - app_demo_01 on job_demo_tech_01: pendingReview with ready mock CV insight
      //    - app_demo_02 on job_demo_biz_01: pendingReview with failed CV extraction (manual review path!)
      final mayaPdfBytes = SyntheticPdfBuilder.buildPdf(
        SyntheticPdfBuilder.demoCandidateCvPages(
          candidateName: 'Maya Chen (Demo)',
          email: 'maya.chen@demo.invalid',
        ),
      );
      final mayaPdfMeta = SyntheticPdfBuilder.validatePdfBytes(mayaPdfBytes);

      final app1 = Application(
        applicationId: 'app_demo_01',
        jobId: 'job_demo_tech_01',
        jobVersion: 1,
        candidateId: 'usr_cand_02',
        candidateName: 'Maya Chen (Demo)',
        candidateEmail: 'maya.chen@demo.invalid',
        cvDocumentId: 'doc_demo_01',
        formResponses: const <String, String>{
          'grad_year': '2026',
          'work_mode': 'Hybrid',
          'github_note':
              'Built an offline campus tracker app in Flutter with SQLite.',
          'availability': 'true',
        },
        status: ApplicationStatus.pendingReview,
        submittedAt: utc.subtract(const Duration(hours: 6)),
        updatedAt: utc.subtract(const Duration(hours: 6)),
        version: 1,
      );

      final doc1 = CvDocument(
        documentId: 'doc_demo_01',
        applicationId: 'app_demo_01',
        filename: 'maya_chen_demo_cv.pdf',
        mimeType: 'application/pdf',
        sizeBytes: mayaPdfMeta.sizeBytes,
        sha256: mayaPdfMeta.sha256Hex,
        uploadState: UploadState.uploaded,
        processingState: CvProcessingState.ready,
        version: 1,
        pageCount: mayaPdfMeta.pageCount,
      );

      final ins1 = CvInsight(
        insightId: 'ins_demo_01',
        applicationId: 'app_demo_01',
        cvVersion: 1,
        requirementFindings: <RequirementFinding>[
          RequirementFinding(
            requirementId: 'req_flutter',
            requirementLabel: 'Flutter & Dart',
            status: FindingStatus.evidenced,
            explanation: 'Project section cites an Android Flutter app built with Riverpod and SQLite.',
            evidence: const <EvidenceReference>[
              EvidenceReference(
                documentId: 'doc_demo_01',
                cvVersion: 1,
                pageNumber: 1,
                excerpt: 'Built an Android Flutter application using Riverpod and SQLite.',
                section: 'Projects',
                extractionQuality: 'high',
              ),
            ],
          ),
          RequirementFinding(
            requirementId: 'req_sql',
            requirementLabel: 'SQL & Relational Modeling',
            status: FindingStatus.mentioned,
            explanation:
                'Skills section mentions SQLite schema design and SQL joins.',
            evidence: const <EvidenceReference>[
              EvidenceReference(
                documentId: 'doc_demo_01',
                cvVersion: 1,
                pageNumber: 2,
                excerpt: 'Databases: SQLite schema design and SQL joins',
                section: 'Technical Skills',
                extractionQuality: 'high',
              ),
            ],
          ),
          RequirementFinding(
            requirementId: 'req_docker',
            requirementLabel: 'Docker / Containers',
            status: FindingStatus.notFound,
            explanation:
                'No Docker or container experience located in submitted CV. '
                'Missing evidence is not proof of absence; verify if needed.',
            evidence: const <EvidenceReference>[],
          ),
        ],
        highlights: const <CvHighlight>[
          CvHighlight(
            title: 'Offline Campus Tracker (Flutter & Dart)',
            summary: 'Android mobile app using Riverpod and SQLite.',
            pageNumber: 1,
          ),
          CvHighlight(
            title: 'Classroom Inventory REST API (Python)',
            summary: 'Structured Python endpoints with unit test coverage.',
            pageNumber: 1,
          ),
        ],
        unknowns: const <String>[
          'Deployment workflow and team size not specified in CV.',
        ],
        generatedAt: utc.subtract(const Duration(hours: 5)),
        modelVersion: null,
        source: InsightSource.mock,
      );

      final app2 = Application(
        applicationId: 'app_demo_02',
        jobId: 'job_demo_biz_01',
        jobVersion: 1,
        candidateId: 'usr_cand_02',
        candidateName: 'Maya Chen (Demo)',
        candidateEmail: 'maya.chen@demo.invalid',
        cvDocumentId: 'doc_demo_02',
        formResponses: const <String, String>{
          'case_summary':
              'Modeled warehouse stockout rates across 12 retail locations.',
        },
        status: ApplicationStatus.pendingReview,
        submittedAt: utc.subtract(const Duration(hours: 3)),
        updatedAt: utc.subtract(const Duration(hours: 3)),
        version: 1,
      );

      final doc2 = CvDocument(
        documentId: 'doc_demo_02',
        applicationId: 'app_demo_02',
        filename: 'maya_chen_scanned_portfolio.pdf',
        mimeType: 'application/pdf',
        sizeBytes: mayaPdfMeta.sizeBytes,
        sha256: mayaPdfMeta.sha256Hex,
        uploadState: UploadState.uploaded,
        processingState: CvProcessingState.failed,
        version: 1,
        pageCount: 2,
      );

      for (final a in <Application>[app1, app2]) {
        await db
            .into(db.applicationsTable)
            .insertOnConflictUpdate(
              ApplicationsTableCompanion.insert(
                applicationId: a.applicationId,
                jobId: a.jobId,
                candidateId: a.candidateId,
                status: a.status.name,
                version: a.version,
                payloadJson: jsonEncode(a.toJson()),
                updatedAtUtc: a.updatedAt,
              ),
            );
      }

      for (final d in <CvDocument>[doc1, doc2]) {
        await db
            .into(db.cvDocumentsTable)
            .insertOnConflictUpdate(
              CvDocumentsTableCompanion.insert(
                documentId: d.documentId,
                applicationId: d.applicationId,
                version: d.version,
                processingState: d.processingState.name,
                payloadJson: jsonEncode(d.toJson()),
              ),
            );
      }

      await db
          .into(db.cvInsightsTable)
          .insertOnConflictUpdate(
            CvInsightsTableCompanion.insert(
              insightId: ins1.insightId,
              applicationId: ins1.applicationId,
              cvVersion: ins1.cvVersion,
              payloadJson: jsonEncode(ins1.toJson()),
            ),
          );

      // Seed welcome notification for demo candidate Sam Rivera
      final welcomeNotif = AppNotification(
        notificationId: 'not_demo_welcome',
        recipientId: 'usr_cand_01',
        type: 'system_demo',
        title: 'Demo workspace ready',
        message:
            'Explore open roles and submit a synthetic application to walk '
            'through the full HR review and timed MCQ assessment flow.',
        actionRoute: '/candidate/jobs',
        createdAt: utc,
        deliveryState: NotificationDeliveryState.simulated,
      );
      await db
          .into(db.notificationsTable)
          .insertOnConflictUpdate(
            NotificationsTableCompanion.insert(
              notificationId: welcomeNotif.notificationId,
              recipientId: welcomeNotif.recipientId,
              isOutbox: const Value(false),
              dedupKey: const Value('seed:welcome:usr_cand_01'),
              createdAtUtc: welcomeNotif.createdAt,
              payloadJson: jsonEncode(welcomeNotif.toJson()),
            ),
          );

      await db
          .into(db.demoMetaTable)
          .insertOnConflictUpdate(
            DemoMetaTableCompanion.insert(key: 'seeded_v1', value: 'true'),
          );
    });
  }
}
