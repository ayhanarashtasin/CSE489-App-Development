# Recruitment feature specification

**Version:** 1.1 | **Scope:** Android demo and planned connected flow using Supabase PostgreSQL, Auth, private Storage, and server-side Groq evidence. Live outbound email is deferred.

## 1. Job creation and form builder

HR creates a draft job with title (required, 3–100 chars proposed), description (required), organization (from session), category (`business` or `technical`), application deadline (future on publish), ordered required/preferred requirements, optional instructions and custom questions. Form types v1: short text, long text, single select, boolean; each has stable field ID, prompt, required flag, options if applicable. No arbitrary scripts, hidden discriminatory filters or sensitive mandatory fields without review. Basic validation: trim input, unique IDs, at least two distinct options for select, valid deadline, requirement rubric. Draft may be incomplete; publication requires valid configuration. Published requirements/form schema are versioned and pinned to submissions; do not retroactively change eligibility or fields for prior applicants. Closing prevents new submissions, not review of existing ones. Reopening is deferred unless explicit policy added.

Job states: `draft -> published -> closed`. Draft edit permitted; published edit creates reviewed new revision where allowed; existing application stores job/form version. Close with confirmation. HR list filtering by status/category, stable sorting updatedAt/id. Use repository-driven counts. Share action uses Android system share sheet, not contacts access.

## 2. Job links

Demo uses stable fixture ID and app route `/apply/:jobId`; share a clearly labeled example link, e.g. `https://example.invalid/apply/job_demo_001`, and provide an in-app paste/test route. A connected link resolves a published job through the restricted Supabase lookup; verified App Links still require an owned domain, `android:autoVerify`, Digital Asset Links and the signing fingerprint. Validate scheme/host/path and require authenticated, authorized state before submission. A link is not authorization, and a browser application form remains outside scope. Reference: https://developer.android.com/training/app-links/about.

## 3. Application submission

Candidate enters role-relevant profile fields, job-specific form, PDF CV and optional portfolio URL. Validate email format, required fields, length limits and allowed `https` links; connected submissions also verify the Supabase Auth identity and validate on the server. Do not request national ID, photo, age, marital status or other sensitive fields as defaults. Explain purpose of CV and data use. Demo uses synthetic records. Scope drafts to the candidate and job. Both the mock and connected authorities check publication, deadline and required fields; PostgreSQL enforces one application per candidate/job and creates the application transactionally. Retry timeouts with the same request ID and display pending until confirmed.

### PDF handling

PDF only in v1; maximum 10 MiB proposed. Use Android system picker; no broad filesystem access. Check selected file metadata, file header/type plausibility, length and readable bytes; file extension alone insufficient. Reject invalid/unreadable/oversize gracefully, no fake success; encrypted/password-protected document => ask for readable PDF or manual alternative. Display original filename safely (no path traversal); use generated internal ID. Stream/bounded copy into app-private temporary location only when necessary; avoid loading entire large PDF in UI thread. Do not open external links or execute PDF content automatically. Temporary copies removed on cancel/logout/expiry per privacy policy. File selection is not proof of safe upload; future server scans, validates and isolates PDF/OCR processing.

CV processing statuses: `pending`, `processing`, `ready`, `failed`. These belong to CvDocument, independent of Application. Demo shows `source=mock` from synthetic PDFs and simulated outcomes. In connected mode, the backend checks ownership and issues a scoped upload for a private Supabase Storage object. It validates the actual bytes, quarantines pending files until scan approval, and records the immutable object/version and processing status in PostgreSQL. Issue short-lived preview URLs only after access and scan checks; remove abandoned uploads. Android does not perform OCR or call Groq.

### Shareable application form and AI screening (D024-D028)

HR builds one form per job in the app (Links tab): questions picked from presets (University, CGPA, Degree, Graduation year, LinkedIn, GitHub, Portfolio, Cover note) or custom (short/long answer, number, dropdown, yes/no, link, email), plus screening rules (minimum CGPA, preferred or required universities, pass mark, auto-shortlist). Saving creates a 12-character link; HR opens it and shares `https://gradgate-apply.vercel.app/f/<code>` anywhere. Students use the public page, not the app: name, email, phone, the HR questions, a PDF CV and consent.

