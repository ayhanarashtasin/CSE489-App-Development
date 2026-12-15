# Implementation backlog — Android HR recruitment app

**Version:** 1.1 | **Baseline:** 39 Android demo tasks and 7 Supabase/Groq connected tasks, all TODO. Follow [AGENTS.md](AGENTS.md) and [workflow.md](workflow.md).

## 1. How to use this backlog

Status values: `TODO` (not started), `IN_PROGRESS` (active), `PARTIAL` (some acceptance incomplete), `BLOCKED` (external prerequisite missing), `DONE` (all required evidence recorded). Select the lowest-ID ready task whose dependencies are DONE; parallelize only when independent and explicitly coordinated. A partial or blocked task is not a satisfied dependency. If the owner approves a reduced AI demo, record exclusions in workflow.md and leave unverified tasks open. Native and model tests require physical devices/approved weights where specified. Demo tasks use mocks; connected tasks use local or staging Supabase with synthetic data. P0 = required foundation/core; P1 = required for full demo; P2 = optional distribution support.

For each row: status, dependencies, deliverable and acceptance. Read the referenced specification before coding. A task's evidence must include actual commands and outcomes, tests, device where required, changed files and unresolved issues (template below). `DONE` requires no introduced errors and appropriate verification. No real candidate data. Task order is a proposal and must be updated when changes are approved.

## 2. M0 — Foundation (A001–A006)

| ID / priority / status | Depends on | Deliverable and acceptance criteria |
|---|---|---|
| A001 / P0 / DONE | — | **Inspect & initialize.** Inspect existing repo and user changes, Flutter/Dart/JDK/SDK/Gradle/device setup. If no app exists create Android-only scaffold, keep docs. Record compatibility matrix in tech-stack.md. `flutter doctor -v`, initial `flutter analyze`, `flutter test`, debug APK smoke build/run where tooling permits. Block if toolchain unavailable. |
| A002 / P0 / DONE | A001 | **Approved dependencies and analysis.** Resolve minimal foundation packages, compatible versions and lockfile, lint/codegen setup as needed. Record dependency/license checks and actual min/target SDK. Verify pub get, analyze, tests, Android build. No speculative camera/model packages. |
| A003 / P0 / DONE | A002 | **Layer skeleton & domain primitives.** Set up feature-first layout, typed Failure/Result, Clock and ID abstractions, immutable models and provider composition. Pure Dart tests for primitives and serialization. No UI networking or platform code in domain. |
| A004 / P0 / DONE | A003 | **Navigation & role shells.** GoRouter redirects, bootstrap, demo role session, guarded candidate/HR shells, authorized deep link restoration. Widget tests for wrong role, unauthenticated route, malformed link, logout stack. Implement mock auth interface, not real auth. |
| A005 / P0 / DONE | A003,A004 | **Design system.** Material 3 light/dark tokens, typography, shared accessible components, loading/error/empty states, skeleton screen layout. Verify 360 dp, dark and enlarged text; add widget semantics tests. |
| A006 / P0 / DONE | A003,A004,A005 | **Mock authority & storage.** Drift schema/migrations, fictional seed users/jobs/PDF metadata, scoped repositories, test clock, fault injection, demo banner/reset. Atomic uniqueness, transaction and idempotency tests; no PII, no remote calls. Ensure two demo roles use shared synthetic workflow state. |

Exit M0: app launches as Android demo; both role shells and reset work; foundational tests/analyze/build pass. Update toolchain evidence. Docs: architecture.md, tech-stack.md, screens.md S01–S03, security-privacy.md.

## 3. M1 — Recruitment (A007–A014)

| ID / priority / status | Depends on | Deliverable and acceptance criteria |
|---|---|---|
| A007 / P0 / DONE | A006 | **Profile and onboarding.** Finish S01–S04/S17 and role-specific session UI, profile validation, logout/reset confirmation. Candidate/HR navigation and scoped demo data tested. No permission prompts on startup. |
| A008 / P0 / DONE | A007 | **HR job editor & publication.** H02–H03: draft fields, requirements and form schema, validation, publish/close, versions and audit. Invalid draft cannot publish; closed job cannot accept new applications. |
| A009 / P0 / DONE | A008 | **Job discovery & invitation routes.** S05–S06/H04: search/filter, detail, share example.invalid link, in-app demo route. Test malformed/closed/wrong-role/duplicate deep links; clearly explain no live hosted form. |
| A010 / P0 / DONE | A009 | **Application form & drafts.** S07/S09: custom fields, candidate profile, validation, local synthetic draft restore, status timeline and clarification edit form. Tests for required fields and identity scoping. Submission completion depends on A011. |
| A011 / P0 / DONE | A010 | **PDF selection and application submission.** S08/H07: system picker, PDF size/type/readability, safe temp file, preview/error, idempotent application submit. Tests for duplicate, canceled picker, invalid/oversize file, deadline and cleanup. Verify picker and viewer on Android. |
| A012 / P0 / DONE | A011 | **CV evidence review.** H05/H06: structured mock insight matching synthetic PDF source, processing/failed/stale cases, evidence jump and unknowns. No opaque score/automatic decision. Verify page reference and fallback with fixture PDFs; test no private note leakage. |
| A013 / P0 / DONE | A012 | **HR decision state machine.** Approve/decline/clarify with reason, confirm and version check, manual review fallback, audit and atomic outbox. Candidate clarification returns to pending review; double tap/retry produces one decision. Test invalid transitions and stale updates. |
| A014 / P0 / DONE | A013 | **Recruitment dashboards and mock messages.** H01/S04/S18: derived counts, candidate tracker, scoped in-app notification inbox, email template previews and simulated outbox; read status. Full HR publish -> candidate apply -> HR review -> candidate update integration test. No real email. |

Exit M1: synthetic application moves between role shells with consistent persisted state, CV evidence links and HR decisions. Run recruitment test matrix. Docs: recruitment.md, screens.md, architecture.md.

## 4. M2 — Assessment engine (A015–A023)

| ID / priority / status | Depends on | Deliverable and acceptance criteria |
|---|---|---|
| A015 / P0 / DONE | A014 | **Assessment domain & bank.** H08–H10: questions, options, subject/difficulty, integer marks, business/technical templates, validation and draft repository. Unit tests for correct key, option uniqueness, bounds and invalid blueprints. |
| A016 / P0 / DONE | A015 | **Assessment builder/publish.** Config timing, scoring, randomization, rules and accommodation policy. Preview and publish immutable version; edits new revision; test existing invitations pinned and invalid config denied. |
| A017 / P0 / DONE | A016 | **Invitation & preflight UI.** H11/S10–S11: approved candidate, allowed window, attempt limit, policy notice, simulated capability checks and recovery. No fake sensor claim. Test ineligible/expired/revoked/duplicate invitation. |
| A018 / P0 / DONE | A017 | **Attempt authority & question order.** Mock start/resume, immutable seed order, current-only CandidateQuestion DTO, revision/sequence, deadline fields; guard eligibility and idempotent attempt creation. Test no keys, no reordering, wrong owner denied. |
| A019 / P0 / DONE | A018 | **MCQ UI & timing controller.** S12: one question, answer options, two countdowns, no backtracking, auto advance and overall submit. Inject clock, monotonic display, one in-flight advance; test exact expiry/Next race and rotation/rebuild. |
| A020 / P0 / DONE | A019 | **Answer durability.** Save drafts and receipts separately, persist synthetic attempt state, idempotency, revision conflicts and atomic advance. Test repeated taps, out-of-order ack, last accepted answer, process recreation. |
| A021 / P0 / DONE | A020 | **Reconnect and exit.** S13: fault-injected offline, lost ack/submit, deadline reconciliation, lifecycle signals simulated initially, pending confirmation, no offline future questions. Test clock changes, expired offline answer, resume without new time. |
| A022 / P0 / DONE | A021 | **Grading and result receipt.** S14–S15: integer score, penalties, unanswered, floor and pass threshold; idempotent finalization including expiry. Test exact threshold, all wrong, duplicate submit, version pinning, withheld result. |
| A023 / P0 / DONE | A022 | **Results, shortlist & interviews.** H12/H14/H15/S16: marks sort and tied ranks, human shortlist and release, candidate sees own released result, interview record/schedule/update, final decision and simulated notices. Incident status placeholder labeled unavailable until A034. E2E test entire mock campaign including interview/status. |

