# Android client architecture and contracts

**Version:** 1.1 | **Scope:** Flutter Android, Kotlin bridges, Supabase and Groq. The Android entry point uses Supabase Auth and membership reads; the business workflow API contracts below describe the remaining migration.

## 1. Architecture

Use a feature-first Clean Architecture approach adapted to Flutter. Keep the domain layer lightweight; add use cases for business rules and coordination, not for trivial getters. Riverpod provides dependency injection and application state. Views render typed states and send intents; repositories own data synchronization; native services encapsulate platform operations.

```mermaid
flowchart TD
 UI[Flutter widgets and GoRouter] --> APP[Riverpod controllers / use cases]
 APP --> DOM[Pure Dart entities and repository interfaces]
 DATA[Data repository implementations] --> DOM
 DATA --> MOCK[Deterministic local mock authority]
 DATA --> DB[Drift / SQLite non-sensitive metadata]
 DATA -. connected .-> API[Supabase Flutter data adapter]
 API --> AUTH[Supabase Auth]
 API --> EDGE[Supabase Edge Functions]
 API --> STORAGE[Private Supabase Storage]
 EDGE --> PG[Supabase PostgreSQL with RLS and transactional functions]
 EDGE --> STORAGE
 EDGE --> GROQ[Groq CV evidence drafting]
 APP --> PORT[Domain native capability interfaces]
 NATIVE[Kotlin plugin implementation] --> PORT
 NATIVE --> OS[CameraX / AudioRecord / secure window / ONNX Runtime]
```

Dependency direction is inward: presentation -> application -> domain; data and native adapters implement domain interfaces. Compose dependencies in `app/providers`. Domain imports neither Flutter nor Supabase, Drift, Riverpod or Android code. No circular imports. Cross-feature coordination uses application services and domain contracts, not imports into another feature's screens. One source of truth per mutable entity; do not duplicate exam state between route, widget and repository.

## 2. Target repository layout

```text
AGENTS.md
.env.example                  # non-secret local configuration template
android/                      # Android Gradle/Kotlin host only
assets/
  fixtures/                   # fictional JSON/PDF, no real PII
  models/                     # approved, checksum-verified assets only
lib/
  main.dart
  app/
    app.dart
    config/                   # mode and non-secret environment settings
    providers/                # composition root and repository bindings
    router/
    theme/
  core/
    errors/                   # typed Failure / Result, mapping
    time/                     # Clock, monotonic deadline abstraction
    network/                  # Supabase client configuration and DTO transport
    storage/                  # Drift DB, migrations, secure store adapter
    security/                 # access checks, redaction, session cleanup
    native/                   # typed bridge client
    ui/                       # shared accessible components
  features/
    auth/
    jobs/
    applications/
    cv_review/
    notifications/
    assessments/
    exam_attempt/
    proctoring/
    results/
    interviews/
    settings/
  shared/                     # small shared domain types and formatting
packages/
  secure_exam/                # local Flutter Android plugin (Kotlin)
    lib/
    android/src/main/kotlin/
    android/src/test/kotlin/
    android/src/androidTest/kotlin/
  mobile_ai/                  # optional Android inference plugin, only when needed
    lib/
    android/
test/                         # mirrors lib; unit/widget and fixtures
integration_test/             # end-to-end demo flows
supabase/                     # connected track; migrations, functions and synthetic seeds
  migrations/
  functions/
  tests/                      # database/RLS regression tests
pubspec.yaml
pubspec.lock
```

Each feature uses `presentation/`, `application/`, `domain/`, `data/` when needed. Data may contain `dto/`, `repositories/` and `sources/`; domain contains `entities/`, `repositories/`, `use_cases/`. Avoid empty placeholder directories. Native ownership: `secure_exam` owns window/lifecycle, CameraX, AudioRecord and session coordinator; `mobile_ai` (when separated) owns pure inference/pre/post-processing only, no second camera or mic. Prefer one plugin initially if splitting complicates lifecycle; log decision.

Naming: Dart files snake_case, types PascalCase, members lowerCamelCase. Kotlin types PascalCase, package names lowercase. JSON camelCase; database snake_case. Tests `*_test.dart`; repository interface e.g. `ApplicationRepository`; implementations `MockApplicationRepository`, future `RemoteApplicationRepository`. Keep generated files as per tool convention, not manually edited.

## 3. Runtime and environments

