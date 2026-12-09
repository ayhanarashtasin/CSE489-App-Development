# Project specification — Android AI recruitment & assessment

**Version:** 1.1 | **Status:** Supabase and Groq selected; implementation pending | **App name:** GradGate

## 1. Product vision

An Android-first recruitment application that helps organizations receive graduate and internship applications, review CV evidence efficiently, administer role-specific assessments, and prepare a transparent interview shortlist. HR and candidates use different experiences inside the same app. The app is a recruitment/assessment client, not a complete HRIS.

### Problem

HR teams manually review large numbers of inconsistent PDF resumes, send repetitive emails, create exams and aggregate results. Candidates face fragmented forms, unclear progress and unreliable online testing. A unified workflow with structured CV insights and reliable examinations can reduce repetitive work while preserving accountable human decisions.

### Intended users

| Role | Primary goal | Authority in Supabase-connected mode |
|---|---|---|
| Candidate | Apply, follow status, complete assessment, view released updates | Own applications and attempts only |
| HR reviewer | Create jobs, review CV evidence, approve/decline, publish assessments and review results | Assigned organization/jobs; explicitly granted permissions |
| HR manager | Same HR interface with campaign administration and publication permissions | Organization-scoped; no cross-tenant access |

No separate system administrator app in v1. Demo role selection is local only. Production roles must come from verified identity and organization membership, not user-selected permissions.

## 2. Scope boundaries

### Included: Android demo and staged connected mode

- Android-only Flutter app; role-specific navigation and shared design system.
- Candidate profile, job discovery and invitation links, application form and PDF CV selection/preview.
- HR job configuration, shareable invitation UI, applicant list, evidence-based CV insight presentation, approve/decline and clarification flows.
- Mock CV extraction statuses, mock AI insights, mock notification outbox and in-app notification history. No actual AI CV parsing or outbound email in this phase.
- HR assessment/question bank editor; business and technical MCQ templates; timed candidate attempts, deterministic mock scoring, results and shortlist review.
- Android native exam security: secure window, lifecycle and multi-window signals; camera/microphone preflight; reliable cleanup.
- On-device visual object detection and speech activity detection as separately gated experimental tasks using approved models. Incident evidence is minimal and reviewable.
- Interview invitation/status UI, release-ready architecture, automated tests and physical-device verification.
- Connected track: Supabase Auth, PostgreSQL, private Storage and Edge Functions for shared HR/candidate workflows. Use Groq server-side to draft structured, source-linked CV evidence after the privacy gate. Start with synthetic data in local or staging Supabase.

### Owner-approved additions (2026-12-06, D019-D023)

Shareable application form links (HR-built fields, public web page, AI CV screening with match scores and optional auto-shortlist, D024-D028); in-app landing screen; applications without an account; HR company self-registration; one-click exam invitations that create a candidate exam account with a temporary password (3 sign-ins) and email it through Resend; server-run MCQ exams with HR-released results.

### Not included now

SMS, a public browser form, iOS, web or desktop apps, billing, payroll, HRIS, identity verification/face matching, emotion detection, automated interview analysis, remote device administration, hidden surveillance, code execution and live video streaming. Coding challenges and real calendar scheduling are outside v1.

### Mock versus production contract

| Capability | Demo client | Supabase-connected mode (not implemented) |
|---|---|---|
| Login | Synthetic identities | Supabase Auth and server-managed organization/job membership |
| Application link | Local fixtures and deep link simulation | Scoped published job lookup; verified HTTPS App Links require an owned domain |
| CV | Local synthetic PDF and fixture insights | Private Storage, upload validation, isolated extraction/OCR, Groq-assisted evidence, human review |
| Approve/decline | Transactional local demo state | Authorized PostgreSQL transaction with version check and audit |
| Notifications | Labeled outbox, preview and local inbox | Durable PostgreSQL outbox and authorized in-app inbox; outbound delivery deferred |
| Exam | Injected mock authority | Supabase issues question/deadline and PostgreSQL authoritatively grades |
| Integrity | Local event simulation and native sensors when available | Authorized ingestion and human review of minimal event metadata |
| Results | Synthetic scoring and publication | Supabase checks publication and returns authorized results |

Cross-device workflows require verified Supabase integration. Production use requires the security, privacy and release gates in [workflow.md](workflow.md). Verified App Links also require an owned HTTPS domain and Digital Asset Links association. The Supabase project URL does not provide a browser application form.

## 3. Core journey

```mermaid
flowchart TD
 A[HR creates and publishes job] --> B[Share link]
 B --> C[Candidate opens job in app and applies]
 C --> D[CV processing status and evidence insights]
 D --> E{HR review}
 E -->|Request clarification| C
 E -->|Decline| F[Decision notification]
 E -->|Approve| G[Assessment invitation]
 G --> H[Instructions and preflight]
 H --> I[Timed MCQ attempt]
 I --> J[Marks and separate integrity events]
 J --> K[HR reviews and publishes shortlist]
 K --> L[Interview invitation or not selected]
```

Do not skip a human approval stage. Invalid/unknown CV data routes to manual review rather than rejection. HR may approve applicants with pending/failed extraction after explicitly reviewing the original CV and recording a reason.

## 4. Functional requirements

