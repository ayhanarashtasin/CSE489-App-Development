# AI coding agent workflow, quality gates and handover

**Version:** 1.1 | **Purpose:** Engineering process and decision log for the Android demo and Supabase/Groq connected track.

## 1. Session start

Read AGENTS.md, project, architecture, tech-stack, tasks and relevant feature spec. Inspect repository tree, README if present, git branch/status/diff, existing source and tests, pubspec, Android Gradle config, tooling and devices. Never assume files exist or task is done because a previous agent says so. Identify the next ready task (dependencies DONE), current blockers and any user-changed files. If environment is missing Flutter/Android SDK, produce analysis/source only within requested scope and mark verification blocked; never report fake tests. Do not install large SDKs, download models, connect paid services, push or release without appropriate authorization.

### Project-local skills

Open `HiringManagementSystem/` as the working directory or workspace folder. Codex, OpenCode and Antigravity discover `.agents/skills/`; Claude Code discovers `.claude/skills/` and imports `AGENTS.md` through `CLAUDE.md`. The directories contain real files for Windows checkouts. `skills-lock.json` tracks upstream skills; `hiring-*` skills are maintained here. When editing a `hiring-*` skill, update the Claude Code copy as well.

| Use | Skills |
|---|---|
| Flutter/Dart, Riverpod and role navigation | `flutter-expert`, `flutter-setup-declarative-routing` |
| Recruitment, Drift demo and connected contract boundaries | `hiring-demo-workflows`, `dart-add-unit-test`, `flutter-add-widget-test` |
| Android UI design and accessibility | `hiring-material-design`, `ui-ux-pro-max`, `flutter-build-responsive-layout` |
| Kotlin bridge, CameraX, AudioRecord and gated ONNX experiments | `hiring-native-exam`, `camerax` |

The skills are references. Use the versions, architecture and acceptance criteria in this project; keep its platform and runtime dependency scope.

## 2. Task cycle

1. Select one task from tasks.md. Confirm prerequisites, scope, acceptance criteria and whether native/hardware approval needed. Change status to IN_PROGRESS. Document assumptions.
2. Make a brief plan: affected files, data/state/API changes, tests and privacy risks. Inspect existing implementation and reusable widgets/services. If task changes canonical design, record decision and update spec first.
3. Implement narrow vertical slice: domain rules and test seams, repository/data mapping, application/controller and UI; native changes isolated behind port. For demo, use shared mock authority rather than fake independent screens. No incomplete buttons pretending success.
4. Add tests for happy path, failure and relevant edge cases. Use deterministic clock, fixtures, fake repositories and synthetic incidents. Fix introduced lint/build/test failures. Review diff for unrelated changes, secrets, private data and generated files.
5. Run validation commands appropriate to task; capture actual exit code, environment and output summary. Execute physical tests for native behavior. If unavailable record specific blocker. Inspect representative UI at small screen, large text and dark theme. Do not broaden scope just to fix unrelated pre-existing failures; record them.
6. Update task status and completion evidence, decision log and handover. Report exactly what changed, tests, limitations and next ready task. Only mark DONE if required acceptance evidence exists. Do not silently skip failing checks.

## 3. Coding conventions

- Dart null safety; prefer immutable typed domain models, explicit async states, typed failures and meaningful names. Avoid dynamic maps in presentation, unbounded providers and hidden global mutable state. Use Riverpod dependency overrides for tests. Dispose timers, streams, controllers and native sessions; protect against stale asynchronous callbacks.
- Flutter widgets render state; no repository mutation during build. Use semantics/accessible labels, stable keys in lists and responsive layout. Handle empty, loading, stale, permission, error, retry and cancellation. Use shared theme tokens and components. Avoid duplicated UI logic, unnecessary animations in exam, and nested unbounded scrolls.
- Kotlin: explicit session ownership, structured concurrency/executors, thread-safe events and one result per channel call. CameraX ImageProxy closed in finally, AudioRecord stopped/released, model tensors/session resources released. No heavy inference on main thread. Native permission and capture callbacks guarded by active session ID. No sensitive logcat.
- Keep DTOs separate from domain values; serialization and migration tests. Use optimistic revision/idempotency contracts. Never expose real keys/answers in candidate DTO. Mock/connected implementation boundaries explicit. Keep package choices minimal, validate license/source/version, commit lockfile; no silent dependency upgrades.
- Record nontrivial decisions and tradeoffs below. Do not create architecture layers for their own sake. No unrelated refactors, duplicate code or destructive commands. Respect user work. Commit only if requested; descriptive commits by task ID if authorized.

