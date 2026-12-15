# Assessment and timed examination engine

**Version:** 1.1 | **Scope:** Android client, deterministic local mock authority, and planned Supabase PostgreSQL exam authority.

## 1. Assessment configuration

One MCQ engine supports both business and technical roles. Business templates: quantitative aptitude, reasoning, English, economics, finance, operations or case-based MCQ. Technical templates: programming, DSA, SQL, OS, networking, software engineering, role-specific MCQ. All v1 questions single-select. No coding execution, free-text automated grading or live AI question generation in scope; HR manually creates/edits questions or uses explicitly fictional seeds. Future AI question drafts require human verification.

| Field | Default / rule |
|---|---|
| Assessment | Linked published job, draft title and instructions |
| Mode | `business` or `technical` |
| Question count | Positive, proposed max 100 for demo |
| Options | 2–6 distinct non-empty options, exactly one correct |
| Difficulty | `easy`, `medium`, `hard`; used for blueprint, not grading inference |
| Points | Positive integer hundredths of a point; penalty nonnegative and <= question points |
| Overall duration | Positive; proposed 5–120 minutes for demo |
| Per-question timer | Default on for technical, optional for business; proposed 15–300 s each |
| Navigation | Sequential, no backtracking in v1 for both modes; disclose clearly |
| Randomization | Optional seeded question order and option shuffle; pinned to attempt |
| Pass mark | Configurable integer 0–100 percent; proposed default 60 |
| Attempts | One by default; additional attempt requires explicit authorized policy/new invitation |
| Window | Opens/closes UTC, closes after opens; deadline cannot exceed closing time |
| Monitoring | Explicit versioned policy and accommodations; no mandatory AI if unavailable without alternative |
| Result release | HR-controlled; score withheld until publication |

HR previews questions, timing, marks, instructions, policy and accommodation before publishing. Reject invalid option IDs, duplicate questions, impossible blueprint selection or uninitialized timing. If all questions are timed and overall duration is shorter than sum, require explicit warning/confirmation (overall deadline can finish before all questions); prefer overall time sufficient for full planned sequence. Published assessment version and questions immutable; edits create new version only for future invitations. Existing invitations/attempts retain version and grading policy. HR answer keys accessible only to authorized editor/authority. Candidate payload never includes key or solution before approved release.

## 2. Invitation and preflight

Invitation states `issued`, `active`, `completed`, `expired`, `revoked`. Start only if application approved/invited, correct candidate, assessment version exists, window open, attempt allowance available, rules acknowledged, required monitoring preflight passes or approved accommodation exists. No exam clock starts during instruction reading or preflight. Preflight explicitly explains camera/mic use, visibility limits, incident review, time/navigation rules, reconnect behavior and help/alternative. Camera/mic preflight starts only after permission and candidate action, stops when leaving. Check front camera availability, microphone capability, model status, multi-window, secure window ability, reachable mock authority, clock sync, storage and battery warning. Failures describe issue and offer retry/support/reschedule or accommodation; no automatic misconduct label. Store acknowledged notice/policy version, not legal conclusion. Demo mode may simulate hardware clearly; native tests must exercise actual sensors.

## 3. Attempt lifecycle

Canonical attempt states: `notStarted`, `inProgress`, `submitting`, `submitted`, `expired`, `cancelled`. `reconnecting` and `backgrounded` are client conditions, not authority states. `expired` is terminal after authoritative finalization at deadline (valid committed answers graded). `cancelled` only by explicit authorized cancellation; not triggered by one lifecycle event. `submitting` is pending final receipt; avoid infinite limbo by resume query. On restart load active attempt from repository; restore snapshot and deadlines; no new attempt ID or shuffled order. Start and submit idempotent. Simulated authority and UI both use injectable Clock; tests can advance fake time deterministically.

```mermaid
stateDiagram-v2
 [*] --> notStarted
 notStarted --> inProgress: authorized start
 inProgress --> inProgress: save / advance / resume
 inProgress --> submitting: final question or explicit submit
 submitting --> submitted: authority receipt
 inProgress --> expired: deadline finalization
 submitting --> expired: authority deadline finalization
 notStarted --> cancelled: authorized revoke
 inProgress --> cancelled: authorized cancellation
 submitted --> [*]
 expired --> [*]
 cancelled --> [*]
```

