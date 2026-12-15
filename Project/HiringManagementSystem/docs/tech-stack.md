# Technology stack and compatibility policy

**Version:** 1.1 | **Platform:** Android only | **Status:** Selected stack; exact versions must be resolved in the relevant implementation task.

## 1. Foundation

| Area | Selection | Rationale |
|---|---|---|
| App | Flutter stable + bundled Dart | Single Android UI codebase, typed and testable |
| Native | Kotlin + AndroidX | Native security, lifecycle, camera and audio |
| Architecture | Feature-first Clean Architecture | Separates UI, domain and adapters |
| State/DI | flutter_riverpod | Testable providers and async state |
| Navigation | go_router | Role-based routes and deep links |
| Design | Material 3 | Accessible reusable mobile components |
| Connected access | `supabase_flutter` over HTTPS | Supabase Auth sessions, Edge Function calls and scoped Storage access |
| Connected backend | Supabase PostgreSQL, Auth, private Storage and Edge Functions | Shared authority, transactional business rules and organization-scoped RLS |
| Local persistence | drift + SQLite | Transactional offline demo; connected cache only where explicitly approved |
| Hosted AI | Groq API, server-side only | Structured, source-linked CV evidence drafting after privacy and model evaluation gates |
| Model serialization | freezed, json_serializable | Immutable models and generated DTO mapping where useful |
| Storage | flutter_secure_storage + Android Keystore | Sensitive small secrets; not a general DB encryption solution |
| Build | Flutter tool, Gradle wrapper, Android Gradle Plugin, Kotlin DSL where scaffold supports | Reproducible Android builds |

## 2. Dependency allowlist and installation phases

This list authorizes evaluation, not unconditional installation. Add only when a task requires the dependency. Verify pub.dev/Maven artifact, maintenance, compatibility, transitive dependencies, license, download source and existing alternative. Prefer Dart/Android standard APIs when sufficient. Do not implement competing sensor pipelines.

| Stage | Package / artifact | Use |
|---|---|---|
| M0 | flutter_riverpod, go_router | State and routes |
| M0 | drift, drift_flutter (if compatible), drift_dev | Local demo DB and generated schema; choose one supported SQLite integration |
| M0 | freezed, freezed_annotation, json_serializable, json_annotation, build_runner | Code generation where justified |
| M0 | flutter_secure_storage | Future session secret store; demo uses synthetic session |
| M0 | flutter_lints, mocktail | Analysis and mocks |
| M1 | file_picker | Android system file picker / PDF selection |
| M1 | flutter_pdfview (candidate; evaluate) | Local PDF viewer; alternative Android PdfRenderer if unsuitable |
| M1 | share_plus | Android share sheet |
| M1 | app_links (optional) | Use only if GoRouter/Flutter default handling is insufficient; avoid double delivery |
| M2 | connectivity_plus | Connectivity hint, not proof of reachable server |
| M2 | wakelock_plus | Keep screen awake during active exam; release afterward |
| M2 | fl_chart (optional) | Result charts with accessible text equivalent |
| M3 | permission_handler (optional) | Runtime permissions if not centralized in Kotlin; one permission owner |
| M3 | AndroidX CameraX camera-core, camera-camera2, camera-lifecycle, camera-view | Single native camera pipeline with preview/analysis |
| M3 | Android AudioRecord (SDK) | Native PCM audio input |
| M4 | com.microsoft.onnxruntime:onnxruntime-android | Native inference; exact tested version later |
| M4 | OpenCV Android (optional) | Only if native preprocessing needs it; benchmark size and speed |
| M4 | Approved YOLO-family ONNX model | Visible person/phone detection, subject to license and eval gate |
| M4 | Approved Silero VAD ONNX model | Speech activity, not speaker identity or transcript |
| M6 | `supabase_flutter`, Supabase CLI and Edge Functions runtime | Connected access, versioned SQL migrations and local/staging verification |
| M6 | Groq HTTPS API from the connected backend | Server-only CV evidence; validate schema and source references |
| Future | firebase_messaging, flutter_local_notifications | Push/in-app alert support; requires config and privacy review; no live push in mock phase |
| Future | Play Integrity SDK | Server-verified risk signal; mock interface until backend exists |
| Optional | sentry_flutter | Disabled by default; redaction and privacy review before enabling |

Flutter `camera` and `record` plugins are not selected for simultaneous exam capture because CameraX/AudioRecord own the production sensor pipeline. A temporary prototype may use one capture implementation at a time; remove or isolate it before native integration. Do not add broad storage, accessibility or device-admin permissions for convenience. A separate `mobile_ai` plugin is optional; `secure_exam` owns sensors.

## 3. Android toolchain