| ID | Requirement | Acceptance summary | Canonical detail |
|---|---|---|---|
| FR-01 | Demo identity and role access | Candidate cannot navigate to HR screens via links/back; demo identity visible | [architecture](architecture.md), [screens](screens.md) |
| FR-02 | Job management | Draft, edit, publish and close with validation | [recruitment](recruitment.md) |
| FR-03 | Invite link | Copy/share mock link; valid app route; malformed link handled | [recruitment](recruitment.md) |
| FR-04 | Application | Required fields, PDF validation, draft and idempotent submission | [recruitment](recruitment.md) |
| FR-05 | CV review | Evidence, confidence/unknowns, processing states and original PDF | [recruitment](recruitment.md) |
| FR-06 | HR decisions | Approve, request clarification, decline with confirmation and audit | [recruitment](recruitment.md) |
| FR-07 | Notifications | State-based mock outbox, in-app messages, read status | [recruitment](recruitment.md) |
| FR-08 | Assessment builder | Question bank, subject mix, per-question/overall timing, validation and immutable published version | [exam-engine](exam-engine.md) |
| FR-09 | Attempt entry | Eligibility, rules, explicit notice and permissions, test device | [exam-engine](exam-engine.md), [security](security-privacy.md) |
| FR-10 | Exam execution | One question at a time, auto-advance, durable answer state, safe retry/reconnect | [exam-engine](exam-engine.md) |
| FR-11 | Results and ranking | Deterministic MCQ marks, configurable pass rule, human shortlist/publication | [exam-engine](exam-engine.md) |
| FR-12 | Android signals | Secure window and lifecycle events with cleanup and safe failure states | [security](security-privacy.md) |
| FR-13 | On-device inference | Gated camera/audio inference and explicit unavailable state, no misconduct verdict | [ai-proctoring](ai-proctoring.md) |
| FR-14 | Incident review | Separate time-stamped events, review outcome and candidate explanation | [ai-proctoring](ai-proctoring.md) |
| FR-15 | Interview and final status | HR records decision and candidate sees released notice | [recruitment](recruitment.md) |
| FR-16 | Privacy | Scoped storage, redacted logs, no background capture, demo reset and retention boundaries | [security](security-privacy.md) |

## 5. Non-functional requirements and initial targets

These are provisional acceptance targets, not measured claims. Record device/environment and revise with evidence in workflow.md.

| ID | Target |
|---|---|
| NFR-01 | Android minimum API 29 (Android 10) proposed; verify dependency compatibility and Google Play target requirement before release. |
| NFR-02 | Responsive layout from 360 dp phone width; support larger text and landscape without clipping or losing answers. |
| NFR-03 | Typical non-network UI interactions respond within 200 ms p95 in profile/release on reference device; no AI on UI thread. |
| NFR-04 | Stable 30-minute mock exam and repeated start/stop cycles; no crash, leaked camera, lost committed answers or duplicate submission. |
| NFR-05 | Timer remains correct after UI stalls, navigation, clock changes and reconnect; server authority required for real exams. |
| NFR-06 | On-device analysis adaptive, bounded queues, no continuous camera/audio upload; benchmark RAM, temperature, battery and inference latency. |
| NFR-07 | Accessibility: screen-reader labels, at least 48 dp interactive targets, contrast, no color-only statuses, approved accommodations. |
| NFR-08 | Default logs omit PII; offline persistence scoped to signed-in identity; no production keys in client. |
| NFR-09 | Every feature has tests; domain and failure-path coverage prioritized; analyze/build gates recorded. |
| NFR-10 | Human review, explainability, role-related criteria and non-punitive handling of technical interruptions. |

## 6. Delivery milestones

| Milestone | Scope | Exit gate |
|---|---|---|
| M0 Foundation | Android scaffold, architecture, themes, mock services | A001–A006 verified |
| M1 Recruitment | Auth demo, job, application, CV, HR, notification flows | A007–A014 verified; one end-to-end mock workflow |
| M2 Assessment | Builder, preflight UI, engine, recovery, results | A015–A023 verified; timing/scoring/failure tests |
| M3 Native security | Kotlin bridge, FLAG_SECURE, permissions and lifecycle | A024–A027 verified on physical Android |
| M4 AI experiment | CameraX, model gate, inference, audio, incidents | A028–A034 verified; model license and evaluation gate |
| M5 Quality | Accessibility, security, performance, build and handover | A035–A039 verified; demo release candidate only |
| M6 Connected mode | Supabase persistence, Auth, private CVs, server-authoritative assessment and server-side Groq evidence | A040–A046 verified in local/staging; production requires separate authorization and privacy/release gates |

See [tasks.md](tasks.md) for dependencies. No timeline is promised without team/device estimates. Optional AI features must not block a working non-AI demo if explicitly disabled and clearly labeled. They do block any claim that the full AI monitoring specification has been delivered.

## 7. Success metrics for eventual pilot

- HR review time per application versus manual baseline, measured using a comparable set of synthetic or lawfully authorized applications.
- CV extraction/evidence error rate and HR override/clarification rate; check false negatives, not only time savings.
- Application and exam completion rate, reconnect recovery rate, and rate of unrecoverable submissions.
- Incidents per assessment, false-positive rate, device incompatibility and accessibility accommodation completion rate.
- Candidate and HR feedback on clarity, fairness and workload.

Do not invent pilot results. Record methodology and limitations before reporting effectiveness.

## 8. Assumptions requiring owner validation

Single app rather than separate HR/candidate packages; Android 10+; PDF-only CV for v1 (10 MiB proposed cap); one application per candidate/job; one default attempt per invitation; question timers enabled by default for technical exams; optional per-question timing for business exams; no automatic rejection or hiring; provisional design/retention/benchmark targets. Connected sign-in methods, staging target, Groq model/version and provider data handling still need validation. Any change affecting exam fairness, capture or personal data needs explicit review.
