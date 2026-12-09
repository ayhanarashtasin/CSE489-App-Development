# On-device AI proctoring specification — Android

**Version:** 1.1 | **Scope:** Foreground examination integrity assistance; connected mode stores authorized event metadata in Supabase PostgreSQL. Model integration is experimental until licensing, performance, accuracy, and privacy gates pass.

## 1. Goals and non-goals

Detect observable exam conditions: visible additional person, visible phone-like object, no visible person, possible camera obstruction, speech activity, app backgrounding, multi-window mode, permission or sensor loss. Give the candidate clear status and generate minimal time-stamped review events for authorized HR. Never identify people, infer emotions/intent, track eye gaze as dishonesty, recognize speakers, transcribe conversations, monitor outside an exam or inspect other apps. No remote microphone/camera activation. No automatic marks deduction, rejection, or permanent misconduct label. A phone outside frame, assistance outside microphone range, tampered device or external capture cannot be ruled out; this is not cheat-proof technology.

## 2. Architecture and ownership

```mermaid
flowchart TD
 P[Disclosed exam policy + explicit preflight] --> S[Kotlin session coordinator]
 S --> C[CameraX front camera Preview + ImageAnalysis]
 S --> A[AudioRecord mono PCM]
 S --> O[Android lifecycle and window signals]
 C --> V[Bounded preprocessing + approved ONNX detector]
 A --> D[Approved VAD or disabled state]
 V --> E[Temporal event aggregation]
 D --> E
 O --> E
 E --> F[EventChannel: typed health + incident metadata]
 F --> R[Dart ProctoringController / repository]
 R --> Q[Bounded demo event queue]
 Q --> H[HR review UI]
 Q -. connected .-> B[Authorized Supabase Edge Function]
 B --> DB[Supabase PostgreSQL event metadata]
```

One session owns camera, audio and native observers. Kotlin controls capture/cleanup; Dart owns exam presentation and forwards policy/session IDs. Use one CameraX provider, with Preview and ImageAnalysis bound to same lifecycle. Do not simultaneously start Flutter `camera`/`record`. Use native preview surface only if required by UX. No raw image/audio over platform channels or continuous upload. ONNX runtime initialized off UI thread; one worker per modality only when device budget permits. Bounded latest-frame behavior; no unbounded video queue.

Demo records events locally. In connected mode use a bounded metadata batch through the authenticated Supabase API, validate attempt ownership and session/policy version, deduplicate events in PostgreSQL, and scope reviewer access by organization and assignment. Retain only approved metadata. Raw camera frames and microphone samples never go to Supabase or Groq; Groq is for CV evidence only.

## 3. Model selection gate (A029)

The agent must produce an approval record before downloading/bundling nontrivial weights. Prototype fake inference may proceed with synthetic deterministic events, labeled simulated. Owner confirms artifact and license; commercial use not assumed. Verify model source, exact version, SHA-256, license for code and weights, redistribution terms, classes, input/output shapes, opset, export procedure, supported ABI/runtime, preprocessing, thresholds, test data provenance and known limitations. Ultralytics YOLO-family nano is a candidate, not automatically approved. Ultralytics describes AGPL/Enterprise options; verify actual terms or select separately approved alternative. ONNX export does not remove license obligations. Silero VAD upstream is MIT-licensed; verify specific artifact. No network download at exam start. Use signed/validated app asset distribution, checksum mismatch fails safely. Use separate model version and policy config version in events.