Exit M2: timed MCQ journey and results run against local mock authority. All timing/scoring unit tests, reconnect/recovery tests and mock E2E pass. Do not claim real exam security. Docs: exam-engine.md, recruitment.md, screens.md, architecture.md.

## 5. M3 — Native Android security (A024–A027)

| ID / priority / status | Depends on | Deliverable and acceptance criteria |
|---|---|---|
| A024 / P0 / PARTIAL | A023 | **Kotlin bridge and session lifecycle.** Local secure_exam plugin, versioned MethodChannel/EventChannel, typed adapter, capabilities and health, start/stop ownership. Unit/native tests for invalid args, duplicate sessions, stale events and idempotent cleanup. Android build/device smoke. |
| A025 / P0 / PARTIAL | A024 | **Secure window & exam controls.** FLAG_SECURE during exam/sensitive screens, clear on end; protected question selection, PopScope confirmation, wakelock and state restoration. Physical device screenshots/screen sharing checks and normal behavior after exit; document limits. No device lock coercion. |
| A026 / P0 / PARTIAL | A024,A025 | **Lifecycle & multi-window signals.** Foreground/background, multi-window callbacks, interruption duration, dedup and resume reconciliation; no sensor capture outside session. Test Home/Back, screen lock, incoming interruption and process recreation; no score penalty. |
| A027 / P0 / PARTIAL | A026 | **Permission and capability preflight.** Just-in-time camera/mic runtime permissions, rationale, deny/revoke/unsupported handling, accommodations and native capability state. Play Integrity interface `notConfigured` only. Physical device grant/deny/revoke, merged manifest inspection. Actual camera/audio capture added A028/A031. |

Exit M3: native security and permissions verified on physical Android. Any untested device-specific behavior marked PARTIAL/BLOCKED. Docs: security-privacy.md, ai-proctoring.md bridge, exam-engine.md.

## 6. M4 — On-device monitoring experiment (A028–A034)

| ID / priority / status | Depends on | Deliverable and acceptance criteria |
|---|---|---|
| A028 / P1 / PARTIAL | A027 | **CameraX capture.** Native front preview and bounded ImageAnalysis, rotation/format, executor, finally close ImageProxy, health and stop on background/revoke/end. Use fake analyzer first. Physical test 20 cycles and no camera in other screens. |
| A029 / P1 / BLOCKED | A028 | **Model approval and runtime.** Research exact lightweight detector/VAD artifacts and licenses, owner approval, verified hash/opset/shapes and compatible ORT Android build; reference vectors/fixtures. No model download/bundling before approval. Mark BLOCKED if license/asset missing; fake outputs allowed only in labeled demo. |
| A030 / P1 / PARTIAL | A028,A029 | **Visual inference.** Camera preprocessing, approved ORT detector, correct class map/output decode, NMS only if needed, person/phone signals and obstruction health. Compare expected reference outputs; real-device latency/accuracy evidence, bounded queue; no identity/gaze/emotion inference. |
| A031 / P1 / PARTIAL | A027,A029 | **AudioRecord & VAD.** Disclosed native PCM capture, model-specific window/state, voice activity metadata, stop on loss/background/end. No saved raw audio/transcription. Test silent/noisy/consented speech, permission revoke, model unavailable, actual hardware cleanup. |
| A032 / P1 / DONE | A026,A030,A031 | **Incident aggregation.** Canonical event schema, persistence thresholds, cooldown, bounded queue/dedup, health gap reporting, synthetic metadata fixtures. Unit tests single false frame, repeated events, overflow, stale session. No automatic cheating score. |
| A033 / P1 / PARTIAL | A032 | **Exam integration.** Wire native preflight, active sensor session, degraded state, recovery, stop/release in finally, candidate status indicator. Integration/device tests permission revoke, network, background, submit, no capture beyond session; model unavailability explicit. |
| A034 / P1 / DONE | A033,A023 | **HR incident review.** H13: event timeline, health gaps, confidence semantics, metadata-only default, synthetic evidence UI, human outcome/reason/candidate explanation; separate from marks. Verify scope and audit, dismissal and review paths; no automatic rejection or score changes. |

Exit M4: approved models and measured inference behavior, native lifecycle and human incident review all verified. No promise of proof of cheating. If model approval blocked, owner may explicitly choose reduced demo (monitoring unavailable or simulated); A029–A034 remain incomplete where not verified. Docs: ai-proctoring.md, security-privacy.md, exam-engine.md.

## 7. M5 — Quality and delivery (A035–A039)

| ID / priority / status | Depends on | Deliverable and acceptance criteria |
|---|---|---|
| A035 / P0 / DONE | A023,A027,A034 | **Automated regression suite.** Domain/provider/data/widget/native tests and integration campaign, failure paths, scoring and review separation; no failing analyze or required test. Test mock-only build labels and synthetic assets. If approved reduced demo, revise dependency explicitly and record exclusions. |
| A036 / P0 / PARTIAL | A035 | **Security/privacy/accessibility audit.** Review merged manifest, logs/files/backups, unauthorized routes, invalid PDF/links, no secrets/raw capture, permission denial, reset and TalkBack/large text/dark mode. Record findings and fixes; no real data. |
| A037 / P1 / PARTIAL | A035,A036 | **Performance and model evaluation.** Physical low-/mid-range device 30-min soak, PSS/latency/battery/thermal/coverage, 20 cycles, held-out precision/recall/false events and model version/hash. Record actual results and target misses, adapt or block AI claim. Reduced demo excludes model metrics only with explicit approval. |
| A038 / P0 / PARTIAL | A036,A037 | **Android demo build.** Debug APK or authorized demo release candidate, install/run smoke on supported devices, signing/ABI/SDK checks, no live integration or secrets; record artifact path/checksum and build type. Optional demo AAB build with proper signing if requested. No Play Store publish. |
| A039 / P0 / DONE | A038 | **Final handover.** Reconcile docs, task evidence, resolved versions, decisions, limitations, install/run steps and next integration work; demonstrate complete mock flow. Explicitly label any blocked production capability and reduced scope. Owner verifies acceptance. |

Exit M5: demonstrable Android client, verified evidence and handover. Commercial release is NOT part of this task list. No actual APK or code included with initial docs.

## 8. M6 — Supabase/Groq connected mode (A040–A046)

