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

| Model record | Approved value (owner-approved 2026-12-12, D030) |
|---|---|
| Detector name and variant | **YOLOX-Nano** (`Megvii-BaseDetection/YOLOX`, Apache-2.0, COCO 80 classes: `person`=0, `cell phone`=67, input `1x3x416x416` RGB letterbox). Single model detects both mobile phones and human counts (0, 1, 2+). |
| Detector source + license | Apache-2.0 (`yolox_nano.onnx`, bundled in `android/app/src/main/assets/models/`); commercial-safe, zero OpenCV dependency. |
| Detector file/hash/opset | `yolox_nano.onnx` (Megvii 0.1.1rc0, opset 11, 3,659,407 bytes, SHA-256 `c789161ed43c8269fcd4e67c67eeeb4e80c622da2eb296a20bc6007bd18a0b7d`), verified at load time. Checksum mismatch fails safely to `degraded`. |
| Input/output layout, class map | Input `images` `[1, 3, 416, 416]` float32 NCHW top-left letterbox, **raw BGR 0–255 with no mean/std** (Megvii 0.1.1rc0 non-legacy contract), gray pad 114, bilinear downscale. The earlier "RGB ImageNet mean/std" entry was wrong: offline, that input produced zero detections with this artifact (D035). Output `output` `[1, 3549, 85]` (strides 8/16/32 -> raw `cx, cy, w, h` grid offsets, then sigmoid-applied `obj` and 80 class scores; score = obj x class). Class `0` (`person`): present at >= 0.30, counted for multi-person rules at >= 0.50 and >= 0.5% of the frame, NMS IoU 0.45 plus containment suppression (>= 80% of the smaller box inside a stronger one). Class `67` (`cell phone`): >= 0.20 and highest class at that anchor, class-wise NMS so several phones are kept (rules-v2, D035). |
| VAD artifact/source/license/hash | **Silero VAD v5.1.2** (`snakers4/silero-vad`, MIT license, opset 16, 2,327,524 bytes, SHA-256 `2623a2953f6ff3d2c1e61740c6cdb7168133479b267dfef114a4a3cc5bdd788f`), 16 kHz mono PCM (`input` `[1, 576]` = 64 context + 512 samples, `state` `[2, 1, 128]`, scalar `sr = 16000`). |
| Runtime version and providers | `com.microsoft.onnxruntime:onnxruntime-android:1.32.0` (MIT), CPU Execution Provider with `intraOpNumThreads = min(4, cores / 2)` for vision (VAD stays at 1), intra-op spinning disabled, reused direct input buffer and pinned direct output buffer, off main thread. Foreground inference with this setting: p50 about 84 ms on a Pixel 6 Pro. XNNPACK measured slower for this graph only with the app confined to the little cores (background CPU set); a foreground benchmark should confirm the provider and thread choice (D035). |
| Quantization and thresholds | FP32, no quantization. Per-frame (rules-v2, D035): phone >= 0.20 (top class), person present >= 0.30, person counted >= 0.50; VAD onset 0.50 / offset 0.35. Temporal rules in section 6. Live-exam precision/recall on staged scenes still requires physical-device verification (A037). |
| Evaluation report and device matrix | **Offline (D035):** 793 COCO val2017 images (held out from YOLOX training), app letterbox reproduced in Python with ONNX Runtime 1.32.0. Per-frame phone recall for large / medium phones: old pipeline (nearest-neighbour letterbox, 0.40 hit threshold) 52% / 34%; rules-v2 (bilinear, 0.20) 77% / 56%; phone-free false-image rate 0.2% -> 1.0% (2.0% on images with remotes, books, laptops and similar). Small phones stay weak (~10%). These are independent images: in live video a misread object repeats every frame, so a static false positive could recur each cooldown; if staged clutter scenes show this, raise the phone threshold to 0.25 (offline: 0.3% false images, 68% large-phone recall). False multi-person on single-person images 5.8% -> 2.6%; multi-person recall 85% -> 83%. **Pixel 6 Pro (Tensor, Android 17) benchmark, synthetic frames, app in the background CPU set (little cores):** old per-frame path p50 444 ms, new path p50 294 ms; preprocessing 55 -> 28 ms. **Foreground exam run by the owner (2026-12-13, rules-v2 build):** whole frame p50 87–90 ms (p95 100–126 ms), inference p50 83–86 ms, preprocessing about 2 ms, 4.3–5.0 fps achieved, thermal status LIGHT; the owner reported detection clearly better than before but not instant, which led to the live badge (D036). Staged-scene precision/recall, the clutter scene and the 30-minute soak remain pending (A037). |
| Owner approval | **APPROVED (2026-12-12, D030–D032)** — snapshot-on-flag (D031) and optional VAD-triggered Groq Whisper transcription (D032) enabled per exam policy with explicit preflight disclosure. |

## 4. Camera pipeline