- The Android entry point starts with Supabase email/password sign-in and verifies the session and server-managed membership before showing the account screen. Supply only the project URL and publishable key to Android. Missing configuration or unavailable identity verification blocks entry. HTTP loopback is restricted to debug builds.
- Mock accounts, Drift fixtures, and role switching remain available to the legacy test harness while business workflows are ported. The connected entry point does not import that harness. No real PII is used in development or QA. Sensor tests use informed volunteers or synthetic inputs only.
- Keep access and refresh tokens in Android Keystore-backed storage. Do not log private payloads in debug or release builds.
- Local mocks emulate server authorization, version conflicts, idempotency and failure cases; not a security boundary. Use single transactional local state (Drift or test fake), not disconnected per-screen fixtures. Inject a clock, deterministic random source and failure toggles through test/demo providers.

## 4. Domain model (canonical vocabulary)

Use immutable typed models, opaque string IDs, UTC ISO-8601 timestamps for interchange, integer milliseconds for durations, and integer scoring units (e.g. hundredths of a point) for precise grading. No double-based equality for marks. Nullable fields represent absence, never substitute fake evidence. `version` is an optimistic concurrency token. Internal enum serialization must match these values.

| Entity | Essential fields |
|---|---|
| UserSession | userId, role (`candidate`, `hrReviewer`, `hrManager`), organizationId? (HR), permissions[], demoMode |
| CandidateProfile | candidateId, displayName, email, phone?, education?, skills[], portfolioUrls[], updatedAt |
| Job | jobId, organizationId, title, description, category (`business`, `technical`), requirements[], applicationDeadlineUtc, status (`draft`, `published`, `closed`), version |
| JobRequirement | requirementId, label, type (`required`, `preferred`), rubric, order |
| CvDocument | documentId, applicationId, filename, mimeType, sizeBytes, sha256?, uploadState, processingState (`pending`, `processing`, `ready`, `failed`), version |
| CvInsight | insightId, applicationId, cvVersion, requirementFindings[], highlights[], unknowns[], generatedAt, modelVersion?, source (`mock`, `remote`) |
| RequirementFinding | requirementId, status (`evidenced`, `mentioned`, `notFound`, `needsReview`), explanation, evidence[] |
| EvidenceReference | documentId, cvVersion, pageNumber (1-based), excerpt, section?, extractionQuality? |
| Application | applicationId, jobId, candidateId, cvDocumentId?, formResponses, status, submittedAt?, updatedAt, version |
| RecruitmentDecision | decisionId, applicationId, actorId, action, reasonCode, privateNote?, candidateMessage?, createdAt |
| Assessment | assessmentId, jobId, version, title, mode, publishedState, durationMs, questionPolicy, questionsCount, passPercent, proctoringPolicyId |
| QuestionDraft | questionId, category, difficulty, prompt, options[], correctOptionId, pointsUnits, penaltyUnits, timeLimitMs? |
| CandidateQuestion | questionId, attemptQuestionId, position, prompt, shuffledOptions[], deadlineUtc, questionVersion; NO correctOptionId or rationale before release |
| ExamInvitation | invitationId, applicationId, assessmentId, assessmentVersion, opensAt, closesAt, allowedAttempts, status |
| ExamAttempt | attemptId, invitationId, state, currentPosition, examDeadlineUtc, questionDeadlineUtc?, revision, lastAckSequence, startedAt?, submittedAt? |
| AnswerDraft | attemptId, attemptQuestionId, optionId?, sequence, locallySavedAt; persisted only under approved storage policy |
| AnswerReceipt | attemptId, attemptQuestionId, acceptedOptionId?, sequence, disposition, lockedAt?, revision |
| ExamResult | attemptId, assessmentVersion, earnedUnits, maxUnits, correctCount, wrongCount, unansweredCount, sectionScores[], passed, publicationStatus |
| MonitoringPolicy | policyId, version, cameraRequired, micRequired, visionEnabled, vadEnabled, evidenceMode, accommodationOverrides |
| IntegrityEvent | eventId, attemptId, sequence, type, elapsedMs, occurredAtUtc?, durationMs?, confidence?, modelVersion?, evidenceRef?, source, schemaVersion |
| IncidentReview | eventId, reviewerId, outcome (`pending`, `dismissed`, `needsClarification`, `confirmedPolicyIssue`), reason, reviewedAt?, candidateExplanation? |
| Notification | notificationId, recipientId, type, title, message, relatedId?, createdAt, readAt?, deliveryState |
| InterviewInvitation | interviewId, applicationId, scheduledAtUtc, locationOrLink, instructions, status |
| AuditEvent | auditId, action, targetType, targetId, actorId, createdAt, previousState?, newState?, correlationId |