- Proposed `minSdk = 29` (Android 10). Validate against selected plugin requirements and intended low-end devices. Do not silently raise minimum SDK; record rationale/impact and obtain approval if needed.
- Use compileSdk/targetSdk from compatible stable Flutter/AGP/Android requirements. Verify current Google Play target API policy at release time; do not freeze a guessed future target. Preserve scaffold Gradle plugin configuration; choose JDK supported by actual Gradle/AGP matrix.
- Kotlin and Java language target aligned with AGP. Use Gradle wrapper; avoid globally installed incompatible Gradle. NDK only if a selected dependency needs it. Verify native ABIs (at least arm64-v8a physical; x86_64 emulator if supported; other ABIs only if required and tested) and current Play native binary/page-size requirements before real distribution.
- Application ID is an owner decision. Temporary `com.example.hrrecruitment` acceptable in demo only; don't register a real package/domain without approval. Signing keys and passwords stay outside git. Use debug signing for local testing.
- Support Windows or Linux dev environment; Android Studio SDK Manager, platform-tools/adb, emulator and physical devices. Validate PATH and licenses.

## 4. Initialization commands (new repository only)

Inspect the worktree first. If scaffolding the app in this folder, preserve the root project specifications and local environment configuration.

```bash
flutter --version
flutter doctor -v
flutter devices
java -version
adb version
# Only if a Flutter app does not already exist:
flutter create --platforms=android --org com.example --project-name hr_recruitment .
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=APP_MODE=demo
```

If Flutter SDK is unavailable, record blocker; do not invent a successful build. Prefer `flutter pub add` for verified dependencies and review diff, lockfile and licenses. Use codegen when selected:

```bash
dart run build_runner build --delete-conflicting-outputs
```

The codegen command may remove generated conflicting outputs; inspect uncommitted work and use only within the agreed task. Do not hand edit generated source. Commit app `pubspec.lock` and Gradle wrapper files. Record versions in table below after running actual checks.

## 5. Compatibility record (fill in during A001/A002)

