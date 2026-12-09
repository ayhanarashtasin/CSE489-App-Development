---
name: hiring-native-exam
description: Implements and verifies the Android Kotlin exam bridge and on-device experiments for HiringManagementSystem. Use for platform channels, secure windows, permission preflight, CameraX, AudioRecord, ONNX Runtime, and physical-device lifecycle tests.
---

# Native Android exam integration

1. Read `ai-proctoring.md`, `security-privacy.md`, and the relevant backlog task. Keep capture owned by one Kotlin session. Use the specified versioned MethodChannel/EventChannel contract and validate types, sequence and session on both sides. See [Flutter platform channels](https://docs.flutter.dev/platform-integration/platform-channels).
2. Request each permission after disclosure and candidate action. Perform capture and inference only in permitted foreground preflight or active exam. Make stop idempotent on backgrounding, permission loss, completion, cancellation and activity detach; ignore callbacks from old sessions. Test the stop path after partial initialization and remove secure-window and wake state at the specified exit points.
3. Use `camerax` for Android camera API reference. Bind preview and analysis to one owner; bound the analysis queue and close every `ImageProxy`. Use [AudioRecord](https://developer.android.com/reference/android/media/AudioRecord) for disclosed PCM capture and release it on each exit path. Keep only the authorized event metadata; never send raw frames or audio through the bridge. Expose degraded and unavailable states to the UI.
4. Wait for the A029 artifact and license approval before downloading or bundling model weights. See [ONNX Runtime Mobile](https://onnxruntime.ai/docs/get-started/with-mobile.html) for the approved runtime version. Check SHA-256, ABI, opset, tensor shape/layout and reference vectors; start with CPU inference off the UI thread and release native resources. Use synthetic outputs until real inference is approved and label them simulated.
5. Verify consent, permission denial and revocation, app backgrounding, interruptions and repeated start/stop on physical Android. Measure the approved model on the target device matrix with authorized test inputs. Separate observed runtime behavior from simulated tests, and keep all monitoring events out of marks and automatic decisions.
6. Store only authorized event metadata in connected Supabase, through the authenticated attempt API. Groq is reserved for server-side CV evidence; neither provider receives raw exam sensor data.
