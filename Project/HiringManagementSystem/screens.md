# UI/UX specification — Android screens and design system

**Version:** 1.1 | **Status:** Proposed visual direction for the Android demo and Supabase-connected flow; no approved brand assets yet.

## 1. Design principles

Professional, calm, efficient and mobile-first. HR needs dense but readable lists and a fast review flow; candidates need clear next steps and a distraction-free exam. Avoid decorative effects on timed assessment screens. Use Material 3 components, predictable navigation, accessible interaction, and no desktop-only layouts. Build portrait-first but preserve usability and state under resizing/rotation. No hardcoded pixel widths or heights for long text.

### Proposed design tokens

| Token | Light | Dark |
|---|---|---|
| Primary | #1D4ED8 | #AFC6FF |
| On primary | #FFFFFF | #08265F |
| Background | #F6F8FC | #101623 |
| Surface | #FFFFFF | #1B2434 |
| Primary text | #142033 | #E9EEF8 |
| Secondary text | #475569 | #B9C5D7 |
| Outline | #CBD5E1 | #61718A |
| Success text | #166534 | #91E6AE |
| Warning text | #92400E | #FACC80 |
| Error text | #B91C1C | #FCA5A5 |

Validate final contrast and semantics; pair status color with text/icon. Use system font initially, no paid font. Typography: display 28/34, screen title 24/30, section 18/24, body 16/24, secondary 14/20, caption 12/16 (sp/line height). Spacing scale 4, 8, 12, 16, 24, 32. Screen padding 16 dp; 12–16 dp card radius; 48 dp minimum actionable target; shadows restrained. Use ThemeData/ColorScheme and shared semantic tokens. Light/dark/system preference; theme not changed unexpectedly during exam. Use standard icons, motion 120–220 ms optional, respect reduced motion.

### Shared reusable components

AppScaffold, role-specific navigation shell, primary/secondary buttons, FormField with errors, AsyncStateView (loading/empty/error/content), status chip, search/filter bar, applicant summary card, evidence card, timeline, confirmation sheet, notification row, question card, answer option, timer display, camera status, integrity event row, permission rationale, reconnect banner and accessible score summary. Each component has widget tests or is covered by screen tests. Do not build redundant component libraries.

## 2. Navigation model

Use GoRouter and a session-aware redirect. Public routes accessible without identity; protected routes require matching role. A link cannot change roles. Route params carry opaque identifiers, not names/CV data. On logout, clear navigation stack and scoped caches. During an active attempt, route guard directs the candidate to the active attempt or explicit exit confirmation; cannot trap user in app. System Back still follows Android user control. Restore authorized deep link destination after login; validate identifier, job publication, ownership and invitation status through repository. Prevent redirect loops.

| Route group | Access | Navigation |
|---|---|---|
| Android startup / sign-in | Public | Session verification and Supabase email/password sign-in. The test harness retains legacy onboarding and demo-role routes. |
| `/apply/:jobId` | Public job summary; candidate login required to submit | Entry from demo invitation or job list |
| `/candidate/home`, `/candidate/jobs`, `/candidate/applications`, `/candidate/profile` | Candidate | Bottom bar: Home, Jobs, Applications, Profile |
| `/candidate/jobs/:jobId`, `/candidate/apply/:jobId`, `/candidate/applications/:id` | Candidate | Stack pages |
| `/exam/:invitationId/instructions`, `/exam/:invitationId/preflight`, `/attempt/:id` | Eligible candidate | Dedicated exam flow, no bottom bar |
| `/attempt/:id/submitted`, `/candidate/results/:id` | Owner | Confirmation and released results |
| `/hr/home`, `/hr/jobs`, `/hr/assessments`, `/hr/more` | HR | Bottom bar: Overview, Jobs, Assessments, More |
| `/hr/jobs/new`, `/hr/jobs/:id/edit`, `/hr/jobs/:id/applications` | HR | Job flow |
| `/hr/applications/:id`, `/hr/applications/:id/cv` | Authorized HR | Candidate review and CV viewer |
| `/hr/assessments/:id/edit`, `/hr/assessments/:id/questions`, `/hr/assessments/:id/results` | HR | Builder, questions, results |
| `/hr/attempts/:id/incidents`, `/hr/applications/:id/interview` | HR | Review and invitation flow |
| `/notifications`, `/settings`, `/privacy`, `/help` | Appropriate access | Shared screens, context-scoped |

