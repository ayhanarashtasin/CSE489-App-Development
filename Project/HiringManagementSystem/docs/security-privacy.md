# Android security, privacy and responsible assessment

**Version:** 1.1 | **Status:** Mandatory baseline for the Android demo and Supabase/Groq connected track. Proposed retention/configuration values require owner and legal/privacy review before real deployment.

## 1. Security boundaries

The app runs on candidates' personal Android phones (BYOD). Flutter and Kotlin are not trusted enforcement authorities. Connected mode uses verified Supabase Auth identities, server-managed membership, PostgreSQL grants/RLS and server-side validation of invitations, time, grading, idempotency and publication. Apply default-deny policies to every API-exposed table and private Storage object. Scope candidate data to its owner and HR data to authorized organizations/jobs. Demo data must be fictional and sensor tests disclosed. Real applicant collection requires production controls and review.

## 2. Android exam controls

| Control | Implementation | Limits / expected handling |
|---|---|---|
| Secure window | Kotlin add `WindowManager.LayoutParams.FLAG_SECURE` during active exam and sensitive authorized CV/evidence view when appropriate; clear on exit | Restricts normal screenshots and non-secure display capture; behavior may vary on compromised devices/OEM; external camera not preventable |
| App switching | Flutter AppLifecycleListener plus native activity lifecycle, deduplicated by session | Detect relevant transitions, not contents of other apps or exact reason; permission dialogs/calls can be benign |
| Multi-window | Android `isInMultiWindowMode()` and callback | Detect supported state; not broad app usage monitoring |
| Back / exit | Flutter PopScope confirmation where allowed, preserve state, reconcile | User may leave/kill app; no coercive lock, no auto-fail |
| Copy/paste | Disable text selection/copy of protected exam question UI, limit exam input actions as needed | No global clipboard clearing/reading; MCQ requires no text input; do not disable accessibility |
| Screen awake | Wakelock only during active attempt | Release on background, submit, cancel, exception |
| Optional screen pinning | Only if user explicitly opts in and policy approved | User can exit; not genuine kiosk lockdown; not required in MVP |
| Device integrity | Future Play Integrity token request and backend validation | Not local verdict/trust; unavailability not proof; evaluate and provide alternative |
| Camera/microphone | Explicit runtime grants and session-specific capture | Foreground preflight/active attempt only, stop on exit or loss |

Full Android lock-task mode requires appropriate device policy controller/allowlisting, and is outside BYOD app scope. No rooting, device-admin tricks, accessibility service misuse, overlay spying, uninstall prevention, installed-app inventory, usage stats scraping, SMS/contacts/location collection, global screen recording or background microphone/camera. No hidden monitoring. If a future managed-device offering is desired, separate scope and explicit policy approval required. Do not promise app exit can be prevented.

## 3. Permission matrix

Request minimal permissions just in time. Do not request all on startup. Android manifest matches actual feature use; inspect merged manifest for transitive permissions. No `MANAGE_EXTERNAL_STORAGE`, broad media/storage, overlay, AccessibilityService, device-admin or background location for this app.

| Permission/capability | Purpose | When requested / denied path |
|---|---|---|
| INTERNET | Connected HTTPS to Supabase | Normal permission; no provider calls in demo; Groq runs server-side |
| CAMERA | Front camera preflight/active assessment when policy enabled | Explain before prompt; denied/unavailable -> retry, settings link when appropriate, support/accommodation |
| RECORD_AUDIO | VAD preflight/assessment only if policy requires | Separate explanation; denial -> alternative/retry, no automatic misconduct |
| POST_NOTIFICATIONS (API 33+) | Future optional push notifications | Ask contextually only when enabled; denied -> in-app inbox |
| ACCESS_NETWORK_STATE | Connectivity hints if selected package requires | Normal permission; never equate connected with authority reachable |
| WAKE_LOCK if needed | Keep exam screen awake | Only active session; cleanup guaranteed |
| System file picker | Candidate chooses PDF | URI grant/stream; no broad storage permission; revoke/release after use |

Support privacy toggles, one-time permission grants, revoked permissions, camera/mic busy and hardware missing. Capture health reflects real state. Do not request permissions irrelevant to chosen monitoring policy/accommodation. Native APIs are source of truth for sensor lifecycle. Test Android OS versions/device OEMs. User can deny permission and seek approved alternative rather than be labeled a cheater.

