// Transcribes bounded VAD-triggered exam speech clips via Groq Whisper
// (decision D032 in workflow.md).
//
// Security & privacy guarantees:
//   1. Authorizes the candidate's own JWT against an active exam attempt with
//      voice_transcription enabled and a hard cap of 12 clips/attempt.
//   2. Accepts WAV audio <= 500 KB (~15 s at 16 kHz mono 16-bit PCM).
//   3. Calls Groq whisper-large-v3-turbo server-side with GROQ_API_KEY.
//   4. Stores ONLY the resulting text transcript + metadata via service_role
//      RPC `record_proctor_transcript` and immediately discards raw audio.
//   5. Fails safely: if Groq is unreachable/unconfigured, still records a
//      metadata-only `speechActivity` event so monitoring gaps are visible.

const MAX_AUDIO_BYTES = 512 * 1024;
const ID_PATTERN = /^[A-Za-z0-9_-]{3,120}$/;

async function rpc<T>(
  base: string,
  apikey: string,
  bearer: string,
  name: string,
  body: unknown,
): Promise<{ ok: boolean; status: number; data: T | null; message?: string }> {
  const response = await fetch(new URL(`/rest/v1/rpc/${name}`, base), {
    method: "POST",
    headers: {
      apikey,
      Authorization: `Bearer ${bearer}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(10_000),
  });
  const payload = await response.json().catch(() => null);
  if (!response.ok) {
    return {
      ok: false,
      status: response.status,
      data: null,
      message: typeof payload?.message === "string" ? payload.message : `${name} failed`,
    };
  }
  return { ok: true, status: response.status, data: payload as T };
}

function decodeBase64(b64: string): Uint8Array {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

async function transcribeWithGroq(
  wavBytes: Uint8Array,
): Promise<{ transcript: string | null; detail: string }> {
  const key = Deno.env.get("GROQ_API_KEY");
  if (!key) {
    return { transcript: null, detail: "Speech detected (transcription service not configured)." };
  }
  const base = (Deno.env.get("GROQ_BASE_URL") ?? "https://api.groq.com/openai/v1").replace(/\/$/, "");
  const model = Deno.env.get("GROQ_WHISPER_MODEL") ?? "whisper-large-v3-turbo";

  const form = new FormData();
  const blob = new Blob([wavBytes], { type: "audio/wav" });
  form.append("file", blob, "speech.wav");
  form.append("model", model);
  form.append("response_format", "json");
  form.append("temperature", "0");

  try {
    const response = await fetch(`${base}/audio/transcriptions`, {
      method: "POST",
      headers: { Authorization: `Bearer ${key}` },
      body: form,
      signal: AbortSignal.timeout(25_000),
    });
    const payload = await response.json().catch(() => null);
    if (!response.ok) {
      return { transcript: null, detail: `Speech detected (transcription unavailable: ${response.status}).` };
    }
    const text = typeof payload?.text === "string" ? payload.text.replace(/\s+/g, " ").trim().slice(0, 1000) : "";
    return {
      transcript: text.length > 0 ? text : null,
      detail: text.length > 0
        ? "Sustained speech detected and transcribed for HR review."
        : "Sustained speech activity detected (no intelligible words transcribed).",
    };
  } catch {
    return { transcript: null, detail: "Speech detected (transcription request timed out)." };
  }
}

export async function handle(req: Request): Promise<Response> {
  if (req.method !== "POST") {
    return Response.json({ message: "Only POST is supported." }, { status: 405 });
  }
  const base = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anonKey = req.headers.get("apikey") ?? Deno.env.get("SUPABASE_ANON_KEY");
  const bearer = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!base || !serviceKey || !anonKey) {
    return Response.json({ message: "Service configuration unavailable." }, { status: 500 });
  }
  if (!bearer) {
    return Response.json({ message: "Sign in again to continue." }, { status: 401 });
  }

  let body: {
    attempt_id?: unknown;
    session_id?: unknown;
    sequence?: unknown;
    elapsed_ms?: unknown;
    duration_ms?: unknown;
    confidence?: unknown;
    question_index?: unknown;
    audio_base64?: unknown;
  };
  try {
    body = await req.json();
  } catch {
    return Response.json({ message: "Invalid request." }, { status: 400 });
  }

  const attemptId = typeof body.attempt_id === "string" ? body.attempt_id : "";
  const sessionId = typeof body.session_id === "string" ? body.session_id : "";
  const sequence = typeof body.sequence === "number" ? Math.trunc(body.sequence) : 0;
  const elapsedMs = typeof body.elapsed_ms === "number" ? Math.max(0, Math.trunc(body.elapsed_ms)) : 0;
  const durationMs = typeof body.duration_ms === "number" ? Math.max(0, Math.trunc(body.duration_ms)) : 0;
  const confidence = typeof body.confidence === "number" ? body.confidence : null;
  const questionIndex = typeof body.question_index === "number" ? Math.trunc(body.question_index) : null;
  const audioB64 = typeof body.audio_base64 === "string" ? body.audio_base64.trim() : "";

  if (!ID_PATTERN.test(attemptId) || !ID_PATTERN.test(sessionId) || sequence < 1 || audioB64.length < 64) {
    return Response.json({ message: "Invalid audio clip payload." }, { status: 400 });
  }

  let wavBytes: Uint8Array;
  try {
    wavBytes = decodeBase64(audioB64);
  } catch {
    return Response.json({ message: "Audio encoding is invalid." }, { status: 400 });
  }
  if (wavBytes.byteLength < 44 || wavBytes.byteLength > MAX_AUDIO_BYTES) {
    return Response.json({ message: "Audio clip must be 512 KB or less." }, { status: 400 });
  }

  // Authorize caller & attempt with the candidate's own JWT.
  const authz = await rpc(base, anonKey, bearer, "authorize_proctor_audio_clip", {
    p_attempt_id: attemptId,
  });
  if (!authz.ok) {
    return Response.json({ message: authz.message ?? "Not authorized." }, { status: authz.status >= 500 ? 502 : authz.status });
  }

  // Transcribe in-memory and immediately drop raw bytes.
  const { transcript, detail } = await transcribeWithGroq(wavBytes);
  wavBytes.fill(0);

  const recorded = await rpc<{ event_id: string }>(base, serviceKey, serviceKey, "record_proctor_transcript", {
    p_attempt_id: attemptId,
    p_session_id: sessionId,
    p_sequence: sequence,
    p_elapsed_ms: elapsedMs,
    p_duration_ms: durationMs,
    p_confidence: confidence,
    p_transcript: transcript,
    p_detail: detail,
    p_question_index: questionIndex,
  });
  if (!recorded.ok) {
    return Response.json({ message: "Could not save speech event." }, { status: 502 });
  }

  return Response.json(
    { event_id: recorded.data?.event_id ?? null, transcribed: transcript !== null },
    { headers: { "Cache-Control": "no-store" } },
  );
}

if (import.meta.main) {
  Deno.serve(handle);
}