| Model record | Required value (researched in A029 — still NOT APPROVED / NOT BUNDLED) |
|---|---|
| Detector name and variant | Candidate A: YOLOX-Nano (Apache-2.0, COCO classes `person`=0, `cell phone`=67) or RT-DETR-R18 (Apache-2.0). Candidate B: Ultralytics YOLO11n (AGPL-3.0 / commercial Enterprise license required — avoid for closed-source distribution without paid license). |
| Detector source + license | Apache-2.0 preferred (`Megvii-BaseDetection/YOLOX` or `lyuwenyu/RT-DETR`) pending owner legal review; Ultralytics AGPL-3.0 flagged for license risk. No weights downloaded or bundled. |
| Detector file/hash/opset | TBD after owner selects artifact and exports verified ONNX opset 17/18 + SHA-256 checksum |
| Input/output layout, class map | TBD per chosen exported model (e.g. `1x3x416x416` RGB letterbox for YOLOX-Nano; verify NMS requirement via reference test vectors) |
| VAD artifact/source/license/hash | Candidate: Silero VAD v5 (`snakers4/silero-vad`, MIT license, 16 kHz mono PCM, 512-sample windows, stateful hidden tensor `h`/`c`); specific release artifact hash pending owner approval |
| Runtime version and providers | Candidate: `com.microsoft.onnxruntime:onnxruntime-android` (MIT) CPU Execution Provider baseline, 1 worker thread; NOT installed until A029 approval |
| Quantization and thresholds | FP32/INT8 latency & precision/recall NOT MEASURED (awaits A029 + physical hardware in A037) |
| Evaluation report and device matrix | NOT MEASURED (no physical Android test devices connected) |
| Owner approval | **NOT APPROVED (A029 BLOCKED)** — app ships with explicit `modelStatus = unapproved_not_bundled` |

## 4. Camera pipeline

Front camera with visible preview/status during preflight. During exam, small preview or clear active indicator per accessibility/design policy; native camera remains foreground only. Start with proposed 640x480 or comparable supported analysis resolution and sample 2 frames/s (tunable 1–3 fps). Preview independent of analysis speed. Use `ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST`; release `ImageProxy` in `finally`; handle sensor rotation, front-camera mirroring, aspect ratio and YUV/RGB conversion correctly. Reuse buffers and input tensors; do not create unnecessary bitmaps each frame. Use executor off main thread. Stop analysis and release resources on session end/background/detach. Detect permission loss and camera busy/disconnect; surface health event, no misconduct verdict.

Preprocessing: upright orientation -> resize/letterbox to model input -> normalize per model spec -> tensor layout per artifact. Map boxes back to original coordinates for approved evidence/preview; do not assume output layout or NMS behavior. Decode class scores correctly; apply NMS only if not already built into model. Validate with fixed synthetic/authorized reference images and expected outputs before live use. OpenCV optional; prefer minimal native preprocessing unless benchmark justifies it. Never identify a face or estimate demographic features.

## 5. Audio pipeline

Use AudioRecord only after explicit microphone permission and session disclosure. Model-compatible mono PCM; initial candidate 16 kHz signed 16-bit input, confirm exact VAD artifact contract and resample only if necessary. Process fixed-size windows per model signature (e.g. 512 samples if specified by artifact), reset recurrent state on start/stop/discontinuity; avoid arbitrary overlapping state reuse. Run audio worker with bounded buffer; verify read lengths, errors and sample format. Convert to expected float scale. VAD probability estimates speech presence, not number of speakers, content or help. Candidate reading aloud, family noise, TV and environmental speech can trigger it. Do not transcribe or diarize. Default retain speech activity timestamp/duration only, no raw audio or transcript, even when flagged. Microphone unavailable or muted => health state and accommodation route. Stop/release AudioRecord promptly.

## 6. Event rules and schema

Thresholds below are starting experiment settings, not validated enforcement. Tune on consented test sets, version config and report false positives. Do not hardcode product penalties. Time-based persistence more robust than one frame. Event aggregation uses monotonic timestamps; store estimated authority UTC only when synchronized.