## 4. Monitoring notice and review safeguards

Before examination, clearly state what camera/mic observes, purpose, timing, model limitations, data saved, who can access it, proposed retention, how to stop, technical interruption policy and contact/alternative assessment/accommodation. Show active indicators; capture begins only after candidate action and grants, never silently on onboarding or HR screens. Record policy version/acknowledgement and accommodations with minimal metadata. Consent/acknowledgement alone may not establish valid legal basis in employment context; owner must obtain appropriate legal review before deployment. Do not treat refusal as misconduct. No face recognition, biometric identity templates, demographic inference, emotion/gaze-based trust scores, speaker identification or speech transcription. Speech activity and objects are contextual observations only.

Human HR review required for CV decisions and integrity incidents. Provide candidate explanation/correction/appeal channel and review status. Do not infer protected traits from CV, video or audio. Job-related requirements only, no opaque automated fit ranking or automatic rejection. Reasonable accommodations can change timing, allowed resources or monitoring policy without exposing disability details to unnecessary reviewers. Do not penalize assistive technologies or benign background activity. Audit decisions and distinguish assessment marks from incident review. Before real use, evaluate fairness and accessibility, employment/privacy laws for applicable jurisdiction, contractual requirements, data location and candidate rights; no unsupported claim of legal compliance.

## 5. Data inventory and retention

| Data | Demo handling | Connected policy proposal (owner review required) |
|---|---|---|
| Profile/application | Fictional records in scoped Drift DB | Server authoritative; authorized role access, deletion/export request workflow |
| CV PDF/insight | Synthetic PDF and fixture; temporary copies only | Private Supabase Storage for PDFs; scoped PostgreSQL evidence, expiring authorized access, no durable client cache by default |
| Session tokens | Synthetic mock identity; no real token | Android Keystore-backed secure storage; short-lived access and rotation/revocation |
| Candidate answer drafts | Synthetic local transaction | Avoid persistent sensitive queue until encrypted design approved; minimize and purge after confirmation |
| Marks/decisions | Synthetic scoped DB | Role-scoped server records; no candidate access before release |
| Video frames/audio PCM | Transient memory during disclosed tests | Transient on-device processing; no continuous recording/upload; raw audio never retained by default |
| Event metadata | Synthetic or informed test events, scoped | Scoped PostgreSQL metadata only; proposed deletion 30 days after campaign closure, subject to approved policy and review holds |
| Optional still evidence | Synthetic fixtures only | Off by default; separate approval; encryption/access audit; proposed 30-day retention or shorter |
| Logs/telemetry | Redacted technical codes only | No sensitive payloads; proposed <= 30 days technical logs, vendor/privacy review |
| Recruitment records | Demo reset removes all fixtures/drafts | Proposed 90 days after campaign closure unless required/authorized retention; legal review |

Demo reset clears DB, private temp files, pending queues, mock sessions and event metadata, then optionally reseeds fictional data. It cannot reset Supabase. Connected logout ends the Supabase Auth session according to the configured sign-out policy, clears local credentials and user caches, and stops native sessions. Connected retention/deletion acts through authorized PostgreSQL and Storage operations. Delete temporary copies on cancel/exit and verify failure cleanup. Exclude private client data from Android backups.

## 6. Threat model and mitigations

| Threat | Android client mitigation | Connected service requirement |
|---|---|---|
| Candidate changes role or deep link ID | Session-aware routes, scoped repositories, validate URL | Server authorization per resource/tenant; never trust client role |
| Another applicant's CV/result accessed | Owner checks, no shared cache leak | Object-level authorization and short-lived scoped URLs |
| Replayed/double decisions/submissions | Stable idempotency IDs, in-flight guard, versions | Enforce idempotency and optimistic concurrency atomically |
| Timer manipulation | Monotonic display, deadline reconciliation | Server clock and acceptance deadline, server-issued questions |
| Extracting answer keys | Candidate DTO excludes keys; mock-only seeds | Never ship real keys; server grading; no production mock bypass |
| Tampered app/device | Input validation, minimal local data, optional integrity integration | Verify Play Integrity verdict with request binding; risk-based reviewed policy |
| Malicious PDF/URI | System picker, type/size/readability validation, safe names, no execution | Malware scan, parser isolation, file validation and quotas |
| AI prompt injection in CV | Render structured evidence as untrusted text, no execution/links | Treat extraction input as data, schema/evidence validation, no tool execution |
| Network interception | HTTPS only, standard trust, no debug trust override | TLS, token validation, scoped auth, rotate secrets |
| Sensitive logging | Redact URLs/headers/bodies, no PII crash metadata | Access control/retention and audit |
| Local storage theft | Minimize data, app-private files, secure small secrets | Encrypt at rest, revoke session, no long-lived sensitive client cache |
| Malicious/false monitoring event | Versioned schema, bounds, context, no auto sanctions | Validate event identity/replay; review and candidate explanation |
| Camera/mic leak | Single lifecycle owner, finally cleanup, visible status | Policy enforcement and audit; no covert requests |
| Model/supply-chain tampering | Pinned dependencies, approved assets/hash, review license | Controlled releases/signing, dependency scanning |