Application and attempt state enums are defined in [recruitment](recruitment.md) and [exam-engine](exam-engine.md); do not invent aliases. Status of document processing, attempt and application are separate. Never persist production answer keys on a candidate device. A synthetic mock grader may contain keys for fixture questions only; exclude mock grading assets from connected builds.

## 5. Repository interfaces (conceptual Dart signatures)

Use typed results/failures, not dynamic maps in UI. DTOs map at adapter boundary. These signatures describe intent; choose exact return types with implementation and preserve semantics.

```dart
abstract interface class RecruitmentRepository {
  Future<Job> saveJob(JobDraft draft, {required String requestId});
  Future<Job> getJob(String jobId);
  Future<Application> submitApplication(ApplicationDraft draft,
      {required String requestId});
  Future<CvInsight> getCvInsight(String applicationId);
  Future<Application> decide(String applicationId, DecisionInput input,
      {required int expectedVersion, required String requestId});
}
abstract interface class ExamRepository {
  Future<AttemptSnapshot> start(String invitationId, String requestId);
  Future<AttemptSnapshot> resume(String attemptId);
  Future<AnswerReceipt> saveAnswer(AnswerCommand command);
  Future<AttemptSnapshot> advance(AdvanceCommand command);
  Future<SubmissionReceipt> submit(SubmitCommand command);
  Future<ExamResult> getReleasedResult(String attemptId);
}
abstract interface class ProctoringPort {
  Future<CapabilityReport> capabilities();
  Future<void> start(ProctoringConfig config);
  Stream<NativeEvent> get events;
  Future<void> stop(String sessionId);
}
```

Other interfaces: AuthRepository, NotificationRepository, AssessmentRepository (HR drafts and publishing), IncidentRepository, InterviewRepository, SecureStore, Clock, AttachmentStore. Access through Riverpod providers; override in tests. Cancel listeners and asynchronous operations on disposal; use generation/session identifiers to ignore stale callbacks.

## 6. Connected API and authorization

The routes below are logical HTTPS JSON contracts. Map authenticated routes below `/functions/v1/api/v1` on Supabase (the `api` Edge Function with versioned routes). Use the publishable key as `apikey` and the signed-in user's Supabase Auth JWT as `Authorization: Bearer`. Serve the anonymous published-job summary through a separate read-only `public-jobs` function, returning allowlisted fields with rate limiting. User routes verify the JWT, then resolve role, organization and job assignment from server-managed membership. Request `userId`, `orgId` and client-editable metadata grant no authority.

Enforce least-privilege grants and default-deny RLS on every Data API-exposed table and private Storage object. Use a caller-scoped database client for user requests. Keep answer keys, internal notes, outbox processing and unauthorized results outside client-readable tables or projections; RLS scopes rows and does not hide individual columns. Keep staff and worker privileges separate. Critical mutations call transactional PostgreSQL functions with explicit ownership, membership and state checks. Prefer invoker rights; narrowly scope and audit any elevated functions, fix their search path, and restrict `EXECUTE`. The service credential bypasses RLS and is reserved for controlled backend jobs.

The connected job workspace currently uses authenticated PostgreSQL RPCs for paged discovery and versioned job changes. Managers are scoped to their organization. Reviewers need a server-managed `job_assignments` row for the job and the corresponding membership permission. `jobs:read` permits access to the assigned job, `applications:review` permits access to its applicant records, CV insights and decisions, and `results:read` permits access to its result rows. PostgreSQL evaluates both on each request. The Android account rechecks membership on foreground resume, token refresh and once per minute while active.

The anonymous `public-jobs` Edge Function returns a single unexpired published listing from a fixed service-only projection. Keep the base jobs table unavailable to anonymous callers. The handler limits requests per warm instance. Shared gateway rate limiting and hosted Edge verification are part of staging acceptance.

Mutations require `Idempotency-Key`; versioned decisions include expected version or `If-Match`; retry identical request ID and payload. Pagination uses `cursor`, `limit` (default 20), and stable ordering. Return authoritative timestamps, revision and request ID. Handle 401/403/409/429/5xx explicitly in the UI.

