import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';

import '../../app/config/app_config.dart';
import '../../features/assessments/domain/assessment_rules.dart';
import '../../features/recruitment/domain/recruitment_rules.dart';
import '../../shared/domain/assessment_models.dart';
import '../../shared/domain/auth_models.dart';
import '../../shared/domain/json_utils.dart';
import '../../shared/domain/proctoring_models.dart';
import '../../shared/domain/recruitment_models.dart';
import '../../shared/domain/repositories.dart';
import '../errors/failure.dart';
import '../errors/result.dart';
import '../ids/id_generator.dart';
import '../security/redaction.dart';
import '../time/clock.dart';
import 'demo_database.dart';
import 'demo_seed.dart';

/// Unified transactional local mock authority backed by Drift SQLite.
///
/// Shared seamlessly by Candidate and HR demo sessions. Enforces role/ownership
/// boundaries, optimistic concurrency, atomic uniqueness, idempotency, seeded
/// exam question ordering, server-style deadline checks, and exact integer grading.
/// Fails closed if invoked while [AppConfig.isConnected] is true.
class DemoAuthority
    implements
        RecruitmentRepository,
        AssessmentRepository,
        ExamRepository,
        NotificationRepository,
        InterviewRepository,
        IncidentRepository,
        DemoAdminPort {
  DemoAuthority({
    required this.db,
    required this.config,
    required this.clock,
    required this.ids,
  });

  final DemoDatabase db;
  final AppConfig config;
  final Clock clock;
  final IdGenerator ids;

  DemoFaultSettings _faultSettings = const DemoFaultSettings();
  bool _initialized = false;

  Future<void> _ensureReady() async {
    if (_initialized) return;
    await DemoSeed.seedIfEmpty(db, clock.nowUtc());
    _initialized = true;
  }

  AppFailure? _guardDemoMode({bool checkOffline = true}) {
    if (config.isConnected) {
      return const AppFailure(
        code: FailureCode.unsupported,
        message: 'Local mock authority is disabled in connected mode.',
      );
    }
    if (checkOffline && _faultSettings.simulateOffline) {
      return const AppFailure(
        code: FailureCode.network,
        message:
            'Offline mode simulated. Reconnect to sync changes with authority.',
      );
    }
    return null;
  }

  Future<String?> _readIdempotency(
    String actorId,
    String operation,
    String requestId,
  ) async {
    final row =
        await (db.select(db.idempotencyLedgerTable)..where(
              (t) =>
                  t.actorId.equals(actorId) &
                  t.operation.equals(operation) &
                  t.requestId.equals(requestId),
            ))
            .getSingleOrNull();
    return row?.responseJson;
  }

  Future<void> _writeIdempotency(
    String actorId,
    String operation,
    String requestId,
    Object payload,
  ) async {
    await db
        .into(db.idempotencyLedgerTable)
        .insertOnConflictUpdate(
          IdempotencyLedgerTableCompanion.insert(
            actorId: actorId,
            operation: operation,
            requestId: requestId,
            responseJson: jsonEncode(payload),
            createdAtUtc: clock.nowUtc(),
          ),
        );
  }

  Future<void> _writeAudit({
    required String action,
    required String targetType,
    required String targetId,
    required String actorId,
    String? previousState,
    String? newState,
    required String correlationId,
  }) async {
    final event = AuditEvent(
      auditId: ids.nextId('aud'),
      action: action,
      targetType: targetType,
      targetId: targetId,
      actorId: actorId,
      createdAt: clock.nowUtc(),
      previousState: previousState,
      newState: newState,
      correlationId: correlationId,
    );
    await db
        .into(db.auditEventsTable)
        .insert(
          AuditEventsTableCompanion.insert(
            auditId: event.auditId,
            targetType: event.targetType,
            targetId: event.targetId,
            createdAtUtc: event.createdAt,
            payloadJson: jsonEncode(event.toJson()),
          ),
        );
  }

  Future<void> _emitNotification({
    required String recipientId,
    required String type,
    required String title,
    required String message,
    String? relatedId,
    String? actionRoute,
    required String eventKey,
  }) async {
    final now = clock.nowUtc();
    final inbox = AppNotification(
      notificationId: ids.nextId('not'),
      recipientId: recipientId,
      type: type,
      title: title,
      message: message,
      relatedId: relatedId,
      actionRoute: actionRoute,
      createdAt: now,
      deliveryState: NotificationDeliveryState.simulated,
    );
    await db
        .into(db.notificationsTable)
        .insert(
          NotificationsTableCompanion.insert(
            notificationId: inbox.notificationId,
            recipientId: recipientId,
            isOutbox: const Value(false),
            dedupKey: Value('$eventKey:$recipientId:inapp:v1'),
            createdAtUtc: now,
            payloadJson: jsonEncode(inbox.toJson()),
          ),
          mode: InsertMode.insertOrIgnore,
        );

    final outbox = AppNotification(
      notificationId: ids.nextId('out'),
      recipientId: recipientId,
      type: type,
      title: '[Simulated Email] $title',
      message: message,
      relatedId: relatedId,
      actionRoute: actionRoute,
      createdAt: now,
      deliveryState: NotificationDeliveryState.simulated,
    );
    await db
        .into(db.notificationsTable)
        .insert(
          NotificationsTableCompanion.insert(
            notificationId: outbox.notificationId,
            recipientId: recipientId,
            isOutbox: const Value(true),
            dedupKey: Value('$eventKey:$recipientId:email:v1'),
            createdAtUtc: now,
            payloadJson: jsonEncode(outbox.toJson()),
          ),
          mode: InsertMode.insertOrIgnore,
        );
  }

  // ---------------------------------------------------------------------------
  // DemoAdminPort
  // ---------------------------------------------------------------------------

  @override
  DemoFaultSettings get faultSettings => _faultSettings;

  @override
  void updateFaultSettings(DemoFaultSettings settings) {
    _faultSettings = settings;
  }

  @override
  Future<void> resetDemoData({bool reseed = true}) async {
    if (config.isConnected) return;
    _faultSettings = const DemoFaultSettings();
    await db.clearAllTables();
    _initialized = false;
    if (reseed) {
      await DemoSeed.seedFresh(db, clock.nowUtc());
      _initialized = true;
    }
  }

  // ---------------------------------------------------------------------------
  // RecruitmentRepository
  // ---------------------------------------------------------------------------

  @override
  Future<Result<List<Job>>> listJobs(
    UserSession? session, {
    JobStatus? status,
    JobCategory? category,
    String? search,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<Job>>(err);
    await _ensureReady();

    final rows = await db.select(db.jobsTable).get();
    var jobs = rows
        .map((r) => Job.fromJson(expectJsonMap(jsonDecode(r.payloadJson))))
        .toList();

    // Candidates and anonymous public lookups only see published jobs (unless
    // explicitly filtering via HR role in the same org).
    if (session == null || session.role.isCandidate) {
      jobs = jobs.where((j) => j.status == JobStatus.published).toList();
    } else if (session.role.isHr) {
      jobs = jobs
          .where((j) => j.organizationId == session.organizationId)
          .toList();
    }

    if (status != null) {
      jobs = jobs.where((j) => j.status == status).toList();
    }
    if (category != null) {
      jobs = jobs.where((j) => j.category == category).toList();
    }
    if (search != null && search.trim().isNotEmpty) {
      final needle = search.trim().toLowerCase();
      jobs = jobs
          .where(
            (j) =>
                j.title.toLowerCase().contains(needle) ||
                j.description.toLowerCase().contains(needle),
          )
          .toList();
    }

    jobs.sort((a, b) {
      final cmp = b.updatedAt.compareTo(a.updatedAt);
      return cmp != 0 ? cmp : a.jobId.compareTo(b.jobId);
    });
    return Success<List<Job>>(jobs);
  }

  @override
  Future<Result<Job>> getJob(UserSession? session, String jobId) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Job>(err);
    await _ensureReady();

    final row = await (db.select(
      db.jobsTable,
    )..where((t) => t.jobId.equals(jobId))).getSingleOrNull();
    if (row == null) {
      return const Failure<Job>(
        AppFailure(code: FailureCode.notFound, message: 'Job not found.'),
      );
    }
    final job = Job.fromJson(expectJsonMap(jsonDecode(row.payloadJson)));
    if (session != null && session.role.isHr) {
      if (job.organizationId != session.organizationId) {
        return const Failure<Job>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'You do not have access to this organization job.',
          ),
        );
      }
      return Success<Job>(job);
    }
    if (job.status == JobStatus.draft) {
      return const Failure<Job>(
        AppFailure(
          code: FailureCode.notFound,
          message: 'Job is not publicly available.',
        ),
      );
    }
    return Success<Job>(job);
  }

  @override
  Future<Result<Job>> saveJobDraft(
    UserSession session,
    JobDraftInput input, {
    required String requestId,
    int? expectedVersion,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Job>(err);
    await _ensureReady();

    if (!session.role.isHr || !session.hasPermission('jobs:write')) {
      return const Failure<Job>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can create or edit jobs.',
        ),
      );
    }

    return db.transaction(() async {
      final existingReplay = await _readIdempotency(
        session.userId,
        'job.save',
        requestId,
      );
      if (existingReplay != null) {
        return Success<Job>(
          Job.fromJson(expectJsonMap(jsonDecode(existingReplay))),
        );
      }

      final now = clock.nowUtc();
      Job saved;
      if (input.jobId != null) {
        final row = await (db.select(
          db.jobsTable,
        )..where((t) => t.jobId.equals(input.jobId!))).getSingleOrNull();
        if (row == null) {
          return const Failure<Job>(
            AppFailure(code: FailureCode.notFound, message: 'Job not found.'),
          );
        }
        final current = Job.fromJson(
          expectJsonMap(jsonDecode(row.payloadJson)),
        );
        if (current.organizationId != session.organizationId) {
          return const Failure<Job>(
            AppFailure(
              code: FailureCode.forbidden,
              message: 'Cannot edit a job outside your organization.',
            ),
          );
        }
        if (current.status == JobStatus.closed) {
          return const Failure<Job>(
            AppFailure(
              code: FailureCode.conflict,
              message: 'Closed jobs cannot be modified.',
            ),
          );
        }
        if (expectedVersion != null && current.version != expectedVersion) {
          return const Failure<Job>(
            AppFailure(
              code: FailureCode.conflict,
              message: 'Job was updated elsewhere. Refresh and try again.',
            ),
          );
        }
        saved = current.copyWith(
          title: input.title.trim(),
          description: input.description.trim(),
          category: input.category,
          requirements: input.requirements,
          formFields: input.formFields,
          instructions: input.instructions?.trim(),
          applicationDeadlineUtc: input.applicationDeadlineUtc.toUtc(),
          version: current.version + 1,
          updatedAt: now,
        );
      } else {
        saved = Job(
          jobId: ids.nextId('job'),
          organizationId: session.organizationId ?? 'org_demo_01',
          organizationName: session.organizationName ?? 'Northstar Labs (Demo)',
          title: input.title.trim(),
          description: input.description.trim(),
          category: input.category,
          requirements: input.requirements,
          formFields: input.formFields,
          instructions: input.instructions?.trim(),
          applicationDeadlineUtc: input.applicationDeadlineUtc.toUtc(),
          status: JobStatus.draft,
          version: 1,
          updatedAt: now,
        );
      }

      await db
          .into(db.jobsTable)
          .insertOnConflictUpdate(
            JobsTableCompanion.insert(
              jobId: saved.jobId,
              organizationId: saved.organizationId,
              status: saved.status.name,
              category: saved.category.name,
              version: saved.version,
              payloadJson: jsonEncode(saved.toJson()),
              updatedAtUtc: saved.updatedAt,
            ),
          );
      await _writeAudit(
        action: 'job.save',
        targetType: 'job',
        targetId: saved.jobId,
        actorId: session.userId,
        newState: saved.status.name,
        correlationId: requestId,
      );
      await _writeIdempotency(
        session.userId,
        'job.save',
        requestId,
        saved.toJson(),
      );
      return Success<Job>(saved);
    });
  }

  @override
  Future<Result<Job>> publishJob(
    UserSession session,
    String jobId, {
    required int expectedVersion,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Job>(err);
    await _ensureReady();

    if (!session.role.isHr || !session.hasPermission('jobs:write')) {
      return const Failure<Job>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can publish jobs.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'job.publish',
        requestId,
      );
      if (replay != null) {
        return Success<Job>(Job.fromJson(expectJsonMap(jsonDecode(replay))));
      }

      final row = await (db.select(
        db.jobsTable,
      )..where((t) => t.jobId.equals(jobId))).getSingleOrNull();
      if (row == null) {
        return const Failure<Job>(
          AppFailure(code: FailureCode.notFound, message: 'Job not found.'),
        );
      }
      final current = Job.fromJson(expectJsonMap(jsonDecode(row.payloadJson)));
      if (current.organizationId != session.organizationId) {
        return const Failure<Job>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'Access denied for this organization job.',
          ),
        );
      }
      if (current.version != expectedVersion) {
        return const Failure<Job>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Job version is stale. Refresh and try again.',
          ),
        );
      }
      if (current.status != JobStatus.draft) {
        return const Failure<Job>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Only draft jobs can be published.',
          ),
        );
      }

      final fieldErrors = RecruitmentRules.validateJobForPublish(
        JobDraftInput(
          jobId: current.jobId,
          title: current.title,
          description: current.description,
          category: current.category,
          requirements: current.requirements,
          formFields: current.formFields,
          instructions: current.instructions,
          applicationDeadlineUtc: current.applicationDeadlineUtc,
        ),
        nowUtc: clock.nowUtc(),
      );
      if (fieldErrors.isNotEmpty) {
        return Failure<Job>(
          AppFailure(
            code: FailureCode.validation,
            message: 'Fix validation errors before publishing this job.',
            fieldErrors: fieldErrors,
          ),
        );
      }

      final published = current.copyWith(
        status: JobStatus.published,
        version: current.version + 1,
        updatedAt: clock.nowUtc(),
      );
      await db
          .into(db.jobsTable)
          .insertOnConflictUpdate(
            JobsTableCompanion.insert(
              jobId: published.jobId,
              organizationId: published.organizationId,
              status: published.status.name,
              category: published.category.name,
              version: published.version,
              payloadJson: jsonEncode(published.toJson()),
              updatedAtUtc: published.updatedAt,
            ),
          );
      await _writeAudit(
        action: 'job.publish',
        targetType: 'job',
        targetId: published.jobId,
        actorId: session.userId,
        previousState: 'draft',
        newState: 'published',
        correlationId: requestId,
      );
      await _writeIdempotency(
        session.userId,
        'job.publish',
        requestId,
        published.toJson(),
      );
      return Success<Job>(published);
    });
  }

  @override
  Future<Result<Job>> closeJob(
    UserSession session,
    String jobId, {
    required int expectedVersion,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Job>(err);
    await _ensureReady();

    if (!session.role.isHr || !session.hasPermission('jobs:write')) {
      return const Failure<Job>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can close jobs.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'job.close',
        requestId,
      );
      if (replay != null) {
        return Success<Job>(Job.fromJson(expectJsonMap(jsonDecode(replay))));
      }
      final row = await (db.select(
        db.jobsTable,
      )..where((t) => t.jobId.equals(jobId))).getSingleOrNull();
      if (row == null) {
        return const Failure<Job>(
          AppFailure(code: FailureCode.notFound, message: 'Job not found.'),
        );
      }
      final current = Job.fromJson(expectJsonMap(jsonDecode(row.payloadJson)));
      if (current.version != expectedVersion) {
        return const Failure<Job>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Job version is stale. Refresh and try again.',
          ),
        );
      }
      if (current.status == JobStatus.closed) {
        return Success<Job>(current);
      }

      final closed = current.copyWith(
        status: JobStatus.closed,
        version: current.version + 1,
        updatedAt: clock.nowUtc(),
      );
      await db
          .into(db.jobsTable)
          .insertOnConflictUpdate(
            JobsTableCompanion.insert(
              jobId: closed.jobId,
              organizationId: closed.organizationId,
              status: closed.status.name,
              category: closed.category.name,
              version: closed.version,
              payloadJson: jsonEncode(closed.toJson()),
              updatedAtUtc: closed.updatedAt,
            ),
          );
      await _writeAudit(
        action: 'job.close',
        targetType: 'job',
        targetId: closed.jobId,
        actorId: session.userId,
        previousState: current.status.name,
        newState: 'closed',
        correlationId: requestId,
      );
      await _writeIdempotency(
        session.userId,
        'job.close',
        requestId,
        closed.toJson(),
      );
      return Success<Job>(closed);
    });
  }

  @override
  Future<Result<ApplicationDraftInput?>> loadApplicationDraft(
    UserSession session,
    String jobId,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<ApplicationDraftInput?>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<ApplicationDraftInput?>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only candidates can access application drafts.',
        ),
      );
    }

    final row =
        await (db.select(db.applicationDraftsTable)..where(
              (t) =>
                  t.candidateId.equals(session.userId) & t.jobId.equals(jobId),
            ))
            .getSingleOrNull();
    if (row == null) return const Success<ApplicationDraftInput?>(null);
    final map = expectJsonMap(jsonDecode(row.payloadJson));
    return Success<ApplicationDraftInput?>(
      ApplicationDraftInput(
        jobId: jobId,
        formResponses: parseStringMap(map['formResponses']),
        cvFilename: map['cvFilename'] as String?,
        cvSizeBytes: (map['cvSizeBytes'] as num?)?.toInt(),
        cvSha256: map['cvSha256'] as String?,
        cvLocalPath: map['cvLocalPath'] as String?,
        cvPageCount: (map['cvPageCount'] as num?)?.toInt() ?? 1,
      ),
    );
  }

  @override
  Future<Result<void>> saveApplicationDraft(
    UserSession session,
    ApplicationDraftInput draft,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<void>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<void>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only candidates can save application drafts.',
        ),
      );
    }
    await db
        .into(db.applicationDraftsTable)
        .insertOnConflictUpdate(
          ApplicationDraftsTableCompanion.insert(
            candidateId: session.userId,
            jobId: draft.jobId,
            payloadJson: jsonEncode(<String, Object?>{
              'formResponses': draft.formResponses,
              'cvFilename': draft.cvFilename,
              'cvSizeBytes': draft.cvSizeBytes,
              'cvSha256': draft.cvSha256,
              'cvLocalPath': draft.cvLocalPath,
              'cvPageCount': draft.cvPageCount,
            }),
            updatedAtUtc: clock.nowUtc(),
          ),
        );
    return const Success<void>(null);
  }

  @override
  Future<Result<Application>> submitApplication(
    UserSession session,
    ApplicationDraftInput draft, {
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Application>(err);
    await _ensureReady();

    if (!session.role.isCandidate) {
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only candidates can submit applications.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'application.submit',
        requestId,
      );
      if (replay != null) {
        return Success<Application>(
          Application.fromJson(expectJsonMap(jsonDecode(replay))),
        );
      }

      final jobRow = await (db.select(
        db.jobsTable,
      )..where((t) => t.jobId.equals(draft.jobId))).getSingleOrNull();
      if (jobRow == null) {
        return const Failure<Application>(
          AppFailure(code: FailureCode.notFound, message: 'Job not found.'),
        );
      }
      final job = Job.fromJson(expectJsonMap(jsonDecode(jobRow.payloadJson)));
      if (job.status != JobStatus.published) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'This job is no longer accepting new applications.',
          ),
        );
      }
      final now = clock.nowUtc();
      if (!job.applicationDeadlineUtc.toUtc().isAfter(now)) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.expired,
            message: 'The application deadline for this role has passed.',
          ),
        );
      }

      final existingApp =
          await (db.select(db.applicationsTable)..where(
                (t) =>
                    t.jobId.equals(draft.jobId) &
                    t.candidateId.equals(session.userId),
              ))
              .getSingleOrNull();
      if (existingApp != null) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'You have already submitted an application for this job.',
          ),
        );
      }

      final fieldErrors = RecruitmentRules.validateApplicationResponses(
        job,
        draft.formResponses,
      );
      if (draft.cvFilename == null || draft.cvFilename!.trim().isEmpty) {
        fieldErrors['cv'] = 'Attach a readable PDF CV before submitting.';
      }
      if (fieldErrors.isNotEmpty) {
        return Failure<Application>(
          AppFailure(
            code: FailureCode.validation,
            message: 'Please complete all required application fields.',
            fieldErrors: fieldErrors,
          ),
        );
      }

      final appId = ids.nextId('app');
      final docId = ids.nextId('doc');
      final safeFilename = Redactor.sanitizeFilename(draft.cvFilename!);

      final cvDoc = CvDocument(
        documentId: docId,
        applicationId: appId,
        filename: safeFilename,
        mimeType: 'application/pdf',
        sizeBytes: draft.cvSizeBytes ?? 2048,
        sha256: draft.cvSha256,
        localPath: draft.cvLocalPath,
        uploadState: UploadState.uploaded,
        processingState: CvProcessingState.ready,
        version: 1,
        pageCount: draft.cvPageCount > 0 ? draft.cvPageCount : 1,
      );

      final application = Application(
        applicationId: appId,
        jobId: job.jobId,
        jobVersion: job.version,
        candidateId: session.userId,
        candidateName: session.displayName,
        candidateEmail: session.email,
        cvDocumentId: docId,
        formResponses: draft.formResponses,
        status: ApplicationStatus.pendingReview,
        submittedAt: now,
        updatedAt: now,
        version: 1,
      );

      final insight = _generateMockCvInsight(
        job: job,
        applicationId: appId,
        document: cvDoc,
        generatedAt: now,
      );

      await db
          .into(db.applicationsTable)
          .insert(
            ApplicationsTableCompanion.insert(
              applicationId: application.applicationId,
              jobId: application.jobId,
              candidateId: application.candidateId,
              status: application.status.name,
              version: application.version,
              payloadJson: jsonEncode(application.toJson()),
              updatedAtUtc: now,
            ),
          );

      await db
          .into(db.cvDocumentsTable)
          .insert(
            CvDocumentsTableCompanion.insert(
              documentId: cvDoc.documentId,
              applicationId: appId,
              version: cvDoc.version,
              processingState: cvDoc.processingState.name,
              payloadJson: jsonEncode(cvDoc.toJson()),
            ),
          );

      await db
          .into(db.cvInsightsTable)
          .insert(
            CvInsightsTableCompanion.insert(
              insightId: insight.insightId,
              applicationId: appId,
              cvVersion: insight.cvVersion,
              payloadJson: jsonEncode(insight.toJson()),
            ),
          );

      // Clear local draft on confirmed submission.
      await (db.delete(db.applicationDraftsTable)..where(
            (t) =>
                t.candidateId.equals(session.userId) &
                t.jobId.equals(job.jobId),
          ))
          .go();

      await _writeAudit(
        action: 'application.submit',
        targetType: 'application',
        targetId: appId,
        actorId: session.userId,
        previousState: 'draft',
        newState: 'pendingReview',
        correlationId: requestId,
      );
      await _emitNotification(
        recipientId: session.userId,
        type: 'application_submitted',
        title: 'Application received: ${job.title}',
        message:
            'Your synthetic application for ${job.title} has been received and '
            'is now pending HR review.',
        relatedId: appId,
        actionRoute: '/candidate/applications/$appId',
        eventKey: 'app_submit:$appId',
      );
      await _writeIdempotency(
        session.userId,
        'application.submit',
        requestId,
        application.toJson(),
      );
      return Success<Application>(application);
    });
  }

  CvInsight _generateMockCvInsight({
    required Job job,
    required String applicationId,
    required CvDocument document,
    required DateTime generatedAt,
  }) {
    final findings = <RequirementFinding>[];
    for (var i = 0; i < job.requirements.length; i++) {
      final req = job.requirements[i];
      if (i == 0) {
        findings.add(
          RequirementFinding(
            requirementId: req.requirementId,
            requirementLabel: req.label,
            status: FindingStatus.evidenced,
            explanation:
                'Mock extraction matched project description on page 1 for ${req.label}.',
            evidence: <EvidenceReference>[
              EvidenceReference(
                documentId: document.documentId,
                cvVersion: document.version,
                pageNumber: 1,
                excerpt: 'Built an Android Flutter application using Riverpod and SQLite.',
                section: 'Projects',
                extractionQuality: 'high',
              ),
            ],
          ),
        );
      } else if (i == 1) {
        findings.add(
          RequirementFinding(
            requirementId: req.requirementId,
            requirementLabel: req.label,
            status: FindingStatus.mentioned,
            explanation:
                'Mock extraction located skill mention on page ${document.pageCount > 1 ? 2 : 1}.',
            evidence: <EvidenceReference>[
              EvidenceReference(
                documentId: document.documentId,
                cvVersion: document.version,
                pageNumber: document.pageCount > 1 ? 2 : 1,
                excerpt: 'Databases: SQLite schema design and SQL joins',
                section: 'Technical Skills',
                extractionQuality: 'medium',
              ),
            ],
          ),
        );
      } else {
        findings.add(
          RequirementFinding(
            requirementId: req.requirementId,
            requirementLabel: req.label,
            status: FindingStatus.notFound,
            explanation:
                'No evidence for ${req.label} located in submitted CV. '
                'Missing evidence is not proof of absence; verify during review.',
            evidence: const <EvidenceReference>[],
          ),
        );
      }
    }

    return CvInsight(
      insightId: ids.nextId('ins'),
      applicationId: applicationId,
      cvVersion: document.version,
      requirementFindings: findings,
      highlights: const <CvHighlight>[
        CvHighlight(
          title: 'Offline Campus Tracker',
          summary: 'Flutter & SQLite project cited from synthetic CV.',
          pageNumber: 1,
        ),
      ],
      unknowns: const <String>[
        'Simulated mock evidence only — verify details against original PDF.',
      ],
      generatedAt: generatedAt,
      modelVersion: null,
      source: InsightSource.mock,
    );
  }

  @override
  Future<Result<Application>> submitClarification(
    UserSession session,
    String applicationId, {
    required Map<String, String> updatedResponses,
    CvDocument? replacementCv,
    required int expectedVersion,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Application>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only the applicant can submit clarifications.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'application.clarify',
        requestId,
      );
      if (replay != null) {
        return Success<Application>(
          Application.fromJson(expectJsonMap(jsonDecode(replay))),
        );
      }

      final row = await (db.select(
        db.applicationsTable,
      )..where((t) => t.applicationId.equals(applicationId))).getSingleOrNull();
      if (row == null) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Application not found.',
          ),
        );
      }
      final current = Application.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      if (current.candidateId != session.userId) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'You cannot modify another candidate application.',
          ),
        );
      }
      if (current.version != expectedVersion) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Application changed since you opened it. Refresh first.',
          ),
        );
      }
      if (current.status != ApplicationStatus.clarificationRequested) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Clarification is not currently requested for this item.',
          ),
        );
      }

      final now = clock.nowUtc();
      String? newDocId = current.cvDocumentId;
      if (replacementCv != null) {
        newDocId = replacementCv.documentId;
        await db
            .into(db.cvDocumentsTable)
            .insertOnConflictUpdate(
              CvDocumentsTableCompanion.insert(
                documentId: replacementCv.documentId,
                applicationId: applicationId,
                version: replacementCv.version,
                processingState: replacementCv.processingState.name,
                payloadJson: jsonEncode(replacementCv.toJson()),
              ),
            );
      }

      final merged = Map<String, String>.of(current.formResponses)
        ..addAll(updatedResponses);
      final updated = current.copyWith(
        formResponses: merged,
        cvDocumentId: newDocId,
        status: ApplicationStatus.pendingReview,
        clearClarificationPrompt: true,
        updatedAt: now,
        version: current.version + 1,
      );

      await db
          .into(db.applicationsTable)
          .insertOnConflictUpdate(
            ApplicationsTableCompanion.insert(
              applicationId: updated.applicationId,
              jobId: updated.jobId,
              candidateId: updated.candidateId,
              status: updated.status.name,
              version: updated.version,
              payloadJson: jsonEncode(updated.toJson()),
              updatedAtUtc: now,
            ),
          );
      await _writeAudit(
        action: 'application.clarification_submitted',
        targetType: 'application',
        targetId: applicationId,
        actorId: session.userId,
        previousState: 'clarificationRequested',
        newState: 'pendingReview',
        correlationId: requestId,
      );
      await _writeIdempotency(
        session.userId,
        'application.clarify',
        requestId,
        updated.toJson(),
      );
      return Success<Application>(updated);
    });
  }

  @override
  Future<Result<Application>> withdrawApplication(
    UserSession session,
    String applicationId, {
    required int expectedVersion,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Application>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only the applicant can withdraw an application.',
        ),
      );
    }

    return db.transaction(() async {
      final row = await (db.select(
        db.applicationsTable,
      )..where((t) => t.applicationId.equals(applicationId))).getSingleOrNull();
      if (row == null) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Application not found.',
          ),
        );
      }
      final current = Application.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      if (current.candidateId != session.userId) {
        return const Failure<Application>(
          AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
        );
      }
      if (current.version != expectedVersion) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Application version conflict. Refresh and retry.',
          ),
        );
      }
      if (!current.status.canCandidateWithdraw) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message:
                'This application cannot be withdrawn in its current state.',
          ),
        );
      }

      // Revoke any unused invitations atomically.
      final invRows = await (db.select(
        db.invitationsTable,
      )..where((t) => t.applicationId.equals(applicationId))).get();
      for (final invRow in invRows) {
        final inv = ExamInvitation.fromJson(
          expectJsonMap(jsonDecode(invRow.payloadJson)),
        );
        if (inv.status == InvitationStatus.issued) {
          final revoked = ExamInvitation(
            invitationId: inv.invitationId,
            applicationId: inv.applicationId,
            candidateId: inv.candidateId,
            assessmentId: inv.assessmentId,
            assessmentVersion: inv.assessmentVersion,
            opensAtUtc: inv.opensAtUtc,
            closesAtUtc: inv.closesAtUtc,
            allowedAttempts: inv.allowedAttempts,
            usedAttempts: inv.usedAttempts,
            status: InvitationStatus.revoked,
            policyAcknowledgedVersion: inv.policyAcknowledgedVersion,
            accommodationExtraTimeMs: inv.accommodationExtraTimeMs,
            monitoringExempt: inv.monitoringExempt,
          );
          await db
              .into(db.invitationsTable)
              .insertOnConflictUpdate(
                InvitationsTableCompanion.insert(
                  invitationId: revoked.invitationId,
                  applicationId: revoked.applicationId,
                  candidateId: revoked.candidateId,
                  assessmentId: revoked.assessmentId,
                  assessmentVersion: revoked.assessmentVersion,
                  status: revoked.status.name,
                  payloadJson: jsonEncode(revoked.toJson()),
                ),
              );
        }
      }

      final now = clock.nowUtc();
      final updated = current.copyWith(
        status: ApplicationStatus.withdrawn,
        updatedAt: now,
        version: current.version + 1,
      );
      await db
          .into(db.applicationsTable)
          .insertOnConflictUpdate(
            ApplicationsTableCompanion.insert(
              applicationId: updated.applicationId,
              jobId: updated.jobId,
              candidateId: updated.candidateId,
              status: updated.status.name,
              version: updated.version,
              payloadJson: jsonEncode(updated.toJson()),
              updatedAtUtc: now,
            ),
          );
      await _writeAudit(
        action: 'application.withdraw',
        targetType: 'application',
        targetId: applicationId,
        actorId: session.userId,
        previousState: current.status.name,
        newState: 'withdrawn',
        correlationId: requestId,
      );
      return Success<Application>(updated);
    });
  }

  @override
  Future<Result<List<Application>>> listApplications(
    UserSession session, {
    String? jobId,
    ApplicationStatus? status,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<Application>>(err);
    await _ensureReady();

    final rows = await db.select(db.applicationsTable).get();
    var apps = rows
        .map(
          (r) => Application.fromJson(expectJsonMap(jsonDecode(r.payloadJson))),
        )
        .toList();

    if (session.role.isCandidate) {
      apps = apps.where((a) => a.candidateId == session.userId).toList();
    } else if (session.role.isHr) {
      final orgJobIds =
          (await (db.select(db.jobsTable)..where(
                    (t) =>
                        t.organizationId.equals(session.organizationId ?? ''),
                  ))
                  .get())
              .map((j) => j.jobId)
              .toSet();
      apps = apps.where((a) => orgJobIds.contains(a.jobId)).toList();
    }

    if (jobId != null) {
      apps = apps.where((a) => a.jobId == jobId).toList();
    }
    if (status != null) {
      apps = apps.where((a) => a.status == status).toList();
    }
    apps.sort((a, b) {
      final cmp = b.updatedAt.compareTo(a.updatedAt);
      return cmp != 0 ? cmp : a.applicationId.compareTo(b.applicationId);
    });
    return Success<List<Application>>(apps);
  }

  @override
  Future<Result<Application>> getApplication(
    UserSession session,
    String applicationId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Application>(err);
    await _ensureReady();

    final row = await (db.select(
      db.applicationsTable,
    )..where((t) => t.applicationId.equals(applicationId))).getSingleOrNull();
    if (row == null) {
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.notFound,
          message: 'Application not found.',
        ),
      );
    }
    final app = Application.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    if (session.role.isCandidate && app.candidateId != session.userId) {
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'You do not have permission to view this application.',
        ),
      );
    }
    if (session.role.isHr) {
      final jobRow = await (db.select(
        db.jobsTable,
      )..where((t) => t.jobId.equals(app.jobId))).getSingleOrNull();
      if (jobRow == null || jobRow.organizationId != session.organizationId) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'Application belongs to another organization.',
          ),
        );
      }
    }
    return Success<Application>(app);
  }

  @override
  Future<Result<CvDocument?>> getCvDocument(
    UserSession session,
    String applicationId,
  ) async {
    final appRes = await getApplication(session, applicationId);
    if (appRes is Failure<Application>) {
      return Failure<CvDocument?>(appRes.failure);
    }
    final app = (appRes as Success<Application>).value;
    if (app.cvDocumentId == null) return const Success<CvDocument?>(null);
    final row = await (db.select(
      db.cvDocumentsTable,
    )..where((t) => t.documentId.equals(app.cvDocumentId!))).getSingleOrNull();
    if (row == null) return const Success<CvDocument?>(null);
    return Success<CvDocument?>(
      CvDocument.fromJson(expectJsonMap(jsonDecode(row.payloadJson))),
    );
  }

  @override
  Future<Result<CvInsight?>> getCvInsight(
    UserSession session,
    String applicationId,
  ) async {
    if (!session.role.isHr) {
      return const Failure<CvInsight?>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'CV review insights are visible to authorized HR only.',
        ),
      );
    }
    final appRes = await getApplication(session, applicationId);
    if (appRes is Failure<Application>) {
      return Failure<CvInsight?>(appRes.failure);
    }
    final rows = await (db.select(
      db.cvInsightsTable,
    )..where((t) => t.applicationId.equals(applicationId))).get();
    if (rows.isEmpty) return const Success<CvInsight?>(null);
    rows.sort((a, b) => b.cvVersion.compareTo(a.cvVersion));
    return Success<CvInsight?>(
      CvInsight.fromJson(expectJsonMap(jsonDecode(rows.first.payloadJson))),
    );
  }

  @override
  Future<Result<List<RecruitmentDecision>>> listDecisions(
    UserSession session,
    String applicationId,
  ) async {
    final appRes = await getApplication(session, applicationId);
    if (appRes is Failure<Application>) {
      return Failure<List<RecruitmentDecision>>(appRes.failure);
    }
    final rows = await (db.select(
      db.decisionsTable,
    )..where((t) => t.applicationId.equals(applicationId))).get();
    rows.sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
    final decisions = rows.map((r) {
      final d = RecruitmentDecision.fromJson(
        expectJsonMap(jsonDecode(r.payloadJson)),
      );
      return session.role.isCandidate ? d.redactedForCandidate() : d;
    }).toList();
    return Success<List<RecruitmentDecision>>(decisions);
  }

  @override
  Future<Result<Application>> decide(
    UserSession session,
    String applicationId,
    DecisionInput input, {
    required int expectedVersion,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Application>(err);
    await _ensureReady();

    if (!session.role.isHr || !session.hasPermission('applications:review')) {
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR reviewers can record decisions.',
        ),
      );
    }
    if (input.reasonCode == DecisionReasonCode.other &&
        (input.reasonDetail == null || input.reasonDetail!.trim().isEmpty)) {
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Provide a written explanation when selecting reason Other.',
          fieldErrors: <String, String>{
            'reasonDetail': 'Explanation required.',
          },
        ),
      );
    }
    if (_faultSettings.simulateVersionConflictOnce) {
      _faultSettings = _faultSettings.copyWith(
        simulateVersionConflictOnce: false,
      );
      return const Failure<Application>(
        AppFailure(
          code: FailureCode.conflict,
          message: 'Simulated version conflict: application was modified by another reviewer.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'application.decide',
        requestId,
      );
      if (replay != null) {
        return Success<Application>(
          Application.fromJson(expectJsonMap(jsonDecode(replay))),
        );
      }

      final row = await (db.select(
        db.applicationsTable,
      )..where((t) => t.applicationId.equals(applicationId))).getSingleOrNull();
      if (row == null) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Application not found.',
          ),
        );
      }
      final current = Application.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      if (current.version != expectedVersion) {
        return const Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Application changed before your decision was saved. Refresh and review again.',
          ),
        );
      }

      final nextStatus = RecruitmentRules.nextStatusForDecision(
        current: current.status,
        action: input.action,
      );
      if (nextStatus == null) {
        return Failure<Application>(
          AppFailure(
            code: FailureCode.conflict,
            message:
                'Cannot perform ${input.action.name} while status is ${current.status.name}.',
          ),
        );
      }

      // Check CV extraction failure/pending fallback rule (project.md / recruitment.md).
      if (input.action == DecisionAction.approve &&
          current.cvDocumentId != null) {
        final cvRow =
            await (db.select(db.cvDocumentsTable)
                  ..where((t) => t.documentId.equals(current.cvDocumentId!)))
                .getSingleOrNull();
        if (cvRow != null &&
            cvRow.processingState != CvProcessingState.ready.name &&
            !input.manualOriginalCvReviewed) {
          return const Failure<Application>(
            AppFailure(
              code: FailureCode.validation,
              message:
                  'CV extraction is pending or failed. Confirm that you '
                  'reviewed the original PDF before approving.',
              fieldErrors: <String, String>{
                'manualOriginalCvReviewed':
                    'Confirm manual review of the original PDF.',
              },
            ),
          );
        }
      }

      final now = clock.nowUtc();
      final decision = RecruitmentDecision(
        decisionId: ids.nextId('dec'),
        applicationId: applicationId,
        actorId: session.userId,
        action: input.action,
        reasonCode: input.reasonCode,
        reasonDetail: input.reasonDetail?.trim(),
        privateNote: input.privateNote?.trim(),
        candidateMessage: input.candidateMessage?.trim(),
        manualOriginalCvReviewed: input.manualOriginalCvReviewed,
        createdAt: now,
      );
      await db
          .into(db.decisionsTable)
          .insert(
            DecisionsTableCompanion.insert(
              decisionId: decision.decisionId,
              applicationId: applicationId,
              createdAtUtc: now,
              payloadJson: jsonEncode(decision.toJson()),
            ),
          );

      final updated = current.copyWith(
        status: nextStatus,
        clarificationPrompt: input.action == DecisionAction.requestClarification
            ? (input.candidateMessage?.trim().isNotEmpty == true
                  ? input.candidateMessage!.trim()
                  : 'HR requested additional clarification on your application.')
            : null,
        clearClarificationPrompt:
            input.action != DecisionAction.requestClarification,
        updatedAt: now,
        version: current.version + 1,
      );

      await db
          .into(db.applicationsTable)
          .insertOnConflictUpdate(
            ApplicationsTableCompanion.insert(
              applicationId: updated.applicationId,
              jobId: updated.jobId,
              candidateId: updated.candidateId,
              status: updated.status.name,
              version: updated.version,
              payloadJson: jsonEncode(updated.toJson()),
              updatedAtUtc: now,
            ),
          );

      await _writeAudit(
        action: 'application.decision.${input.action.name}',
        targetType: 'application',
        targetId: applicationId,
        actorId: session.userId,
        previousState: current.status.name,
        newState: updated.status.name,
        correlationId: requestId,
      );

      final defaultMsg = switch (input.action) {
        DecisionAction.approve => 'Your application was approved by HR. Watch for your assessment invitation.',
        DecisionAction.requestClarification =>
          updated.clarificationPrompt ?? 'HR requested clarification.',
        DecisionAction.decline => 'Thank you for applying. HR decided not to move forward at this stage.',
        DecisionAction.shortlistForInterview =>
          'You have been shortlisted for an interview!',
        DecisionAction.markSelected =>
          'Congratulations — HR recorded your status as selected.',
        DecisionAction.markNotSelected =>
          'HR updated your final status to not selected.',
      };
      await _emitNotification(
        recipientId: updated.candidateId,
        type: 'decision_${input.action.name}',
        title: 'Application update: ${updated.status.name}',
        message: input.candidateMessage?.trim().isNotEmpty == true
            ? input.candidateMessage!.trim()
            : defaultMsg,
        relatedId: applicationId,
        actionRoute: '/candidate/applications/$applicationId',
        eventKey: 'decision:${decision.decisionId}',
      );

      await _writeIdempotency(
        session.userId,
        'application.decide',
        requestId,
        updated.toJson(),
      );
      return Success<Application>(updated);
    });
  }

  @override
  Future<Result<List<AuditEvent>>> listAuditEvents(UserSession session) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<AuditEvent>>(err);
    await _ensureReady();
    if (!session.role.isHr) {
      return const Failure<List<AuditEvent>>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Audit trail is visible to authorized HR only.',
        ),
      );
    }
    final rows = await db.select(db.auditEventsTable).get();
    rows.sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
    return Success<List<AuditEvent>>(
      rows
          .map(
            (r) =>
                AuditEvent.fromJson(expectJsonMap(jsonDecode(r.payloadJson))),
          )
          .toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // AssessmentRepository
  // ---------------------------------------------------------------------------

  @override
  Future<Result<List<QuestionDraft>>> listQuestions(
    UserSession session, {
    AssessmentMode? category,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<QuestionDraft>>(err);
    await _ensureReady();
    if (!session.role.isHr) {
      return const Failure<List<QuestionDraft>>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Question bank and answer keys are HR-only.',
        ),
      );
    }
    final rows = await db.select(db.questionsTable).get();
    var list = rows
        .map(
          (r) =>
              QuestionDraft.fromJson(expectJsonMap(jsonDecode(r.payloadJson))),
        )
        .toList();
    if (category != null) {
      list = list.where((q) => q.category == category).toList();
    }
    list.sort((a, b) => a.questionId.compareTo(b.questionId));
    return Success<List<QuestionDraft>>(list);
  }

  @override
  Future<Result<QuestionDraft>> saveQuestion(
    UserSession session,
    QuestionDraft question, {
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<QuestionDraft>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('assessments:write')) {
      return const Failure<QuestionDraft>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can manage questions.',
        ),
      );
    }
    final errors = AssessmentRules.validateQuestion(question);
    if (errors.isNotEmpty) {
      return Failure<QuestionDraft>(
        AppFailure(
          code: FailureCode.validation,
          message: errors.values.first,
          fieldErrors: errors,
        ),
      );
    }
    final id = question.questionId.isEmpty
        ? ids.nextId('q')
        : question.questionId;
    final saved = QuestionDraft(
      questionId: id,
      category: question.category,
      section: question.section.trim(),
      difficulty: question.difficulty,
      prompt: question.prompt.trim(),
      options: question.options,
      correctOptionId: question.correctOptionId,
      pointsUnits: question.pointsUnits,
      penaltyUnits: question.penaltyUnits,
      timeLimitMs: question.timeLimitMs,
      version: question.version,
    );
    await db
        .into(db.questionsTable)
        .insertOnConflictUpdate(
          QuestionsTableCompanion.insert(
            questionId: saved.questionId,
            category: saved.category.name,
            payloadJson: jsonEncode(saved.toJson()),
          ),
        );
    return Success<QuestionDraft>(saved);
  }

  @override
  Future<Result<void>> deleteQuestion(
    UserSession session,
    String questionId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<void>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('assessments:write')) {
      return const Failure<void>(
        AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
      );
    }
    await (db.delete(
      db.questionsTable,
    )..where((t) => t.questionId.equals(questionId))).go();
    return const Success<void>(null);
  }

  @override
  Future<Result<List<Assessment>>> listAssessments(
    UserSession session, {
    String? jobId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<Assessment>>(err);
    await _ensureReady();
    if (!session.role.isHr) {
      return const Failure<List<Assessment>>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Assessment list is HR-only.',
        ),
      );
    }
    final rows = await db.select(db.assessmentsTable).get();
    var list = rows
        .map(
          (r) => Assessment.fromJson(expectJsonMap(jsonDecode(r.payloadJson))),
        )
        .toList();
    if (jobId != null) {
      list = list.where((a) => a.jobId == jobId).toList();
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return Success<List<Assessment>>(list);
  }

  @override
  Future<Result<Assessment>> getAssessment(
    UserSession session,
    String assessmentId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Assessment>(err);
    await _ensureReady();

    final row = await (db.select(
      db.assessmentsTable,
    )..where((t) => t.assessmentId.equals(assessmentId))).getSingleOrNull();
    if (row == null) {
      return const Failure<Assessment>(
        AppFailure(
          code: FailureCode.notFound,
          message: 'Assessment not found.',
        ),
      );
    }
    final asm = Assessment.fromJson(expectJsonMap(jsonDecode(row.payloadJson)));
    if (session.role.isCandidate) {
      // Candidate can only inspect metadata of an assessment they are invited to.
      final inv =
          await (db.select(db.invitationsTable)..where(
                (t) =>
                    t.candidateId.equals(session.userId) &
                    t.assessmentId.equals(assessmentId),
              ))
              .get();
      if (inv.isEmpty) {
        return const Failure<Assessment>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'You are not invited to this assessment.',
          ),
        );
      }
    }
    return Success<Assessment>(asm);
  }

  @override
  Future<Result<Assessment>> saveAssessmentDraft(
    UserSession session,
    Assessment draft, {
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Assessment>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('assessments:write')) {
      return const Failure<Assessment>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can configure assessments.',
        ),
      );
    }

    return db.transaction(() async {
      final existingRow =
          await (db.select(db.assessmentsTable)
                ..where((t) => t.assessmentId.equals(draft.assessmentId)))
              .getSingleOrNull();
      final now = clock.nowUtc();
      Assessment toSave;
      if (existingRow == null) {
        final id = draft.assessmentId.isEmpty
            ? ids.nextId('asm')
            : draft.assessmentId;
        toSave = Assessment(
          assessmentId: id,
          jobId: draft.jobId,
          version: 1,
          title: draft.title.trim(),
          instructions: draft.instructions.trim(),
          mode: draft.mode,
          publishedState: PublishState.draft,
          durationMs: draft.durationMs,
          perQuestionTimerEnabled: draft.perQuestionTimerEnabled,
          defaultQuestionTimeMs: draft.defaultQuestionTimeMs,
          shuffleQuestions: draft.shuffleQuestions,
          shuffleOptions: draft.shuffleOptions,
          passPercent: draft.passPercent,
          proctoringPolicyId: draft.proctoringPolicyId,
          questionIds: draft.questionIds,
          allowedResources: draft.allowedResources,
          accommodationNotes: draft.accommodationNotes,
          updatedAt: now,
        );
      } else {
        final current = Assessment.fromJson(
          expectJsonMap(jsonDecode(existingRow.payloadJson)),
        );
        // Editing a published assessment bumps version into a new draft revision
        // while keeping previous published snapshots immutable!
        final nextVersion = current.publishedState == PublishState.published
            ? current.version + 1
            : current.version;
        toSave = draft.copyWith(
          version: nextVersion,
          publishedState: PublishState.draft,
          updatedAt: now,
        );
      }

      await db
          .into(db.assessmentsTable)
          .insertOnConflictUpdate(
            AssessmentsTableCompanion.insert(
              assessmentId: toSave.assessmentId,
              jobId: toSave.jobId,
              version: toSave.version,
              publishedState: toSave.publishedState.name,
              payloadJson: jsonEncode(toSave.toJson()),
            ),
          );
      return Success<Assessment>(toSave);
    });
  }

  @override
  Future<Result<Assessment>> publishAssessment(
    UserSession session,
    String assessmentId, {
    required int expectedVersion,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<Assessment>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('assessments:write')) {
      return const Failure<Assessment>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can publish assessments.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'assessment.publish',
        requestId,
      );
      if (replay != null) {
        return Success<Assessment>(
          Assessment.fromJson(expectJsonMap(jsonDecode(replay))),
        );
      }

      final row = await (db.select(
        db.assessmentsTable,
      )..where((t) => t.assessmentId.equals(assessmentId))).getSingleOrNull();
      if (row == null) {
        return const Failure<Assessment>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Assessment not found.',
          ),
        );
      }
      final current = Assessment.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      if (current.version != expectedVersion) {
        return const Failure<Assessment>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Assessment version changed. Refresh and try again.',
          ),
        );
      }

      final jobRow = await (db.select(
        db.jobsTable,
      )..where((t) => t.jobId.equals(current.jobId))).getSingleOrNull();
      if (jobRow == null || jobRow.status != JobStatus.published.name) {
        return const Failure<Assessment>(
          AppFailure(
            code: FailureCode.validation,
            message: 'Assessment must be linked to a published job.',
          ),
        );
      }

      final qRows = await db.select(db.questionsTable).get();
      final bankById = <String, QuestionDraft>{};
      for (final qr in qRows) {
        final q = QuestionDraft.fromJson(
          expectJsonMap(jsonDecode(qr.payloadJson)),
        );
        bankById[q.questionId] = q;
      }

      final validation = AssessmentRules.validateAssessmentForPublish(
        current,
        bankById,
      );
      if (validation.errors.isNotEmpty) {
        return Failure<Assessment>(
          AppFailure(
            code: FailureCode.validation,
            message: validation.errors.values.first,
            fieldErrors: validation.errors,
          ),
        );
      }

      final published = current.copyWith(
        publishedState: PublishState.published,
        updatedAt: clock.nowUtc(),
      );
      final pinnedQuestions = published.questionIds
          .map((id) => bankById[id]!.toJson())
          .toList();

      await db
          .into(db.assessmentsTable)
          .insertOnConflictUpdate(
            AssessmentsTableCompanion.insert(
              assessmentId: published.assessmentId,
              jobId: published.jobId,
              version: published.version,
              publishedState: published.publishedState.name,
              payloadJson: jsonEncode(published.toJson()),
            ),
          );
      await db
          .into(db.assessmentSnapshotsTable)
          .insertOnConflictUpdate(
            AssessmentSnapshotsTableCompanion.insert(
              assessmentId: published.assessmentId,
              version: published.version,
              assessmentJson: jsonEncode(published.toJson()),
              questionsJson: jsonEncode(pinnedQuestions),
            ),
          );

      await _writeAudit(
        action: 'assessment.publish',
        targetType: 'assessment',
        targetId: published.assessmentId,
        actorId: session.userId,
        previousState: 'draft',
        newState: 'published_v${published.version}',
        correlationId: requestId,
      );
      await _writeIdempotency(
        session.userId,
        'assessment.publish',
        requestId,
        published.toJson(),
      );
      return Success<Assessment>(published);
    });
  }

  @override
  Future<Result<MonitoringPolicy>> getMonitoringPolicy(String policyId) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<MonitoringPolicy>(err);
    await _ensureReady();
    final row = await (db.select(
      db.monitoringPoliciesTable,
    )..where((t) => t.policyId.equals(policyId))).getSingleOrNull();
    if (row == null) {
      return const Failure<MonitoringPolicy>(
        AppFailure(
          code: FailureCode.notFound,
          message: 'Monitoring policy not found.',
        ),
      );
    }
    return Success<MonitoringPolicy>(
      MonitoringPolicy.fromJson(expectJsonMap(jsonDecode(row.payloadJson))),
    );
  }

  @override
  Future<Result<ExamInvitation>> issueInvitation(
    UserSession session, {
    required String applicationId,
    required String assessmentId,
    required DateTime opensAtUtc,
    required DateTime closesAtUtc,
    int allowedAttempts = 1,
    int accommodationExtraTimeMs = 0,
    bool monitoringExempt = false,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<ExamInvitation>(err);
    await _ensureReady();

    if (!session.role.isHr || !session.hasPermission('assessments:write')) {
      return const Failure<ExamInvitation>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can issue invitations.',
        ),
      );
    }
    if (!closesAtUtc.toUtc().isAfter(opensAtUtc.toUtc())) {
      return const Failure<ExamInvitation>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Invitation closing time must be after opening time.',
        ),
      );
    }
    if (allowedAttempts < 1 || allowedAttempts > 3) {
      return const Failure<ExamInvitation>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Allowed attempts must be between 1 and 3.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'invitation.issue',
        requestId,
      );
      if (replay != null) {
        return Success<ExamInvitation>(
          ExamInvitation.fromJson(expectJsonMap(jsonDecode(replay))),
        );
      }

      final appRow = await (db.select(
        db.applicationsTable,
      )..where((t) => t.applicationId.equals(applicationId))).getSingleOrNull();
      if (appRow == null) {
        return const Failure<ExamInvitation>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Application not found.',
          ),
        );
      }
      final app = Application.fromJson(
        expectJsonMap(jsonDecode(appRow.payloadJson)),
      );
      if (app.status != ApplicationStatus.approved) {
        return const Failure<ExamInvitation>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Candidate must be approved by HR before issuing an assessment invitation.',
          ),
        );
      }

      // Prevent duplicate active/issued invitations for same application.
      final existingInvs = await (db.select(
        db.invitationsTable,
      )..where((t) => t.applicationId.equals(applicationId))).get();
      for (final e in existingInvs) {
        if (e.status == InvitationStatus.issued.name ||
            e.status == InvitationStatus.active.name) {
          return const Failure<ExamInvitation>(
            AppFailure(
              code: FailureCode.conflict,
              message: 'An active assessment invitation already exists for this application.',
            ),
          );
        }
      }

      // Resolve latest immutable published snapshot for assessmentId.
      final snapshots = await (db.select(
        db.assessmentSnapshotsTable,
      )..where((t) => t.assessmentId.equals(assessmentId))).get();
      if (snapshots.isEmpty) {
        return const Failure<ExamInvitation>(
          AppFailure(
            code: FailureCode.validation,
            message: 'Publish the assessment before issuing invitations.',
          ),
        );
      }
      snapshots.sort((a, b) => b.version.compareTo(a.version));
      final latestSnapshot = snapshots.first;

      final invitation = ExamInvitation(
        invitationId: ids.nextId('inv'),
        applicationId: app.applicationId,
        candidateId: app.candidateId,
        assessmentId: latestSnapshot.assessmentId,
        assessmentVersion: latestSnapshot.version,
        opensAtUtc: opensAtUtc.toUtc(),
        closesAtUtc: closesAtUtc.toUtc(),
        allowedAttempts: allowedAttempts,
        usedAttempts: 0,
        status: InvitationStatus.issued,
        accommodationExtraTimeMs: accommodationExtraTimeMs,
        monitoringExempt: monitoringExempt,
      );

      await db
          .into(db.invitationsTable)
          .insert(
            InvitationsTableCompanion.insert(
              invitationId: invitation.invitationId,
              applicationId: invitation.applicationId,
              candidateId: invitation.candidateId,
              assessmentId: invitation.assessmentId,
              assessmentVersion: invitation.assessmentVersion,
              status: invitation.status.name,
              payloadJson: jsonEncode(invitation.toJson()),
            ),
          );

      final updatedApp = app.copyWith(
        status: ApplicationStatus.examInvited,
        updatedAt: clock.nowUtc(),
        version: app.version + 1,
      );
      await db
          .into(db.applicationsTable)
          .insertOnConflictUpdate(
            ApplicationsTableCompanion.insert(
              applicationId: updatedApp.applicationId,
              jobId: updatedApp.jobId,
              candidateId: updatedApp.candidateId,
              status: updatedApp.status.name,
              version: updatedApp.version,
              payloadJson: jsonEncode(updatedApp.toJson()),
              updatedAtUtc: updatedApp.updatedAt,
            ),
          );

      await _writeAudit(
        action: 'invitation.issue',
        targetType: 'invitation',
        targetId: invitation.invitationId,
        actorId: session.userId,
        previousState: 'approved',
        newState: 'examInvited',
        correlationId: requestId,
      );
      await _emitNotification(
        recipientId: app.candidateId,
        type: 'exam_invited',
        title: 'Assessment invitation ready',
        message:
            'You are invited to complete your timed MCQ assessment before '
            '${closesAtUtc.toUtc().toIso8601String()}.',
        relatedId: invitation.invitationId,
        actionRoute: '/exam/${invitation.invitationId}/instructions',
        eventKey: 'inv_issue:${invitation.invitationId}',
      );
      await _writeIdempotency(
        session.userId,
        'invitation.issue',
        requestId,
        invitation.toJson(),
      );
      return Success<ExamInvitation>(invitation);
    });
  }

  @override
  Future<Result<List<ExamInvitation>>> listInvitations(
    UserSession session, {
    String? assessmentId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<ExamInvitation>>(err);
    await _ensureReady();

    final rows = await db.select(db.invitationsTable).get();
    final now = clock.nowUtc();
    var list = rows.map((r) {
      var inv = ExamInvitation.fromJson(
        expectJsonMap(jsonDecode(r.payloadJson)),
      );
      if (inv.status == InvitationStatus.issued &&
          !inv.closesAtUtc.toUtc().isAfter(now)) {
        inv = ExamInvitation(
          invitationId: inv.invitationId,
          applicationId: inv.applicationId,
          candidateId: inv.candidateId,
          assessmentId: inv.assessmentId,
          assessmentVersion: inv.assessmentVersion,
          opensAtUtc: inv.opensAtUtc,
          closesAtUtc: inv.closesAtUtc,
          allowedAttempts: inv.allowedAttempts,
          usedAttempts: inv.usedAttempts,
          status: InvitationStatus.expired,
          policyAcknowledgedVersion: inv.policyAcknowledgedVersion,
          accommodationExtraTimeMs: inv.accommodationExtraTimeMs,
          monitoringExempt: inv.monitoringExempt,
        );
      }
      return inv;
    }).toList();

    if (session.role.isCandidate) {
      list = list.where((i) => i.candidateId == session.userId).toList();
    }
    if (assessmentId != null) {
      list = list.where((i) => i.assessmentId == assessmentId).toList();
    }
    return Success<List<ExamInvitation>>(list);
  }

  @override
  Future<Result<ExamInvitation>> getInvitation(
    UserSession session,
    String invitationId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<ExamInvitation>(err);
    await _ensureReady();

    final row = await (db.select(
      db.invitationsTable,
    )..where((t) => t.invitationId.equals(invitationId))).getSingleOrNull();
    if (row == null) {
      return const Failure<ExamInvitation>(
        AppFailure(
          code: FailureCode.notFound,
          message: 'Assessment invitation not found.',
        ),
      );
    }
    var inv = ExamInvitation.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    if (session.role.isCandidate && inv.candidateId != session.userId) {
      return const Failure<ExamInvitation>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'You do not have access to this invitation.',
        ),
      );
    }
    if (inv.status == InvitationStatus.issued &&
        !inv.closesAtUtc.toUtc().isAfter(clock.nowUtc())) {
      inv = ExamInvitation(
        invitationId: inv.invitationId,
        applicationId: inv.applicationId,
        candidateId: inv.candidateId,
        assessmentId: inv.assessmentId,
        assessmentVersion: inv.assessmentVersion,
        opensAtUtc: inv.opensAtUtc,
        closesAtUtc: inv.closesAtUtc,
        allowedAttempts: inv.allowedAttempts,
        usedAttempts: inv.usedAttempts,
        status: InvitationStatus.expired,
        policyAcknowledgedVersion: inv.policyAcknowledgedVersion,
        accommodationExtraTimeMs: inv.accommodationExtraTimeMs,
        monitoringExempt: inv.monitoringExempt,
      );
    }
    return Success<ExamInvitation>(inv);
  }

  @override
  Future<Result<ExamInvitation>> revokeInvitation(
    UserSession session,
    String invitationId, {
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<ExamInvitation>(err);
    await _ensureReady();
    if (!session.role.isHr) {
      return const Failure<ExamInvitation>(
        AppFailure(code: FailureCode.forbidden, message: 'HR only.'),
      );
    }

    final row = await (db.select(
      db.invitationsTable,
    )..where((t) => t.invitationId.equals(invitationId))).getSingleOrNull();
    if (row == null) {
      return const Failure<ExamInvitation>(
        AppFailure(
          code: FailureCode.notFound,
          message: 'Invitation not found.',
        ),
      );
    }
    final inv = ExamInvitation.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    if (inv.status == InvitationStatus.completed) {
      return const Failure<ExamInvitation>(
        AppFailure(
          code: FailureCode.conflict,
          message: 'Completed invitation cannot be revoked.',
        ),
      );
    }
    final revoked = ExamInvitation(
      invitationId: inv.invitationId,
      applicationId: inv.applicationId,
      candidateId: inv.candidateId,
      assessmentId: inv.assessmentId,
      assessmentVersion: inv.assessmentVersion,
      opensAtUtc: inv.opensAtUtc,
      closesAtUtc: inv.closesAtUtc,
      allowedAttempts: inv.allowedAttempts,
      usedAttempts: inv.usedAttempts,
      status: InvitationStatus.revoked,
      policyAcknowledgedVersion: inv.policyAcknowledgedVersion,
      accommodationExtraTimeMs: inv.accommodationExtraTimeMs,
      monitoringExempt: inv.monitoringExempt,
    );
    await db
        .into(db.invitationsTable)
        .insertOnConflictUpdate(
          InvitationsTableCompanion.insert(
            invitationId: revoked.invitationId,
            applicationId: revoked.applicationId,
            candidateId: revoked.candidateId,
            assessmentId: revoked.assessmentId,
            assessmentVersion: revoked.assessmentVersion,
            status: revoked.status.name,
            payloadJson: jsonEncode(revoked.toJson()),
          ),
        );
    await _writeAudit(
      action: 'invitation.revoke',
      targetType: 'invitation',
      targetId: invitationId,
      actorId: session.userId,
      previousState: inv.status.name,
      newState: 'revoked',
      correlationId: requestId,
    );
    return Success<ExamInvitation>(revoked);
  }

  @override
  Future<Result<ExamInvitation>> acknowledgePolicy(
    UserSession session,
    String invitationId, {
    required int policyVersion,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<ExamInvitation>(err);
    await _ensureReady();
    final invRes = await getInvitation(session, invitationId);
    if (invRes is Failure<ExamInvitation>) return invRes;
    final inv = (invRes as Success<ExamInvitation>).value;
    if (!session.role.isCandidate || inv.candidateId != session.userId) {
      return const Failure<ExamInvitation>(
        AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
      );
    }
    final updated = ExamInvitation(
      invitationId: inv.invitationId,
      applicationId: inv.applicationId,
      candidateId: inv.candidateId,
      assessmentId: inv.assessmentId,
      assessmentVersion: inv.assessmentVersion,
      opensAtUtc: inv.opensAtUtc,
      closesAtUtc: inv.closesAtUtc,
      allowedAttempts: inv.allowedAttempts,
      usedAttempts: inv.usedAttempts,
      status: inv.status,
      policyAcknowledgedVersion: policyVersion,
      accommodationExtraTimeMs: inv.accommodationExtraTimeMs,
      monitoringExempt: inv.monitoringExempt,
    );
    await db
        .into(db.invitationsTable)
        .insertOnConflictUpdate(
          InvitationsTableCompanion.insert(
            invitationId: updated.invitationId,
            applicationId: updated.applicationId,
            candidateId: updated.candidateId,
            assessmentId: updated.assessmentId,
            assessmentVersion: updated.assessmentVersion,
            status: updated.status.name,
            payloadJson: jsonEncode(updated.toJson()),
          ),
        );
    return Success<ExamInvitation>(updated);
  }

  // ---------------------------------------------------------------------------
  // ExamRepository (Authoritative timing, pinned order, integer grading)
  // ---------------------------------------------------------------------------

  @override
  Future<Result<AttemptSnapshot>> startAttempt(
    UserSession session,
    String invitationId, {
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<AttemptSnapshot>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<AttemptSnapshot>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only the invited candidate can start an assessment.',
        ),
      );
    }

    return db.transaction(() async {
      // Idempotency by requestId OR existing active attempt on this invitation.
      final replayAttemptId = await _readIdempotency(
        session.userId,
        'attempt.start',
        requestId,
      );
      if (replayAttemptId != null) {
        final existingId = jsonDecode(replayAttemptId) as String;
        return _buildSnapshot(existingId);
      }

      final invRow = await (db.select(
        db.invitationsTable,
      )..where((t) => t.invitationId.equals(invitationId))).getSingleOrNull();
      if (invRow == null) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Assessment invitation not found.',
          ),
        );
      }
      final inv = ExamInvitation.fromJson(
        expectJsonMap(jsonDecode(invRow.payloadJson)),
      );
      if (inv.candidateId != session.userId) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'This invitation belongs to another candidate.',
          ),
        );
      }

      // If an in-progress attempt already exists for this invitation, resume it
      // idempotently instead of creating a second attempt!
      final existingAttempt =
          await (db.select(db.attemptsTable)..where(
                (t) =>
                    t.invitationId.equals(invitationId) &
                    t.state.equals(AttemptState.inProgress.name),
              ))
              .getSingleOrNull();
      if (existingAttempt != null) {
        await _writeIdempotency(
          session.userId,
          'attempt.start',
          requestId,
          existingAttempt.attemptId,
        );
        return _buildSnapshot(existingAttempt.attemptId);
      }

      final now = clock.nowUtc();
      if (inv.status == InvitationStatus.revoked) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'This invitation has been revoked by HR.',
          ),
        );
      }
      if (now.isBefore(inv.opensAtUtc.toUtc())) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'This assessment window is not open yet.',
          ),
        );
      }
      if (!inv.closesAtUtc.toUtc().isAfter(now)) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.expired,
            message: 'This assessment invitation window has expired.',
          ),
        );
      }
      if (inv.usedAttempts >= inv.allowedAttempts ||
          inv.status == InvitationStatus.completed) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'No remaining attempts on this invitation.',
          ),
        );
      }
      if (inv.policyAcknowledgedVersion == null) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.validation,
            message:
                'Acknowledge the assessment rules and monitoring notice first.',
          ),
        );
      }

      // Load immutable published snapshot pinned to invitation.assessmentVersion!
      final snapRow =
          await (db.select(db.assessmentSnapshotsTable)..where(
                (t) =>
                    t.assessmentId.equals(inv.assessmentId) &
                    t.version.equals(inv.assessmentVersion),
              ))
              .getSingleOrNull();
      if (snapRow == null) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Published assessment version snapshot is missing.',
          ),
        );
      }
      final assessment = Assessment.fromJson(
        expectJsonMap(jsonDecode(snapRow.assessmentJson)),
      );
      final rawQuestions = (jsonDecode(snapRow.questionsJson) as List<Object?>)
          .map((e) => QuestionDraft.fromJson(expectJsonMap(e)))
          .toList();

      final attemptId = ids.nextId('att');
      final seed = _stableSeed('$attemptId:${inv.invitationId}');
      final rng = Random(seed);

      final ordered = List<QuestionDraft>.of(rawQuestions);
      if (assessment.shuffleQuestions) {
        ordered.shuffle(rng);
      }

      final pinned = <_PinnedQuestion>[];
      for (var i = 0; i < ordered.length; i++) {
        final q = ordered[i];
        final opts = List<QuestionOption>.of(q.options);
        if (assessment.shuffleOptions) {
          opts.shuffle(rng);
        }
        pinned.add(
          _PinnedQuestion(
            attemptQuestionId: 'aq_${attemptId}_${i + 1}',
            position: i + 1,
            question: q,
            shuffledOptions: opts,
          ),
        );
      }

      final rawExamEnd = now.add(
        Duration(
          milliseconds: assessment.durationMs + inv.accommodationExtraTimeMs,
        ),
      );
      final examDeadline = rawExamEnd.isBefore(inv.closesAtUtc.toUtc())
          ? rawExamEnd
          : inv.closesAtUtc.toUtc();
      final firstQDeadline = _computeQuestionDeadline(
        now: now,
        examDeadline: examDeadline,
        assessment: assessment,
        question: pinned.first.question,
      );

      final attempt = ExamAttempt(
        attemptId: attemptId,
        invitationId: inv.invitationId,
        candidateId: session.userId,
        assessmentId: assessment.assessmentId,
        assessmentVersion: assessment.version,
        state: AttemptState.inProgress,
        currentPosition: 1,
        totalQuestions: pinned.length,
        examDeadlineUtc: examDeadline,
        questionDeadlineUtc: firstQDeadline,
        revision: 1,
        lastAckSequence: 0,
        startedAtUtc: now,
      );

      await db
          .into(db.attemptsTable)
          .insert(
            AttemptsTableCompanion.insert(
              attemptId: attempt.attemptId,
              invitationId: attempt.invitationId,
              candidateId: attempt.candidateId,
              assessmentId: attempt.assessmentId,
              assessmentVersion: attempt.assessmentVersion,
              state: attempt.state.name,
              revision: attempt.revision,
              payloadJson: jsonEncode(attempt.toJson()),
              pinnedQuestionsJson: jsonEncode(
                pinned.map((p) => p.toJson()).toList(),
              ),
              acceptedAnswersJson: jsonEncode(<String, Object?>{}),
            ),
          );

      // Update invitation to active and increment usedAttempts.
      final activeInv = ExamInvitation(
        invitationId: inv.invitationId,
        applicationId: inv.applicationId,
        candidateId: inv.candidateId,
        assessmentId: inv.assessmentId,
        assessmentVersion: inv.assessmentVersion,
        opensAtUtc: inv.opensAtUtc,
        closesAtUtc: inv.closesAtUtc,
        allowedAttempts: inv.allowedAttempts,
        usedAttempts: inv.usedAttempts + 1,
        status: InvitationStatus.active,
        policyAcknowledgedVersion: inv.policyAcknowledgedVersion,
        accommodationExtraTimeMs: inv.accommodationExtraTimeMs,
        monitoringExempt: inv.monitoringExempt,
      );
      await db
          .into(db.invitationsTable)
          .insertOnConflictUpdate(
            InvitationsTableCompanion.insert(
              invitationId: activeInv.invitationId,
              applicationId: activeInv.applicationId,
              candidateId: activeInv.candidateId,
              assessmentId: activeInv.assessmentId,
              assessmentVersion: activeInv.assessmentVersion,
              status: activeInv.status.name,
              payloadJson: jsonEncode(activeInv.toJson()),
            ),
          );

      // Transition application to examInProgress.
      final appRow =
          await (db.select(db.applicationsTable)
                ..where((t) => t.applicationId.equals(inv.applicationId)))
              .getSingleOrNull();
      if (appRow != null) {
        final app = Application.fromJson(
          expectJsonMap(jsonDecode(appRow.payloadJson)),
        );
        final updatedApp = app.copyWith(
          status: ApplicationStatus.examInProgress,
          updatedAt: now,
          version: app.version + 1,
        );
        await db
            .into(db.applicationsTable)
            .insertOnConflictUpdate(
              ApplicationsTableCompanion.insert(
                applicationId: updatedApp.applicationId,
                jobId: updatedApp.jobId,
                candidateId: updatedApp.candidateId,
                status: updatedApp.status.name,
                version: updatedApp.version,
                payloadJson: jsonEncode(updatedApp.toJson()),
                updatedAtUtc: now,
              ),
            );
      }

      await _writeAudit(
        action: 'attempt.start',
        targetType: 'attempt',
        targetId: attemptId,
        actorId: session.userId,
        previousState: 'notStarted',
        newState: 'inProgress',
        correlationId: requestId,
      );
      await _writeIdempotency(
        session.userId,
        'attempt.start',
        requestId,
        attemptId,
      );
      return _buildSnapshot(attemptId);
    });
  }

  @override
  Future<Result<AttemptSnapshot>> resumeAttempt(
    UserSession session,
    String attemptId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<AttemptSnapshot>(err);
    await _ensureReady();

    return db.transaction(() async {
      final row = await (db.select(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(attemptId))).getSingleOrNull();
      if (row == null) {
        return const Failure<AttemptSnapshot>(
          AppFailure(code: FailureCode.notFound, message: 'Attempt not found.'),
        );
      }
      if (session.role.isCandidate && row.candidateId != session.userId) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'You cannot access another candidate attempt.',
          ),
        );
      }
      await _reconcileAttemptDeadlines(row);
      return _buildSnapshot(attemptId);
    });
  }

  @override
  Future<Result<ExamAttempt?>> findActiveAttemptForCandidate(
    UserSession session,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<ExamAttempt?>(err);
    await _ensureReady();
    if (!session.role.isCandidate) return const Success<ExamAttempt?>(null);

    final row =
        await (db.select(db.attemptsTable)..where(
              (t) =>
                  t.candidateId.equals(session.userId) &
                  t.state.equals(AttemptState.inProgress.name),
            ))
            .getSingleOrNull();
    if (row == null) return const Success<ExamAttempt?>(null);
    return Success<ExamAttempt?>(
      ExamAttempt.fromJson(expectJsonMap(jsonDecode(row.payloadJson))),
    );
  }

  @override
  Future<Result<AnswerReceipt>> saveAnswer(
    UserSession session,
    AnswerCommand command,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<AnswerReceipt>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<AnswerReceipt>(
        AppFailure(code: FailureCode.forbidden, message: 'Candidate only.'),
      );
    }

    final result = await db.transaction<Result<AnswerReceipt>>(() async {
      final replay = await _readIdempotency(
        session.userId,
        'attempt.save_answer',
        command.requestId,
      );
      if (replay != null) {
        final m = expectJsonMap(jsonDecode(replay));
        return Success<AnswerReceipt>(
          AnswerReceipt(
            attemptId: m['attemptId']! as String,
            attemptQuestionId: m['attemptQuestionId']! as String,
            acceptedOptionId: m['acceptedOptionId'] as String?,
            sequence: (m['sequence']! as num).toInt(),
            disposition: parseEnum(AnswerDisposition.values, m['disposition']),
            lockedAtUtc: parseNullableUtc(m['lockedAtUtc']),
            revision: (m['revision']! as num).toInt(),
            serverNowUtc: parseUtc(m['serverNowUtc']),
          ),
        );
      }

      final row = await (db.select(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(command.attemptId))).getSingleOrNull();
      if (row == null) {
        return const Failure<AnswerReceipt>(
          AppFailure(code: FailureCode.notFound, message: 'Attempt not found.'),
        );
      }
      if (row.candidateId != session.userId) {
        return const Failure<AnswerReceipt>(
          AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
        );
      }

      final now = clock.nowUtc();
      final attempt = ExamAttempt.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      if (attempt.state != AttemptState.inProgress) {
        return Failure<AnswerReceipt>(
          AppFailure(
            code: FailureCode.expired,
            message: 'Attempt is already ${attempt.state.name}.',
          ),
        );
      }

      // Check authoritative deadlines BEFORE accepting answer!
      final expiredOverall = !attempt.examDeadlineUtc.toUtc().isAfter(now);
      final expiredQuestion =
          attempt.questionDeadlineUtc != null &&
          !attempt.questionDeadlineUtc!.toUtc().isAfter(now);
      if (expiredOverall || expiredQuestion) {
        if (expiredOverall) {
          await _finalizeAttempt(
            row: row,
            finalState: AttemptState.expired,
            requestId: command.requestId,
          );
        }
        return Success<AnswerReceipt>(
          AnswerReceipt(
            attemptId: attempt.attemptId,
            attemptQuestionId: command.attemptQuestionId,
            acceptedOptionId: null,
            sequence: command.sequence,
            disposition: AnswerDisposition.rejectedExpired,
            revision: attempt.revision,
            serverNowUtc: now,
          ),
        );
      }

      final pinned = _decodePinnedQuestions(row.pinnedQuestionsJson);
      final currentQ = pinned[attempt.currentPosition - 1];
      if (currentQ.attemptQuestionId != command.attemptQuestionId ||
          attempt.revision != command.expectedRevision) {
        return Success<AnswerReceipt>(
          AnswerReceipt(
            attemptId: attempt.attemptId,
            attemptQuestionId: command.attemptQuestionId,
            acceptedOptionId: null,
            sequence: command.sequence,
            disposition: AnswerDisposition.rejectedStale,
            revision: attempt.revision,
            serverNowUtc: now,
          ),
        );
      }

      final accepted = _decodeAcceptedAnswers(row.acceptedAnswersJson);
      final existingEntry = accepted[command.attemptQuestionId];
      if (existingEntry != null && command.sequence <= existingEntry.sequence) {
        return Success<AnswerReceipt>(
          AnswerReceipt(
            attemptId: attempt.attemptId,
            attemptQuestionId: command.attemptQuestionId,
            acceptedOptionId: existingEntry.optionId,
            sequence: existingEntry.sequence,
            disposition: AnswerDisposition.rejectedStale,
            revision: attempt.revision,
            serverNowUtc: now,
          ),
        );
      }

      if (command.optionId != null &&
          !currentQ.question.options.any((o) => o.id == command.optionId)) {
        return const Failure<AnswerReceipt>(
          AppFailure(
            code: FailureCode.validation,
            message: 'Selected option is not valid for this question.',
          ),
        );
      }

      accepted[command.attemptQuestionId] = _AcceptedAnswerEntry(
        questionId: currentQ.question.questionId,
        optionId: command.optionId,
        sequence: command.sequence,
      );
      final updatedAttempt = ExamAttempt(
        attemptId: attempt.attemptId,
        invitationId: attempt.invitationId,
        candidateId: attempt.candidateId,
        assessmentId: attempt.assessmentId,
        assessmentVersion: attempt.assessmentVersion,
        state: attempt.state,
        currentPosition: attempt.currentPosition,
        totalQuestions: attempt.totalQuestions,
        examDeadlineUtc: attempt.examDeadlineUtc,
        questionDeadlineUtc: attempt.questionDeadlineUtc,
        revision: attempt.revision,
        lastAckSequence: command.sequence,
        startedAtUtc: attempt.startedAtUtc,
        submittedAtUtc: attempt.submittedAtUtc,
      );

      await (db.update(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(attempt.attemptId))).write(
        AttemptsTableCompanion(
          payloadJson: Value(jsonEncode(updatedAttempt.toJson())),
          acceptedAnswersJson: Value(_encodeAcceptedAnswers(accepted)),
        ),
      );

      final receipt = AnswerReceipt(
        attemptId: attempt.attemptId,
        attemptQuestionId: command.attemptQuestionId,
        acceptedOptionId: command.optionId,
        sequence: command.sequence,
        disposition: AnswerDisposition.accepted,
        revision: attempt.revision,
        serverNowUtc: now,
      );
      await _writeIdempotency(
        session.userId,
        'attempt.save_answer',
        command.requestId,
        <String, Object?>{
          'attemptId': receipt.attemptId,
          'attemptQuestionId': receipt.attemptQuestionId,
          'acceptedOptionId': receipt.acceptedOptionId,
          'sequence': receipt.sequence,
          'disposition': receipt.disposition.name,
          'lockedAtUtc': receipt.lockedAtUtc?.toUtc().toIso8601String(),
          'revision': receipt.revision,
          'serverNowUtc': receipt.serverNowUtc.toUtc().toIso8601String(),
        },
      );
      return Success<AnswerReceipt>(receipt);
    });

    // Fault injection: simulate lost network ACK *after* server commit!
    if (result is Success<AnswerReceipt> && _faultSettings.dropNextSaveAck) {
      _faultSettings = _faultSettings.copyWith(dropNextSaveAck: false);
      return const Failure<AnswerReceipt>(
        AppFailure(
          code: FailureCode.uncertainOutcome,
          message:
              'Answer acknowledgement was lost in transit. Retry safely with '
              'the same request ID to confirm.',
        ),
      );
    }
    return result;
  }

  @override
  Future<Result<AttemptSnapshot>> advanceQuestion(
    UserSession session,
    AdvanceCommand command,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<AttemptSnapshot>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<AttemptSnapshot>(
        AppFailure(code: FailureCode.forbidden, message: 'Candidate only.'),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'attempt.advance',
        command.requestId,
      );
      if (replay != null) {
        return _buildSnapshot(command.attemptId);
      }

      final row = await (db.select(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(command.attemptId))).getSingleOrNull();
      if (row == null) {
        return const Failure<AttemptSnapshot>(
          AppFailure(code: FailureCode.notFound, message: 'Attempt not found.'),
        );
      }
      if (row.candidateId != session.userId) {
        return const Failure<AttemptSnapshot>(
          AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
        );
      }

      final now = clock.nowUtc();
      final attempt = ExamAttempt.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      if (attempt.state.isTerminal) {
        return _buildSnapshot(attempt.attemptId);
      }
      if (attempt.revision != command.expectedRevision) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Question already advanced. Refreshing current snapshot.',
          ),
        );
      }

      final pinned = _decodePinnedQuestions(row.pinnedQuestionsJson);
      final currentQ = pinned[attempt.currentPosition - 1];
      if (currentQ.attemptQuestionId != command.attemptQuestionId) {
        return const Failure<AttemptSnapshot>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Stale question advance request.',
          ),
        );
      }

      final accepted = _decodeAcceptedAnswers(row.acceptedAnswersJson);
      // Accept optional finalOptionId ONLY when explicitly advancing BEFORE deadline.
      final beforeOverall = attempt.examDeadlineUtc.toUtc().isAfter(now);
      final beforeQuestion =
          attempt.questionDeadlineUtc == null ||
          attempt.questionDeadlineUtc!.toUtc().isAfter(now);
      if (!command.timedOut &&
          command.finalOptionId != null &&
          beforeOverall &&
          beforeQuestion &&
          currentQ.question.options.any((o) => o.id == command.finalOptionId)) {
        final nextSeq =
            (accepted[currentQ.attemptQuestionId]?.sequence ?? 0) + 1;
        accepted[currentQ.attemptQuestionId] = _AcceptedAnswerEntry(
          questionId: currentQ.question.questionId,
          optionId: command.finalOptionId,
          sequence: nextSeq,
        );
      }

      // If overall deadline reached OR this was the final question, finalize!
      final isFinalQuestion = attempt.currentPosition >= attempt.totalQuestions;
      if (!beforeOverall || isFinalQuestion) {
        await (db.update(
          db.attemptsTable,
        )..where((t) => t.attemptId.equals(attempt.attemptId))).write(
          AttemptsTableCompanion(
            acceptedAnswersJson: Value(_encodeAcceptedAnswers(accepted)),
          ),
        );
        final refreshedRow = await (db.select(
          db.attemptsTable,
        )..where((t) => t.attemptId.equals(attempt.attemptId))).getSingle();
        await _finalizeAttempt(
          row: refreshedRow,
          finalState: beforeOverall
              ? AttemptState.submitted
              : AttemptState.expired,
          requestId: command.requestId,
        );
        await _writeIdempotency(
          session.userId,
          'attempt.advance',
          command.requestId,
          'finalized',
        );
        return _buildSnapshot(attempt.attemptId);
      }

      // Advance to next question with authoritative deadline.
      final snapRow =
          await (db.select(db.assessmentSnapshotsTable)..where(
                (t) =>
                    t.assessmentId.equals(attempt.assessmentId) &
                    t.version.equals(attempt.assessmentVersion),
              ))
              .getSingle();
      final assessment = Assessment.fromJson(
        expectJsonMap(jsonDecode(snapRow.assessmentJson)),
      );
      final nextPos = attempt.currentPosition + 1;
      final nextQ = pinned[nextPos - 1];
      final nextDeadline = _computeQuestionDeadline(
        now: now,
        examDeadline: attempt.examDeadlineUtc,
        assessment: assessment,
        question: nextQ.question,
      );

      final updatedAttempt = ExamAttempt(
        attemptId: attempt.attemptId,
        invitationId: attempt.invitationId,
        candidateId: attempt.candidateId,
        assessmentId: attempt.assessmentId,
        assessmentVersion: attempt.assessmentVersion,
        state: AttemptState.inProgress,
        currentPosition: nextPos,
        totalQuestions: attempt.totalQuestions,
        examDeadlineUtc: attempt.examDeadlineUtc,
        questionDeadlineUtc: nextDeadline,
        revision: attempt.revision + 1,
        lastAckSequence: 0,
        startedAtUtc: attempt.startedAtUtc,
      );

      await (db.update(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(attempt.attemptId))).write(
        AttemptsTableCompanion(
          revision: Value(updatedAttempt.revision),
          payloadJson: Value(jsonEncode(updatedAttempt.toJson())),
          acceptedAnswersJson: Value(_encodeAcceptedAnswers(accepted)),
        ),
      );
      await _writeIdempotency(
        session.userId,
        'attempt.advance',
        command.requestId,
        'pos:$nextPos',
      );
      return _buildSnapshot(attempt.attemptId);
    });
  }

  @override
  Future<Result<SubmissionReceipt>> submitAttempt(
    UserSession session,
    SubmitCommand command,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<SubmissionReceipt>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<SubmissionReceipt>(
        AppFailure(code: FailureCode.forbidden, message: 'Candidate only.'),
      );
    }

    final result = await db.transaction<Result<SubmissionReceipt>>(() async {
      final replay = await _readIdempotency(
        session.userId,
        'attempt.submit',
        command.requestId,
      );
      if (replay != null) {
        final m = expectJsonMap(jsonDecode(replay));
        return Success<SubmissionReceipt>(
          SubmissionReceipt(
            receiptId: m['receiptId']! as String,
            attemptId: m['attemptId']! as String,
            finalState: parseEnum(AttemptState.values, m['finalState']),
            submittedAtUtc: parseUtc(m['submittedAtUtc']),
            answeredCount: (m['answeredCount']! as num).toInt(),
            totalQuestions: (m['totalQuestions']! as num).toInt(),
          ),
        );
      }

      final row = await (db.select(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(command.attemptId))).getSingleOrNull();
      if (row == null) {
        return const Failure<SubmissionReceipt>(
          AppFailure(code: FailureCode.notFound, message: 'Attempt not found.'),
        );
      }
      if (row.candidateId != session.userId) {
        return const Failure<SubmissionReceipt>(
          AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
        );
      }

      final attempt = ExamAttempt.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      final now = clock.nowUtc();
      final desiredState =
          command.timedOut || !attempt.examDeadlineUtc.toUtc().isAfter(now)
          ? AttemptState.expired
          : AttemptState.submitted;

      final receipt = await _finalizeAttempt(
        row: row,
        finalState: desiredState,
        requestId: command.requestId,
      );
      await _writeIdempotency(
        session.userId,
        'attempt.submit',
        command.requestId,
        <String, Object?>{
          'receiptId': receipt.receiptId,
          'attemptId': receipt.attemptId,
          'finalState': receipt.finalState.name,
          'submittedAtUtc': receipt.submittedAtUtc.toUtc().toIso8601String(),
          'answeredCount': receipt.answeredCount,
          'totalQuestions': receipt.totalQuestions,
        },
      );
      return Success<SubmissionReceipt>(receipt);
    });

    if (result is Success<SubmissionReceipt> &&
        _faultSettings.dropNextSubmitResponse) {
      _faultSettings = _faultSettings.copyWith(dropNextSubmitResponse: false);
      return const Failure<SubmissionReceipt>(
        AppFailure(
          code: FailureCode.uncertainOutcome,
          message:
              'Submission confirmation was lost due to network interruption. '
              'Tap Confirm Status to verify without duplicating submission.',
        ),
      );
    }
    return result;
  }

  /// Reconciles expired question or overall deadlines on resume/reconnect.
  ///
  /// Per exam-engine.md section 3: if disconnected past the current question
  /// deadline while overall time remains, lock the current question and advance
  /// to the next question at reconciliation time (no unissued question timer
  /// runs during an outage, and no extra overall time is granted).
  Future<void> _reconcileAttemptDeadlines(AttemptsTableData row) async {
    final attempt = ExamAttempt.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    if (attempt.state != AttemptState.inProgress) return;
    final now = clock.nowUtc();

    if (!attempt.examDeadlineUtc.toUtc().isAfter(now)) {
      await _finalizeAttempt(
        row: row,
        finalState: AttemptState.expired,
        requestId: 'reconcile_exp_${attempt.attemptId}',
      );
      return;
    }

    if (attempt.questionDeadlineUtc != null &&
        !attempt.questionDeadlineUtc!.toUtc().isAfter(now)) {
      if (attempt.currentPosition >= attempt.totalQuestions) {
        await _finalizeAttempt(
          row: row,
          finalState: AttemptState.submitted,
          requestId: 'reconcile_fin_${attempt.attemptId}',
        );
        return;
      }
      final snapRow =
          await (db.select(db.assessmentSnapshotsTable)..where(
                (t) =>
                    t.assessmentId.equals(attempt.assessmentId) &
                    t.version.equals(attempt.assessmentVersion),
              ))
              .getSingle();
      final assessment = Assessment.fromJson(
        expectJsonMap(jsonDecode(snapRow.assessmentJson)),
      );
      final pinned = _decodePinnedQuestions(row.pinnedQuestionsJson);
      final nextPos = attempt.currentPosition + 1;
      final nextDeadline = _computeQuestionDeadline(
        now: now,
        examDeadline: attempt.examDeadlineUtc,
        assessment: assessment,
        question: pinned[nextPos - 1].question,
      );
      final updated = ExamAttempt(
        attemptId: attempt.attemptId,
        invitationId: attempt.invitationId,
        candidateId: attempt.candidateId,
        assessmentId: attempt.assessmentId,
        assessmentVersion: attempt.assessmentVersion,
        state: AttemptState.inProgress,
        currentPosition: nextPos,
        totalQuestions: attempt.totalQuestions,
        examDeadlineUtc: attempt.examDeadlineUtc,
        questionDeadlineUtc: nextDeadline,
        revision: attempt.revision + 1,
        lastAckSequence: 0,
        startedAtUtc: attempt.startedAtUtc,
      );
      await (db.update(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(attempt.attemptId))).write(
        AttemptsTableCompanion(
          revision: Value(updated.revision),
          payloadJson: Value(jsonEncode(updated.toJson())),
        ),
      );
    }
  }

  Future<SubmissionReceipt> _finalizeAttempt({
    required AttemptsTableData row,
    required AttemptState finalState,
    required String requestId,
  }) async {
    final attempt = ExamAttempt.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    final accepted = _decodeAcceptedAnswers(row.acceptedAnswersJson);
    final answeredCount = accepted.values
        .where((e) => e.optionId != null && e.optionId!.isNotEmpty)
        .length;

    if (attempt.state.isTerminal) {
      return SubmissionReceipt(
        receiptId: 'rcpt_${attempt.attemptId}',
        attemptId: attempt.attemptId,
        finalState: attempt.state,
        submittedAtUtc: attempt.submittedAtUtc ?? clock.nowUtc(),
        answeredCount: answeredCount,
        totalQuestions: attempt.totalQuestions,
      );
    }

    final now = clock.nowUtc();
    final finalized = ExamAttempt(
      attemptId: attempt.attemptId,
      invitationId: attempt.invitationId,
      candidateId: attempt.candidateId,
      assessmentId: attempt.assessmentId,
      assessmentVersion: attempt.assessmentVersion,
      state: finalState,
      currentPosition: attempt.currentPosition,
      totalQuestions: attempt.totalQuestions,
      examDeadlineUtc: attempt.examDeadlineUtc,
      questionDeadlineUtc: attempt.questionDeadlineUtc,
      revision: attempt.revision + 1,
      lastAckSequence: attempt.lastAckSequence,
      startedAtUtc: attempt.startedAtUtc,
      submittedAtUtc: now,
    );

    await (db.update(
      db.attemptsTable,
    )..where((t) => t.attemptId.equals(attempt.attemptId))).write(
      AttemptsTableCompanion(
        state: Value(finalized.state.name),
        revision: Value(finalized.revision),
        payloadJson: Value(jsonEncode(finalized.toJson())),
      ),
    );

    // Mark invitation completed.
    final invRow = await (db.select(
      db.invitationsTable,
    )..where((t) => t.invitationId.equals(attempt.invitationId))).getSingle();
    final inv = ExamInvitation.fromJson(
      expectJsonMap(jsonDecode(invRow.payloadJson)),
    );
    final completedInv = ExamInvitation(
      invitationId: inv.invitationId,
      applicationId: inv.applicationId,
      candidateId: inv.candidateId,
      assessmentId: inv.assessmentId,
      assessmentVersion: inv.assessmentVersion,
      opensAtUtc: inv.opensAtUtc,
      closesAtUtc: inv.closesAtUtc,
      allowedAttempts: inv.allowedAttempts,
      usedAttempts: inv.usedAttempts,
      status: InvitationStatus.completed,
      policyAcknowledgedVersion: inv.policyAcknowledgedVersion,
      accommodationExtraTimeMs: inv.accommodationExtraTimeMs,
      monitoringExempt: inv.monitoringExempt,
    );
    await db
        .into(db.invitationsTable)
        .insertOnConflictUpdate(
          InvitationsTableCompanion.insert(
            invitationId: completedInv.invitationId,
            applicationId: completedInv.applicationId,
            candidateId: completedInv.candidateId,
            assessmentId: completedInv.assessmentId,
            assessmentVersion: completedInv.assessmentVersion,
            status: completedInv.status.name,
            payloadJson: jsonEncode(completedInv.toJson()),
          ),
        );

    // Grade using pinned immutable assessment snapshot + accepted answers ONLY.
    final snapRow =
        await (db.select(db.assessmentSnapshotsTable)..where(
              (t) =>
                  t.assessmentId.equals(attempt.assessmentId) &
                  t.version.equals(attempt.assessmentVersion),
            ))
            .getSingle();
    final assessment = Assessment.fromJson(
      expectJsonMap(jsonDecode(snapRow.assessmentJson)),
    );
    final pinned = _decodePinnedQuestions(row.pinnedQuestionsJson);
    final appRow = await (db.select(
      db.applicationsTable,
    )..where((t) => t.applicationId.equals(inv.applicationId))).getSingle();
    final app = Application.fromJson(
      expectJsonMap(jsonDecode(appRow.payloadJson)),
    );

    final acceptedByQId = <String, String?>{
      for (final entry in accepted.values) entry.questionId: entry.optionId,
    };

    final examResult = AssessmentRules.gradeAttempt(
      attemptId: attempt.attemptId,
      applicationId: app.applicationId,
      candidateId: attempt.candidateId,
      candidateName: app.candidateName,
      assessmentId: assessment.assessmentId,
      assessmentVersion: assessment.version,
      passPercent: assessment.passPercent,
      pinnedQuestions: pinned.map((p) => p.question).toList(),
      acceptedOptionByQuestionId: acceptedByQId,
      gradedAtUtc: now,
    );

    await db
        .into(db.examResultsTable)
        .insertOnConflictUpdate(
          ExamResultsTableCompanion.insert(
            attemptId: examResult.attemptId,
            applicationId: examResult.applicationId,
            assessmentId: examResult.assessmentId,
            candidateId: examResult.candidateId,
            publicationStatus: examResult.publicationStatus.name,
            payloadJson: jsonEncode(examResult.toJson()),
          ),
        );

    // Move application to resultsReady (examCompleted -> resultsReady atomically).
    final updatedApp = app.copyWith(
      status: ApplicationStatus.resultsReady,
      updatedAt: now,
      version: app.version + 1,
    );
    await db
        .into(db.applicationsTable)
        .insertOnConflictUpdate(
          ApplicationsTableCompanion.insert(
            applicationId: updatedApp.applicationId,
            jobId: updatedApp.jobId,
            candidateId: updatedApp.candidateId,
            status: updatedApp.status.name,
            version: updatedApp.version,
            payloadJson: jsonEncode(updatedApp.toJson()),
            updatedAtUtc: now,
          ),
        );

    await _writeAudit(
      action: 'attempt.finalize.${finalState.name}',
      targetType: 'attempt',
      targetId: attempt.attemptId,
      actorId: attempt.candidateId,
      previousState: 'inProgress',
      newState: finalState.name,
      correlationId: requestId,
    );
    await _emitNotification(
      recipientId: attempt.candidateId,
      type: 'attempt_submitted',
      title: 'Assessment submitted',
      message:
          'Receipt rcpt_${attempt.attemptId} recorded. Your marks will appear '
          'once HR reviews and releases results.',
      relatedId: attempt.attemptId,
      actionRoute: '/candidate/results/${attempt.attemptId}',
      eventKey: 'att_submit:${attempt.attemptId}',
    );

    return SubmissionReceipt(
      receiptId: 'rcpt_${attempt.attemptId}',
      attemptId: attempt.attemptId,
      finalState: finalState,
      submittedAtUtc: now,
      answeredCount: answeredCount,
      totalQuestions: attempt.totalQuestions,
    );
  }

  Future<Result<AttemptSnapshot>> _buildSnapshot(String attemptId) async {
    final row = await (db.select(
      db.attemptsTable,
    )..where((t) => t.attemptId.equals(attemptId))).getSingle();
    final attempt = ExamAttempt.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    CandidateQuestion? currentQuestion;
    String? acceptedOptionId;

    if (attempt.state == AttemptState.inProgress) {
      final pinned = _decodePinnedQuestions(row.pinnedQuestionsJson);
      final p = pinned[attempt.currentPosition - 1];
      currentQuestion = CandidateQuestion(
        questionId: p.question.questionId,
        attemptQuestionId: p.attemptQuestionId,
        position: p.position,
        totalQuestions: attempt.totalQuestions,
        section: p.question.section,
        prompt: p.question.prompt,
        shuffledOptions: p.shuffledOptions,
        deadlineUtc: attempt.questionDeadlineUtc ?? attempt.examDeadlineUtc,
        questionVersion: p.question.version,
      );
      final accepted = _decodeAcceptedAnswers(row.acceptedAnswersJson);
      acceptedOptionId = accepted[p.attemptQuestionId]?.optionId;
    }

    return Success<AttemptSnapshot>(
      AttemptSnapshot(
        attempt: attempt,
        serverNowUtc: clock.nowUtc(),
        currentQuestion: currentQuestion,
        acceptedOptionId: acceptedOptionId,
      ),
    );
  }

  @override
  Future<Result<ExamResult>> getResultForCandidate(
    UserSession session,
    String attemptId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<ExamResult>(err);
    await _ensureReady();

    final row = await (db.select(
      db.examResultsTable,
    )..where((t) => t.attemptId.equals(attemptId))).getSingleOrNull();
    if (row == null) {
      return const Failure<ExamResult>(
        AppFailure(code: FailureCode.notFound, message: 'Result not found.'),
      );
    }
    final result = ExamResult.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    if (session.role.isCandidate) {
      if (result.candidateId != session.userId) {
        return const Failure<ExamResult>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'You cannot view another candidate result.',
          ),
        );
      }
      if (result.publicationStatus != ResultPublicationStatus.released) {
        return const Failure<ExamResult>(
          AppFailure(
            code: FailureCode.forbidden,
            message: 'Your assessment result is pending HR review and release.',
          ),
        );
      }
    }
    return Success<ExamResult>(result);
  }

  @override
  Future<Result<List<ExamResult>>> listResultsForAssessment(
    UserSession session,
    String assessmentId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<ExamResult>>(err);
    await _ensureReady();
    if (!session.role.isHr) {
      return const Failure<List<ExamResult>>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Assessment results dashboard is HR-only.',
        ),
      );
    }
    final rows = await (db.select(
      db.examResultsTable,
    )..where((t) => t.assessmentId.equals(assessmentId))).get();
    final results = rows
        .map(
          (r) => ExamResult.fromJson(expectJsonMap(jsonDecode(r.payloadJson))),
        )
        .toList();
    results.sort((a, b) {
      final cmp = b.compareScoreRatioTo(a);
      return cmp != 0 ? cmp : a.attemptId.compareTo(b.attemptId);
    });
    return Success<List<ExamResult>>(results);
  }

  @override
  Future<Result<List<ExamResult>>> publishResults(
    UserSession session,
    String assessmentId,
    List<String> attemptIds, {
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<ExamResult>>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('results:publish')) {
      return const Failure<List<ExamResult>>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can publish results.',
        ),
      );
    }

    return db.transaction(() async {
      final now = clock.nowUtc();
      final released = <ExamResult>[];
      for (final attemptId in attemptIds) {
        final row = await (db.select(
          db.examResultsTable,
        )..where((t) => t.attemptId.equals(attemptId))).getSingleOrNull();
        if (row == null || row.assessmentId != assessmentId) continue;
        final current = ExamResult.fromJson(
          expectJsonMap(jsonDecode(row.payloadJson)),
        );
        final updated = ExamResult(
          attemptId: current.attemptId,
          applicationId: current.applicationId,
          candidateId: current.candidateId,
          candidateName: current.candidateName,
          assessmentId: current.assessmentId,
          assessmentVersion: current.assessmentVersion,
          rawUnits: current.rawUnits,
          earnedUnits: current.earnedUnits,
          maxUnits: current.maxUnits,
          passPercent: current.passPercent,
          correctCount: current.correctCount,
          wrongCount: current.wrongCount,
          unansweredCount: current.unansweredCount,
          sectionScores: current.sectionScores,
          passed: current.passed,
          publicationStatus: ResultPublicationStatus.released,
          gradedAtUtc: current.gradedAtUtc,
          releasedAtUtc: current.releasedAtUtc ?? now,
        );
        await db
            .into(db.examResultsTable)
            .insertOnConflictUpdate(
              ExamResultsTableCompanion.insert(
                attemptId: updated.attemptId,
                applicationId: updated.applicationId,
                assessmentId: updated.assessmentId,
                candidateId: updated.candidateId,
                publicationStatus: updated.publicationStatus.name,
                payloadJson: jsonEncode(updated.toJson()),
              ),
            );
        await _emitNotification(
          recipientId: updated.candidateId,
          type: 'results_released',
          title: 'Assessment result released',
          message:
              'HR has released your assessment results. Open the app to view '
              'your score breakdown.',
          relatedId: updated.attemptId,
          actionRoute: '/candidate/results/${updated.attemptId}',
          eventKey: 'res_release:${updated.attemptId}',
        );
        released.add(updated);
      }
      await _writeAudit(
        action: 'results.publish',
        targetType: 'assessment',
        targetId: assessmentId,
        actorId: session.userId,
        newState: 'released:${released.length}',
        correlationId: requestId,
      );
      return Success<List<ExamResult>>(released);
    });
  }

  @override
  Future<Result<void>> shortlistCandidates(
    UserSession session,
    String assessmentId,
    List<String> applicationIds, {
    required String reason,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<void>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('results:publish')) {
      return const Failure<void>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can shortlist candidates.',
        ),
      );
    }
    if (reason.trim().isEmpty) {
      return const Failure<void>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Provide a job-related reason for shortlisting.',
        ),
      );
    }

    for (final appId in applicationIds) {
      final appRes = await getApplication(session, appId);
      if (appRes is! Success<Application>) continue;
      final app = appRes.value;
      if (app.status != ApplicationStatus.resultsReady) continue;
      await decide(
        session,
        appId,
        DecisionInput(
          action: DecisionAction.shortlistForInterview,
          reasonCode: DecisionReasonCode.requirementsMet,
          reasonDetail: reason.trim(),
          candidateMessage: 'You have been shortlisted for an interview following your assessment.',
        ),
        expectedVersion: app.version,
        requestId: '${requestId}_$appId',
      );
    }
    return const Success<void>(null);
  }

  // ---------------------------------------------------------------------------
  // NotificationRepository
  // ---------------------------------------------------------------------------

  @override
  Future<Result<List<AppNotification>>> listNotifications(
    UserSession session,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<List<AppNotification>>(err);
    await _ensureReady();
    final rows =
        await (db.select(db.notificationsTable)..where(
              (t) =>
                  t.recipientId.equals(session.userId) &
                  t.isOutbox.equals(false),
            ))
            .get();
    rows.sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
    return Success<List<AppNotification>>(
      rows
          .map(
            (r) => AppNotification.fromJson(
              expectJsonMap(jsonDecode(r.payloadJson)),
            ),
          )
          .toList(),
    );
  }

  @override
  Future<Result<AppNotification>> markRead(
    UserSession session,
    String notificationId,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<AppNotification>(err);
    await _ensureReady();
    final row = await (db.select(
      db.notificationsTable,
    )..where((t) => t.notificationId.equals(notificationId))).getSingleOrNull();
    if (row == null) {
      return const Failure<AppNotification>(
        AppFailure(
          code: FailureCode.notFound,
          message: 'Notification not found.',
        ),
      );
    }
    if (row.recipientId != session.userId) {
      return const Failure<AppNotification>(
        AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
      );
    }
    final current = AppNotification.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    final updated = current.copyWith(readAt: current.readAt ?? clock.nowUtc());
    await (db.update(
      db.notificationsTable,
    )..where((t) => t.notificationId.equals(notificationId))).write(
      NotificationsTableCompanion(
        payloadJson: Value(jsonEncode(updated.toJson())),
      ),
    );
    return Success<AppNotification>(updated);
  }

  @override
  Future<Result<List<AppNotification>>> listSimulatedOutbox(
    UserSession session,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<List<AppNotification>>(err);
    await _ensureReady();
    if (!session.role.isHr) {
      return const Failure<List<AppNotification>>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Simulated email outbox is HR-only.',
        ),
      );
    }
    final rows = await (db.select(
      db.notificationsTable,
    )..where((t) => t.isOutbox.equals(true))).get();
    rows.sort((a, b) => b.createdAtUtc.compareTo(a.createdAtUtc));
    return Success<List<AppNotification>>(
      rows
          .map(
            (r) => AppNotification.fromJson(
              expectJsonMap(jsonDecode(r.payloadJson)),
            ),
          )
          .toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // InterviewRepository
  // ---------------------------------------------------------------------------

  @override
  Future<Result<List<InterviewInvitation>>> listInterviews(
    UserSession session,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<List<InterviewInvitation>>(err);
    await _ensureReady();
    final rows = await db.select(db.interviewsTable).get();
    final all = rows
        .map(
          (r) => InterviewInvitation.fromJson(
            expectJsonMap(jsonDecode(r.payloadJson)),
          ),
        )
        .toList();
    if (session.role.isHr) return Success<List<InterviewInvitation>>(all);

    final ownApps =
        (await (db.select(
              db.applicationsTable,
            )..where((t) => t.candidateId.equals(session.userId))).get())
            .map((a) => a.applicationId)
            .toSet();
    return Success<List<InterviewInvitation>>(
      all.where((i) => ownApps.contains(i.applicationId)).toList(),
    );
  }

  @override
  Future<Result<InterviewInvitation?>> getForApplication(
    UserSession session,
    String applicationId,
  ) async {
    final appRes = await getApplication(session, applicationId);
    if (appRes is Failure<Application>) {
      return Failure<InterviewInvitation?>(appRes.failure);
    }
    final row = await (db.select(
      db.interviewsTable,
    )..where((t) => t.applicationId.equals(applicationId))).getSingleOrNull();
    if (row == null) return const Success<InterviewInvitation?>(null);
    return Success<InterviewInvitation?>(
      InterviewInvitation.fromJson(expectJsonMap(jsonDecode(row.payloadJson))),
    );
  }

  @override
  Future<Result<InterviewInvitation>> scheduleInterview(
    UserSession session, {
    required String applicationId,
    required DateTime scheduledAtUtc,
    required String locationOrLink,
    required String instructions,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<InterviewInvitation>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('interviews:write')) {
      return const Failure<InterviewInvitation>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR managers can schedule interviews.',
        ),
      );
    }
    if (!scheduledAtUtc.toUtc().isAfter(clock.nowUtc())) {
      return const Failure<InterviewInvitation>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Interview time must be in the future.',
        ),
      );
    }
    if (locationOrLink.trim().isEmpty || instructions.trim().isEmpty) {
      return const Failure<InterviewInvitation>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Provide both location/link and candidate instructions.',
        ),
      );
    }

    return db.transaction(() async {
      final replay = await _readIdempotency(
        session.userId,
        'interview.schedule',
        requestId,
      );
      if (replay != null) {
        return Success<InterviewInvitation>(
          InterviewInvitation.fromJson(expectJsonMap(jsonDecode(replay))),
        );
      }

      final appRow = await (db.select(
        db.applicationsTable,
      )..where((t) => t.applicationId.equals(applicationId))).getSingleOrNull();
      if (appRow == null) {
        return const Failure<InterviewInvitation>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Application not found.',
          ),
        );
      }
      final app = Application.fromJson(
        expectJsonMap(jsonDecode(appRow.payloadJson)),
      );
      if (app.status != ApplicationStatus.interviewShortlisted &&
          app.status != ApplicationStatus.interviewInvited) {
        return const Failure<InterviewInvitation>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Shortlist the candidate before scheduling an interview.',
          ),
        );
      }

      final interview = InterviewInvitation(
        interviewId: ids.nextId('itv'),
        applicationId: applicationId,
        scheduledAtUtc: scheduledAtUtc.toUtc(),
        locationOrLink: locationOrLink.trim(),
        instructions: instructions.trim(),
        status: InterviewStatus.scheduled,
        revision: 1,
      );
      await db
          .into(db.interviewsTable)
          .insertOnConflictUpdate(
            InterviewsTableCompanion.insert(
              interviewId: interview.interviewId,
              applicationId: interview.applicationId,
              status: interview.status.name,
              payloadJson: jsonEncode(interview.toJson()),
            ),
          );

      final updatedApp = app.copyWith(
        status: ApplicationStatus.interviewInvited,
        updatedAt: clock.nowUtc(),
        version: app.version + 1,
      );
      await db
          .into(db.applicationsTable)
          .insertOnConflictUpdate(
            ApplicationsTableCompanion.insert(
              applicationId: updatedApp.applicationId,
              jobId: updatedApp.jobId,
              candidateId: updatedApp.candidateId,
              status: updatedApp.status.name,
              version: updatedApp.version,
              payloadJson: jsonEncode(updatedApp.toJson()),
              updatedAtUtc: updatedApp.updatedAt,
            ),
          );

      await _writeAudit(
        action: 'interview.schedule',
        targetType: 'interview',
        targetId: interview.interviewId,
        actorId: session.userId,
        previousState: app.status.name,
        newState: 'interviewInvited',
        correlationId: requestId,
      );
      await _emitNotification(
        recipientId: app.candidateId,
        type: 'interview_invited',
        title: 'Interview scheduled',
        message:
            'Your interview is scheduled for ${scheduledAtUtc.toUtc().toIso8601String()}. '
            'Location/link: ${locationOrLink.trim()}',
        relatedId: applicationId,
        actionRoute: '/candidate/applications/$applicationId',
        eventKey: 'itv_sched:${interview.interviewId}',
      );
      await _writeIdempotency(
        session.userId,
        'interview.schedule',
        requestId,
        interview.toJson(),
      );
      return Success<InterviewInvitation>(interview);
    });
  }

  @override
  Future<Result<InterviewInvitation>> updateInterview(
    UserSession session, {
    required String interviewId,
    required DateTime scheduledAtUtc,
    required String locationOrLink,
    required String instructions,
    required InterviewStatus status,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<InterviewInvitation>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('interviews:write')) {
      return const Failure<InterviewInvitation>(
        AppFailure(code: FailureCode.forbidden, message: 'HR managers only.'),
      );
    }

    return db.transaction(() async {
      final row = await (db.select(
        db.interviewsTable,
      )..where((t) => t.interviewId.equals(interviewId))).getSingleOrNull();
      if (row == null) {
        return const Failure<InterviewInvitation>(
          AppFailure(
            code: FailureCode.notFound,
            message: 'Interview not found.',
          ),
        );
      }
      final current = InterviewInvitation.fromJson(
        expectJsonMap(jsonDecode(row.payloadJson)),
      );
      final updated = InterviewInvitation(
        interviewId: current.interviewId,
        applicationId: current.applicationId,
        scheduledAtUtc: scheduledAtUtc.toUtc(),
        locationOrLink: locationOrLink.trim(),
        instructions: instructions.trim(),
        status: status,
        candidateAcknowledgedAt: status == InterviewStatus.rescheduled
            ? null
            : current.candidateAcknowledgedAt,
        revision: current.revision + 1,
      );
      await db
          .into(db.interviewsTable)
          .insertOnConflictUpdate(
            InterviewsTableCompanion.insert(
              interviewId: updated.interviewId,
              applicationId: updated.applicationId,
              status: updated.status.name,
              payloadJson: jsonEncode(updated.toJson()),
            ),
          );

      final appRow =
          await (db.select(db.applicationsTable)
                ..where((t) => t.applicationId.equals(current.applicationId)))
              .getSingleOrNull();
      if (appRow != null) {
        final app = Application.fromJson(
          expectJsonMap(jsonDecode(appRow.payloadJson)),
        );
        if (status == InterviewStatus.completed) {
          final doneApp = app.copyWith(
            status: ApplicationStatus.interviewCompleted,
            updatedAt: clock.nowUtc(),
            version: app.version + 1,
          );
          await db
              .into(db.applicationsTable)
              .insertOnConflictUpdate(
                ApplicationsTableCompanion.insert(
                  applicationId: doneApp.applicationId,
                  jobId: doneApp.jobId,
                  candidateId: doneApp.candidateId,
                  status: doneApp.status.name,
                  version: doneApp.version,
                  payloadJson: jsonEncode(doneApp.toJson()),
                  updatedAtUtc: doneApp.updatedAt,
                ),
              );
        }
        await _emitNotification(
          recipientId: app.candidateId,
          type: 'interview_updated',
          title: 'Interview ${status.name}',
          message:
              'Interview status updated to ${status.name} '
              '(${scheduledAtUtc.toUtc().toIso8601String()}).',
          relatedId: app.applicationId,
          actionRoute: '/candidate/applications/${app.applicationId}',
          eventKey: 'itv_upd:${updated.interviewId}:v${updated.revision}',
        );
      }

      await _writeAudit(
        action: 'interview.update.${status.name}',
        targetType: 'interview',
        targetId: interviewId,
        actorId: session.userId,
        previousState: current.status.name,
        newState: status.name,
        correlationId: requestId,
      );
      return Success<InterviewInvitation>(updated);
    });
  }

  @override
  Future<Result<InterviewInvitation>> acknowledgeInterview(
    UserSession session,
    String interviewId,
  ) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<InterviewInvitation>(err);
    await _ensureReady();
    final row = await (db.select(
      db.interviewsTable,
    )..where((t) => t.interviewId.equals(interviewId))).getSingleOrNull();
    if (row == null) {
      return const Failure<InterviewInvitation>(
        AppFailure(code: FailureCode.notFound, message: 'Interview not found.'),
      );
    }
    final current = InterviewInvitation.fromJson(
      expectJsonMap(jsonDecode(row.payloadJson)),
    );
    final appRes = await getApplication(session, current.applicationId);
    if (appRes is Failure<Application>) {
      return Failure<InterviewInvitation>(appRes.failure);
    }
    final acked = InterviewInvitation(
      interviewId: current.interviewId,
      applicationId: current.applicationId,
      scheduledAtUtc: current.scheduledAtUtc,
      locationOrLink: current.locationOrLink,
      instructions: current.instructions,
      status: current.status,
      candidateAcknowledgedAt: clock.nowUtc(),
      revision: current.revision,
    );
    await db
        .into(db.interviewsTable)
        .insertOnConflictUpdate(
          InterviewsTableCompanion.insert(
            interviewId: acked.interviewId,
            applicationId: acked.applicationId,
            status: acked.status.name,
            payloadJson: jsonEncode(acked.toJson()),
          ),
        );
    return Success<InterviewInvitation>(acked);
  }

  // ---------------------------------------------------------------------------
  // IncidentRepository (Separate from marks; human review only)
  // ---------------------------------------------------------------------------

  @override
  Future<Result<void>> recordEvents(
    UserSession session,
    List<IntegrityEvent> events,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<void>(err);
    await _ensureReady();

    await db.transaction(() async {
      for (final evt in events) {
        await db
            .into(db.integrityEventsTable)
            .insert(
              IntegrityEventsTableCompanion.insert(
                eventId: evt.eventId,
                sessionId: evt.sessionId,
                attemptId: evt.attemptId,
                sequence: evt.sequence,
                type: evt.type.name,
                payloadJson: jsonEncode(evt.toJson()),
              ),
              mode: InsertMode.insertOrIgnore,
            );
        await db
            .into(db.incidentReviewsTable)
            .insert(
              IncidentReviewsTableCompanion.insert(
                eventId: evt.eventId,
                reviewVersion: 1,
                payloadJson: jsonEncode(
                  IncidentReview(
                    eventId: evt.eventId,
                    outcome: IncidentReviewOutcome.pending,
                  ).toJson(),
                ),
              ),
              mode: InsertMode.insertOrIgnore,
            );
      }
    });
    return const Success<void>(null);
  }

  @override
  Future<Result<List<IntegrityEvent>>> listEventsForAttempt(
    UserSession session,
    String attemptId,
  ) async {
    final err = _guardDemoMode(checkOffline: false);
    if (err != null) return Failure<List<IntegrityEvent>>(err);
    await _ensureReady();

    if (session.role.isCandidate) {
      final attemptRow = await (db.select(
        db.attemptsTable,
      )..where((t) => t.attemptId.equals(attemptId))).getSingleOrNull();
      if (attemptRow == null || attemptRow.candidateId != session.userId) {
        return const Failure<List<IntegrityEvent>>(
          AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
        );
      }
    }

    final rows = await (db.select(
      db.integrityEventsTable,
    )..where((t) => t.attemptId.equals(attemptId))).get();
    rows.sort((a, b) => a.sequence.compareTo(b.sequence));
    return Success<List<IntegrityEvent>>(
      rows
          .map(
            (r) => IntegrityEvent.fromJson(
              expectJsonMap(jsonDecode(r.payloadJson)),
            ),
          )
          .toList(),
    );
  }

  @override
  Future<Result<Map<String, IncidentReview>>> listReviewsForAttempt(
    UserSession session,
    String attemptId,
  ) async {
    final eventsRes = await listEventsForAttempt(session, attemptId);
    if (eventsRes is Failure<List<IntegrityEvent>>) {
      return Failure<Map<String, IncidentReview>>(eventsRes.failure);
    }
    final eventIds = (eventsRes as Success<List<IntegrityEvent>>).value
        .map((e) => e.eventId)
        .toSet();
    final rows = await db.select(db.incidentReviewsTable).get();
    final map = <String, IncidentReview>{};
    for (final r in rows) {
      if (eventIds.contains(r.eventId)) {
        map[r.eventId] = IncidentReview.fromJson(
          expectJsonMap(jsonDecode(r.payloadJson)),
        );
      }
    }
    return Success<Map<String, IncidentReview>>(map);
  }

  @override
  Future<Result<IncidentReview>> reviewIncident(
    UserSession session, {
    required String eventId,
    required IncidentReviewOutcome outcome,
    required String reason,
    required int expectedReviewVersion,
    required String requestId,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<IncidentReview>(err);
    await _ensureReady();
    if (!session.role.isHr || !session.hasPermission('incidents:review')) {
      return const Failure<IncidentReview>(
        AppFailure(
          code: FailureCode.forbidden,
          message: 'Only authorized HR reviewers can review integrity events.',
        ),
      );
    }
    if (reason.trim().isEmpty) {
      return const Failure<IncidentReview>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Provide a clear human review reason.',
        ),
      );
    }

    return db.transaction(() async {
      final row = await (db.select(
        db.incidentReviewsTable,
      )..where((t) => t.eventId.equals(eventId))).getSingleOrNull();
      final current = row == null
          ? IncidentReview(
              eventId: eventId,
              outcome: IncidentReviewOutcome.pending,
            )
          : IncidentReview.fromJson(expectJsonMap(jsonDecode(row.payloadJson)));

      if (current.reviewVersion != expectedReviewVersion) {
        return const Failure<IncidentReview>(
          AppFailure(
            code: FailureCode.conflict,
            message: 'Incident review changed elsewhere. Refresh and retry.',
          ),
        );
      }

      final updated = IncidentReview(
        eventId: eventId,
        reviewerId: session.userId,
        outcome: outcome,
        reason: reason.trim(),
        reviewedAtUtc: clock.nowUtc(),
        candidateExplanation: current.candidateExplanation,
        reviewVersion: current.reviewVersion + 1,
      );
      await db
          .into(db.incidentReviewsTable)
          .insertOnConflictUpdate(
            IncidentReviewsTableCompanion.insert(
              eventId: updated.eventId,
              reviewVersion: updated.reviewVersion,
              payloadJson: jsonEncode(updated.toJson()),
            ),
          );
      await _writeAudit(
        action: 'incident.review.${outcome.name}',
        targetType: 'incident',
        targetId: eventId,
        actorId: session.userId,
        previousState: current.outcome.name,
        newState: outcome.name,
        correlationId: requestId,
      );
      return Success<IncidentReview>(updated);
    });
  }

  @override
  Future<Result<IncidentReview>> submitCandidateExplanation(
    UserSession session, {
    required String eventId,
    required String explanation,
  }) async {
    final err = _guardDemoMode();
    if (err != null) return Failure<IncidentReview>(err);
    await _ensureReady();
    if (!session.role.isCandidate) {
      return const Failure<IncidentReview>(
        AppFailure(code: FailureCode.forbidden, message: 'Candidate only.'),
      );
    }
    if (explanation.trim().isEmpty) {
      return const Failure<IncidentReview>(
        AppFailure(
          code: FailureCode.validation,
          message: 'Explanation cannot be empty.',
        ),
      );
    }

    final eventRow = await (db.select(
      db.integrityEventsTable,
    )..where((t) => t.eventId.equals(eventId))).getSingleOrNull();
    if (eventRow == null) {
      return const Failure<IncidentReview>(
        AppFailure(code: FailureCode.notFound, message: 'Event not found.'),
      );
    }
    final attemptRow = await (db.select(
      db.attemptsTable,
    )..where((t) => t.attemptId.equals(eventRow.attemptId))).getSingleOrNull();
    if (attemptRow == null || attemptRow.candidateId != session.userId) {
      return const Failure<IncidentReview>(
        AppFailure(code: FailureCode.forbidden, message: 'Access denied.'),
      );
    }

    final row = await (db.select(
      db.incidentReviewsTable,
    )..where((t) => t.eventId.equals(eventId))).getSingleOrNull();
    final current = row == null
        ? IncidentReview(
            eventId: eventId,
            outcome: IncidentReviewOutcome.pending,
          )
        : IncidentReview.fromJson(expectJsonMap(jsonDecode(row.payloadJson)));

    final updated = IncidentReview(
      eventId: eventId,
      reviewerId: current.reviewerId,
      outcome: current.outcome,
      reason: current.reason,
      reviewedAtUtc: current.reviewedAtUtc,
      candidateExplanation: explanation.trim(),
      reviewVersion: current.reviewVersion + 1,
    );
    await db
        .into(db.incidentReviewsTable)
        .insertOnConflictUpdate(
          IncidentReviewsTableCompanion.insert(
            eventId: updated.eventId,
            reviewVersion: updated.reviewVersion,
            payloadJson: jsonEncode(updated.toJson()),
          ),
        );
    return Success<IncidentReview>(updated);
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  static DateTime _computeQuestionDeadline({
    required DateTime now,
    required DateTime examDeadline,
    required Assessment assessment,
    required QuestionDraft question,
  }) {
    if (!assessment.perQuestionTimerEnabled) return examDeadline;
    final limitMs = question.timeLimitMs ?? assessment.defaultQuestionTimeMs;
    if (limitMs == null) return examDeadline;
    final candidateEnd = now.add(Duration(milliseconds: limitMs));
    return candidateEnd.isBefore(examDeadline) ? candidateEnd : examDeadline;
  }

  static int _stableSeed(String input) {
    var hash = 2166136261;
    for (final code in input.codeUnits) {
      hash ^= code;
      hash = (hash * 16777619) & 0x7FFFFFFF;
    }
    return hash;
  }

  static List<_PinnedQuestion> _decodePinnedQuestions(String rawJson) {
    final list = jsonDecode(rawJson) as List<Object?>;
    return list.map((e) => _PinnedQuestion.fromJson(expectJsonMap(e))).toList();
  }

  static Map<String, _AcceptedAnswerEntry> _decodeAcceptedAnswers(
    String rawJson,
  ) {
    final map = expectJsonMap(jsonDecode(rawJson));
    return map.map(
      (k, v) => MapEntry(k, _AcceptedAnswerEntry.fromJson(expectJsonMap(v))),
    );
  }

  static String _encodeAcceptedAnswers(
    Map<String, _AcceptedAnswerEntry> entries,
  ) {
    return jsonEncode(entries.map((k, v) => MapEntry(k, v.toJson())));
  }
}