| Event type (canonical) | Candidate signal / proposed initial rule | Treatment |
|---|---|---|
| `phoneVisible` | Phone class >= 0.65 on >= 3 sampled observations within 3 s | Possible visible device; review only |
| `additionalPersonVisible` | >= 2 person detections above 0.65 persist >= 2 s | Presence only; context may be benign |
| `personNotVisible` | Healthy camera, no person detection for >= 5 s | Ask candidate to adjust; no identity inference |
| `cameraPossiblyObstructed` | Sustained poor brightness/variance or lens blockage heuristic >= 5 s | Health warning; low light can cause false alarms |
| `speechActivity` | VAD >= 0.6, sustained >= 2 s with gap merge | Metadata only; cannot tell who spoke |
| `appBackgrounded` | Native lifecycle transition while attempt active | Technical event; duration when returning |
| `multiWindowDetected` | Supported Android multi-window state true during attempt | Contextual event; not proof |
| `cameraUnavailable` | Permission loss/busy/disconnected/failed start | Technical interruption |
| `microphoneUnavailable` | Permission loss/read failure/disabled hardware | Technical interruption |
| `monitoringDegraded` | Model error, thermal throttling, sustained skipped inference or missing health | Explain and offer recovery/accommodation |
| `monitoringRestored` | Required health checks recover | Recovery event |

Suggested cooldown 10 s per visual/audio type; coalesce ongoing event and update duration using event ID, rather than spam each frame. Bound in-memory queue (proposed 100 events), local demo persistence and batch size (proposed 20). If overflowing, keep essential health/session events and aggregate counts; report data loss/degraded monitoring. Deduplicate by `(sessionId, sequence)`/eventId; reject out-of-session events. Do not conceal unavailable monitoring as clean session. Schema example:

```json
{
  "schemaVersion":1,"sessionId":"session_demo_01","attemptId":"att_demo_01",
  "eventId":"evt_demo_01","sequence":4,"type":"phoneVisible",
  "elapsedMs":45200,"occurredAtUtc":null,"durationMs":2400,
  "confidence":0.79,"modelVersion":"approved-model-id",
  "policyVersion":1,"source":"native","evidenceRef":null
}
```

`confidence` is model score, not probability of cheating. Null for non-model events. `source` is `native` or `simulated`; never mix without labeling. No raw audio/images in event payloads. Default evidenceMode `metadataOnly`. Optional still evidence is deferred until owner/privacy approval, encryption, restricted review access, deletion and tests; no actual image upload in this Android-only scope. A synthetic evidence attachment can test UI. Missing evidence explicitly shown, never fabricated.

## 7. Flutter/Kotlin bridge contract

Use MethodChannel `hr_recruitment/secure_exam/v1` and EventChannel `hr_recruitment/secure_exam/events/v1` or typed Pigeon equivalent if approved. Keep schemaVersion 1, validate map types and required fields on both sides. Native error codes `INVALID_ARGUMENT`, `PERMISSION_DENIED`, `UNSUPPORTED`, `SENSOR_BUSY`, `MODEL_UNAVAILABLE`, `SESSION_CONFLICT`, `INTERNAL`; redacted messages. Return result exactly once on main thread. Heavy work off main. Native callbacks ignored if session no longer current.

| Method | Input | Output / semantics |
|---|---|---|
| `getCapabilities` | None | SDK, frontCamera, mic, multiWindowSupport, modelStatus, secureWindowSupport (capabilities, not proof) |
| `checkPermissions` | cameraRequired, micRequired | granted/denied/permanentlyDenied/unavailable per permission |
| `requestPermissions` | requested permission types | user result; only after explanation |
| `setSecureWindow` | enabled, sessionId | actual applied/failed state; clear on session stop |
| `startPreflight` | sessionId, policyVersion, required sensors | health/preview handle; no exam recording/incident punishment |
| `stopPreflight` | sessionId | idempotent cleanup |
| `startMonitoring` | sessionId, attemptId, policy, modelConfigVersion | started/degraded or typed failure; requires disclosed preflight and active attempt |
| `getHealth` | sessionId | capture states, last sample age, inference status, queue counters |
| `stopMonitoring` | sessionId | idempotent cleanup; no late sensor callbacks |

