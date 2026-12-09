---
name: hiring-demo-workflows
description: Implements and tests mock-first recruitment and assessment workflows in HiringManagementSystem. Use for Riverpod controllers, Drift persistence and migrations, CV evidence, HR decisions, timed attempts, recovery, grading, or Android integration tests for the demo.
---

# Hiring demo workflows

1. Read `tasks.md` and pick the authorized ready task. Read `architecture.md`, `security-privacy.md`, and the relevant `recruitment.md` or `exam-engine.md` sections. Use the tests and commands in `workflow.md`.
2. Keep state shared across HR and candidate flows. Widgets render Riverpod state and dispatch intents; repositories own data mutations. Enforce role and ownership checks at the repository boundary, including deep-link targets. Use synthetic fixtures and override repositories, clocks and IDs in tests.
3. Use the [Drift docs](https://drift.simonbinder.eu/) for the project's pinned version. Keep version checks, unique request IDs and related state/audit/outbox writes in the same transaction. Test old schemas against planned migrations and use an in-memory database for uniqueness, rollback, retry and identity scoping. A retry after an uncertain response reuses the original request ID and payload.
4. For recruitment, test closed jobs, duplicate applications, stale review decisions and invalid attachments. Keep CV conclusions linked to the exact document version and page. Missing evidence is not proof of absence; require a human decision and keep HR notes out of candidate state.
5. For assessments, pin the published version and question order, issue only the current question, and derive the countdown from a deadline and injected time. Test the timeout/Next race, lost acknowledgement, process recreation and submission retry. Grade only accepted answers with integer marks and keep incident review separate. Verify that candidate-facing values contain no answer keys.
6. Use Dart unit tests for rules, Drift and provider tests for state and transactions, and Flutter widget tests for role guards and failure states. Use the Flutter SDK's `integration_test` binding for the synthetic HR-to-candidate journey. From the app root, run `flutter test integration_test -d <android-device-id> --dart-define=APP_MODE=demo`; no driver extension is needed in the app entry point. Report the Android run separately from host tests.
7. When matching connected behavior, use the Supabase contracts in `architecture.md` and tasks A040–A046. Keep Drift fixtures independent of Supabase/Groq. Verify authorization and transactional behavior separately in local/staging PostgreSQL, with a fake Groq provider by default.