Deep link `/apply/:jobId` uses a fixture ID in demo or a published-job lookup in Supabase-connected mode. Verified HTTPS association requires a separate owned domain; no browser form is in scope. Keep one link handler and reject open redirects, arbitrary embedded URLs and URL-based privileges.

In connected mode, bootstrap restores a Supabase Auth session and fetches server-managed membership before showing a role shell. Show sign-in for an absent/expired session and a retry or support state for connection/configuration failures. Remove the demo role picker and reset controls from connected builds. Route guards improve navigation; Supabase authorizes each resource.

## 3. Common and candidate screens

| ID / screen | Content and key actions | States / acceptance |
|---|---|---|
| S01 Bootstrap/splash | Brand wordmark, restore session, load config | Retry DB failure; no indefinite spinner; route to correct shell |
| S02 Onboarding | Benefits, demo disclosure, privacy link | Skip/continue; no sensor permissions asked here |
| S03 Sign-in | Email and password for a provisioned Supabase account | Failed credentials and unverified sessions show recoverable errors; roles come from server-managed membership |
| S04 Candidate home | Next action card, applications, upcoming exam/interview, notifications | Empty state invites browsing; show deadlines in local time with zone |
| S05 Jobs | Search, business/tech filters, cards, status/deadline | Loading, empty, closed job and paging; preserve filter state |
| S06 Job detail / public entry | Title, employer, requirements, deadline, share, apply | Closed or duplicate application has clear next action; no sensitive HR data |
| S07 Application form | Profile prefill, education, custom job questions, consent/notice, review | Validate per field; save synthetic draft; prevent duplicate submit |
| S08 CV attachment | PDF picker, filename, size, preview, remove/replace | Canceled picker not an error; wrong size/type/corrupt file; clear progress and retry |
| S09 Application detail/tracker | Status timeline, document processing, candidate-visible decisions, clarification response | Never show private HR notes, unreviewed rankings or other applicants |
| S10 Exam invitation/instructions | Position, test rules, duration, timing, resources, privacy, accommodation/help | Expired/not open/used/pending; acknowledge required rules before preflight |
| S11 Device preflight | Camera preview, permission check, microphone activity, secure window readiness, network/clock, monitoring notice | Clear denied/unavailable/disabled/simulated distinctions; retry or alternative route, no automatic rejection |
| S12 Active MCQ | Question progress, remaining time, single-select options, save state, next, optional camera indicator | Timeouts auto-advance; no previous answers if no-backtrack; recover after interruption; no answer keys |
| S13 Exit/reconnect overlay | Save status, remaining authority time, reconnect / explicit submit or exit | Never reset deadline or imply unsynced answer accepted; no coercive lock |
| S14 Submission confirmation | Receipt ID, submitted time, result release expectation | If uncertain show pending confirmation and retry; never fake success |
| S15 Released results | Score, section marks, passed status if released, next steps | Withheld result shows pending; no confidential event detail unless authorized policy |
| S16 Interview status | Date/time, instructions, location or approved link, acknowledge | Rescheduled/cancelled states; no auto calendar action |
| S17 Profile/settings | Own details, theme, notification settings, help, privacy, demo reset/signout | Validation; confirm reset; active attempt exit policy |
| S18 Notifications | Inbox, read/unread, related item, mock delivery badge | Scoped user only; invalid link safe fallback; read status persists |

## 4. HR screens