Attempt creation atomically pins ordered question IDs, shuffled option IDs, assessment version, score rules, policy and deadlines. Issue only the current candidate question. Use deterministic seeded randomization in demo; the connected authority chooses and pins order in PostgreSQL. The authority stores start time and `examDeadlineUtc = min(start + duration, invitation closes)`. The current question deadline is `min(issuedAt + per-question duration, examDeadlineUtc)`, or `examDeadlineUtc` if no per-question timer. Require authority acknowledgement to advance. If disconnected, show reconnect status and continue the current deadlines without issuing a cached question. On reconnect, finalize the timed-out current question and issue the next one at reconciliation time if overall time remains. If a next question was already issued, restore that exact question and deadline. No extra overall time is granted, and unissued question timers do not run during an outage.

## 4. Timing algorithm

In connected mode, authenticated Edge Function routes call PostgreSQL transactions for start, resume/reconciliation, save, advance, submit and release. Resolve candidate identity and attempt ownership server-side. Pin versions and order in PostgreSQL and use authoritative server time at receipt for deadline checks; persist the accepted answer, revisions and idempotent receipts atomically. Serialize competing commands per attempt and return only the current question or released result. Keep answer keys and unreleased data outside client-visible projections.

Authority sends `serverNowUtc`, exam/question deadlines, revision. Client records monotonic time at receipt and estimates offset/uncertainty using the connected request round trip; display uses conservative estimated authority time from elapsed monotonic time, not device wall clock. A periodic Dart Timer only triggers UI repaint; authoritative deadlines never decrement by widget tick. On resume/reconnect refresh snapshot and reconcile; across reboot/process restart reacquire authoritative time before claiming timing accuracy. Local mock clock persists demo deadlines and uses injected time; tamper resistance not promised. Changing date/time or timezone cannot reset a live deadline. Disable answer input if deadline reached locally; coordinate exactly one timeout/advance for `(attemptId, attemptQuestionId, revision)`; authority decides accepted answer and actual expiry.

```text
remaining = max(0, min(examDeadline, questionDeadline) - estimatedAuthorityNow)
if overall deadline reached: request finalization once
else if question deadline reached: request lock/advance once
else: allow input and show countdown
```

Race policy: server-received answer at or after deadline rejected; before deadline eligible if revision/ownership valid. Client timestamps do not override authority. Save selected option as soon as selected (optimistic draft with saving state), track sequence and ack. Next may send final option atomically with advance when before deadline. Timeout locks last accepted answer; locally pending draft is not automatically credited. Empty selected option is allowed/unanswered. If save and advance race, authority serializes by revision/sequence; UI reconciles receipt, no double transition. Use mutex/single-flight controller, cancel prior timer/subscriptions on question/session change. Use generation token to ignore stale responses. On last question submit, or automatically when overall deadline reached. A server-like mock finalizes expired attempts even if app was closed (on next access). Never fake successful submission if request outcome uncertain.

## 5. Answer persistence, connection and interruptions

- Maintain `AnswerDraft` and `AnswerReceipt` separately. Save synthetic draft transactionally, with monotonic sequence per attempt question; received acknowledgment marks committed. Reject stale sequence or wrong question; retry exact request ID, same payload. Show `Saving`, `Saved`, `Not yet confirmed` states.
- Process death: restart and load authority attempt snapshot plus allowed local pending draft; reconcile matching question/revision only. If closed/expired, do not replay stale answers. Production offline sensitive persistence disabled until encrypted queue approved. Do not store candidate answer keys in local cache.
- On network loss, display reconnect banner and continue deadline display. Accept local selection only before estimated deadline; no false saved status. Retry bounded on reconnect; server may reject expired. No fresh question delivered offline. Preserve committed answers; don't grant time extension automatically. HR accommodation or retry policy handles material outage.
- Backgrounding, permission revocation, camera failure, screen lock or incoming call: pause sensors immediately, record interruption and show recovery on foreground. Exam time continues. If monitoring policy requires camera/mic, block further answer interaction until preflight restored or approved accommodation, but do not revoke score or force background capture. Reconcile before resuming. User may leave app; explain timing consequences. Android system events may be benign.
- Exam exit: confirm when feasible; offer resume or explicit submit. OS kill cannot be prevented. Under owner decision D029 (2026-12-12), assessments may enable configurable app-switch strike enforcement (`max_app_switches`, default 2 warnings -> automatic exam submission on the 3rd leave; configurable to 0 for instant auto-submit or log-only). Automatic submission submits committed answers with `termination_reason = 'app_switch_limit'` and logs the incident for HR verification rather than deleting earned answers. App lock, back handling and wakelock cleanup in finally paths. No monitoring outside exam/preflight.