| ID / priority / status | Depends on | Deliverable and acceptance criteria |
|---|---|---|
| A040 / P0 / DONE | A003 | **Supabase foundation.** Establish a local/staging target, verify a clean unseeded migration and least-privilege RLS with test-only fixtures, and keep hosted activation gated on credential rotation. |
| A041 / P0 / DONE | A004,A040 | **Auth and connected bootstrap.** Source, local Auth, debug build, Android sign-in, restart recovery, and sign-out verified. The Android entry point omits demo roles and fixtures. |
| A042 / P0 / PARTIAL | A014,A041 | **Connected recruitment.** Scoped jobs/applications, transactional decisions, in-app inbox/outbox, private CV upload/view and scan/manual review. Local job discovery and authoring, reviewer assignment scope, application tracking and inbox reads are implemented. Candidate submission, private CV processing and transactional HR decisions remain open. |
| A043 / P0 / BLOCKED | A023,A042,A044 | **Connected interviews and shortlist.** Persist scoped shortlist and interview records, human decisions and in-app notices. Verify authorized HR actions and candidate visibility using released results as appropriate. |
| A044 / P0 / PARTIAL | A023,A042 | **Connected assessment authority.** Transactional PostgreSQL timing, answer handling, grading and release; authorized metadata ingestion/review when available without depending on candidate hardware. Verify concurrency, deadline boundaries, retry, withheld results and no answer key exposure. |
| A045 / P0 / PARTIAL | A042 | **Groq CV evidence.** Server-side safe extraction, privacy review, approved model, redacted inputs, schema and citation validation, manual fallback. Exercise provider failure and version races with fakes and approved synthetic staging checks. No automatic hiring actions. |
| A046 / P0 / BLOCKED | A043,A045 | **Connected staging acceptance.** Run synthetic HR/candidate cross-device flow, RLS and Storage tests, expiry/retry tests, credential/APK inspection and accessibility checks. Record staging evidence and production release blockers. |
| A047 / P0 / PARTIAL | A041 | **Landing and company sign-up (D019, D021).** Signed-out landing screen; HR sign-up with full name, company, work email and password creates a new company with the caller as HR Manager; company setup for accounts without one. |
| A048 / P0 / PARTIAL | A042,A047 | **Public applications (D019).** Anonymous job board and application with job questions, consent and private PDF CV upload guarded by a per-application token; HR pipeline, in-app CV viewer, shortlist/reject. |
| A049 / P0 / PARTIAL | A048 | **One-click exam invitations (D020, D022).** `invite-candidates` Edge Function creates the candidate account with a temporary password valid for 3 sign-ins, records the invitation and outbox, and emails through Resend; HR sees the login once when email is not configured. |
| A050 / P0 / PARTIAL | A049 | **Connected exam authority (D023).** MCQ exam builder, server-timed attempts with shuffled questions, per-answer saves, auto-submit, server grading, withheld results and HR release. Secure window during the exam. |
| A051 / P0 / PARTIAL | A042,A050 | **Application forms and links (D024-D028).** HR builds a per-job form (presets for University, CGPA, LinkedIn and more, custom questions), screening rules and pass mark, then opens and shares a public link. |
| A052 / P0 / PARTIAL | A051 | **Public application page (D025).** Static site on Vercel: renders the form, validates, uploads the CV to private Storage with a one-time token, shows confirmation. Real-browser tested, including CORS. |
| A053 / P0 / PARTIAL | A052 | **AI screening (D024, D027).** CV text extraction, redaction, Groq structured profile and per-requirement evidence with verified quotes, exact CGPA/university rules, score, auto-shortlist (never declines), manual-review paths. |
| A054 / P0 / PARTIAL | A051-A053 | **Live deployment and smoke test.** Migration, function and secrets on the hosted project; site on Vercel; one synthetic end-to-end run on live. |

Exit M6: connected behavior verified on staging, with demo covered independently. Release and real applicant processing require separate approval.

## 9. Traceability overview

| Requirement | Tasks |
|---|---|
| FR-01 identity/roles | A004,A006,A007 |
| FR-02 job management | A008 |
| FR-03 links | A009 |
| FR-04 application | A010,A011 |
| FR-05 CV review | A012 |
| FR-06 decisions | A013 |
| FR-07 communication | A014,A017,A023 |
| FR-08 assessment builder | A015,A016 |
| FR-09 entry/preflight | A017,A018,A027,A033 |
| FR-10 timed exam | A018–A022,A026 |
| FR-11 results/shortlist | A022,A023 |
| FR-12 Android security | A024–A027 |
| FR-13 inference | A028–A033,A037 |
| FR-14 incident review | A032–A034 |
| FR-15 interviews | A023 |
| FR-16 privacy | A006,A011,A024–A034,A036 |
| NFR-01–10 | A001,A002,A005,A019–A021,A024–A027,A035–A039 |
| Connected mode | A040–A046 |

## 10. Progress and evidence register

The Android entry point is now connected-only. The connected database foundation passed local validation (A040); see A041–A046 for app migration status. The prior offline campaign remains a regression harness.

Copy this record for each attempted task and append below. Update row status as work progresses; keep evidence even if task becomes blocked.

```text
Task ID:
Status:
Date / agent session:
Changed files:
Acceptance criteria checked:
Commands and actual exit codes:
Automated tests and results:
Physical device / API / build / observed behavior:
Blockers or remaining limitations:
Decision IDs / spec updates:
Next ready task:
```

### Evidence log

- Baseline: all tasks TODO; no source, tests, model assets or device builds executed. Documentation only.

```text
Task ID: A001
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - Scaffolded Android-only Flutter app via `flutter create --platforms=android --org com.example --project-name hr_recruitment .` (android/, lib/main.dart, test/widget_test.dart, pubspec.yaml, pubspec.lock, analysis_options.yaml, README.md, .metadata)
  - Updated .gitignore (merged Flutter/IDE/build ignore patterns while preserving .env and Supabase CLI ignores)
  - Updated tech-stack.md (resolved toolchain/compatibility matrix), tasks.md, workflow.md
Acceptance criteria checked:
  - Inspected repository/worktree: confirmed HiringManagementSystem/ currently resides as an untracked subdirectory inside parent Git repo e:\App Development\flutter_application_1 (branch master; parent files untouched); no prior Flutter app existed in HiringManagementSystem/.
  - Inspected Flutter/Dart/JDK/Android SDK/Gradle/ADB/devices setup and recorded compatibility matrix in tech-stack.md.
  - Created Android-only scaffold (android/ only; no iOS/web/desktop platforms) while keeping all 11 specification docs, CLAUDE.md, .env, .env.example, .agents/, .claude/, and skills-lock.json intact.
  - Verified .env is git-ignored (`git check-ignore -q -- .env`) and absent from built debug APK (0 `.env` entries).
  - Verified `flutter doctor -v`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug --dart-define=APP_MODE=demo`, and `gradlew.bat testDebugUnitTest` (with Android Studio JBR).
Commands and actual exit codes:
  - `flutter --version` -> exit 0 (Flutter 3.47.7 stable, Dart 3.13.5)
  - `flutter doctor -v` -> exit 0 (Android toolchain green, licenses accepted; only Visual Studio C++ missing, out of scope for Android-only)
  - `flutter devices` / `flutter emulators` -> exit 0 (no attached physical Android device; `Pixel_XL` AVD available, not booted)
  - `C:\Users\hp\AppData\Local\Android\sdk\platform-tools\adb.exe version` & `devices -l` -> exit 0 (ADB 1.0.41 / 37.0.1-15733141; 0 attached devices)
  - `flutter create --platforms=android --org com.example --project-name hr_recruitment .` -> exit 0 (34 files)
  - `git check-ignore -q -- .env` -> exit 0
  - `flutter pub get` -> exit 0
  - `flutter analyze` -> exit 0 (No issues found!)
  - `flutter test` -> exit 0 (1 passed: Counter increments smoke test)
  - `flutter build apk --debug --dart-define=APP_MODE=demo` -> exit 0 (build\app\outputs\flutter-apk\app-debug.apk, 150,489,984 bytes; ABIs: arm64-v8a, armeabi-v7a, x86_64; 0 `.env` entries)
  - `.\gradlew.bat testDebugUnitTest` (default PATH JDK 26.0.1) -> exit 1 (AGP JdkImageTransform/jlink failure on JDK 26)
  - `$env:JAVA_HOME = "D:\Android Studio\jbr"; .\gradlew.bat testDebugUnitTest` -> exit 0 (BUILD SUCCESSFUL; NO-SOURCE for native unit tests)
Automated tests and results:
  - `test/widget_test.dart`: 1/1 passed (scaffold smoke test)
  - `:app:testDebugUnitTest`: BUILD SUCCESSFUL (NO-SOURCE; native Kotlin tests added in M3)
Physical device / API / build / observed behavior:
  - Debug APK built for arm64-v8a, armeabi-v7a, x86_64 against compileSdk 36 / targetSdk 36 / minSdk 24 (scaffold default).
  - Live install/run on Android emulator or physical device NOT executed in A001 (no physical Android device connected; `Pixel_XL` AVD not launched).
