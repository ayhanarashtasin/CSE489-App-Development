import 'package:drift/drift.dart';

part 'demo_database.g.dart';

class JobsTable extends Table {
  TextColumn get jobId => text()();
  TextColumn get organizationId => text()();
  TextColumn get status => text()();
  TextColumn get category => text()();
  IntColumn get version => integer()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAtUtc => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {jobId};
}

class ApplicationDraftsTable extends Table {
  TextColumn get candidateId => text()();
  TextColumn get jobId => text()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAtUtc => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {candidateId, jobId};
}

class ApplicationsTable extends Table {
  TextColumn get applicationId => text()();
  TextColumn get jobId => text()();
  TextColumn get candidateId => text()();
  TextColumn get status => text()();
  IntColumn get version => integer()();
  TextColumn get payloadJson => text()();
  DateTimeColumn get updatedAtUtc => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {applicationId};

  /// Enforces one application per candidate per job atomically at the DB layer.
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {jobId, candidateId},
  ];
}

class CvDocumentsTable extends Table {
  TextColumn get documentId => text()();
  TextColumn get applicationId => text()();
  IntColumn get version => integer()();
  TextColumn get processingState => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {documentId};
}

class CvInsightsTable extends Table {
  TextColumn get insightId => text()();
  TextColumn get applicationId => text()();
  IntColumn get cvVersion => integer()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {insightId};
}

class DecisionsTable extends Table {
  TextColumn get decisionId => text()();
  TextColumn get applicationId => text()();
  DateTimeColumn get createdAtUtc => dateTime()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {decisionId};
}

class QuestionsTable extends Table {
  TextColumn get questionId => text()();
  TextColumn get category => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {questionId};
}

class AssessmentsTable extends Table {
  TextColumn get assessmentId => text()();
  TextColumn get jobId => text()();
  IntColumn get version => integer()();
  TextColumn get publishedState => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {assessmentId};
}

/// Immutable published assessment version snapshots (assessment + question keys).
class AssessmentSnapshotsTable extends Table {
  TextColumn get assessmentId => text()();
  IntColumn get version => integer()();
  TextColumn get assessmentJson => text()();
  TextColumn get questionsJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {assessmentId, version};
}

class MonitoringPoliciesTable extends Table {
  TextColumn get policyId => text()();
  IntColumn get version => integer()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {policyId};
}

class InvitationsTable extends Table {
  TextColumn get invitationId => text()();
  TextColumn get applicationId => text()();
  TextColumn get candidateId => text()();
  TextColumn get assessmentId => text()();
  IntColumn get assessmentVersion => integer()();
  TextColumn get status => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {invitationId};
}

class AttemptsTable extends Table {
  TextColumn get attemptId => text()();
  TextColumn get invitationId => text()();
  TextColumn get candidateId => text()();
  TextColumn get assessmentId => text()();
  IntColumn get assessmentVersion => integer()();
  TextColumn get state => text()();
  IntColumn get revision => integer()();
  TextColumn get payloadJson => text()();
  TextColumn get pinnedQuestionsJson => text()();
  TextColumn get acceptedAnswersJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {attemptId};
}

class AnswerDraftsTable extends Table {
  TextColumn get attemptId => text()();
  TextColumn get attemptQuestionId => text()();
  IntColumn get sequence => integer()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {attemptId, attemptQuestionId};
}

class ExamResultsTable extends Table {
  TextColumn get attemptId => text()();
  TextColumn get applicationId => text()();
  TextColumn get assessmentId => text()();
  TextColumn get candidateId => text()();
  TextColumn get publicationStatus => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {attemptId};
}

class IntegrityEventsTable extends Table {
  TextColumn get eventId => text()();
  TextColumn get sessionId => text()();
  TextColumn get attemptId => text()();
  IntColumn get sequence => integer()();
  TextColumn get type => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {eventId};

  /// Enforces per-session sequence deduplication.
  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {sessionId, sequence},
  ];
}

class IncidentReviewsTable extends Table {
  TextColumn get eventId => text()();
  IntColumn get reviewVersion => integer()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {eventId};
}

class NotificationsTable extends Table {
  TextColumn get notificationId => text()();
  TextColumn get recipientId => text()();
  BoolColumn get isOutbox => boolean().withDefault(const Constant(false))();
  TextColumn get dedupKey => text().nullable()();
  DateTimeColumn get createdAtUtc => dateTime()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {notificationId};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {dedupKey},
  ];
}

class InterviewsTable extends Table {
  TextColumn get interviewId => text()();
  TextColumn get applicationId => text().unique()();
  TextColumn get status => text()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {interviewId};
}

class AuditEventsTable extends Table {
  TextColumn get auditId => text()();
  TextColumn get targetType => text()();
  TextColumn get targetId => text()();
  DateTimeColumn get createdAtUtc => dateTime()();
  TextColumn get payloadJson => text()();

  @override
  Set<Column<Object>> get primaryKey => {auditId};
}

class IdempotencyLedgerTable extends Table {
  TextColumn get actorId => text()();
  TextColumn get operation => text()();
  TextColumn get requestId => text()();
  TextColumn get responseJson => text()();
  DateTimeColumn get createdAtUtc => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {actorId, operation, requestId};
}

/// Metadata table introduced in schema v2 to track demo seed state & migration checks.
class DemoMetaTable extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: <Type>[
    JobsTable,
    ApplicationDraftsTable,
    ApplicationsTable,
    CvDocumentsTable,
    CvInsightsTable,
    DecisionsTable,
    QuestionsTable,
    AssessmentsTable,
    AssessmentSnapshotsTable,
    MonitoringPoliciesTable,
    InvitationsTable,
    AttemptsTable,
    AnswerDraftsTable,
    ExamResultsTable,
    IntegrityEventsTable,
    IncidentReviewsTable,
    NotificationsTable,
    InterviewsTable,
    AuditEventsTable,
    IdempotencyLedgerTable,
    DemoMetaTable,
  ],
)
class DemoDatabase extends _$DemoDatabase {
  DemoDatabase(super.executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      if (from < 2) {
        await m.createTable(demoMetaTable);
      }
    },
    beforeOpen: (OpeningDetails details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Clears all tables atomically inside a single SQLite transaction.
  Future<void> clearAllTables() async {
    await transaction(() async {
      for (final table in allTables) {
        await delete(table).go();
      }
    });
  }
}