### Public form link and AI screening (D024-D028)

- The form page is public and unauthenticated. It uses only the publishable key, a strict Content-Security-Policy and no inline scripts; user text is inserted with `textContent`.
- Abuse limits: 5 applications per email per hour, 150 new applications per form per hour, 1,500 screenings per day, one claimed screening per application, and an anonymous trigger that only accepts applications submitted in the last 30 minutes.
- Before any text goes to Groq the function removes email addresses, phone numbers, links and the applicant's name, and sends at most 16,000 characters. The model must not infer protected attributes; its output is validated and cited quotes are verified against the CV text. The consent text on the form tells applicants that an AI service analyses their CV and that people make the decisions.
- The AI never declines anyone and never contacts anyone. An AI shortlist records its source and an audit row, and HR can reject any applicant. Screening results are readable only by HR with access to the job.
- `GROQ_API_KEY` and `RESEND_API_KEY` exist only as Edge Function secrets.

### Public applications and temporary exam logins (D019-D022)

- Anonymous callers can only list published jobs (safe projection without rubrics) and submit applications through `SECURITY DEFINER` RPCs. They cannot read applications or CVs.
- CV objects can be created only at a path containing a 256-bit token whose SHA-256 is stored on the draft application; HR read access is checked per job through `has_job_permission`.
- Temporary passwords are 12 random characters from a 56-symbol alphabet (about 70 bits), generated in the Edge Function, never stored or logged; the outbox stores a redacted body. Each new session must be registered through `register_candidate_login`; candidate RPCs require a registered, unexpired session, so a fourth sign-in or an expired credential cannot read or answer exams. Credentials expire 7 days after the exam closes.
- Candidate accounts cannot register companies; company accounts cannot receive exam logins.
- The Resend API key is an Edge Function secret only.

### Proctoring evidence snapshots and optional voice transcription (D029-D032)

- Violation snapshots (`proctor-evidence` private Storage bucket, `public = false`, max 512 KB `image/jpeg`) are captured **only** when visual detection confirms a phone or person-count incident, never continuously. Candidate upload RLS restricts writes to `<attempt_id>/<event_id>.jpg` while the candidate's own attempt is `inProgress`; reads require HR `applications:review` / `results:read` permission on that job. Local temporary files are deleted immediately after upload and on session teardown. Proposed retention: 30 days after campaign closure.
- Voice transcription (`voice_transcription` toggle per exam) runs only after explicit preflight disclosure and runtime `RECORD_AUDIO` permission. On-device Silero VAD gates clip capture to sustained speech (>= 2 s, max 15 s/clip, max 12 clips/attempt). The `transcribe-proctor-audio` Edge Function sends the clip to Groq Whisper (`whisper-large-v3-turbo`) using server-only `GROQ_API_KEY`, stores only the resulting text transcript + timestamp on `integrity_events`, and immediately discards raw audio without writing audio to Storage or PostgreSQL.
- Android 14+ (`API >= 34`) `Activity.ScreenCaptureCallback` logs `screenshotAttempted` events alongside `FLAG_SECURE`. App-switch auto-submission uses persisted server counters (`app_switch_count`) and records `termination_reason` while leaving final cheating confirmation/disqualification to HR human review.

## 7. Implementation rules