## 4. Verification commands

Run in actual Flutter root; adjust paths for repo. Commands below are intended checks, not executed results. For Windows use equivalent PowerShell/Gradle wrapper paths. Avoid formatting unrelated pre-existing user changes. For a new repo these commands cover all files.

```bash
flutter --version
flutter doctor -v
flutter pub get
# If relevant models/schema changed and codegen configured:
dart run build_runner build --delete-conflicting-outputs
# Format changed Dart files (or whole project when authorized):
dart format lib test integration_test
flutter analyze
flutter test
# When integration suite and device are available:
flutter test integration_test -d <android-device-id> --dart-define=APP_MODE=demo
# Debug demo APK smoke build:
flutter build apk --debug --dart-define=APP_MODE=demo
```

Native Gradle checks (actual module/task names discovered via wrapper; do not assume exact plugin task):

```bash
cd android
./gradlew tasks
./gradlew testDebugUnitTest
# Connected physical device / emulator where appropriate:
./gradlew connectedDebugAndroidTest
```

Windows: `gradlew.bat`. If a local plugin uses module-specific task names, run corresponding tasks. Use adb/logcat and Flutter DevTools/Android Profiler with synthetic data. At release-candidate task, build demo AAB only if signing/format appropriate and requested; do not publish. `flutter build appbundle --dart-define=APP_MODE=demo` is a build check, not production approval. No upload credentials in CI. Track baseline failures separately, and require no introduced failures plus task-specific tests; unresolved baseline errors block release gate.