| ID / screen | Content and key actions | States / acceptance |
|---|---|---|
| H01 HR overview | Active jobs, applicant counts, pending review, assessments and next steps | Scoped aggregates from repository, not static fake counters |
| H02 Job list | Draft/published/closed tabs, search, publish/close action | Confirmation and version conflict handling |
| H03 Job editor | Title, description, role category, required/preferred criteria, form fields, deadline | Draft save; field validation; published change policy |
| H04 Share job | Preview, copy/share link, demo label in demo | Distinguish simulated links from verified Android App Links; do not advertise a browser form |
| H05 Applicant list | Job context, status/filter/sort, CV processing badge, review queue | Pagination, accessible cards, no appearance-based sorting, stale state refresh |
| H06 Candidate review | Structured evidence, projects, skills, original CV access, unknowns, review action | Identify mock vs. Groq-assisted evidence, show failed/stale state and manual review, confirm reason and human decision |
| H07 PDF viewer | Original file, page indicator, jump from evidence page | Refresh an expired private Storage link only after renewed access check; handle denied/corrupt/unavailable data |
| H08 Assessment list | Draft/published version, linked job, invitation count | Draft edit only, published version immutable |
| H09 Assessment editor | Category, question count, timing, scoring, pass rule, allowed resources, accommodations, monitoring policy | Validate impossible time/marks configuration; preview before publish |
| H10 Question bank/editor | Prompt, choices, correct option, category, difficulty, marks, timer | HR only; answer keys never appear on candidate routes; immutable version on publish |
| H11 Invitation management | Eligible approved candidates, window, version and notification preview | Idempotent issue, per candidate confirmation and status; no real send in demo |
| H12 Results dashboard | Applicant marks, section breakdown, completion state, separate integrity review badge | Sort by marks, stable tie presentation; no hidden integrity penalty |
| H13 Incident review | Timeline, source, timestamps, confidence if available, evidence status, candidate explanation and reviewer outcome | Pending/dismissed/needs clarification/confirmed policy issue; no automatic guilt; restricted evidence |
| H14 Shortlist/release | Explicit candidate selections, reasons, confirm summary, publish | Audit and version checks; marks and incident decisions remain separate |
| H15 Interview editor | Schedule, instructions, candidate-visible message, mock notification | Validate future time and required data; reschedule/cancel recorded |
| H16 HR settings/more | Organization context, role permissions, notification previews, privacy/help | No tenant switching via arbitrary IDs; demo reset requires confirmation |

## 5. Exam screen wireframe (text specification)

```text
+----------------------------------+
| Assessment       Q 07 / 30       |
| Question 00:39   Exam 18:52      |
| [progress]       Camera active   |
| Answer saved / Saving / Offline  |
|----------------------------------|
| Question prompt (scrollable)     |
| ( ) Option A                     |
| ( ) Option B                     |
| ( ) Option C                     |
| ( ) Option D                     |
|                                  |
| [Next question]                  |
+----------------------------------+
```

Do not implement a UI decrement counter as timing authority. Derive from exam-engine deadline and monotonic clock. Display seconds rounded up until expiry; screen-reader announce important thresholds rather than every tick. If zero, disable inputs immediately and coordinate one advance through the controller. On final question label `Submit assessment`, show confirmation when time remains; at deadline auto-submit without waiting for confirmation. Warn about no backtracking before attempt. Allow accessible scroll and keyboard/screen reader interaction; clipboard restrictions apply only to exam content where relevant, not global device input.

## 6. HR review wireframe and decision UX

```text
Candidate #demo-1042     Pending HR review
Role: Junior Software Engineer
Education / submitted date / CV processing state

Requirements        Evidence summary
Python              Evidenced (CV p.1) [View]
SQL                 Mentioned  (CV p.2) [View]
Docker              Not found - verify if needed

Projects: name, concise role/achievement, CV page reference
Unknowns / possible extraction errors
[View original PDF]

[Approve] [Clarify] [Decline]
```

Decision confirmation shows job/candidate, action, reason, candidate-visible message preview and consequence (exam eligibility or rejection). Keep private notes visually separate. Disable repeated taps while saving; handle conflict by refreshing without overwriting another review. Provide next-applicant navigation only after confirmed mutation. Use accessible action controls; avoid swipe-to-reject.

## 7. Global error/empty/loading rules

Use skeletons only when useful; no endless shimmer. Explain recovery in plain language without leaking raw exceptions. Connectivity alone does not prove Supabase is reachable. Label mock data as local and timestamp stale connected data. Confirm dangerous actions, disable repeated mutation submissions while pending and preserve input on errors. Offer help and retry after timeouts or denied permissions. Never prevent the candidate from leaving. Test TalkBack, 200% text, applicable keyboard focus, dark theme and a 360 dp phone; use status text alongside color. UI copy never says 'AI caught cheating' or 'AI rejected'.

## 8. Design acceptance and deferred decisions

All screen IDs must map to a task in tasks.md. Owner review requested for branding, primary palette, density and name before commercial release. Initial mock design may be implemented using these defaults; don't create unrelated marketing screens or paid assets. Build and visually inspect representative screens on Android; record actual device screenshots only with synthetic data. No screenshots of real CVs or exams in logs.
