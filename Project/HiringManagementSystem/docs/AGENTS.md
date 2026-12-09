# AGENTS.md — Android recruitment application

**Status:** Implementation specification, v1.1. Supabase PostgreSQL and Groq are selected for connected mode; the integration and build are unverified.

## 1. Mission and scope

Act as a senior Flutter/Android engineer working on an Android-only recruitment and assessment app for HR reviewers and candidates. Deliver small, tested increments. Build the offline demo and native experiments first for each feature, then implement the connected work in [tasks.md](tasks.md) on Supabase. Groq supports server-side CV evidence drafting. Web portals, additional app platforms, and live outbound email remain outside scope.

Use Flutter/Dart, Riverpod, GoRouter, Drift for demo storage, `supabase_flutter` for connected access, and Kotlin, CameraX, AudioRecord and ONNX Runtime for on-device work according to [tech-stack.md](tech-stack.md). Dependencies are a staged allowlist, not an instruction to install everything immediately. Model assets are separately licensed and gated.

## 2. Required reading and authority

| File | Canonical responsibility |
|---|---|
| [project.md](project.md) | Scope, goals, functional requirements, phases and product acceptance |
| [architecture.md](architecture.md) | Layer boundaries, Supabase schema and authorization, repository and API contracts |
| [tech-stack.md](tech-stack.md) | Approved dependencies, compatibility checks and build setup |
| [screens.md](screens.md) | Design system, navigation, screen inventory and UI states |
| [recruitment.md](recruitment.md) | Job and application workflow, CV evidence, human review, notification behavior |
| [exam-engine.md](exam-engine.md) | Assessment configuration, timers, attempts, recovery and scoring |
| [ai-proctoring.md](ai-proctoring.md) | Native capture, model inference, monitoring events, performance and evaluation |
| [security-privacy.md](security-privacy.md) | Privacy, permissions, threat model and mandatory safety restrictions |
| [workflow.md](workflow.md) | Agent operating procedure, verification, decision and handover logs |
| [tasks.md](tasks.md) | Ordered backlog, dependencies, acceptance criteria and progress |

Read this file, project, architecture, tech-stack, workflow and tasks at the start of a session. Read the relevant feature and screen specifications before modifying any feature. Read security-privacy before any work involving auth, personal data, network, exam or native sensors. Use relative links in this pack. Follow the user's explicit current instructions, then scope and privacy constraints, then the canonical feature specification. Do not silently resolve conflicting requirements: record the conflict, propose a decision and choose only a safe reversible approach if necessary. Do not create redundant documents as a substitute for updating these files.

Start the coding agent in `HiringManagementSystem/` to load its project-local [skills](workflow.md#project-local-skills). Apply skill guidance within the Android-only, mock-first scope and the approved stack in this specification.

## 3. Non-negotiable engineering rules

- Inspect the actual repository, current branch, worktree, installed SDKs and existing files before making changes. Never assume a fresh repo or delete existing work. Do not use destructive git commands, overwrite user changes or push without instruction.
- Keep Android as the only target. If creating a new project, use `flutter create --platforms=android` (see tech-stack). Do not remove existing platforms without approval if the repository is not empty.
- Maintain feature-first separation of UI, application, domain and data. Domain stays framework-independent; platform and network services stay behind interfaces. No direct HTTP, file I/O or native calls inside widgets.
- Use mock repositories by default, with deterministic fixtures and a controllable clock. Demo mode makes no Supabase or Groq calls. Connected mode uses verified Supabase Auth, server-managed membership, Row Level Security (RLS) and private Storage. Fail closed if connected configuration or access is missing; never fall back to demo inside a connected session.
- Do not add unapproved dependencies, paid services, analytics SDKs, new architectures or model downloads without checking need, compatibility, licenses and owner approval where appropriate. Pin resolved versions and commit `pubspec.lock` for the app. No invented packages or model weights.
- Write typed, null-safe, accessible UI and immutable domain values. Inject clocks and ID generation when relevant. Handle loading, empty, errors, retry and cancellation; keep changes limited to the selected task.
- Supabase Edge Functions and transactional PostgreSQL logic own connected timing, answer validation, authorization and result publication. Groq receives approved minimized CV text only through a server-side worker. Flutter gets the Supabase URL and publishable key only. Keep `.env` ignored and out of app assets; never pass Supabase secret keys or the Groq API key via `--dart-define`, or print them in verification evidence.
- Require explicit monitoring disclosure and runtime permission before capture. Camera/microphone run only during disclosed foreground preflight or active exam; stop them on backgrounding, completion, cancellation and disposal. Never secretly record, collect other apps' content or attempt to override Android user control.
- AI CV summaries must cite the CV source and distinguish missing evidence from negative evidence. HR makes the final decision. Do not infer protected or sensitive attributes, personality, honesty, emotion or ability from appearance or voice. Monitoring events are uncertain observations, not proof of cheating or a grading input. No automatic rejection or score deduction from AI flags.
- Use synthetic candidate records, simulated incidents and consented test recordings only. Never include private CVs, exam answers, raw audio, images, tokens or personal identifiers in git, telemetry, screenshots for issue reports or chat logs.
- No fake completion. If a physical device, approved model, backend, key or permission is missing, document the blocker and distinguish implementation from verified behavior.

## 4. Work sequence

1. Read [tasks.md](tasks.md), choose one ready task with all prerequisites satisfied, mark it `IN_PROGRESS`, and state acceptance criteria.
2. Inspect affected source/test files; make a short implementation plan and identify risk, dependencies and migration effects.
3. Implement the minimum complete vertical slice. Add or update tests; use abstractions and existing components instead of parallel systems.
4. Run formatting, analysis, relevant tests and build checks as specified in [workflow.md](workflow.md). Run device tests when native behavior is involved. Inspect failures; fix regressions within scope.
5. Record actual commands, results, remaining risks and changed files in the task record. Mark `DONE` only when required evidence exists; otherwise use `IN_PROGRESS`, `BLOCKED` or `PARTIAL` per tasks.md.
6. Update the decision/handover logs in workflow.md and any changed canonical specification. Report the next ready task. Stop after the agreed task unless instructed to continue.

## 5. Definition of done

A feature is done only when its behavior matches acceptance criteria, error/permission/offline paths are covered, relevant tests pass, no new analysis errors appear, documentation matches implementation, no private data or secrets are leaked, and required physical-device or integration evidence has been recorded. A demo-ready feature is not a production-ready feature. Do not conflate generated source, successful compilation, simulated behavior and measured device behavior.

## 6. First run prompt

> Read AGENTS.md and the linked specifications. Inspect the repository and installed tooling. Start with A001 in tasks.md if no work is complete. Implement only the next ready task, run required checks, record evidence and report blockers and the next task. Keep the demo independent of Supabase and Groq. Use synthetic data and local or staging Supabase for connected development; do not deploy to a live project or download an unapproved model without approval.
