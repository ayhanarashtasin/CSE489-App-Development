# GradGate — Android AI Recruitment & Examination App

Android-only Flutter/Dart + Kotlin recruitment and assessment application.

## Get started

From the coursework repository root, open the Flutter project:

```powershell
cd Project/HiringManagementSystem
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The debug build generates the Android Gradle wrapper used by the Kotlin test command below. To sign in on Android, configure your own local or authorized staging Supabase project using the setup steps below. Keep `.env` and generated `web/config.js` local.

## Run the connected Android app

Real Supabase accounts; no demo data.

### How it works

1. **HR creates a company account** in the app (full name, company, work email, password) and adds a **job** with its requirements (Jobs tab).
2. **HR builds the application form** (Links tab → job): pick questions such as University, CGPA, LinkedIn or add custom ones, set the screening rules (minimum CGPA, preferred universities, pass mark, auto-shortlist), save, turn on **Accepting applications**, then **Copy link** or **Share**. The link looks like `https://gradgate-apply.vercel.app/f/<code>`.
3. **HR posts the link** on LinkedIn, X, Instagram, Facebook or anywhere.
4. **Students open the link in a browser** (no app, no account), fill the form and upload a PDF CV.
5. **AI screens each CV**: it reads the CV into structured data, compares it and the form answers with your requirements and rules, and stores a **match score** with quotes from the CV as evidence. Applicants at or above your pass mark move to **Shortlisted** automatically (switchable per form). The AI never rejects anyone; everyone else stays in **New**, ranked by score, for you to review.
6. **HR reviews** (Applicants tab → job): read the CV in the app, see the evidence, shortlist or reject.
7. **Invite**: in *Shortlisted*, select candidates → *Invite to exam* → choose exam, closing time and message. Each student gets an exam login (their email) and a temporary password that works for **3 sign-ins**, by email through Resend (or shown once to HR if email is not set up).
8. **Students take the timed exam** in the app (*I have an exam login*); HR releases the results.

### One-time setup