Front camera with visible preview/status during preflight. During exam, small preview or clear active indicator per accessibility/design policy; native camera remains foreground only. Analysis uses 640x480 (4:3, `ResolutionSelector`) YUV frames. Sampling is adaptive (D035, supersedes the earlier 2 fps baseline): targets of 4 fps at rest and 8 fps for 2 s after a frame with a phone or a second counted person, capped by a duty budget of 2.5x (rest) or 1.25x (burst) the measured processing time, 2 fps or 1 fps under moderate or severe Android thermal status, and never below 1 fps. The targets are reached only when a frame takes under about 100 ms; slower devices run at the budget rate (for example about 1.4 fps rest / 2.7 fps burst at 294 ms per frame). Report the measured `analysisFps`, not the target. Preview independent of analysis speed. Use `ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST`; release `ImageProxy` in `finally`; only sampled frames are converted to RGB (skipped frames cost nothing); rotation, front-camera mirroring and bilinear scaling happen in one matrix draw into the reused 416x416 letterbox. Reuse buffers and input/output tensors; an upright evidence bitmap is made only when an event needs a snapshot, and annotation/JPEG encoding run on a separate thread. Use executor off main thread. Stop analysis and release resources on session end/background/detach. Detect permission loss and camera busy/disconnect; surface health event, no misconduct verdict. `getHealth` reports pipeline counters only (frames analyzed/skipped, fps, p50/p95 timings, thermal status); developers can enable a logcat summary every 5 s with `adb shell setprop log.tag.HrProctorBench DEBUG` and, separately, a startup benchmark on synthetic frames with `adb shell setprop log.tag.HrProctorBenchRun DEBUG` (run it with the app in the foreground; clear both properties afterwards).

Preprocessing: upright orientation -> resize/letterbox to model input -> normalize per model spec -> tensor layout per artifact. Map boxes back to original coordinates for approved evidence/preview; do not assume output layout or NMS behavior. Decode class scores correctly; apply NMS only if not already built into model. Validate with fixed synthetic/authorized reference images and expected outputs before live use. OpenCV optional; prefer minimal native preprocessing unless benchmark justifies it. Never identify a face or estimate demographic features.

## 5. Audio pipeline

Use AudioRecord only after explicit microphone permission and session disclosure. Model-compatible mono PCM; initial candidate 16 kHz signed 16-bit input, confirm exact VAD artifact contract and resample only if necessary. Process fixed-size windows per model signature (e.g. 512 samples if specified by artifact), reset recurrent state on start/stop/discontinuity (including resume after backgrounding); avoid arbitrary overlapping state reuse. Run audio worker at audio thread priority with a bounded 0.5 s AudioRecord buffer so vision inference cannot cause overruns; verify read lengths, errors and sample format. Metadata speech events use Silero's hysteresis (start at 0.50, continue while >= 0.35) and merge pauses up to 500 ms (D035). With transcription enabled, clip capture keeps the owner-approved D032 rule unchanged (VAD >= 0.55 adding up to 2 s, 1.5 s silence cut-off, 15 s max, 15 s cooldown, 12 clips); the clip carries the single HR record. When a clip reaches that 2 s minimum the candidate gets an alert-only signal (envelope kind `health`, never recorded) instead of waiting for the clip to end. Metadata-only speech records are written in transcription mode only after the 12-clip budget is spent, so the server cap is not consumed early. Convert to expected float scale. VAD probability estimates speech presence, not number of speakers, content or help. Candidate reading aloud, family noise, TV and environmental speech can trigger it. Do not transcribe or diarize. Default retain speech activity timestamp/duration only, no raw audio or transcript, even when flagged. Microphone unavailable or muted => health state and accommodation route. Stop/release AudioRecord promptly.

## 6. Event rules and schema

Thresholds below are starting experiment settings, not validated enforcement. Tune on consented test sets, version config and report false positives. Do not hardcode product penalties. Time-based persistence more robust than one frame. Event aggregation uses monotonic timestamps; store estimated authority UTC only when synchronized.

| Event type (canonical) | Candidate signal / proposed initial rule | Treatment |
|---|---|---|
| `phoneVisible` | rules-v2 (D035): two frames with phone >= 0.40 within 1 s, or phone >= 0.20 on at least half the frames for >= 1 s. `count` = phones seen on most recent frames (1–3); the snapshot boxes every phone | Possible visible device; review only |
| `additionalPersonVisible` | rules-v2: a second counted person (>= 0.50, >= 0.5% of frame) on >= 60% of frames for >= 1 s; `count` = people (2–3) | Presence only; context may be benign |
| `personNotVisible` | rules-v2: healthy camera, nobody >= 0.30 on >= 85% of frames for >= 5 s | Ask candidate to adjust; no identity inference |
| `cameraPossiblyObstructed` | Dark/flat frame (mean luma < 15 and variance < 25) on >= 80% of frames for >= 5 s | Health warning; low light can cause false alarms |
| `speechActivity` | rules-v2: VAD hysteresis 0.50 on / 0.35 off, pauses <= 500 ms merged, sustained >= 1.5 s on >= 50% of windows | Metadata only; cannot tell who spoke |
| `appBackgrounded` | Native lifecycle transition while attempt active | Technical event; duration when returning |
| `multiWindowDetected` | Supported Android multi-window state true during attempt | Contextual event; not proof |
| `cameraUnavailable` | Permission loss/busy/disconnected/failed start | Technical interruption |
| `microphoneUnavailable` | Permission loss/read failure/disabled hardware | Technical interruption |
| `monitoringDegraded` | Model error, thermal throttling, sustained skipped inference or missing health | Explain and offer recovery/accommodation |
| `monitoringRestored` | Required health checks recover | Recovery event |