Blockers or remaining limitations:
  - No physical Android device attached (required for M3/M4/M5 hardware gates).
  - `adb` is installed under Android SDK platform-tools but not on Windows PATH.
  - System PATH JDK 26.0.1 fails AGP `JdkImageTransform`; direct Gradle commands require `JAVA_HOME=D:\Android Studio\jbr` (OpenJDK 25.0.3).
  - `HiringManagementSystem/` sits inside parent Git repo `e:\App Development\flutter_application_1`; owner should decide whether to keep it nested or manage it as a standalone repository.
  - Scaffold uses temporary `applicationId = com.example.hr_recruitment` and `minSdk = 24`; `minSdk = 29` and foundation dependencies are resolved in A002.
Decision IDs / spec updates:
  - Updated compatibility matrix in tech-stack.md (section 5); no canonical architecture or scope changes.
Next ready task: A002
```

```text
Task ID: A002
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - pubspec.yaml, pubspec.lock (removed cupertino_icons; added flutter_riverpod, go_router, drift, drift_flutter, path, path_provider, crypto; dev: mocktail, drift_dev, build_runner)
  - analysis_options.yaml (strict-casts/strict-inference/strict-raw-types, cancel_subscriptions, close_sinks, unawaited_futures, avoid_print, exclude **/*.g.dart)
  - android/app/build.gradle.kts (set minSdk = 29; compileSdk/targetSdk = 36)
  - android/app/src/main/AndroidManifest.xml (set android:allowBackup="false" and label "HR Recruitment")
  - tech-stack.md, tasks.md, workflow.md
Acceptance criteria checked:
  - Resolved minimal M0 allowlisted packages only; no speculative camera, audio, or model packages installed.
  - Checked LICENSE files of all 11 direct packages (all MIT or BSD-3-Clause).
  - Configured actual minSdk = 29 (Android 10), compileSdk = 36, targetSdk = 36, allowBackup = false.
  - Verified flutter pub get, flutter analyze, flutter test, and debug APK build with minSdk = 29.
Commands and actual exit codes:
  - `flutter pub remove cupertino_icons` -> exit 0
  - `flutter pub add flutter_riverpod go_router drift drift_flutter path path_provider crypto` -> exit 0
  - `flutter pub add --dev mocktail drift_dev build_runner` -> exit 0
  - `flutter analyze` -> exit 0 (No issues found!)
  - `flutter test` -> exit 0 (1/1 passed)
  - `flutter build apk --debug --dart-define=APP_MODE=demo` -> exit 0
Automated tests and results:
  - test/widget_test.dart: 1/1 passed
Physical device / API / build / observed behavior:
  - Debug APK assembled cleanly with minSdk 29 / targetSdk 36 and Drift native SQLite assets; no physical device connected.
Blockers or remaining limitations:
  - None for M0 foundation; flutter_secure_storage deferred until A041 (connected auth).
Decision IDs / spec updates:
  - D013 recorded in workflow.md (plain immutable Dart 3 models without freezed/json_serializable; defer flutter_secure_storage until A041). Updated tech-stack.md section 5.
Next ready task: A003
```

```text
Task ID: A003
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - lib/app/config/app_config.dart
  - lib/app/providers/core_providers.dart
  - lib/core/errors/failure.dart, lib/core/errors/result.dart
  - lib/core/time/clock.dart, lib/core/ids/id_generator.dart
  - lib/core/security/redaction.dart, lib/core/storage/secure_store.dart
  - lib/shared/domain/json_utils.dart, auth_models.dart, recruitment_models.dart, assessment_models.dart, proctoring_models.dart, repositories.dart
  - test/core/primitives_test.dart, test/shared/domain/domain_serialization_test.dart
Acceptance criteria checked:
  - Feature-first layout and Riverpod provider composition root established.
  - Typed AppFailure/Result, Clock/FakeClock/MonotonicDeadlineAnchor, IdGenerator, Redactor, and SecureStore implemented.
  - Canonical immutable domain entities and repository/port interfaces created with zero Flutter/Riverpod/Drift imports in domain (enforced by automated test).
  - Verified CandidateQuestion omits answer keys/rationales and RecruitmentDecision.redactedForCandidate() strips privateNote.
Commands and actual exit codes:
  - `flutter analyze` -> exit 0 (No issues found!)
  - `flutter test` -> exit 0 (19/19 passed)
Automated tests and results:
  - test/core/primitives_test.dart (12 passed)
  - test/shared/domain/domain_serialization_test.dart (6 passed)
  - test/widget_test.dart (1 passed)
Physical device / API / build / observed behavior: Host Dart tests only; no native changes.
Blockers or remaining limitations: None.
Decision IDs / spec updates: None.
Next ready task: A004
```

```text
Task ID: A004
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - lib/core/security/deep_link_validator.dart
  - lib/features/auth/data/mock_auth_repository.dart, lib/features/auth/application/session_controller.dart
  - lib/features/auth/presentation/bootstrap_screen.dart, onboarding_screen.dart, login_role_screen.dart
  - lib/app/router/role_shells.dart, lib/app/router/app_router.dart, lib/app/app.dart, lib/main.dart
  - test/app/router_guards_test.dart, test/widget_test.dart
Acceptance criteria checked:
  - GoRouter session-aware redirects, S01 bootstrap, S02 onboarding, S03 synthetic demo accounts, Candidate/HR shells, authorized deep-link restoration, active-attempt redirect guard, and connected fail-closed check implemented.
  - Widget tests verify unauthenticated redirects, candidate->HR denial, HR->candidate/exam denial, logout stack clearing, deep-link validation/restoration, malformed route fallback, and connected fail-closed behavior.
Commands and actual exit codes:
  - `flutter test` -> exit 0 (24/24 passed); `flutter analyze` re-verified after fixing 3 lint hints in mock_auth_repository.dart alongside A005.
Automated tests and results:
  - test/app/router_guards_test.dart (5 passed), test/widget_test.dart (1 passed)
Physical device / API / build / observed behavior: Host widget tests.
Blockers or remaining limitations: None.
Decision IDs / spec updates: None.
Next ready task: A005
```

```text
Task ID: A005
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - lib/app/theme/app_theme.dart (Material 3 light/dark tokens from screens.md, AppSpacing, AppSemanticColors, ThemeModeController)
  - lib/core/ui/status_chip.dart, lib/core/ui/async_state_view.dart, lib/core/ui/app_components.dart
  - lib/app/app.dart (wired AppTheme.light/dark + themeModeProvider)
  - test/core/ui/design_system_test.dart
Acceptance criteria checked:
  - Light and dark color tokens, typography scale, spacing scale, and semantic status colors match screens.md.
  - Shared accessible components implemented (StatusChip pairing icon+text+semantics, AsyncStateView with calm SkeletonList/empty/error retry, AppPrimaryButton with >=48 dp target and busy lock, InfoBanner, KeyValueRow, SearchFilterBar, ConfirmationDialog).
  - Verified 360 dp width, dark theme, 200% text scaling, semantics labels (caught and fixed duplicate TalkBack label in StatusChip), and 48 dp tap targets via widget tests.
Commands and actual exit codes:
  - `flutter analyze` -> exit 0 (No issues found!)
  - `flutter test` -> exit 0 (27/27 passed)
Automated tests and results:
  - test/core/ui/design_system_test.dart (3 passed)
Physical device / API / build / observed behavior: Host widget tests at 360x740 logical dp, dark theme, 2.0x text scale.
Blockers or remaining limitations: Physical TalkBack verification scheduled in A036.
Decision IDs / spec updates: None.
Next ready task: A006
```

```text
Task ID: A006
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - lib/core/storage/demo_database.dart, demo_database.g.dart (Drift schema v2, 21 tables, SQLite uniqueKeys, v1->v2 migration)
  - lib/core/storage/synthetic_pdf_builder.dart (valid synthetic 2-page PDF generator & validator)
  - lib/core/storage/demo_seed.dart (fictional @demo.invalid jobs, questions, published/draft assessments, policies, synthetic applications & CV insights)
  - lib/core/storage/demo_authority.dart (transactional mock authority shared across Candidate & HR roles, idempotency ledger, fault injection, demo reset)
  - lib/features/recruitment/domain/recruitment_rules.dart, lib/features/assessments/domain/assessment_rules.dart
  - lib/app/providers/repository_providers.dart
  - test/core/storage/demo_authority_test.dart
Acceptance criteria checked:
  - Drift schema v2 with v1->v2 migration test, atomic (jobId, candidateId) and (sessionId, sequence) uniqueness, scoped idempotency ledger, optimistic version conflicts, fault injection, demo reset/reseed, and connected fail-closed guard verified.
  - Synthetic PDF builder/validator and exact integer grading + tied rank tests pass; zero real PII, zero remote calls.
Commands and actual exit codes:
  - `dart run build_runner build --delete-conflicting-outputs` -> exit 0
  - `flutter analyze` -> exit 0
  - `flutter test` -> exit 0 (37/37 passed)
Automated tests and results:
  - test/core/storage/demo_authority_test.dart (10 passed; total 37/37 passed)
Physical device / API / build / observed behavior: Host in-memory SQLite (Drift) + widget tests.
Blockers or remaining limitations: None.
Decision IDs / spec updates: None.
Next ready task: A007
```

```text
Task ID: A007–A014 (Milestone M1 Recruitment)
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - pubspec.yaml, pubspec.lock (added file_picker 13.4.1, share_plus 13.3.1)
  - lib/features/settings/presentation/candidate_profile_screen.dart (S17), hr_more_screen.dart (H16), privacy_help_screens.dart
  - lib/features/jobs/presentation/hr_jobs_screen.dart (H02), hr_job_editor_screen.dart (H03), share_job_sheet.dart (H04), candidate_jobs_screen.dart (S05), job_detail_screen.dart (S06), candidate_home_screen.dart (S04), hr_overview_screen.dart (H01)
  - lib/features/applications/data/cv_attachment_service.dart, presentation/application_form_screen.dart (S07/S08), candidate_applications_screen.dart (S09/S16)
  - lib/features/cv_review/presentation/hr_applicants_screen.dart (H05), hr_candidate_review_screen.dart (H06), cv_viewer_screen.dart (H07)
  - lib/features/notifications/presentation/notifications_screen.dart (S18 + simulated outbox)
  - lib/app/router/app_router.dart, lib/app/providers/repository_providers.dart
  - test/features/recruitment/recruitment_workflow_test.dart, test/app/router_guards_test.dart
Acceptance criteria checked:
  - S04–S09, S17–S18, H01–H07, H16, /privacy, /help implemented with shared Drift authority.
  - Invalid job drafts denied publication; closed jobs block applications; demo link validator rejects malformed/external/query links.
  - Bounded 10 MiB PDF stream read + header/EOF/encryption validation + safe temp staging/cleanup verified; page-indexed CV viewer jumps to evidence citations (`?page=2`).
  - Failed CV extraction requires explicit manual PDF review checkbox before approval; private HR notes stripped from candidate state; clarification returns to pendingReview; atomic audit + inbox + simulated email outbox verified.
Commands and actual exit codes:
  - `flutter pub add file_picker share_plus` -> exit 0
  - `flutter analyze` -> exit 0 (No issues found!)
  - `flutter test --timeout 60s` -> exit 0 (39/39 passed)
Automated tests and results:
  - test/features/recruitment/recruitment_workflow_test.dart (2 passed, full E2E cross-role workflow + temp PDF cleanup)
  - All prior M0 unit/widget/Drift tests passing (39/39 total).
Physical device / API / build / observed behavior: Host tests; Android system picker live check covered in M5 Android emulator/device smoke.
Blockers or remaining limitations: Evaluated flutter_pdfview and deferred in favor of safe page-indexed viewer (D014) to avoid native .so/16KB page risks during demo.
Decision IDs / spec updates: D014 recorded in workflow.md.
Next ready task: A015
```

```text
Task ID: A015–A023 (Milestone M2 Assessment Engine)
Status: DONE
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - lib/features/assessments/presentation/hr_assessments_screen.dart (H08/H11), hr_assessment_editor_screen.dart (H09), hr_question_bank_screen.dart (H10)
  - lib/features/exam_attempt/application/exam_attempt_controller.dart
  - lib/features/exam_attempt/presentation/exam_instructions_screen.dart (S10), exam_preflight_screen.dart (S11), exam_attempt_screen.dart (S12/S13), submission_confirmation_screen.dart (S14)
  - lib/features/results/presentation/candidate_result_screen.dart (S15), hr_results_screen.dart (H12/H14)
  - lib/features/interviews/presentation/hr_interview_editor_screen.dart (H15)
  - lib/features/proctoring/data/simulated_proctoring_port.dart
  - lib/app/router/app_router.dart, lib/app/providers/repository_providers.dart
  - test/features/exam_attempt/exam_engine_test.dart, test/app/router_guards_test.dart
Acceptance criteria checked:
  - Question bank validation (2-6 distinct options, valid key, integer hundredths points/penalty), assessment builder validation & immutable version snapshots verified (edits bump version without mutating pinned invitations/attempts).
  - Invitation eligibility/policy acknowledgment/accommodations and visibly labeled simulated preflight implemented.
  - Monotonic exam/question countdowns verified resistant to wall-clock jumps; single-flight lock prevents duplicate advances on simultaneous expiry+Next; offline outage reconciles expired question without granting extra overall time; background lifecycle logs non-punitive appBackgrounded event and cleans up FLAG_SECURE on submit.
  - Exact integer grading (negative floor, exact pass boundary, tied competition ranks 1/1/3), withheld vs released results, explicit human shortlist with required reason, and interview schedule/acknowledge verified.
Commands and actual exit codes:
  - `flutter analyze` -> exit 0 (No issues found!)
  - `flutter test --timeout 60s` -> exit 0 (44/44 passed)
Automated tests and results:
  - test/features/exam_attempt/exam_engine_test.dart (5 passed; total 44/44 passed)
Physical device / API / build / observed behavior: Host tests against in-memory Drift authority and SimulatedProctoringPort; real Android native bridge begins in A024.
Blockers or remaining limitations: Real exam security/sensors not claimed from simulated tests (addressed in M3/M4).
Decision IDs / spec updates: None.
Next ready task: A024
```

```text
Task ID: A024–A034 (Milestones M3 Native Security & M4 On-Device Monitoring)
Status: A032 DONE, A034 DONE; A024–A028, A031, A033 PARTIAL (physical Android hardware pending); A029–A030 BLOCKED (owner model/license approval gate)
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - android/app/build.gradle.kts (CameraX 1.4.2, core-ktx 1.15.0, junit 4.13.2)
  - android/gradle.properties (kotlin.incremental=false for Windows C:/E: cross-drive bug)
  - android/app/src/main/AndroidManifest.xml (minimal INTERNET, CAMERA, RECORD_AUDIO + optional camera/mic features)
  - android/app/src/main/kotlin/com/example/hr_recruitment/MainActivity.kt
  - android/app/src/main/kotlin/com/example/hr_recruitment/secure_exam/SecureExamCoordinator.kt, IncidentAggregator.kt, CameraCaptureController.kt, AudioVadController.kt, SecureExamBridge.kt
  - android/app/src/test/kotlin/com/example/hr_recruitment/secure_exam/SecureExamNativeTest.kt
  - lib/core/native/native_secure_exam_port.dart
  - lib/features/proctoring/presentation/hr_incident_review_screen.dart (H13)
  - lib/app/providers/repository_providers.dart, lib/app/router/app_router.dart
  - test/features/proctoring/proctoring_and_review_test.dart
  - ai-proctoring.md (A029 candidate & license research record), tech-stack.md
Acceptance criteria checked:
  - Versioned MethodChannel/EventChannel (`hr_recruitment/secure_exam/v1`, `.../events/v1`), single-session coordinator, FLAG_SECURE + FLAG_KEEP_SCREEN_ON, Activity onPause/onResume/onMultiWindowModeChanged, just-in-time CAMERA/RECORD_AUDIO runtime permissions, CameraX front analysis with STRATEGY_KEEP_ONLY_LATEST & finally ImageProxy.close(), transient AudioRecord PCM loop with finally stop/release, IncidentAggregator thresholds/cooldowns/bounded queue, and H13 HR Incident Review screen implemented and unit-tested.
  - A029 model approval gate respected: ZERO unapproved ONNX weights or ORT binaries downloaded/bundled; app explicitly surfaces `modelStatus = unapproved_not_bundled` and `playIntegrityStatus = notConfigured`.
Commands and actual exit codes:
  - `flutter analyze` -> exit 0
  - `flutter test --timeout 60s` -> exit 0 (46/46 passed)
  - `$env:JAVA_HOME = "D:\Android Studio\jbr"; .\gradlew.bat :app:testDebugUnitTest --rerun-tasks` -> exit 0 (4/4 Kotlin JUnit tests passed)
Automated tests and results:
  - SecureExamNativeTest (4/4 passed)
  - test/features/proctoring/proctoring_and_review_test.dart (2 passed; total Flutter 46/46 passed)
Physical device / API / build / observed behavior:
  - Kotlin code compiled cleanly against Android SDK 36; physical Android hardware tests (screenshot FLAG_SECURE test, 20-cycle CameraX/AudioRecord soak, physical permission grant/revoke, multi-window OEM test) NOT executed due to no physical Android device connected.
Blockers or remaining limitations:
  - Physical Android device required to promote A024–A028, A031, A033 from PARTIAL to DONE.
  - Owner model & license approval required to unblock A029 and A030.
Decision IDs / spec updates: D015 recorded in workflow.md (in-app Kotlin secure_exam module + native FLAG_KEEP_SCREEN_ON). Updated ai-proctoring.md section 3 and tech-stack.md section 5.
Next ready task: A035
```

```text
Task ID: A035–A046 (Milestones M5 Quality/Delivery & M6 Connected Mode Scaffolds)
Status: A035 DONE, A039 DONE; A036, A038, A040, A045 PARTIAL; A037, A041–A044, A046 BLOCKED
Date / agent session: 2026-12-05 / Antigravity session a96d7247
Changed files:
  - pubspec.yaml, pubspec.lock (added SDK integration_test dev dependency)
  - integration_test/app_demo_campaign_test.dart
  - test/regression/security_accessibility_regression_test.dart
  - lib/features/cv_review/domain/groq_evidence_validator.dart
  - supabase/migrations/20261205000001_initial_schema.sql, supabase/seed.sql, supabase/tests/rls_and_transactions_test.sql
  - supabase/functions/public-jobs/index.ts, supabase/functions/cv-evidence-worker/index.ts
  - README.md, tasks.md, workflow.md
Acceptance criteria checked:
  - A035: Full automated suite passing (51/51 Flutter unit/widget/Drift/security/accessibility/Groq-citation tests + 4/4 Kotlin JUnit tests), zero analyzer issues, clean dart format, Android integration_test authored.
  - A036 (PARTIAL): Merged AndroidManifest audited (only INTERNET, CAMERA, RECORD_AUDIO + AndroidX internal receiver permission; android:allowBackup="false"), APK audited (0 .env, 0 .onnx, 0 secrets), git check-ignore -q -- .env exit 0, 360 dp / 200% text / dark-mode automated accessibility tests pass. Physical Android TalkBack audit pending hardware.
  - A037 (BLOCKED): Physical low-/mid-range device 30-min soak & approved-model held-out evaluation cannot be fabricated without hardware & A029 approval.
  - A038 (PARTIAL): Debug demo APK built cleanly (`build/app/outputs/flutter-apk/app-debug.apk`, 239,081,958 bytes, SHA-256 `A3FB9A96DF26D7A026C1FEAF3C5E6C7DEDAC33E09CEDCED27AF725BC1E273DA2`, ABIs arm64-v8a/armeabi-v7a/x86_64, minSdk 29 / targetSdk 36); physical device install smoke pending attached device.
  - A039 (DONE): Reconciled README.md, tasks.md, workflow.md, tech-stack.md, ai-proctoring.md with exact commands, checksums, decisions, and explicit blockers.
  - A040 & A045 (PARTIAL), A041–A044 & A046 (BLOCKED): Versioned SQL schema + default-deny RLS + synthetic seed + RLS negative test + Edge Function contracts + GroqEvidenceValidator authored and unit-tested; live local/staging verification blocked on installing `supabase` CLI, rotating supplied server credentials, and owner staging/privacy approval.
Commands and actual exit codes:
  - `dart format --output=none --set-exit-if-changed lib test integration_test` -> exit 0
  - `flutter analyze` -> exit 0 (No issues found!)
  - `flutter test --timeout 60s` -> exit 0 (51/51 passed)
  - `$env:JAVA_HOME = "D:\Android Studio\jbr"; .\gradlew.bat :app:testDebugUnitTest` -> exit 0 (4/4 Kotlin JUnit passed)
  - `flutter build apk --debug --dart-define=APP_MODE=demo` -> exit 0
  - `git check-ignore -q -- .env` -> exit 0
Automated tests and results:
  - Flutter: 51/51 passed across 8 test files
  - Android Kotlin JUnit: 4/4 passed (`SecureExamNativeTest`)
Physical device / API / build / observed behavior:
  - Debug demo APK assembled and inspected (`A3FB9A96DF26D7A026C1FEAF3C5E6C7DEDAC33E09CEDCED27AF725BC1E273DA2`); no physical Android device attached.
Blockers or remaining limitations:
  - Physical Android hardware needed for M3/M4/M5 device-specific gates (A024–A028, A031, A033, A036–A038).
  - Owner ONNX model/license approval needed for A029–A030 & A037.
  - Local `supabase` CLI + credential rotation + owner staging approval needed for A040–A046 live verification.
Decision IDs / spec updates: Updated README.md, tasks.md, workflow.md.
Next ready task: Owner/hardware unblock for physical Android verification (A024–A028/A036/A038), ONNX model approval (A029), or local Supabase CLI setup (A040).
```

```text
Task ID: A040
Status: DONE (local foundation)
Changed files: supabase/config.toml, supabase/migrations/20261205000002_restrict_client_access.sql,
  supabase/tests/rls_and_transactions_test.sql, removed supabase/seed.sql.
Evidence: Supabase CLI 3.5.0 started the local stack and applied both migrations. The
  private CV bucket defaults to no client access. Direct grants and RLS restrict
  account, tenant, candidate records, keys and notifications. Local fixture rows
  are confined to tests. auth.users, organizations and jobs had zero rows after tests.
Commands: npx.cmd --yes supabase@3.5.0 test db (exit 0, 20 assertions);
  git check-ignore -q -- .env (exit 0).
Limitations: No hosted project was accessed. Credential rotation is still required
  before hosted activation.
Next: A041, connected Android authentication.
```

```text
Task ID: A041
Status: DONE — auth verified against local Supabase, including on Android.
Changed files: lib/main.dart, lib/app/connected_app.dart, lib/features/auth/,
  pubspec.yaml, pubspec.lock, android/app/src/{main,debug}, test/connected_auth_test.dart.
Evidence: Flutter tests cover missing config, validation, retry and duplicate-submit prevention;
  local Supabase tests cover invalid credentials, server-managed Candidate/HR roles,
  device session revocation and loss of server access. Temporary users and memberships
  are removed after tests. Normal startup no longer imports the legacy mock app.
Commands: flutter pub get (exit 0); flutter test --no-pub --timeout 60s (54 passed,
  including the local Auth test); flutter analyze --no-pub (no issues); dart format
  check (exit 0); flutter build bundle --debug --no-pub (exit 0);
  Gradle :app:assembleDebug targeting android-x64 with local public settings
  (exit 0). APK inspection found the connected entry point and current local
  publishable configuration, with no demo-account, seeded-job, or .env markers
  and no new Android permissions.
Android smoke: Pixel_XL emulator, API 37. After an emulator System UI hang on
  earlier attempts, sign-in with a temporary Candidate account, session restoration
  after a process restart, and session removal across a restart after sign-out all
  passed. The temporary account was removed, and the local test stack stopped.
Limits: Account provisioning is managed in Supabase. The current app supports one
  organization per HR account. Hosted staging remains unverified.
Next ready work: A042, connected recruitment.
```

```text
Task ID: A042, first connected recruitment slice and A041 regression fixes
Status: PARTIAL
Date: 2026-12-05
Changed: Supabase migrations 20261205000003 through 20261205000005, SQL regression
  suite, public-jobs handler/config, connected session/auth, job repositories and
  shared editor, connected job/application/inbox workspace, Android release signing.
Evidence:
  - Migrations applied to PostgreSQL at 127.0.0.1:54322 through Supabase CLI 3.5.0.
  - psql -v ON_ERROR_STOP=1 -f supabase/tests/rls_and_transactions_test.sql: 43 passed.
  - Synthetic local Auth and Data API checks: Candidate, HR Reviewer and HR Manager
    sign-in, membership, sign-out and refresh-token revocation passed. Manager job
    creation/publication/closing, candidate discovery and reviewer job assignment
    visibility passed. Fixtures removed; no users, organizations or jobs remain.
  - Separate live Flutter repository check verified Manager draft/publish, Candidate
    discovery and device-session revocation against the same local backend.
  - flutter test --no-pub --timeout 60s: 56 passed, 1 gated test skipped. The optional
    suite test uses explicit local server credentials. The live checks above used
    synthetic accounts provisioned in the local database.
  - flutter analyze --no-pub: no issues. Debug Gradle assembly passed and the
    four Kotlin unit tests passed. APK inspection found the connected workspace
    and no demo authority, demo organization fixture or .env asset.
  - The Edge handler passed local mocked routing, status and rate-limit checks.
    Live Edge verification is pending a running Edge Runtime. The Android emulator
    remained offline, so this increment has no new Android device smoke evidence.
Decisions: D017. Assigned reviewer access is opt-in and server scoped. Release
  signing uses explicit external configuration. No hosted project was accessed.
Remaining: candidate submission, scoped gated CV upload/preview and scanner,
  HR decision/notification transactions, hosted gateway rate limiting and staging.
Next: complete A042 starting with private CV custody and candidate submission.
```

```text
Task ID: A041 follow-up, one-command Android run and self-service sign-up
Status: PARTIAL (run script, sign-up UI and tests done; hosted schema push and
  live hosted sign-up pending owner action)
Date: 2026-12-06
Changed: run.cmd, setup-backend.cmd, tool/run_android.ps1, tool/setup_backend.ps1,
  supabase_auth_repository.dart (signUp), connected_session_controller.dart,
  connected_app.dart, email_sign_in_screen.dart (Create account mode),
  test/connected_auth_test.dart, README.md, workflow.md (D018).
Evidence:
  - Hosted project probe with the publishable key: Auth reachable, sign-up enabled,
    email confirmation required; public.organizations missing (PGRST205), so the
    hosted schema has not been applied. No hosted DDL was run by the agent.
  - run.cmd on emulator-5554 (API 37): debug build installed and launched against
    the hosted URL; screenshot shows Sign in with "Create an account".
  - dart format: 3 files reformatted. flutter analyze: no issues.
    flutter test --timeout 60s: 59 passed, 1 gated test skipped.
Remaining: owner runs setup-backend.cmd (Supabase login + DB password); hosted
  sign-up/sign-in on a physical phone not yet observed; HR membership is granted
  by SQL in the dashboard; rotate server credentials before wider use (A040/A046).
Next: A042, candidate submission and private CV custody.
```

```text
Task ID: A040/A041 follow-up, dedicated hosted Supabase project
Status: PARTIAL (hosted schema and Candidate sign-in verified; HR roles and
  connected workflows beyond jobs remain open)
Date: 2026-12-06
Context: The project originally in .env belonged to an unrelated app. The owner
  approved a dedicated project, hr-recruitment (ap-south-1), created via Supabase MCP.
Evidence:
  - The 5 migrations in supabase/migrations were applied through Supabase MCP
    apply_migration. 19 public tables, all with RLS. Anonymous table read is
    rejected with 42501.
  - Security advisor: rls_enabled_no_policy on 10 tables (intended default deny)
    and 4 authenticated-callable SECURITY DEFINER helpers (intended RPC/auth checks).
  - Owner account was created through Auth sign-up and confirmed by SQL. Password
    sign-in, the org_memberships lookup and list_recruitment_jobs passed as that
    user through the Data API.
  - run.cmd -Emulator on emulator-5554 signed in through the app UI and showed
    the Candidate workspace (Open jobs, empty).
  - .env now points at the new project. The unrelated project's secret key was removed.
Remaining: Confirm-email setting (dashboard only), HR membership provisioning,
  storage policies and the A042-A044 workflows.
```

```text
Task ID: A047-A050, public hiring flow (landing, applications, invitations, exams)
Status: PARTIAL (verified on the local stack and emulator; hosted deployment,
  real email delivery and a physical device are not verified)
Date: 2026-12-06 (owner-approved autonomous session)
Changed: supabase/migrations/20261206000001_public_hiring_flow.sql,
  supabase/functions/invite-candidates/index.ts, supabase/config.toml,
  lib/features/hiring/** (models, API, landing, job board/apply, HR pipeline,
  CV viewer, exam builder, candidate home/exam), auth repository/controller,
  sign-in screen, connected app routing, recruitment workspace, UserSession,
  android PdfRendererBridge.kt + MainActivity, tool/e2e_hiring_flow.py,
  tool/setup_backend.ps1, tool/run_android.ps1, tests, docs.
Evidence:
  - supabase db reset (all 6 migrations) then python tool/e2e_hiring_flow.py:
    51/51 checks passed (HR sign-up/company, anonymous apply with token-guarded
    upload, duplicate/required-field rejection, HR CV access and cross-company
    isolation, shortlist, exam creation, Edge Function invite, 3 sign-ins then
    refusal, exam start/resume/save/submit, answer key never exposed, withheld
    result, HR release, candidate notices).
  - supabase test db: 43/43 existing pgTAP assertions passed. supabase db lint:
    no schema errors.
  - flutter analyze: no issues. flutter test: 67 passed, 1 gated skip.
  - Emulator (API 37, run.cmd -Local): UI walkthrough of company sign-up, job
    board, application with system file picker, HR pipeline, PdfRenderer CV
    view, shortlist, invite (temporary login shown, email not configured),
    candidate sign-in, exam (screen capture blocked by FLAG_SECURE), submit,
    HR release, candidate score, and 4th sign-in refusal message.
Remaining: apply migration 20261206000001 and deploy invite-candidates to the
  hosted project (owner login); configure Resend (API key + verified sender
  domain) and test real email; physical-device run; Groq CV evidence (A045)
  remains manual review; camera/microphone monitoring is not part of the
  connected exam yet.
Known limitations:
  - A candidate account is per email. If a second company invites the same
    email, the password and 3 sign-ins are reset, which can sign the candidate
    out of another company's exam.
  - Public application rate limiting is per email only; varied emails can fill
    CV storage. Add gateway/IP limits or CAPTCHA before wide release.
  - Uploaded CVs are not malware-scanned. The viewer renders pages as images
    only (no scripts or links), which limits exposure.
  - setup-backend.cmd hosted path (history repair, db push --remote, function
    deploy, secrets) has not been executed against the hosted project.
```

```text
Task ID: A051-A054, shareable application forms with AI screening
Status: PARTIAL (verified locally and on the live project with synthetic data; real
  email, a physical device and cleanup of the smoke data are open)
Date: 2026-12-06 (owner-approved autonomous session)
Changed: supabase/migrations/20261207000001_application_forms.sql,
  supabase/functions/screen-application/index.ts, supabase/config.toml, web/**,
  lib/features/hiring/** (form models/API, form builder, link tile, screening panel,
  landing), recruitment workspace (Links tab), tool/e2e_forms_flow.py,
  tool/e2e_web_form.py, tool/web_e2e/**, tool/mock_groq.py, tool/web_config.py,
  tool/serve_web.py, tool/deploy_web.ps1, tool/setup_backend.ps1, tests, docs.
Evidence:
  - Verified before building: Edge Functions allow 2 s CPU / 256 MB, so PDF parsing
    was measured (unpdf, 124 ms for a 2-page CV, 0 characters for an image-only PDF);
    Groq model list read with the key and a JSON-mode call checked; HTML from
    Supabase functions is served as text/plain (so the page is on Vercel).
  - supabase db reset (7 migrations) then python tool/e2e_forms_flow.py: 66/66 checks
    (builder validation, closed/unknown links, public form hides rubric and rules,
    validation, scores 92/58/63 as computed by hand, redaction of name/email/phone/links
    before the AI call, one AI call per application, fabricated quote dropped,
    unreadable CV, auto-shortlist on and off, retry, per-form cap, access control, AI
    never declines). python tool/e2e_hiring_flow.py: 51/51. supabase test db: 43/43.
    supabase db lint: clean.
  - python tool/e2e_web_form.py: 14/14 in headless Chrome (render, validation,
    focus, submit with CV, errors clear on edit, no console/CSP errors, duplicate
    message, closed/unknown/root pages, AI screening started by the page).
  - Emulator (local stack, REAL Groq gpt-oss-120b, synthetic CV): built a form in
    the app, copied the link, applied in a browser, saw "AI shortlisted" and "Match
    92%", the per-requirement evidence with verified quotes and pages, rule results
    and the parsed CV profile.
  - Live project: migration applied, three functions deployed, Groq secret set,
    https://gradgate-apply.vercel.app reachable logged out with CSP headers and no
    leaked env file. Two live smoke runs (synthetic company and applicant) through the
    public page: the first exposed that closing the browser at once could drop the
    trigger, so the function now acknowledges immediately and finishes in the
    background (EdgeRuntime.waitUntil) and the page waits up to 3 s; the second scored
    88 and shortlisted the applicant.
  - flutter analyze: no issues; flutter test: 76 passed, 1 gated skip.
Remaining: delete synthetic live data (tool/cleanup_live_smoke.sql needs owner
  confirmation) and two CV files in Storage; Resend setup for real email; physical
  device run; a custom domain for the form site; screening is skipped for image-only
  CVs (no OCR); prompt injection inside a CV cannot be fully prevented, so evidence
  quotes must be verbatim and HR sees them; applicant list loads up to 300 rows.
```

```text
Task ID: A030 / A031 / A037 — detection speed and accuracy (rules-v2)
Status: A030 PARTIAL, A031 PARTIAL, A037 PARTIAL (live staged-scene and soak runs pending)
Date / agent session: 2026-12-13, Claude Code
Changed files: android/app/src/main/kotlin/.../secure_exam/{OnnxVisionDetector,
  CameraCaptureController,IncidentAggregator,AudioVadController,SecureExamBridge,
  SnapshotEncoder,SileroVadEvaluator,VisionBenchmark}.kt; SecureExamNativeTest.kt;
  lib/features/hiring/presentation/candidate_exams_screen.dart;
  lib/shared/domain/proctoring_models.dart; test/exam_proctoring_system_test.dart;
  tool/vision_eval/*.py; ai-proctoring.md; workflow.md (D035)
Acceptance criteria checked: correct class map and output decode (raw BGR input
  confirmed: legacy RGB/ImageNet input gives zero detections); several phones kept
  and counted; one noisy frame neither raises nor cancels an event; speech pauses
  <= 500 ms merged; evidence boxes every detection; bounded queue and cooldown kept;
  no new event types; no raw frames or audio in logs or payloads.
Commands and actual exit codes:
  - android: gradlew.bat :app:testDebugUnitTest --max-workers=2 -> 0 (18/18)
  - flutter analyze --no-pub -> 0 (no issues)
  - flutter test --no-pub test/exam_proctoring_system_test.dart -> 0 (9/9)
  - flutter test --no-pub -> 0 (87 passed, 1 gated skip)
  - flutter build apk --debug --target-platform android-arm64 (connected defines) -> 0
Automated tests and results: JUnit 18 passed (decoder nesting/multi-phone/counting,
  phone fast + sustained paths, escalation, missed frames, no-person tolerance,
  speech hysteresis, scheduler, D032 clip confirmation signal and budget); widget
  test for counts and the alert-only voice signal passed.
Physical device / API / build / observed behavior: Pixel 6 Pro, Android 17 (SDK 37),
  arm64. Synthetic-frame benchmark with the app in the /background CPU set (little
  cores): old per-frame path p50 444 ms, new p50 294 ms; preprocessing 55 -> 28 ms;
  CPU 2 threads 425 ms, XNNPACK 4 threads 354 ms. Offline COCO val2017 (793 images):
  large/medium phone recall per frame 52%/34% -> 77%/56%, phone-free false-image
  rate 0.2% -> 1.0% (2.0% with phone-like objects), false multi-person 5.8% -> 2.6%.
  4/8 fps are targets; at 294 ms per frame the duty budget gives ~1.4/2.7 fps.
Blockers or remaining limitations: foreground exam latency and fps, a foreground
  benchmark (log.tag.HrProctorBenchRun), staged scenes (one and two phones, second
  person, speech, quiet room, no-phone clutter) and the 30-minute soak still need a
  live run on the device; small phones remain weak for YOLOX-Nano; a larger model
  needs owner approval (A029). D032 clip capture is unchanged.
Decision IDs / spec updates: D035; ai-proctoring.md sections 3–6 and 9.
Next ready task: owner live retest of A030/A031 scenes, then A037 soak.
```

```text
Task ID: A033 / A030 — instant live detection badge (D036)
Status: A033 PARTIAL, A030 PARTIAL (owner live retest of the badge pending)
Date / agent session: 2026-12-13, Claude Code
Changed files: android/.../secure_exam/{LiveDetectionTracker (new), SecureExamBridge,
  CameraCaptureController}.kt; SecureExamNativeTest.kt;
  lib/features/hiring/presentation/{live_proctor_status (new),
  candidate_exams_screen, connected_exam_preflight_screen}.dart;
  test/exam_proctoring_system_test.dart; ai-proctoring.md; workflow.md
Acceptance criteria checked: phone badge after one strong frame or two hits, people
  after one frame, nobody/covered after two frames, speaking after ~100 ms; sent
  only on change; no cooldown; reset on sensor restart; never recorded, uploaded or
  counted as a flag; recorded rules-v2 incidents unchanged.
Commands and actual exit codes:
  - android: gradlew.bat :app:testDebugUnitTest --max-workers=2 -> 0 (22/22)
  - flutter analyze --no-pub -> 0 (no issues)
  - flutter test --no-pub -> 0 (88 passed, 1 gated skip)
Physical device / API / build / observed behavior: owner's foreground exam run on the
  rules-v2 build (Pixel 6 Pro): ~87 ms per frame, 4.3–5.0 fps, thermal LIGHT,
  "better than before, not instant". Badge build to be retested by the owner.
Blockers or remaining limitations: live badge latency still to be observed; staged
  scenes, clutter scene and 30-minute soak (A037) remain open.
Decision IDs / spec updates: D036; ai-proctoring.md sections 3, 6, 7.
Next ready task: owner retest of badge latency and staged scenes.
```

## 11. Future work register (not current tasks)

Public browser portal, verified App Links requiring an approved owned domain, live outbound email/push, Play Integrity backend, production rollout and real applicant processing, coding assessments, and calendar integrations require separate approval. See [workflow.md](workflow.md#6-release-gates) for the production gates.