For A040–A046, verify the selected environment before running any database command. After Supabase scaffolding exists, start the local stack with `supabase start`, apply pending migrations with `supabase migration up --local`, and run `supabase test db`. Serve Edge Functions against the local stack with CLI-managed Supabase credentials and a fake Groq provider for tests. Do not pass a hosted `.env` to the local stack. Use local or authorized staging only, and review migration/rollback plans before any hosted deployment. Pass just the public Supabase build values to Flutter as specified in [tech-stack.md](tech-stack.md#6-connected-configuration). Never print `.env`; check its ignore status with `git check-ignore -q -- .env`.

## 5. Testing strategy

| Layer | Technique | Representative assertions |
|---|---|---|
| Domain | Pure Dart unit tests | Recruitment state transition, grading integer math, deadlines, rank ties, validation |
| Application | Riverpod/provider tests, fake clock/ports | Single-flight actions, stale response, cancellation, permission recovery, role redirect |
| Data | Repository and Drift in-memory tests | Transactions, migrations, uniqueness, idempotency, version conflict, scoped data |
| Connected backend | Local/staging Supabase tests and fake Groq responses | SQL migrations, JWT/membership, RLS, private Storage paths, transactions, provider failures and citation validation |
| Widget | Flutter widget tests | Loading/empty/error, accessible buttons, timers, form validation, no answer keys |
| End-to-end | integration_test on Android | HR publishes -> candidate submits -> HR reviews -> invite -> exam -> results -> shortlist |
| Native unit | JUnit | Session coordinator, schema mapping, event aggregation, threshold/cooldown, lifecycle state |
| Native device | Instrumentation + manual | FLAG_SECURE, camera/mic grant/revoke, multi-window, background, sensor release |
| AI evaluation | Synthetic/consented reference set and held-out scenes | Detector decode, class precision/recall, event false positives, VAD noise, model latency |
| Performance | Profile/release reference hardware | 30-minute soak, frame time, memory, battery, thermal, repeated start/stop |
| Security/privacy | Negative tests and inspection | Cross-role/ID, PDF path/type, no raw capture/keys/logs, reset, permissions |

Test every new state transition and error path. Avoid arbitrary coverage numbers that incentivize meaningless tests; track meaningful coverage and missing branches. Suggested integration scenarios: duplicate application, clarification loop, CV extraction failure, stale HR decision, closed job, invalid deep link, denied permission, offline near question expiry, lost submit response, clock change, process death, screen lock, score release, review flag dismissed, tied rank, candidate explanation, logout/reset. Include deterministic fake-clock boundary cases. Model tests require separate real-device evidence; fake output is not accuracy evidence.

## 6. Release gates

**Demo milestone:** all applicable tasks verified; synthetic dataset only; demo label everywhere relevant; debug build installs; recruitment + assessment works; no secret/PII; sensor experiments either verified or visibly disabled. If AI tasks blocked, record a reduced non-AI demo scope with owner approval, not full completion.

**Connected staging milestone:** verify A040–A046 using synthetic accounts in separate organizations, test the Android workflow across devices and confirm the demo remains offline.

**Production readiness (separate approval):** verify Supabase auth/tenant isolation, private Storage, authoritative timing/scoring and publication, retention/deletion, incident review, Groq data handling, and credential rotation. Apply privacy/legal, accessibility, signing, current Google Play requirements and on-device model validation as applicable. Gate App Links, Play Integrity and outbound messaging separately if included. A build or staging pass is not production release approval.

## 7. Task evidence template

Append actual evidence to tasks.md or linked handover entry:

```text
Task: Axxx
Status: IN_PROGRESS / PARTIAL / BLOCKED / DONE
Date/session: YYYY-MM-DD / identifier
Scope and changed files:
Acceptance evidence:
Commands + exit codes:
Manual device: model / Android API / build type / scenario / result
Tests added:
Limitations or pre-existing failures:
Decision IDs:
Next action:
```

For blocked work, record precise missing artifact/tool/permission, impact and safe workaround if available. Do not use placeholders like 'tests passed' without execution. Never record sensitive output.

## 8. Decision log (initial proposed decisions)

| ID | Decision | Rationale / alternative | Status |
|---|---|---|---|
| D001 | Android only, single role-based Flutter app | Avoid multi-platform scope; separate apps possible later | Proposed baseline from user scope |
| D002 | Mock-first, no production backend in the initial scope | Android client can be developed independently | Superseded for connected mode by D012 |
| D003 | Riverpod + feature-first layers | Testable DI and modular logic; no premature microservices | Proposed baseline |
| D004 | Native Kotlin owns sensors; one camera/audio path | Avoid plugin contention; Flutter renders status | Proposed baseline |
| D005 | Backend-authoritative future exam timing/grading | Client cannot establish trust; mock simulates contract | Proposed baseline |
| D006 | On-device inference with license/evaluation gate | Reduce continuous upload, preserve privacy; no preapproved model weights | Proposed baseline |
| D007 | Human CV and incident review, separate marks | Reliability/fairness; no automatic rejection from model | Mandatory safety baseline |
| D008 | PDF-only 10 MiB cap, API 29 minimum proposed | Simpler v1; revisit with device/user data | Needs validation |
| D009 | Sequential exam, no backtracking; overall deadline continues offline | Deterministic timing, no cached future questions; accommodations possible | Needs HR validation |
| D010 | Metadata-only monitoring, no raw audio | Data minimization; still evidence deferred | Mandatory default |
| D011 | Exactly 11 docs, embed testing/API/data/design/decisions here | Matches requested package without redundant docs | Applied to documentation |
| D012 | Supabase PostgreSQL/Auth/Storage/Edge Functions and server-side Groq for connected mode | Shared HR/candidate authority and source-linked evidence, with an independent offline demo | Selected by owner request on 2026-12-05; implementation pending A040–A046 |
| D013 | Plain immutable Dart 3 domain models (no freezed/json_serializable) and defer flutter_secure_storage to A041 | Avoids unnecessary codegen overhead/fragility on Dart 3.13 while preserving immutability and Drift codegen; keeps M0 native plugin surface minimal until connected auth needs Android Keystore | Applied in A002 (2026-12-05) |
| D014 | Defer `flutter_pdfview` in favor of safe page-indexed CV viewer backed by `SyntheticPdfBuilder` + `file_picker 13.4.1` bounded streaming | Avoids unverified native third-party PDF `.so` binary / 16 KB page-size risks in M1 demo while supporting exact evidence page jumps (`?page=N`), PDF header/EOF/encryption validation, and safe temp cleanup | Applied in A011–A012 (2026-12-05) |
| D015 | Host Kotlin `secure_exam` bridge inside `android/app/src/main/kotlin/.../secure_exam/` and use Android native `FLAG_KEEP_SCREEN_ON` instead of `wakelock_plus` | Matches `architecture.md` guidance ("Prefer one plugin initially if splitting complicates lifecycle"); gives single Activity/LifecycleOwner ownership of `FLAG_SECURE`, `FLAG_KEEP_SCREEN_ON`, CameraX, AudioRecord, and runtime permissions with zero extra Flutter plugin dependency | Applied in A024–A028 (2026-12-05) |
| D016 | Use the connected Android entry point with email/password and server-managed HR membership; confine legacy mock flows to regression coverage | Replaces the app's demo startup per owner request. A signed-in user can only access connected functionality; unported workflows have no mock fallback. Local Supabase starts unseeded. | Applied in A040/A041 |
| D017 | Use server-provisioned job assignments with explicit reviewer permissions. Keep campaign job mutations manager-scoped and transactional. | Scopes applicant, CV evidence, decision and result reads. Reuses the same Flutter job editor for both repositories. Public job lookup uses a fixed service-only projection. | Applied locally in the first A042 slice |
| D018 | 2026-12-06: Run the connected app against the owner's hosted Supabase project via `run.cmd`, which reads only the public URL and publishable key from `.env`; allow self-service email sign-up that always yields a Candidate | Owner asked for a simple real-device start with no demo accounts. Docker-only local stack and the emulator-only `10.0.2.2` URL blocked phones. HR roles stay server-managed (SQL in the dashboard); no client self-promotion. `.env` is never passed to `--dart-define-from-file` because it holds server keys. | Applied; hosted schema push awaits owner |
| D019 | 2026-12-06: Owner approved an in-app landing page, a public job board, applications without an account, and live email via Resend for exam invitations. Web portal stays out of scope. | Replaces the earlier exclusions of live outbound email and public applications. Server RPCs validate and rate-limit anonymous input; CV uploads require a per-application token. | Applied locally |
| D020 | 2026-12-06: Candidate exam accounts are created by HR invitation with a random temporary password valid for 3 sign-ins (owner choice), enforced server-side by a session registry; no forced password change. | A one-time link was proposed and declined. Credentials expire 7 days after the exam closes; resend issues a new password. | Applied locally |
| D021 | 2026-12-06: Self-service sign-up is for companies only: full name, company, work email and password create a new organization with the caller as HR Manager. Candidates never self-register. | Replaces D018's candidate sign-up. Cannot join an existing company; reviewers stay manager-provisioned. | Applied locally |
| D022 | 2026-12-06: Invitation email uses Resend (3,000 emails/month free) from the `invite-candidates` Edge Function. Without configuration or on failure, HR sees the temporary login once to share manually. | Requires an owned sending domain for delivery to candidates. Password never stored; outbox keeps a redacted body. | Code complete; email untested |
| D023 | 2026-12-06: Connected exams are MCQ, immutable once saved, server-timed with shuffled order, saved per answer and graded in PostgreSQL; results are withheld until HR releases them. Exam screen enables FLAG_SECURE. | Camera/microphone monitoring is not wired into the connected exam yet. | Applied locally |
| D024 | 2026-12-06: Applicants apply through a shareable form link HR builds in the app. Each CV is screened by AI that returns a 0-100 match score with verified evidence, and applicants at or above HR's pass mark are moved to Shortlisted. This supersedes the "AI never assigns suitability scores" wording of the older `cv-evidence-worker` contract for form-link screening. | Owner request. Guardrails kept: the AI never declines anyone; below the pass mark applicants stay in New for human review; auto-shortlist can be switched off per form; the move records `shortlist_source = ai` and an audit row; nobody is contacted until HR invites; HR can reject any applicant. | Applied; live-verified |
| D025 | 2026-12-06: The public form is a small static site (`web/`, no framework) hosted on Vercel at `https://gradgate-apply.vercel.app`, calling Supabase with the publishable key only. | Supabase rewrites HTML served from Edge Functions or Storage to `text/plain` without a custom domain, so the page cannot live there. Strict CSP, no inline scripts, `.env*` excluded from uploads. A custom domain can be attached later. | Applied; live-verified |
| D026 | 2026-12-06: The in-app public job board is hidden (code kept, `LandingScreen.onBrowseJobs` is optional); the landing page now sells the link-and-AI flow. The product name is GradGate. | The owner clarified this is not a job-portal product. Applicants never need the app to apply. | Applied |
| D027 | 2026-12-06: CV text is sent to Groq (`openai/gpt-oss-120b`, configurable with `GROQ_MODEL`) only after removing email addresses, phone numbers, links and the applicant's name. At most 8 pages and 16,000 characters. The form's consent text states that an AI service analyses the CV. Each application is screened exactly once (row-locked claim). Caps: 150 new applications per form per hour, 1,500 screenings per day. Image-only CVs are marked unreadable and go to manual review. | Privacy and cost control for a public, unauthenticated entry point. Excerpts must appear verbatim on the cited CV page or the claim is downgraded to "needs review". | Applied; live-verified |
| D028 | 2026-12-06: The app learns the public form address from the build-time define `PUBLIC_FORM_URL` (set by `deploy-web.cmd`, passed by `run.cmd`). | Avoids a settings table; changing the address needs a rebuild. | Applied |
| D024 | 2026-12-06: Set the application display and brand name to GradGate across Android launcher, Flutter UI, invitation emails, and docs; retain internal Dart package `hr_recruitment`, Android `applicationId = "com.example.hr_recruitment"`, and platform channel IDs until a production store ID is chosen. | Replaces provisional working name `HR Recruitment` without breaking existing package imports, native channels, or local Drift DB file paths. | Applied locally |

New decisions: append ID, date, author, context, options considered, decision, consequences, affected documents/tasks and status. Keep previous record; mark superseded rather than erase. Changes to scope, security, licenses, exam policy or personal-data retention require owner review. Resolve contradictions across docs in same change.

## 9. Handover log

### 2026-12-09 — Coursework repository handoff

- Prepared `Project/HiringManagementSystem` in a separate checkout of the coursework repository and added fresh-checkout instructions to the README.
- `flutter pub get --offline` resolved the staged checkout with the existing lockfile. `dart format --output=none --set-exit-if-changed lib test integration_test` checked 106 files. `flutter analyze --no-pub` found no issues. `flutter test --no-pub --reporter expanded` passed 76 tests and skipped the local Supabase Auth integration test.
- The first `flutter build apk --debug --no-pub` hit JVM native memory exhaustion. The retry passed after setting Gradle's heap to 3 GB and limiting it to two workers. The resulting 239,701,525-byte `build/app/outputs/flutter-apk/app-debug.apk` contained no environment files, signing keystores, or ONNX weights.
- The source snapshot excludes local environment files, generated web configuration, and build outputs. Physical-device installation and connected acceptance were outside this handoff. Existing task statuses still apply.

### 2026-12-06 — Shareable forms and AI screening (A051-A054)

- HR builds a form per job (Links tab), saves it and shares one public link. Students open it in a browser (no app, no account), fill the form and upload a PDF CV. The `screen-application` Edge Function parses the CV, asks Groq for a structured profile and evidence per requirement, applies HR's CGPA/university rules, stores a match score and moves matches to Shortlisted. The HR pipeline shows match chips and an evidence panel. The previous exam-invite flow is unchanged.
- Live project: migration `20261207000001`, the `screen-application` function and the Groq secret are deployed; the form site is at https://gradgate-apply.vercel.app. A live smoke run (synthetic company and applicant, real Groq) scored 88 and shortlisted the applicant. The CLI refused unattended production deletes, so synthetic rows ("ZZ Smoke Test Co", `zz-smoke-*`) remain: remove them with `tool/cleanup_live_smoke.sql` (needs owner confirmation) and delete the two CV files in Storage.
- Next: Resend setup (verified domain) for invitation email; physical-device pass; custom domain for the form site.

### 2026-12-06 — Public hiring flow (A047-A050)

- Built and verified on the local stack: landing screen, company sign-up, public job board and application with CV, HR pipeline with in-app CV viewer, shortlist, one-click exam invitations with 3-sign-in temporary passwords, MCQ exam builder, server-run exams, result release. Evidence is in [tasks.md](tasks.md#10-progress-and-evidence-register).
- Hosted project `hr-recruitment` still runs only the first five migrations. Deploy with `setup-backend.cmd` or through the Supabase MCP server after the owner logs in. Configure Resend before relying on email.
- `tool/e2e_hiring_flow.py` re-runs the 51-check server flow against the local stack.

### 2026-12-06 — One-command Android run and sign-up

- `run.cmd` picks an attached Android phone (or boots the emulator) and runs the connected app against the hosted Supabase project in `.env`. `run.cmd -Local` targets the Docker stack through `adb reverse`. `setup-backend.cmd` logs in, links and pushes migrations to the hosted project.
- The sign-in screen has a Create account mode. Accounts confirm by email when the project requires it. New accounts are Candidates; HR membership is still granted server-side (D018).
- The hosted schema was not applied at handover. Connected application submission, CV upload, decisions and assessments remain A042–A044 work.

### First connected recruitment slice

- Connected Android now has role-aware jobs and applications, an inbox, and manager job authoring. Role changes and sign-out clear protected navigation. Device sign-out status distinguishes local credential removal from server revocation.
- Local Supabase migrations and 43 database assertions passed. All three roles passed live local Auth and Data API verification. The Flutter repository independently passed the live manager-to-candidate job publication check. The public Edge handler has mocked runtime evidence. Android device smoke and hosted staging remain pending. Full evidence is recorded in [tasks.md](tasks.md#10-progress-and-evidence-register).
- A042 remains partial. Implement the private CV submission and validation path before enabling end-to-end applicant review. Provision reviewer assignments for existing jobs when applying the migration in authorized staging.

### Connected-only Android startup

- The normal Android entry point requires a Supabase URL and publishable key. Email/password sign-in verifies identity with Supabase Auth before resolving Candidate/HR membership through RLS. Sign-out revokes the current device's refresh token. The Android storage adapter uses Keystore-backed storage; debug-only loopback supports local testing.
- The local database started without demo seed rows. All 20 pgTAP assertions passed, including tenant separation, private decision and answer-key access, and scoped notification updates. Local Flutter tests verified invalid credentials, role resolution, sign-out and revoked-session recovery with disposable accounts. The connected x86-64 Android debug APK built and passed signature and fixture inspection. On the Pixel_XL emulator (API 37), a Candidate signed in, the session restored after restart, and sign-out persisted after another restart. See [tasks.md](tasks.md#10-progress-and-evidence-register).
- The connected account screen excludes the legacy mock workflow routes. Connected job and application workflows, storage upload/scan, assessments, and the rest of the staged conversion remain in the backlog. The local and staging run commands are in [README.md](README.md#run-the-connected-android-app).

### Initial handover — documentation v1.0

- All 11 documentation files prepared; no application source or model assets generated.
- All 39 tasks are initially TODO. No Flutter SDK, dependency version, device build, model accuracy, or production service has been verified for the user's repository.
- Start A001: inspect repo, environment, toolchain and existing work. Then proceed with dependency order. Owner decisions pending: product name/application ID, SDK matrix, model license/weights, policy/accommodations, backend/domain and privacy/legal approval.
- Current scope is local Android demo only. Do not misrepresent mock CV insights/email/scoring as live services.

### 2026-12-05 — Project-local skill setup

- Installed seven upstream and three project-specific skills under `.agents/skills/` and `.claude/skills/`. Recorded upstream revisions in `skills-lock.json` and linked Claude Code to the shared instructions.
- Verified both copies match byte-for-byte. Claude Code initialization, Codex `skills/list` and Antigravity ACP each reported all ten project skills; OpenCode loaded the three project-specific skills. The UI/UX Pro Max Python search returned Flutter layout and Material 3 theming guidance.
- This setup did not start any implementation backlog task. A001 remains the next ready task.

### 2026-12-05 — Connected backend selection and environment

- Updated the canonical specs for Supabase PostgreSQL and server-side Groq. Added the connected backlog in `tasks.md`.
- Added ignored local `.env` configuration and a shareable `.env.example`. Hosted credentials were not exercised; Supabase secret and Groq keys shared through chat must be rotated before integration. No migrations, provider calls or cloud deployments were performed.
- Verified the five variable names and endpoint shape, Git ignore status, absence of the supplied server keys from Git-visible files, relative document links, and matching local skill copies without printing credentials.
- A001 is still the next ready implementation task; connected implementation begins at A040 after its prerequisites.

### 2026-12-05 — Task A001: Repository inspection & Android scaffold

- **Completed:** `A001` (`DONE`). Inspected existing workspace and toolchain, scaffolded the Android-only Flutter project (`hr_recruitment`, `com.example.hr_recruitment`) while preserving all 11 specification docs, local skills, and `.env`/`.env.example`.
- **Changed files:** Scaffolded `android/`, `lib/main.dart`, `test/widget_test.dart`, `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `README.md`, `.metadata`; updated `.gitignore` (merged Flutter/IDE/build ignores while preserving `.env` and Supabase CLI ignores); updated `tech-stack.md`, `tasks.md`, and `workflow.md`.
- **Verification results:** `flutter doctor -v` (Android toolchain green), `git check-ignore -q -- .env` (exit 0), `flutter pub get` (exit 0), `flutter analyze` (exit 0, no issues), `flutter test` (exit 0, 1/1 passed), `flutter build apk --debug --dart-define=APP_MODE=demo` (exit 0; `build/app/outputs/flutter-apk/app-debug.apk`, ABIs `arm64-v8a`/`armeabi-v7a`/`x86_64`, 0 `.env` entries), and `JAVA_HOME="D:\Android Studio\jbr" .\gradlew.bat testDebugUnitTest` (exit 0, `BUILD SUCCESSFUL`).
- **Environment & open issues:**
  - `HiringManagementSystem/` is currently an untracked directory inside parent Git repo `e:\App Development\flutter_application_1` (parent files left untouched).
  - System `PATH` Java is JDK `26.0.1`, which fails AGP `JdkImageTransform` when invoking `gradlew.bat` directly; set `$env:JAVA_HOME = "D:\Android Studio\jbr"` (OpenJDK `25.0.3`) for direct Gradle commands (Flutter automatically uses JBR).
  - `adb.exe` is present at `C:\Users\hp\AppData\Local\Android\sdk\platform-tools\adb.exe` but not on `PATH`.
  - No physical Android device is attached (`Pixel_XL` AVD available, not booted); live device execution remains unverified until emulator/physical hardware is used.
  - Owner decisions still pending: final app name/`applicationId`, confirmation of `minSdk = 29` (to be applied in A002), model licensing (M4), and staging/production policies.
- **Reproduce:** From `HiringManagementSystem/`, run `flutter pub get; flutter analyze; flutter test; flutter build apk --debug --dart-define=APP_MODE=demo`, and from `android/` run `$env:JAVA_HOME = "D:\Android Studio\jbr"; .\gradlew.bat testDebugUnitTest`.
- **Next ready task:** `A002` (Approved dependencies and analysis).

### 2026-12-05 — Task A002: M0 dependencies, SDK 29, and strict analysis

- **Completed:** `A002` (`DONE`). Resolved minimal M0 packages (`flutter_riverpod 3.5.0`, `go_router 18.1.5`, `drift 2.35.4`, `drift_flutter 0.3.1`, `path 1.9.1`, `path_provider 2.1.6`, `crypto 3.0.8`, dev `mocktail 1.0.5`, `drift_dev 2.35.3`, `build_runner 2.17.1`, `flutter_lints 6.0.0`), verified MIT/BSD-3 licenses, removed `cupertino_icons`, configured `minSdk = 29` and `android:allowBackup="false"`, and enabled strict analyzer/resource-leak lints.
- **Verification:** `flutter analyze` (exit 0), `flutter test` (exit 0, 1/1), `flutter build apk --debug --dart-define=APP_MODE=demo` (exit 0).
- **Decisions:** `D013` (plain immutable Dart 3 models; `flutter_secure_storage` deferred to A041).
- **Next ready task:** `A003` (Layer skeleton & domain primitives).

### 2026-12-05 — Milestone M0 Complete (Tasks A003–A006)

- **Completed:** `A003`, `A004`, `A005`, `A006` (all `DONE` — Milestone M0 Foundation complete).
- **Summary:** Built pure-Dart domain primitives & canonical immutable models (`A003`), GoRouter session/role/active-attempt guards & deep-link validator (`A004`), Material 3 light/dark design system & accessible components verified at 360 dp / 200% text (`A005`), and a unified Drift SQLite v2 transactional mock authority (`DemoAuthority`) with synthetic PDF builder, idempotency ledger, optimistic concurrency, fault injection, and demo reset (`A006`).
- **Verification:** `dart run build_runner build` (exit 0), `flutter analyze` (exit 0), `flutter test` (exit 0, 37/37 passed).
- **Next ready task:** `A007` (Milestone M1 — Profile and onboarding).

### 2026-12-05 — Milestone M1 Complete (Tasks A007–A014)

- **Completed:** `A007`–`A014` (all `DONE` — Milestone M1 Recruitment complete).
- **Summary:** Added `file_picker 13.4.1` and `share_plus 13.3.1`; built Candidate & HR dashboards (`S04`, `H01`), profile & HR settings/fault-injection/audit tools (`S17`, `H16`, `/privacy`, `/help`), HR job list/editor/share (`H02`–`H04`), job discovery & detail (`S05`–`S06`), application form with local drafts & bounded PDF validation/cleanup (`S07`–`S08`), application tracker & clarification loop (`S09`), HR applicant queue, evidence-cited CV review, safe page-jump PDF viewer, and human decision workflow (`H05`–`H07`), plus scoped notifications & simulated email outbox (`S18`).
- **Verification:** `flutter analyze` (exit 0), `flutter test --timeout 60s` (exit 0, 39/39 passed).
- **Decisions:** `D014` (defer `flutter_pdfview` in favor of safe page-indexed viewer in demo).
- **Next ready task:** `A015` (Milestone M2 — Assessment domain & bank).

### 2026-12-05 — Milestone M2 Complete (Tasks A015–A023)

- **Completed:** `A015`–`A023` (all `DONE` — Milestone M2 Assessment Engine complete).
- **Summary:** Built HR assessment list, immutable-version assessment builder, HR-only question bank, approved-candidate invitations (`H08`–`H11`), candidate instructions/preflight/timed MCQ/exit-reconnect/receipt screens (`S10`–`S14`), monotonic `ExamAttemptController`, withheld/released results (`S15`), ranked HR results/shortlist (`H12`/`H14`), interview scheduler (`H15`), and visibly labeled `SimulatedProctoringPort`.
- **Verification:** `flutter analyze` (exit 0), `flutter test --timeout 60s` (exit 0, 44/44 passed).
- **Next ready task:** `A024` (Milestone M3 — Kotlin bridge and session lifecycle).

### 2026-12-05 — Milestones M3 & M4 Implementation (Tasks A024–A034)

- **Status:** `A032` & `A034` `DONE`; `A024–A028`, `A031`, `A033` `PARTIAL` (implemented & unit-tested; physical Android device verification pending hardware); `A029` & `A030` `BLOCKED` (awaiting owner ONNX model/license approval — zero unapproved weights bundled).
- **Summary:** Implemented Kotlin `secure_exam` bridge (`MethodChannel`/`EventChannel`), `SecureExamCoordinator`, `IncidentAggregator`, CameraX `CameraCaptureController` (`STRATEGY_KEEP_ONLY_LATEST`, `finally` close), transient `AudioVadController`, `MainActivity` lifecycle/permission/`FLAG_SECURE`/`FLAG_KEEP_SCREEN_ON` wiring, Dart `NativeSecureExamPort`, and `H13` HR Incident Review screen. Resolved Windows cross-drive Kotlin 2.4 cache bug via `kotlin.incremental=false` in `android/gradle.properties`.
- **Verification:** `flutter analyze` (exit 0), `flutter test --timeout 60s` (exit 0, 46/46), `JAVA_HOME="D:\Android Studio\jbr" .\gradlew.bat :app:testDebugUnitTest --rerun-tasks` (exit 0, 4/4 Kotlin JUnit tests passed).
- **Decisions:** `D015` (host `secure_exam` inside Android app module; use native `FLAG_KEEP_SCREEN_ON`).
- **Next ready task:** `A035` (Milestone M5 — Automated regression suite).

### 2026-12-05 — Final Demo Handover & M5/M6 Completion Summary (Tasks A035–A046)

- **Overall backlog status:** **27 DONE** (`A001–A023`, `A032`, `A034`, `A035`, `A039`), **11 PARTIAL** (`A024–A028`, `A031`, `A033`, `A036`, `A038`, `A040`, `A045`), **8 BLOCKED** (`A029–A030`, `A037`, `A041–A044`, `A046`), **0 TODO**.
- **Deliverables verified:**
  - Complete offline-first Android recruitment & timed MCQ assessment app running on shared Drift SQLite v2 (`DemoAuthority`), Material 3 light/dark themes, strict GoRouter role/attempt guards, bounded PDF validation & page-jump CV viewer, monotonic timing engine, exact integer grading & tied rankings, HR incident review (`H13`), and Kotlin `secure_exam` native bridge (`FLAG_SECURE`, `FLAG_KEEP_SCREEN_ON`, CameraX `1.4.2`, transient `AudioRecord`, `IncidentAggregator`).
  - Versioned M6 Supabase SQL migration with default-deny RLS (`supabase/migrations/20261205000001_initial_schema.sql`), synthetic seed, RLS regression tests, Edge Function contracts (`public-jobs`, `cv-evidence-worker`), and pure-Dart `GroqEvidenceValidator`.
  - Automated checks: `dart format --output=none --set-exit-if-changed` (exit 0), `flutter analyze` (exit 0), `flutter test --timeout 60s` (exit 0, 51/51 passed), `JAVA_HOME="D:\Android Studio\jbr" .\gradlew.bat :app:testDebugUnitTest` (exit 0, 4/4 Kotlin JUnit passed), `flutter build apk --debug --dart-define=APP_MODE=demo` (exit 0; SHA-256 `A3FB9A96DF26D7A026C1FEAF3C5E6C7DEDAC33E09CEDCED27AF725BC1E273DA2`, `239,081,958` bytes, ABIs `arm64-v8a`/`armeabi-v7a`/`x86_64`, `0` `.env` & `0` `.onnx` entries), merged manifest confirmed minimal permissions + `android:allowBackup="false"`, `git check-ignore -q -- .env` (exit 0).
- **Explicit remaining gates (zero fake completion):**
  1. Physical Android hardware testing (`A024–A028`, `A031`, `A033`, `A036–A038`).
  2. Owner model/license sign-off before downloading/bundling ONNX weights (`A029–A030`, `A037`).
  3. Local `supabase` CLI setup, credential rotation, and authorized staging verification (`A040–A046`).
- **Decisions recorded:** `D013`, `D014`, `D015`. See `README.md` for reproduction commands.

Append subsequent dated handover entries: completed task IDs, changed files, actual test results, open issues, decision IDs, next ready task, and how to reproduce. Maintain concise context for the next agent; do not duplicate the whole task list.