Event envelopes include schemaVersion, sessionId, sequence, kind (`health`, `incident`, `lifecycle`, `error`) and payload. No raw frame transfer. Foreground native state machine: `idle -> preflight -> idle -> starting -> active -> stopping -> idle`; active may become `degraded` or `suspended`; stop safe from any state. When app backgrounds, immediately stop/unbind sensors and emit lifecycle event as feasible; do not use a foreground service to keep recording. On resume do not silently restart capture: check active authority attempt, current policy and permissions then recover disclosed monitoring. Reset buffers, VAD state, model resources when appropriate. Activity detach, stop, start failure, permission revoke, submit, cancellation and logout all trigger cleanup. Test repeated stop/start and rapid route changes.

## 8. HR incident review

Show session summary with separate exam marks, event counts by type, health coverage/unknown gaps, timestamps, duration, policy/model version, source and available evidence. Status label `Review required`, not `Cheater`. Reviewer selects `dismissed`, `needsClarification`, or `confirmedPolicyIssue` with reason after contextual review; `pending` default. Candidate can provide explanation/request review per policy. A confirmed policy issue is a human decision about a documented rule. Keep marks and final HR decisions separate. In connected mode scope access, audit reads/reviews in PostgreSQL, and apply retention and redaction policy.

## 9. Benchmark and evaluation plan

Measure on at least a physical low-end Android device (proposed 3–4 GB RAM), mid-range device and different OS/OEM where possible. Use authorized staged scenes: one person, second person briefly passing, visible phone of varying sizes/angles, phone-like objects, low light, different backgrounds, camera occlusion, no person, speech, quiet, fan/TV/outside noise, permission loss, call/lock/background, offline and thermal stress. Include diverse lighting, skin tones, camera placement, accessibility devices and typical home environments without collecting demographic labels unless lawful/approved. Split tuning and held-out evaluation sessions by participant/device where feasible; do not use real applicant footage for model training.

| Metric | Provisional engineering target / measurement |
|---|---|
| Visual processing | 2 fps baseline; p95 end-to-end analysis <= 500 ms on reference device, adapt down if needed |
| UI responsiveness | No persistent jank; measure frame times and interactions during inference |
| Memory | Target incremental PSS <= 150 MiB with both models; log actual peak and device RAM |
| Thermal/power | 30-minute soak; no crash/severe thermal shutdown; record temperature/thermal status and battery delta, target <= 15 percentage points on reference device under documented conditions |
| Sensor lifecycle | Camera/mic inactive after exit/background; repeated 20 cycles without leak |
| Model evaluation | Report per-class precision/recall and event-level false-positive rate on held-out cases; no universal accuracy target assumed |
| Coverage | Time required monitoring healthy vs unavailable; report gaps and frame drops |
| Accessibility | Supported accommodations complete without punitive flagging |

Accuracy thresholds for pilot are owner-reviewed after evidence, not invented. Until then label experimental. Adapt sampling/model/provider when device overheats; if required monitoring becomes insufficient, show degraded state and offer recovery/accommodation. Never silently lower required coverage to claim success. Measure quantized model accuracy before replacing baseline; record APK size, inference provider and model hash. Native tests verify image orientation, class decoding, VAD windowing, release in finally, event cooldown/dedup, queue bounds, cancellation and session isolation. Use fake model outputs for deterministic unit tests; actual model and real hardware gates separate.

## 10. References

- CameraX image analysis and backpressure: https://developer.android.com/media/camera/camerax/analyze
- Android AudioRecord: https://developer.android.com/reference/android/media/AudioRecord
- ONNX Runtime mobile: https://onnxruntime.ai/docs/tutorials/mobile/
- Ultralytics licensing: https://www.ultralytics.com/license
- Silero VAD: https://github.com/snakers4/silero-vad
- Flutter channels: https://docs.flutter.dev/platform-integration/platform-channels

See [security-privacy](security-privacy.md), [exam-engine](exam-engine.md) and tasks A024–A034. Implementation, actual model license and measured accuracy remain unverified until documented.