- AuthRepository selects mock or Supabase Auth explicitly. Validate connected JWTs against the trusted issuer/audience and current signing keys using supported verification; a publishable key is not a user JWT. Serialize token refresh and keep sessions out of URLs, logs, analytics, clipboard and insecure preferences. Use Android Keystore-backed secure storage. Drift/SQLite is not encrypted by default; persistent sensitive offline queues require separately approved encryption and retention design.
- Validate all IDs, DTO fields, enums, maximum lengths, array sizes and file sizes. Treat remote data as untrusted; escape rendered text, no arbitrary WebView or untrusted code. Validate HTTPS allowlisted deep links and external meeting/portfolio links with user action. No sensitive URL query parameters.
- Use HTTPS for connected endpoints; disable cleartext and avoid trust-all SSL. Signed file URLs must expire and be scoped; avoid logging them. Only `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` may be passed from the Supabase configuration to Android builds. Keep `.env` ignored and out of assets. Supabase secret keys bypass RLS and are server-only. Use managed secrets for deployed functions and rotate leaked Supabase and Groq credentials before activation; never send keys through chat or commit them.
- Groq receives only approved, minimized redacted CV text and the job rubric after privacy, retention, residency and provider review. Never send raw PDFs, secrets, exam content, monitoring data or protected attributes. Verify evidence against the document and maintain a manual review path. Keep provider request/response bodies out of logs.
- Android exported components minimal; validate incoming intents; no arbitrary file paths. Keep release signing keys external; no production debug bypass. Review dependencies and merged manifest, ABI/security updates, permissions and privacy declarations. Mock build distinguished from future production application ID/flavor or compile-time exclusion policy.
- `FLAG_SECURE` is window-scoped; use main-thread native operation and finally cleanup, apply to relevant windows/dialogs as needed. Verify on physical devices, avoid promising complete prevention. Allow authorized accessibility flows. No screenshots of real applicant data for QA.
- Play Integrity integration is deferred. If later approved, verify verdicts server-side with request binding. In demo mark `notConfigured` or simulated; do not automatically reject candidates based on the device.

## 8. Privacy and security test gates

1. Deny/revoke camera/mic during preflight and active exam; sensors stop, no crash, visible recovery, no auto rejection.
2. Home/Back/lock/call/multi-window/background/process recreation; capture stops and deadline remains; verify real Android lifecycle and no leaked resources.
3. Attempt ordinary screenshot/screen recording on representative Android devices; inspect protected window behavior, then ensure flag cleared after exam. Record actual limitations.
4. Candidate attempts HR routes, wrong app/invitation IDs, cross-user cache; deny and redact. Mock tests do not certify server authorization.
5. Duplicate submission/decision, stale version, expired time; expected idempotency and safe error states.
6. Corrupt/oversize PDF, malicious filename, invalid URI/deep link; safe rejection and cleanup.
7. Inspect logcat, DB, files, network and build assets for real PII/tokens/keys, unauthorized raw sensor data or candidate answer keys. Demo-only fixtures labeled.
8. Validate logout/reset and process death; sensor cleanup, scoped data deletion, no unexpected backup.
9. Test candidate explanation and reviewer outcomes; marks remain unchanged by AI flags; denied permission not a misconduct event.
10. Test TalkBack, enlarged text, approved accommodations and accessibility interaction; no forced hidden surveillance.
11. In local/staging Supabase, test anonymous/users/HR across organizations with test JWTs, including revoked membership, guessed IDs, public projections, private Storage paths and expired access. Confirm no direct write or procedure invocation bypasses authorization. Test provider failure and inspect redacted Groq requests using synthetic inputs only.

Before real pilot: legal/privacy and model license approval; real backend security tests; authorization audit; data-retention/deletion procedures; accessible alternative; incident false-positive evaluation; signed release and current Google Play Data safety/permission/target API policies. A demo APK can be built without these external integrations but must not collect real applications or be marketed as secure live exam.

## 9. References

- Android secure flag: https://developer.android.com/reference/android/view/WindowManager.LayoutParams#FLAG_SECURE
- Lock task versus screen pinning: https://developer.android.com/work/dpc/dedicated-devices/lock-task-mode
- Play Integrity: https://developer.android.com/google/play/integrity/overview
- Android runtime permissions: https://developer.android.com/training/permissions/requesting
- Android Keystore: https://developer.android.com/privacy-and-security/keystore
- Android App Links: https://developer.android.com/training/app-links/about

See [ai-proctoring](ai-proctoring.md), [exam-engine](exam-engine.md) and [workflow](workflow.md) for implementation and testing. Requirements in this file override convenience or speed of implementation.