1. Copy `.env.example` to `.env` and fill in `SUPABASE_URL` and the public `SUPABASE_PUBLISHABLE_KEY`. `run.cmd` reads only those two plus `PUBLIC_FORM_URL`; server keys never go into the app.
2. For AI screening put your Groq key in `.env` as `GROQ_API_KEY` (optionally `GROQ_MODEL`, default `openai/gpt-oss-120b`). For invitation email add `RESEND_API_KEY` and `EMAIL_FROM` (a domain verified in [Resend](https://resend.com)).
3. `.\setup-backend.cmd` logs in to Supabase if needed, applies migrations, deploys the Edge Functions and sets the secrets above. Run it again after updates.
4. `.\deploy-web.cmd` publishes the public form site (`web/`) to Vercel (`npx vercel login` once) and stores its address in `.env` as `PUBLIC_FORM_URL`.
5. In the Supabase dashboard **Authentication → Sign In / Providers → Email**, **Confirm email** should be off (already applied by `supabase config push` from this repo).

### Every time

```powershell
.\run.cmd                 # first attached Android phone, else boots the emulator
.\run.cmd -Emulator       # use (or boot) the emulator even if a phone is plugged in
.\run.cmd -Device <id>    # a device from `flutter devices`, or an emulator name like Pixel_XL
.\run.cmd -Local          # local Docker Supabase instead (debug only)
```

### Local development and checks

```powershell
npx.cmd --yes supabase@3.5.0 start
npx.cmd --yes supabase@3.5.0 functions serve --no-verify-jwt --env-file supabase/functions/.env.test
python tool/e2e_hiring_flow.py     # accounts, applications, invites, exams (51 checks)
python tool/e2e_forms_flow.py      # forms, links, AI screening with a mock AI (66 checks)
python tool/e2e_web_form.py        # the public page in headless Chrome (14 checks; needs npm install in tool/web_e2e)
python tool/serve_web.py           # serve web/ on :8787 for manual tests
.\run.cmd -Local -Emulator
```

`supabase/functions/.env.test` points the AI at `tool/mock_groq.py` so tests send no CV text anywhere. Create it with `GROQ_API_KEY=mock-key`, `GROQ_BASE_URL=http://host.docker.internal:9911/openai/v1`, `GROQ_MODEL=mock-model`. For a real-AI local run use an ignored env file with your Groq key. Locally, email is not configured, so invitations show the temporary login to HR.

`tool/cleanup_live_smoke.sql` removes synthetic data from live smoke tests (needs your confirmation to run).

Release signing uses the separately provisioned `HIRING_RELEASE_KEYSTORE`, `HIRING_RELEASE_STORE_PASSWORD`, `HIRING_RELEASE_KEY_ALIAS` and `HIRING_RELEASE_KEY_PASSWORD` environment variables. Release builds without these settings are unsigned.

## Legacy workflow coverage

The following local implementations are exercised by the existing regression suites. They are not reachable from the connected Android entry point.

- **M0 Foundation (`A001–A006`):** Android-only scaffold (`minSdk 29`, `targetSdk 36`, `android:allowBackup="false"`), pure-Dart domain models, `AppFailure`/`Result`, monotonic `Clock`, `Redactor`, `GoRouter` role & active-attempt guards, Material 3 light/dark design system (verified at 360 dp & 200% text), and transactional Drift SQLite v2 mock authority (`DemoAuthority`).
- **M1 Recruitment (`A007–A014`):** Candidate & HR dashboards (`S04`, `H01`), profile/settings/fault-injection/audit tools (`S17`, `H16`, `/privacy`, `/help`), HR job builder/publish/close/share (`H02–H04`), job discovery & validated demo invitation links (`S05–S06`), application form with local drafts & bounded 10 MiB PDF validation/cleanup (`S07–S08`), application tracker & clarification loop (`S09`), HR applicant queue, source-cited CV evidence review, page-jump PDF viewer (`H05–H07`), human decision state machine with private-note redaction, and scoped inbox + simulated email outbox (`S18`).
- **M2 Assessment Engine (`A015–A023`):** HR question bank & immutable-version assessment builder (`H08–H11`), candidate instructions/preflight/timed MCQ/exit-reconnect/receipt screens (`S10–S14`), monotonic `ExamAttemptController` (resistant to wall-clock jumps, single-flight expiry+Next race handling, offline reconciliation, idempotent answer/submit retries), exact integer grading with negative floor & tied competition ranks, withheld vs released results (`S15`, `H12`, `H14`), and interview scheduler/acknowledgment (`H15`, `S16`).
- **M3–M4 Native Android Security & Incident Review (`A024–A034`):** Kotlin `secure_exam` bridge (`MethodChannel`/`EventChannel`), single-session `SecureExamCoordinator`, `FLAG_SECURE` + `FLAG_KEEP_SCREEN_ON`, `MainActivity` pause/resume/multi-window/permission hooks, CameraX `1.4.2` front-camera analysis (`STRATEGY_KEEP_ONLY_LATEST`, `finally` close), transient `AudioRecord` PCM capture (zero audio saved), `IncidentAggregator` persistence/cooldown/bounded-queue rules (verified via Kotlin JUnit), and `H13` HR Incident Review screen.
- **M5–M6 QA & Connected Foundations (`A035–A046`):** Automated security/privacy/accessibility regression tests, Android `integration_test` campaign, debug demo APK build & merged-manifest audit, plus versioned Supabase PostgreSQL schema + default-deny RLS migrations (`supabase/migrations/`), RLS test suite, Edge Functions (`public-jobs`, `cv-evidence-worker`), and pure-Dart `GroqEvidenceValidator`.

## Verification commands

```powershell
# Resolve dependencies & verify formatting / static analysis / Dart & widget tests
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test --timeout 60s

# Run Android Kotlin JUnit tests after the first Flutter APK build (use Android Studio JBR 25)
$env:JAVA_HOME = "D:\Android Studio\jbr"
Push-Location android
.\gradlew.bat :app:testDebugUnitTest
Pop-Location

# Build the connected entry point (pass the public staging or local settings as above)
flutter build apk --debug

# Run the legacy widget-driven Android regression campaign
flutter test integration_test -d <android-device-id> --dart-define=APP_MODE=demo

# Verify scoped database access against local Supabase
npx.cmd --yes supabase@3.5.0 test db
```

## Remaining External Gates (Honestly Open)

1. **Physical Android Hardware (`A024–A028`, `A031`, `A033`, `A036–A038`):** Live `FLAG_SECURE` screenshot/screen-share checks, 20-cycle CameraX/AudioRecord lifecycle verification, physical TalkBack audit, and 30-minute thermal/battery/PSS soak require attached physical Android devices.
2. **ONNX Model & License Approval (`A029–A030`, `A037`):** Zero unapproved ONNX weights or ORT binaries are bundled (`modelStatus = unapproved_not_bundled`). Owner must approve Apache-2.0/MIT detector & Silero VAD artifacts in [ai-proctoring.md](ai-proctoring.md) before bundling.
3. **Connected workflows and staging (`A042–A046`):** Finish the connected application and assessment workflows, rotate server credentials before activation, and validate the end-to-end workflow in an authorized staging project using synthetic records.

See [tasks.md](tasks.md), [workflow.md](workflow.md), and [tech-stack.md](tech-stack.md) for complete evidence logs and architectural decisions.