After the CV is stored, `screen-application` claims the screening once, reads the CV text (first 8 pages), removes email, phone, links and the applicant's name, and asks Groq for a structured profile and one finding per job requirement (`evidenced`, `mentioned`, `notFound`, with a verbatim excerpt and page). Excerpts not found on the cited page are dropped and the finding becomes `needsReview`. HR's rules are applied exactly to the form answers. The score is the weighted share of satisfied criteria (required requirements and required rules weigh 3, preferred 1; evidenced 1, mentioned 0.5, needs review 0.25, not found 0). `notFound` means "not mentioned in the CV", never "does not meet the requirement". Image-only CVs are `unreadable` and need manual review. Failed screenings can be retried by HR; HR's app also screens waiting applications when a job's applicant list opens.

### Connected public flow (D019-D022)

Applicants apply from the in-app job board without an account: name, email, optional phone, job questions, consent and one PDF CV (10 MiB). `submit_public_application` validates the job, answers and rate limit (5 per email per hour), and returns a single-use upload path. The CV upload is accepted only with that path's secret token, then `finalize_public_application` checks the stored object and moves the application to `submitted`. One application per job and email.

HR reviews the CV and answers, then shortlists (`approved`) or rejects (`declined`). The AI may advise and, if the form allows it, move applicants at or above the pass mark to Shortlisted (D024), but it never declines anyone. From the Shortlisted tab HR selects one or more applicants, chooses an exam, a closing time and a message, and sends. The `invite-candidates` Edge Function creates or reuses the candidate account (`app_metadata.account_type = candidate`), sets a new random temporary password, issues the invitation (`examInvited`), and emails the login through Resend. Without email configuration the login is shown to HR once. A resend issues a new password and resets the 3 sign-ins; it is refused after the exam has started.

## 4. Application state machine

Canonical statuses and transitions (UI labels may differ, stored enum must match):

| Current | Action / precondition | Next |
|---|---|---|
| `draft` | Candidate submits valid application | `submitted` |
| `submitted` | Mock/remote review queue created | `pendingReview` |
| `pendingReview` | HR requests specific missing information | `clarificationRequested` |
| `clarificationRequested` | Candidate submits requested changes; new CV version if replaced | `pendingReview` |
| `pendingReview` | HR approves and records reason | `approved` |
| `pendingReview` | HR declines and records reason | `declined` |
| `approved` | HR issues valid invitation for published assessment | `examInvited` |
| `examInvited` | Eligible attempt starts | `examInProgress` |
| `examInProgress` | Authoritative submission/expiry finalization | `examCompleted` |
| `examCompleted` | Result available to HR, grading confirmed | `resultsReady` |
| `resultsReady` | HR confirms interview shortlist | `interviewShortlisted` |
| `resultsReady` | HR confirms not selected | `notSelected` |
| `interviewShortlisted` | HR records interview invitation | `interviewInvited` |
| `interviewInvited` | HR records completion | `interviewCompleted` |
| `interviewCompleted` | HR records human decision | `selected` or `notSelected` |

Terminal states `declined`, `notSelected`, `selected`; no silent undo. Candidate withdrawal allowed from draft through resultsReady if no active attempt; maps to `withdrawn` terminal and revokes unused invitations. During active attempt explicit exit/submit/recovery policy applies, not automatic withdrawal. Expired unused invitation keeps `examInvited` with invitation status expired; HR can issue replacement only after explicit policy/approval and audit, not reset used attempt. Approved status does not mean exam scheduled. Result visibility separate from resultsReady. HR cannot edit accepted candidate answers/marks. Corrections require a future formal audited server process. Invalid transition returns typed failure. Mutations use expected version, actor, requestId, UTC timestamp, audit and notification outbox in one transaction.

## 5. AI insight contract and review

The mobile app renders a structured evidence summary, not a free-text autonomous decision. For each job requirement show `evidenced`, `mentioned`, `notFound` or `needsReview`. `notFound` means not located in submitted evidence, not proof of absence of skill. `mentioned` is a CV claim, not independent verification. Highlight projects with candidate's stated role, technologies, measurable claims if explicitly supported and page/excerpt. Display unknowns, inconsistent/ambiguous extraction and model/source version. Evidence page links open the exact document version. A stale summary after CV change is marked stale; do not mix versions or use prior summary to auto-approve. Allow manual review even when extraction fails or is pending; require documented original-CV review and reason for decision in those cases. No unsupported inference from name, school prestige, photo, nationality, age, disability, voice or address. No numeric opaque fit score in MVP; filters by job-related rubric and review status. If future scoring is requested, require validated transparent criteria and human oversight.

Example fixture:

```json
{
  "insightId":"ins_demo_01", "applicationId":"app_demo_01",
  "cvVersion":1, "source":"mock", "modelVersion":null,
  "requirementFindings":[
    {"requirementId":"python", "status":"evidenced",
     "explanation":"Project description states a Python API implementation.",
     "evidence":[{"documentId":"doc_demo_01","cvVersion":1,"pageNumber":1,
       "excerpt":"Built a Python API for a classroom project."}]},
    {"requirementId":"docker", "status":"notFound",
     "explanation":"No Docker evidence located; verify if needed.","evidence":[]}
  ],
  "highlights":[{"title":"Classroom API","summary":"Python API implementation","pageNumber":1}],
  "unknowns":["Deployment environment not specified."]
}
```

Connected processing contract: safely scan and extract page-preserving text in an isolated server-side parser/OCR workflow. After privacy approval, send only redacted, job-relevant text with page labels to Groq from a trusted worker. Treat text as untrusted data, disable tool use, validate structured output, and independently verify each excerpt against the same PDF version and source page. Save verified evidence with `source=remote` and the model version in PostgreSQL; discard stale output. Invalid evidence, timeout, missing text or a disabled provider must leave manual review available. Groq does not score suitability or make decisions.

### HR review

Applicant list: filter job/status/document state, search authorized records, stable sort by submission time or explicit rubric finding; paginate. Candidate detail: profile, job context, document preview, evidence, projects, unknowns, decision history. Approve/decline/clarify require explicit human action and reason; use predefined reason codes (`requirementsMet`, `insufficientEvidenceAfterReview`, `eligibilityNotMet`, `clarificationNeeded`, `other`) with required explanation for `other`, and no sensitive/protected criteria. Candidate-facing message and private note separate. Confirmation prevents accidental one-tap rejection. Stale revision triggers refresh and re-review; repeated request id doesn't create duplicate decisions. Batch reject/AI auto-decisions not in scope. Audit record shows who decided and when.

## 6. Notification and interview contracts

| Event | Recipient | Mock message purpose |
|---|---|---|
| Application submitted | Candidate | Receipt and status link |
| Clarification requested | Candidate | Specific requested information and deadline if provided |
| Approved | Candidate | Approval, assessment scheduling status |
| Declined | Candidate | Reviewed decision message |
| Exam invitation issued | Candidate | Window, duration, rules link, support |
| Exam reminder due | Candidate | Time and preparation (manual simulation in demo) |
| Attempt submitted | Candidate | Receipt; results pending |
| Results released | Candidate | Released result link |
| Interview shortlisted/invited | Candidate | Next steps and schedule where applicable |
| Not selected / selected | Candidate | HR-approved final status |
| Interview updated | Candidate | New schedule or cancellation |

Template preview fields: candidate display name, job title, organization, local display date/time with timezone, action link, HR-approved instructions. Escape data, validate links and avoid raw CV/score/evidence in alerts. The demo outbox records unique `(eventId, recipientId, channel, templateVersion)` and `simulated` status. Connected PostgreSQL writes in-app notifications and outbox/audit state transactionally; recipients can mark their own notifications read. HR previews decision/invite content. Live external email, SMS, calendar or FCM delivery remains deferred.

Interview invitation supports HR-entered future date/time, timezone, instructions, location or validated meeting link, status `scheduled`, `rescheduled`, `cancelled`, `completed`. Record schedule revisions and notify via mock outbox; candidate acknowledges. No automated real calendar booking. Final selection is human-recorded; not based solely on score.

## 7. Acceptance tests

- Publish invalid job rejected; valid job appears to candidate; close blocks new applications.
- Demo link valid, malformed, closed and unauthenticated routes behave correctly; no cross-role escalation.
- Valid PDF accepted, picker cancel preserves state, oversize/corrupt file rejected; temp file removed.
- Duplicate submit/retry same ID returns original record; wrong candidate cannot read another record in mock authority tests.
- Fixture insight matches original PDF page; missing/failed/stale summary presents manual review and no automated exclusion.
- Approve/decline/clarify valid transitions; repeated tap creates one audit/outbox; stale version conflict handled.
- Approved alone not invited; valid published assessment needed. Exam result changes status only on confirmed attempt result.
- Candidate notification never displays private notes; simulated emails explicitly labeled; interview status and reschedule work.

- Connected checks: verify cross-organization and candidate access is denied for rows and PDF paths, upload expiry and cleanup work, and invalid/stale Groq responses never replace valid evidence or prevent manual review.

See A007–A014 and A015–A023 for demo execution; A042, A043 and A045 cover connected recruitment. Use synthetic records in development and staging.