| Method & path | Request / response summary |
|---|---|
| GET `/me` | Session/permissions |
| GET/POST `/jobs` | List scoped jobs / create draft |
| GET/PATCH `/jobs/{id}` | Detail / edit draft or allowed fields |
| POST `/jobs/{id}/publish`, `/close` | Expected version; updated job |
| GET `/public/jobs/{slug}` | Minimal published job metadata only |
| POST `/uploads` | Check ownership/purpose, MIME and size; issue a short-lived upload token for a fixed private Storage object |
| POST `/uploads/{id}/complete` | Validate uploaded bytes and state; return document receipt and queue scan/extraction |
| POST `/applications` | jobId, form responses, documentId; submitted application |
| GET `/applications` | Own or authorized job applications; filters/cursor |
| GET `/applications/{id}` | Scoped detail |
| PATCH `/applications/{id}/clarification` | Requested field changes and expected version |
| GET `/applications/{id}/cv-insights` | Processing state, insight and evidence |
| POST `/applications/{id}/decisions` | action, reason, candidateMessage?, expectedVersion; updated application |
| GET/POST `/assessments` | Scoped list / HR draft |
| PATCH `/assessments/{id}` | Edit draft config and question references |
| POST `/assessments/{id}/publish` | Validated immutable version |
| POST `/applications/{id}/invitations` | Published assessment version, window, attempt policy |
| GET `/invitations/{id}` | Candidate-specific eligibility and policy |
| POST `/invitations/{id}/attempts` | Start with idempotency key; authoritative snapshot |
| GET `/attempts/{id}` | Resume snapshot; serverNowUtc, revision, current question and deadlines |
| PUT `/attempts/{id}/answers/{attemptQuestionId}` | optionId/null, sequence, revision; answer receipt |
| POST `/attempts/{id}/advance` | attemptQuestionId, revision, optional final answer; next snapshot |
| POST `/attempts/{id}/heartbeat` | last revision, health summary; authoritative time/status |
| POST `/attempts/{id}/submit` | last known revision and request ID; final receipt |
| POST `/attempts/{id}/events` | bounded event batch; per-event acknowledgments |
| GET `/attempts/{id}/result` | Candidate sees only published result; HR scoped result |
| GET `/assessments/{id}/results` | HR result list and filters |
| POST `/events/{id}/review` | outcome, reason, review version |
| POST `/assessments/{id}/shortlist` | Explicit application IDs and reasons; audit |
| POST `/assessments/{id}/publish-results` | Selected released results and expected revision |
| GET `/notifications`; PATCH `/notifications/{id}` | List; mark read |
| POST `/applications/{id}/interviews` | Date/time, instructions, scope; invitation |

Example mock snapshot (server-like authority; synthetic values):

```json
{
  "attemptId":"att_demo_01", "state":"inProgress", "revision":3,
  "serverNowUtc":"2027-01-10T10:00:00Z",
  "examDeadlineUtc":"2027-01-10T10:20:00Z",
  "question":{"attemptQuestionId":"aq_001","position":1,"total":20,
    "prompt":"Which data structure is FIFO?",
    "options":[{"id":"o1","text":"Stack"},{"id":"o2","text":"Queue"}],
    "deadlineUtc":"2027-01-10T10:00:45Z"},
  "lastAckSequence":0
}
```

Example error: `{"code":"VERSION_CONFLICT","message":"Refresh and try again.","requestId":"r_demo","fieldErrors":{}}`. Treat response schema as versioned. Failure mapping: validation 400/422, auth 401, permission 403, unavailable resource 404, conflict 409, expired attempt 410, rate limit 429 with Retry-After, server 5xx; offline/timeouts distinguish uncertain mutation result from confirmed failure. No raw server stack traces in UI. If Supabase Realtime is later needed, use authorized change hints only and fetch authoritative state after reconnect. Demo mode makes no network calls.

### Public hiring flow contracts (migration 20261206000001)

| Caller | Contract |
|---|---|
| anon/authenticated | `list_public_jobs(offset)`, `submit_public_application(job, name, email, phone, responses, consent)` -> `{application_id, upload_path}`, Storage insert to `cv-documents/<upload_path>`, `finalize_public_application(id, path, file_name)` |
| authenticated HR | `register_company(company, full_name)`, `list_job_applicants(job)`, `decide_application(id, shortlist/reject, version, note)`, `create_assessment(job, title, instructions, minutes, pass_percent, questions, request_id)`, `list_job_assessments(job)`, `release_results(ids)`, Storage read of CVs, Edge Function `invite-candidates` |
| authenticated candidate | `register_candidate_login()`, `list_my_exams()`, `start_exam(invitation)`, `save_exam_answer(attempt, question, option)`, `submit_exam(attempt)` |
| service role (Edge Function) | `authorize_exam_invitations` (called with the HR JWT), `find_account_by_email`, `issue_exam_invitation`, `record_email_delivery`, Auth admin users API |