| Component | Resolved version / evidence |
|---|---|
| Flutter / Dart stable | Flutter 3.47.7 (stable, rev `abaf9c5237`), Dart 3.13.5, DevTools 2.60.0 (`E:\flutter`; verified 2026-12-05) |
| Android Studio / JDK | Android Studio JBR OpenJDK `25.0.3+-15898627-b508.16` (`D:\Android Studio\jbr\bin\java`); Android SDK (`android-35`, `android-36`, `android-37.0`), build-tools `36.0.0`, NDK `28.2.13676358`, Emulator `37.2.12.0`, ADB `1.0.41` (`37.0.1-15733141`, not on `PATH`). System `PATH` JDK `26.0.1` fails AGP `JdkImageTransform`; set `JAVA_HOME=D:\Android Studio\jbr` for direct `gradlew.bat` calls. |
| Gradle / AGP / Kotlin | Gradle `9.3.1`, AGP `9.1.0`, Kotlin Gradle plugin `2.4.0`, Java/Kotlin target JVM `17` (`applicationId` `com.example.hr_recruitment`, demo-only temporary ID) |
| minSdk / compileSdk / targetSdk | `minSdk 29` (Android 10, applied in `android/app/build.gradle.kts`) / `compileSdk 36` / `targetSdk 36` / NDK `28.2.13676358` |
| Core Flutter package versions | Resolved in `pubspec.lock` (all MIT or BSD-3-Clause): `flutter_riverpod 3.5.0` (MIT), `go_router 18.1.5` (BSD-3), `drift 2.35.4` (MIT), `drift_flutter 0.3.1` (MIT), `path 1.9.1` (BSD-3), `path_provider 2.1.6` (BSD-3), `crypto 3.0.8` (BSD-3), `file_picker 13.4.1` (MIT), `share_plus 13.3.1` (BSD-3); dev: `flutter_lints 6.0.0` (BSD-3), `mocktail 1.0.5` (MIT), `drift_dev 2.35.3` (MIT), `build_runner 2.17.1` (BSD-3). Removed unused `cupertino_icons`; deferred `freezed`/`json_serializable` (D013), `flutter_pdfview` (D014), and `flutter_secure_storage` until A041. Added `kotlin.incremental=false` in `android/gradle.properties` to work around Kotlin 2.4 cross-drive Windows cache bug (`C:\` Pub cache vs `E:\` project). |
| CameraX / ONNX / optional OpenCV | AndroidX CameraX `1.4.2` (`camera-core`, `camera-camera2`, `camera-lifecycle`, Apache-2.0) + `androidx.core:core-ktx:1.15.0` + `com.microsoft.onnxruntime:onnxruntime-android:1.32.0` (MIT) + `junit:junit:4.13.2` verified via `:app:testDebugUnitTest` and debug APK build. OpenCV intentionally omitted (native Android Bitmap/Canvas + CameraX `toBitmap()` used instead). |
| Device matrix / ABIs | Debug APK built (`arm64-v8a`, `armeabi-v7a`, `x86_64`) with ORT native `.so` and both `.onnx` models; NO physical Android device tested yet |
| Model name, source, hash, license | `yolox_nano.onnx` (Megvii 0.1.1rc0, Apache-2.0, 3.66 MB, SHA-256 `c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d`); `silero_vad.onnx` (v5.1.2, MIT, 2.33 MB, SHA-256 `2623a2953f6ff3d2c1e61740c6cdb7168133479b267dfef114a4a3cc5bdd788f`). Owner approved 2026-12-12 (D030). |
| Supabase CLI / Flutter SDK package / staging schema | CLI 3.5.0 via `npx`; PostgreSQL 17.12 local; `supabase_flutter` 2.18.3 and `flutter_secure_storage` 11.2.0 pinned for A041. Hosted staging schema not verified. |
| Groq model ID / structured-output support / provider review | NOT VERIFIED; resolve in A045 |

Do not treat this table as an error to hide. It is the agent's responsibility to resolve versions using actual environment and official package metadata, then record the build evidence.

## 6. Connected configuration

Use [`.env.example`](../.env.example) as the template for the ignored root `.env`, which is for local backend tooling. Never bundle it as a Flutter asset or pass it wholesale to `--dart-define-from-file`. Pass `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` (`sb_publishable_…`) individually to Android. The normal Android entry point requires a Supabase connection; isolated legacy workflow tests can still exercise local mocks.

`SUPABASE_JWKS_URL` is public signing metadata for server-side JWT verification if needed; use the trusted project issuer/audience and a verifier that supports key rotation. `SUPABASE_SECRET_KEY` is a privileged server-only key for controlled local tooling or services; prefer Supabase-managed credentials in hosted Edge Functions. Store `GROQ_API_KEY` in the hosted function secret store. Keep database connection credentials, migration credentials and signing keys in separate secret storage. A Supabase HTTPS project URL is not a PostgreSQL connection string; Flutter must not connect directly to PostgreSQL.

Version migrations under `supabase/migrations/`; apply and test them locally or in authorized staging before hosted rollout. Resolve package/runtime versions and inspect permissions and licenses in the selected task.

## 7. Model and runtime decisions

Start ORT Android with CPU execution and one inference worker; compare supported optimizations only after correctness. Quantization INT8/FP16 and acceleration are experiments; accuracy, operator compatibility, device-specific speed, heat and battery must be measured. Do not assume NPU/GPU support. Do not choose NNAPI as a universal default. The model input/output, preprocessing and threshold configuration must be versioned together. Approved model artifacts must include source, license and SHA-256; do not fetch weights at runtime in a candidate exam. Use dummy inference in automated tests, visibly labeled simulation in demo UI.

Ultralytics publishes AGPL and Enterprise licensing guidance; proprietary distribution of its code/weights must pass a license review, or choose a separately verified compatible detector. An exported ONNX file does not erase its license. Silero VAD upstream identifies its repository as MIT-licensed; verify the specific weights and dependencies. OpenCV is optional; do not install solely because the plan mentions it.

## 8. Tools and testing

Flutter test/widget/integration_test, mocktail, Kotlin JUnit, Android instrumentation/Espresso and Supabase database tests where appropriate. Flutter DevTools, Android Studio Profiler, adb/logcat (redacted) for local diagnosis. Physical hardware is mandatory for sensor, secure window, thermal and battery evidence. Test migrations, RLS and Storage against local/staging Supabase. Test provider error handling with a fake before running synthetic Groq checks. Real-user distribution requires [release approval](workflow.md#6-release-gates).

## 9. Official references

- Flutter installation: https://docs.flutter.dev/get-started/install
- Flutter architecture: https://docs.flutter.dev/app-architecture/guide
- Flutter platform channels: https://docs.flutter.dev/platform-integration/platform-channels
- Flutter Android deployment: https://docs.flutter.dev/deployment/android
- Android CameraX analysis: https://developer.android.com/media/camera/camerax/analyze
- ONNX Runtime mobile deployment: https://onnxruntime.ai/docs/tutorials/mobile/
- Play Integrity: https://developer.android.com/google/play/integrity/overview
- Android App Links: https://developer.android.com/training/app-links/about
- Ultralytics license: https://www.ultralytics.com/license
- Silero VAD upstream: https://github.com/snakers4/silero-vad
- Supabase Flutter SDK: https://supabase.com/docs/reference/dart/introduction
- Supabase Row Level Security: https://supabase.com/docs/guides/database/postgres/row-level-security
- Supabase Edge Function secrets: https://supabase.com/docs/guides/functions/secrets
- Groq Structured Outputs: https://console.groq.com/docs/structured-outputs

These sources guide technical capability, not proof of this app's implementation or legal clearance. Verify versions and distribution rules when implementing/releasing.