## 6. Grading and shortlist

Mock authority computes marks from the pinned question version and locked accepted options. In connected mode only trusted PostgreSQL grading and publication logic may compute or release official marks. Groq and sensor events never take part in grading. Use integer units for exact math:

```text
correct = +pointsUnits
wrong = -penaltyUnits (zero if disabled)
unanswered = 0
rawUnits = sum(question outcomes)
earnedUnits = max(0, rawUnits)  # proposed floor; store rawUnits for audit
maxUnits = sum(question pointsUnits)
passed = earnedUnits * 100 >= passPercent * maxUnits
percentage display = 100 * earnedUnits / maxUnits (round for display only)
```

For section scores store raw, max and display percentage; if negative section score, display policy consistently, floor section display at zero and explain total is based on raw sum (not sum of floored sections). Do not include proctoring flags in marks, rank or automatic eligibility. Example 4 questions each 100 units, penalty 25, 2 correct/1 wrong/1 unanswered => 175/400 = 43.75%, fails 60%. 60% exactly passes. Reject zero maxUnits. Grading tests cover all right, all wrong, unanswered, negative floor, boundary, version pinning and duplicate submit.

HR results: completed candidates only with score available; sort descending by exact ratio using integer cross multiplication when maxima differ (prefer compare same assessment version only); equal percentages show tied rank, stable ID for display not merit. Do not merge incomparable assessment versions without validated equivalence. Candidate sees only own released score and allowed breakdown. HR reviews evidence and incidents separately, records reasons and approves shortlist; rank is guidance. No automatic job rejection or deduction based on incident events. If tie at cutoff, HR applies predefined job-related tie-break or includes tied candidates, not arbitrary ID/arrival time. Audit result release and selected application IDs. No changes to published marks by client.

## 7. Failure and edge-case matrix

| Case | Expected behavior |
|---|---|
| Start double tap | Same attempt receipt, not two attempts |
| Question timeout + Next simultaneously | One lock and one next question |
| Overall timeout while saving | Authority finalizes once, last accepted answer only |
| Device time forward/back | Monotonic live display; resync on resume |
| Rotation/UI rebuild | Same question, option, timer and camera session |
| Force-stop/relaunch | Restore authoritative state; no fresh time |
| Offline at advance | Reconnect, current expires, no cached future question |
| Save response lost | Retry same idempotency key or reconcile receipt |
| Submit response lost | Pending confirmation; GET snapshot/receipt |
| Wrong invitation/role | Denied without leaking exam data |
| Camera denied/revoked | Preflight/failure or accommodation; not misconduct |
| Technical interruption | Record event, offer recovery/support |
| Published edit | New version; old attempt unchanged |
| Incident flagged | Separate human review; marks unchanged |
| Result not released | Candidate sees pending status only |

## 8. Test gates

Pure Dart fake-clock tests for time boundaries (including exact deadline), integer scoring, state transitions, randomization/seed, version/sequence conflict and idempotency. Widget tests for timer rendering, selected answer, loading, reconnect, submit confirmation, accessibility. Integration tests simulate candidate invitation -> attempt -> background/restart -> final receipt -> HR review -> result publication; use compressed fake time and a physical 30-minute soak. Native permissions/lifecycle in security and ai-proctoring. Test no answer keys in candidate DTOs/logs. Do not mark real exam security verified solely from mock tests.

A044 adds Supabase tests for concurrent saves and advances, exact deadline rejection, repeated requests, ownership, hidden keys and result release. Verify cross-device reconnect against staging with synthetic accounts under A046.