Forms and screening (migration 20261207000001):

| Caller | Contract |
|---|---|
| anon/authenticated | `get_public_form(slug)`, `submit_form_application(slug, name, email, phone, responses, consent)` -> `{application_id, upload_path}`, Storage insert, `finalize_form_application(id, path, file_name)` (queues screening), Edge Function `screen-application {application_id}` (acknowledges at once, screens in the background) |
| authenticated HR manager | `save_application_form(job, title, intro, fields, screening)`, `get_application_form(job)`, `set_form_open(job, open)` |
| authenticated HR | `list_job_applicants` (now with `screening_status`, `match_score`, `recommendation`, `shortlist_source`), `get_application_screening(application)`, Edge Function `screen-application {job_id, retry}` with the HR JWT |
| service role | `claim_screening`, `complete_screening` (applies the auto-shortlist) |

The public site lives in `web/` (static, Vercel); `tool/deploy_web.ps1` publishes it. Flutter access lives in `lib/features/hiring/data/hiring_api.dart` behind the `HiringApi` interface.

## 7. PostgreSQL, local storage and synchronization

Supabase PostgreSQL is the connected source of truth for memberships, jobs, applications, CV metadata/evidence, assessments, attempts, receipts, results, incident metadata, notifications and audit. Store PDFs in the private `cv-documents` bucket; PostgreSQL records their object IDs, version, processing state and access scope. Use versioned SQL migrations, `timestamptz` for authoritative UTC timestamps, foreign keys, appropriate unique constraints and indexes on ownership and policy predicates. Scope mutation deduplication to actor and operation; persist state change, receipt, audit and notification/outbox entries in one transaction where applicable. Local databases start without seeded users, organizations or jobs. Database tests create only synthetic rows in transactions that roll back.

When approved, an internal worker claims a versioned CV processing job, scans and extracts text, and calls Groq with minimized, page-labeled evidence. Validate the response against the expected schema and the source pages before saving it. Ignore results for superseded CV versions and route failures to manual review. Never send exam content or sensor data to Groq.

Drift tables for demo entities (jobs, applications, document metadata, decisions, assessments, invitations, attempts, answer drafts/receipts, event metadata, notifications, outbox, audit) and schema version. Use corresponding constraints and transaction behavior in the demo and test its migrations and demo-only reset. Store only synthetic PDFs and evidence in the demo app-private directory. Connected CV/evidence caching is disabled by default. Persist sensitive session tokens with secure storage; Drift is not encrypted by default. A future offline sensitive queue requires authenticated encryption and Keystore-managed keys per security spec.

Pending local actions carry owner/session, idempotency key, sequence, state (`queued`, `sending`, `acknowledged`, `failed`), attempts and retryAt. Bounded retry with jitter for transient errors; never blindly retry a rejected decision or expired question. Stale revision => refresh; conflict resolution explicit. Server wins for exam position/score and authoritative recruitment state. Demo process restart restores committed mock state; never recreate authority or regenerate question order on widget rebuild.

## 8. Native boundary and lifecycle

`secure_exam` method/event protocol defined in [ai-proctoring](ai-proctoring.md). One active native monitoring session per process. Kotlin owns sensor lifecycle and background executors; Flutter receives small typed events, not raw video/audio frames. A native preview surface is optional; use a single CameraX provider with Preview + ImageAnalysis, no parallel Flutter camera plugin capture. Stop capture on app background, activity detach, submission, cancellation, permission loss or process teardown. Native and Dart layers use matching session IDs and schema version; ignore late events after stop.

## 9. Architecture verification

Unit-test domain transitions and grading, fake clocks, typed errors and repository idempotency. Widget-test guards and async states. Test demo recovery and connected cross-device workflows separately. Test migrations, RLS/grants, Storage paths, JWT rejection and transaction races in local/staging Supabase with separate candidate and HR accounts across organizations. Native-test the bridge, lifecycle, permissions and secure windows. See [workflow](workflow.md) and [tasks](tasks.md) for release gates.