class _PinnedQuestion {
  const _PinnedQuestion({
    required this.attemptQuestionId,
    required this.position,
    required this.question,
    required this.shuffledOptions,
  });

  final String attemptQuestionId;
  final int position;
  final QuestionDraft question;
  final List<QuestionOption> shuffledOptions;

  Map<String, Object?> toJson() => <String, Object?>{
    'attemptQuestionId': attemptQuestionId,
    'position': position,
    'question': question.toJson(),
    'shuffledOptions': shuffledOptions.map((o) => o.toJson()).toList(),
  };

  factory _PinnedQuestion.fromJson(Map<String, Object?> json) =>
      _PinnedQuestion(
        attemptQuestionId: json['attemptQuestionId']! as String,
        position: (json['position']! as num).toInt(),
        question: QuestionDraft.fromJson(expectJsonMap(json['question'])),
        shuffledOptions: (json['shuffledOptions']! as List<Object?>)
            .map((e) => QuestionOption.fromJson(expectJsonMap(e)))
            .toList(),
      );
}

class _AcceptedAnswerEntry {
  const _AcceptedAnswerEntry({
    required this.questionId,
    this.optionId,
    required this.sequence,
  });

  final String questionId;
  final String? optionId;
  final int sequence;

  Map<String, Object?> toJson() => <String, Object?>{
    'questionId': questionId,
    'optionId': optionId,
    'sequence': sequence,
  };

  factory _AcceptedAnswerEntry.fromJson(Map<String, Object?> json) =>
      _AcceptedAnswerEntry(
        questionId: json['questionId']! as String,
        optionId: json['optionId'] as String?,
        sequence: (json['sequence']! as num).toInt(),
      );
}
