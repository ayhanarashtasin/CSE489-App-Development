// Extracts draft MCQ questions from a teacher/HR-uploaded image or pasted text
// via Groq (inspired by D:\cuet_Hackathon UploadQuestion.jsx).
//
// Security guarantees:
//   1. Caller must be an authenticated HR Manager (checked via caller JWT).
//   2. Returns UNSAVED drafts only — HR reviews and edits every MCQ before saving.

const MAX_IMAGE_BYTES = 4 * 1024 * 1024;

type ExtractedQuestion = {
  prompt: string;
  options: string[];
  correct_index: number;
  points: number;
  explanation: string;
};

export function sanitizeQuestions(raw: unknown): ExtractedQuestion[] {
  const list = Array.isArray(raw)
    ? raw
    : (raw && typeof raw === "object" && Array.isArray((raw as Record<string, unknown>).questions))
    ? (raw as Record<string, unknown>).questions as unknown[]
    : [];
  const out: ExtractedQuestion[] = [];
  for (const item of list.slice(0, 30)) {
    if (!item || typeof item !== "object") continue;
    const obj = item as Record<string, unknown>;
    const prompt = typeof obj.prompt === "string" ? obj.prompt.trim().slice(0, 2000) : "";
    const options = Array.isArray(obj.options)
      ? obj.options
        .filter((o): o is string => typeof o === "string" && o.trim().length > 0)
        .map((o) => o.trim().slice(0, 500))
        .slice(0, 6)
      : [];
    if (prompt.length < 3 || options.length < 2) continue;
    const rawIdx = typeof obj.correct_index === "number" ? Math.trunc(obj.correct_index) : 0;
    const correctIndex = rawIdx >= 0 && rawIdx < options.length ? rawIdx : 0;
    const rawPts = typeof obj.points === "number" ? Math.trunc(obj.points) : 1;
    const points = rawPts >= 1 && rawPts <= 100 ? rawPts : 1;
    const explanation = typeof obj.explanation === "string" ? obj.explanation.trim().slice(0, 2000) : "";
    out.push({ prompt, options, correct_index: correctIndex, points, explanation });
  }
  return out;
}

const SYSTEM_PROMPT =
  "You extract multiple-choice questions (MCQs) from an image or text provided by an HR recruiter. " +
  "Return ONLY valid JSON with shape: " +
  '{"questions":[{"prompt":"...","options":["...","...","...","..."],"correct_index":0,"points":1,"explanation":""}]}. ' +
  "Each question must have 2 to 6 distinct options and a 0-based correct_index (default 0 if the answer key is not marked). " +
  "Never invent content unrelated to the provided input.";

export async function handle(req: Request): Promise<Response> {
  if (req.method !== "POST") {
    return Response.json({ message: "Only POST is supported." }, { status: 405 });
  }
  const base = Deno.env.get("SUPABASE_URL");
  const anonKey = req.headers.get("apikey") ?? Deno.env.get("SUPABASE_ANON_KEY");
  const bearer = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  const groqKey = Deno.env.get("GROQ_API_KEY");
  if (!base || !anonKey) {
    return Response.json({ message: "Service configuration unavailable." }, { status: 500 });
  }
  if (!bearer) {
    return Response.json({ message: "Sign in again to continue." }, { status: 401 });
  }
  if (!groqKey) {
    return Response.json({ message: "AI question extraction is not configured." }, { status: 503 });
  }

  // Verify caller is an HR Manager using their own JWT (RLS on org_memberships).
  const memberRes = await fetch(new URL("/rest/v1/org_memberships?select=role&limit=1", base), {
    headers: { apikey: anonKey, Authorization: `Bearer ${bearer}` },
    signal: AbortSignal.timeout(10_000),
  });
  const members = await memberRes.json().catch(() => null);
  if (!memberRes.ok || !Array.isArray(members) || members[0]?.role !== "hrManager") {
    return Response.json({ message: "Only HR managers can extract exam questions." }, { status: 403 });
  }

  let body: { image_base64?: unknown; mime_type?: unknown; raw_text?: unknown };
  try {
    body = await req.json();
  } catch {
    return Response.json({ message: "Invalid request." }, { status: 400 });
  }

  const rawText = typeof body.raw_text === "string" ? body.raw_text.trim().slice(0, 12_000) : "";
  const imageB64 = typeof body.image_base64 === "string" ? body.image_base64.trim() : "";
  const mime = typeof body.mime_type === "string" && /^image\/(jpeg|png|webp)$/.test(body.mime_type)
    ? body.mime_type
    : "image/jpeg";

  if (!rawText && !imageB64) {
    return Response.json({ message: "Provide a question image or raw text to extract." }, { status: 400 });
  }
  if (imageB64 && Math.floor((imageB64.length * 3) / 4) > MAX_IMAGE_BYTES) {
    return Response.json({ message: "Image must be 4 MB or smaller." }, { status: 400 });
  }

  const groqBase = (Deno.env.get("GROQ_BASE_URL") ?? "https://api.groq.com/openai/v1").replace(/\/$/, "");
  const model = imageB64
    ? (Deno.env.get("GROQ_VISION_MODEL") ?? "qwen/qwen3.8-27b")
    : (Deno.env.get("GROQ_MODEL") ?? "openai/gpt-oss-120b");

  const userContent = imageB64
    ? [
      { type: "text", text: "Extract every MCQ question, its options, and marked correct answer from this image." },
      { type: "image_url", image_url: { url: `data:${mime};base64,${imageB64}` } },
    ]
    : `Extract every MCQ question, options, and correct answer from this text:\n\n${rawText}`;

  try {
    const response = await fetch(`${groqBase}/chat/completions`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${groqKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model,
        temperature: 0,
        response_format: { type: "json_object" },
        max_completion_tokens: 3000,
        messages: [
          { role: "system", content: SYSTEM_PROMPT },
          { role: "user", content: userContent },
        ],
      }),
      signal: AbortSignal.timeout(45_000),
    });
    const payload = await response.json().catch(() => null);
    if (!response.ok) {
      return Response.json({ message: "Could not extract questions right now. Try again." }, { status: 502 });
    }
    const content = payload?.choices?.[0]?.message?.content;
    const parsed = typeof content === "string" ? JSON.parse(content) : null;
    const questions = sanitizeQuestions(parsed);
    if (questions.length === 0) {
      return Response.json({ message: "No complete MCQ questions were found in that input." }, { status: 422 });
    }
    return Response.json({ questions }, { headers: { "Cache-Control": "no-store" } });
  } catch {
    return Response.json({ message: "Question extraction timed out. Try again." }, { status: 502 });
  }
}

if (import.meta.main) {
  Deno.serve(handle);
}