Every rule tolerates missed frames: a condition stays open while it reappears within max(700 ms, 2.5 x the observed frame interval), so one noisy frame can neither raise nor cancel an event, and model events fire only on a frame that shows the condition (evidence matches the event). Cooldown 10 s per visual/audio type, except that a higher stable count (a second phone, a third person) is reported immediately; coalesce ongoing event and update duration using event ID, rather than spam each frame. Model events carry `modelVersion` `yolox-nano-0.1.1rc0+rules-v2` or `silero-vad-v5.1.2+rules-v2`. Bound in-memory queue (proposed 100 events), local demo persistence and batch size (proposed 20). If overflowing, keep essential health/session events and aggregate counts; report data loss/degraded monitoring. Deduplicate by `(sessionId, sequence)`/eventId; reject out-of-session events. Do not conceal unavailable monitoring as clean session. Schema example:

```json
{
  "schemaVersion":1,"sessionId":"session_demo_01","attemptId":"att_demo_01",
  "eventId":"evt_demo_01","sequence":4,"type":"phoneVisible",
  "elapsedMs":45200,"occurredAtUtc":null,"durationMs":2400,
  "confidence":0.79,"modelVersion":"approved-model-id",
  "policyVersion":1,"source":"native","evidenceRef":null
}
```

**Live indicators (D036).** Separately from recorded incidents, the native side sends instant, never-recorded `health` envelopes so the candidate sees what the sensors observe within about one frame (about 0.1–0.35 s on a Pixel 6 Pro):

- `liveStatus`, with `phones`, `people` (2 or more, else 0), `personPresent` and `obstructed`:
  - a phone shows after one frame >= 0.40 or two consecutive weaker hits;
  - two or more counted people show after one frame;
  - "nobody in view" and "camera covered" show after two frames;
  - phone and people clear 500 ms after their last hit.
- `liveSpeech`, with `speaking`: on after 3 consecutive VAD windows >= 0.50 (about 100 ms), off after 400 ms below 0.35.

Both are sent only when the state changes, have no cooldown, and reset to clear whenever a camera or microphone session (re)starts. Dart shows them as a badge on the exam camera preview, a header status chip and a chip on the preflight preview. They never create `integrity_events` rows, uploads or flags; HR records still come only from the rules above.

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

Event envelopes include schemaVersion, sessionId, sequence, kind (`health`, `incident`, `lifecycle`, `error`) and payload. `health` payloads (`liveStatus`, `liveSpeech`, and the transcription clip's alert-only `speechActivity`) are display-only and must never be recorded. No raw frame transfer. Foreground native state machine: `idle -> preflight -> idle -> starting -> active -> stopping -> idle`; active may become `degraded` or `suspended`; stop safe from any state. When app backgrounds, immediately stop/unbind sensors and emit lifecycle event as feasible; do not use a foreground service to keep recording. On resume do not silently restart capture: check active authority attempt, current policy and permissions then recover disclosed monitoring. Reset buffers, VAD state, model resources when appropriate. Activity detach, stop, start failure, permission revoke, submit, cancellation and logout all trigger cleanup. Test repeated stop/start and rapid route changes.

## 8. HR incident review

Show session summary with separate exam marks, event counts by type, health coverage/unknown gaps, timestamps, duration, policy/model version, source and available evidence. Status label `Review required`, not `Cheater`. Reviewer selects `dismissed`, `needsClarification`, or `confirmedPolicyIssue` with reason after contextual review; `pending` default. Candidate can provide explanation/request review per policy. A confirmed policy issue is a human decision about a documented rule. Keep marks and final HR decisions separate. In connected mode scope access, audit reads/reviews in PostgreSQL, and apply retention and redaction policy.

## 9. Benchmark and evaluation plan

Measure on at least a physical low-end Android device (proposed 3–4 GB RAM), mid-range device and different OS/OEM where possible. Use authorized staged scenes: one person, second person briefly passing, visible phone of varying sizes/angles, phone-like objects, low light, different backgrounds, camera occlusion, no person, speech, quiet, fan/TV/outside noise, permission loss, call/lock/background, offline and thermal stress. Include diverse lighting, skin tones, camera placement, accessibility devices and typical home environments without collecting demographic labels unless lawful/approved. Split tuning and held-out evaluation sessions by participant/device where feasible; do not use real applicant footage for model training.

| Metric | Provisional engineering target / measurement |
|---|---|
| Visual processing | Adaptive 4 fps rest / 8 fps burst (D035); p95 end-to-end analysis <= 500 ms on reference device; the scheduler slows down automatically on slow or hot devices |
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
