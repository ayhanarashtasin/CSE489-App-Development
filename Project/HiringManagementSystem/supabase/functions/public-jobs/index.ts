// Read-only published-job lookup Edge Function (architecture.md section 6).
// Serves allowlisted public fields only; never returns drafts, HR notes, or PII.
const JOB_PATH = /\/public-jobs\/([A-Za-z0-9_-]{3,64})\/?$/;
const WINDOW_MS = 60_000;
const MAX_REQUESTS = 120;
let windowEnd = 0;
let requests = 0;

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "GET") {
    return Response.json(
      { code: "METHOD_NOT_ALLOWED", message: "Only GET is supported." },
      { status: 405, headers: { Allow: "GET" } },
    );
  }
  const url = new URL(req.url);
  const jobId = JOB_PATH.exec(url.pathname)?.[1];
  if (!jobId) {
    return Response.json(
      { code: "INVALID_ID", message: "Invalid job identifier." },
      { status: 400 },
    );
  }

  // Bound work per warm instance. Staging must enforce its own gateway limit
  // across instances before this endpoint is enabled for external traffic.
  const now = Date.now();
  if (now >= windowEnd) {
    requests = 0;
    windowEnd = now + WINDOW_MS;
  }
  if (requests >= MAX_REQUESTS) {
    return Response.json(
      { code: "RATE_LIMITED", message: "Too many requests. Try again shortly." },
      { status: 429, headers: { "Retry-After": String(Math.ceil((windowEnd - now) / 1000)) } },
    );
  }
  requests++;

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceKey) {
    return Response.json(
      { code: "CONFIG_ERROR", message: "Service configuration unavailable." },
      { status: 500 },
    );
  }

  try {
    const response = await fetch(new URL("/rest/v1/rpc/lookup_published_job", supabaseUrl), {
      method: "POST",
      headers: {
        apikey: serviceKey,
        Authorization: `Bearer ${serviceKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ p_job_id: jobId }),
      signal: AbortSignal.timeout(5000),
    });
    if (!response.ok) throw new Error("Job lookup failed");
    const job = await response.json();
    if (job === null) {
      return Response.json(
        { code: "NOT_FOUND", message: "Published job not found." },
        { status: 404 },
      );
    }
    return Response.json({ job });
  } catch {
    return Response.json(
      { code: "SERVER_ERROR", message: "Unable to look up job." },
      { status: 500 },
    );
  }
});
