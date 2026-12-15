// Invites shortlisted applicants to an exam (decisions D020-D022 in workflow.md).
//
// For each application the function:
//   1. checks, with the caller's own JWT, that the caller may invite it;
//   2. creates or updates the candidate's Auth account with a new random
//      temporary password (valid for three sign-ins, enforced in PostgreSQL);
//   3. records the invitation, outbox row and audit event in one transaction;
//   4. emails the login details through Resend when RESEND_API_KEY is set.
//
// The temporary password is never logged or stored. If email delivery is not
// configured or fails, it is returned once in the response so HR can pass it on.

const ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789";
const ID_PATTERN = /^[A-Za-z0-9_-]{3,80}$/;
const MAX_BATCH = 50;

type InviteRow = {
  application_id: string;
  ok: boolean;
  reason: string | null;
  applicant_email: string | null;
  applicant_name: string | null;
  candidate_id: string | null;
  job_title: string | null;
  organization_name: string | null;
  assessment_title: string | null;
  duration_minutes: number | null;
};

type InviteResult = {
  application_id: string;
  ok: boolean;
  reason?: string;
  email_state?: "sent" | "failed" | "notConfigured";
  login?: string;
  temporary_password?: string;
};

class HttpError extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}

export function temporaryPassword(length = 12): string {
  const chars: string[] = [];
  const limit = 256 - (256 % ALPHABET.length);
  while (chars.length < length) {
    const bytes = crypto.getRandomValues(new Uint8Array(length * 2));
    for (const byte of bytes) {
      if (byte < limit && chars.length < length) {
        chars.push(ALPHABET[byte % ALPHABET.length]);
      }
    }
  }
  // Groups of four are easier to type from an email.
  return chars.join("").match(/.{1,4}/g)!.join("-");
}

function escapeHtml(value: string): string {
  return value.replace(/[&<>"']/g, (c) =>
    ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!
  );
}

export function buildEmail(input: {
  name: string;
  company: string;
  jobTitle: string;
  examTitle: string;
  durationMinutes: number;
  opensAt?: string | null;
  closesAt: string;
  message: string;
  login: string;
  password: string;
  downloadUrl?: string;
}) {
  const opens = input.opensAt ? new Date(input.opensAt).toUTCString() : null;
  const closes = new Date(input.closesAt).toUTCString();
  const subject = `${input.company}: exam invitation for ${input.jobTitle}`;
  const lines = [
    `Hello ${input.name},`,
    "",
    input.message.trim(),
    "",
    `Exam: ${input.examTitle} (${input.durationMinutes} minutes)`,
    ...(opens ? [`Opens at: ${opens}`] : []),
    `Complete it before: ${closes}`,
    "",
    "Sign in to the GradGate app with:",
    `  Login ID: ${input.login}`,
    `  Temporary password: ${input.password}`,
    "",
    "This temporary password works for 3 sign-ins. Keep the app signed in while you take the exam.",
    ...(input.downloadUrl ? ["", `Get the app: ${input.downloadUrl}`] : []),
    "",
    `${input.company} recruitment team`,
  ];
  const text = lines.join("\n");
  const redacted = text.replace(input.password, "••••••••••••");
  const html = `<div style="font-family:Arial,sans-serif;font-size:15px;line-height:1.5;color:#111">` +
    lines.map((line) => line === "" ? "<br>" : `<div>${escapeHtml(line)}</div>`).join("") +
    `</div>`;
  return { subject, text, html, redacted };
}

async function rpc<T>(
  base: string,
  apikey: string,
  bearer: string,
  name: string,
  body: unknown,
): Promise<T> {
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
    const message = typeof payload?.message === "string" ? payload.message : `${name} failed`;
    throw new HttpError(response.status === 401 ? 401 : response.status >= 500 ? 502 : 400, message);
  }
  return payload as T;
}

async function authAdmin(
  base: string,
  serviceKey: string,
  method: "POST" | "PUT",
  path: string,
  body: unknown,
): Promise<{ id: string }> {
  const response = await fetch(new URL(`/auth/v1/admin/users${path}`, base), {
    method,
    headers: {
      apikey: serviceKey,
      Authorization: `Bearer ${serviceKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(10_000),
  });
  const payload = await response.json().catch(() => null);
  if (!response.ok || typeof payload?.id !== "string") {
    throw new Error(`auth admin ${method} failed with ${response.status}`);
  }
  return { id: payload.id };
}

function parseSender(from: string): { name?: string; email: string } {
  const match = from.trim().match(/^(.+?)\s*<([^>]+)>$/);
  if (match) {
    return { name: match[1].trim().replace(/^["']|["']$/g, ""), email: match[2].trim() };
  }
  return { email: from.trim() };
}

async function sendEmailGmailScript(
  url: string,
  secret: string,
  from: string | undefined,
  to: string,
  mail: { subject: string; text: string; html: string },
): Promise<{ ok: boolean; id?: string; error?: string }> {
  try {
    const fromName = from ? parseSender(from).name : undefined;
    const response = await fetch(url, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        secret,
        to,
        subject: mail.subject,
        text: mail.text,
        html: mail.html,
        fromName: fromName || "GradGate",
      }),
      redirect: "follow",
      signal: AbortSignal.timeout(15_000),
    });
    const payload = await response.json().catch(() => null);
    if (!response.ok || payload?.ok !== true) {
      return { ok: false, error: `GmailScript ${response.status}: ${payload?.error ?? "error"}` };
    }
    return { ok: true, id: payload?.id ?? "gmail-script" };
  } catch (error) {
    return { ok: false, error: error instanceof Error ? error.message : "send failed" };
  }
}

async function sendEmailBrevo(
  apiKey: string,
  from: string,
  to: string,
  mail: { subject: string; text: string; html: string },
): Promise<{ ok: boolean; id?: string; error?: string }> {
  try {
    const response = await fetch("https://api.brevo.com/v3/smtp/email", {
      method: "POST",
      headers: { "api-key": apiKey, "Content-Type": "application/json", Accept: "application/json" },
      body: JSON.stringify({
        sender: parseSender(from),
        to: [{ email: to }],
        subject: mail.subject,
        textContent: mail.text,
        htmlContent: mail.html,
      }),
      signal: AbortSignal.timeout(10_000),
    });
    const payload = await response.json().catch(() => null);
    if (!response.ok) {
      return { ok: false, error: `Brevo ${response.status}: ${payload?.message ?? "error"}` };
    }
    return { ok: true, id: payload?.messageId };
  } catch (error) {
    return { ok: false, error: error instanceof Error ? error.message : "send failed" };
  }
}

async function sendEmail(
  apiKey: string,
  from: string,
  to: string,
  mail: { subject: string; text: string; html: string },
): Promise<{ ok: boolean; id?: string; error?: string }> {
  try {
    const response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${apiKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({ from, to: [to], subject: mail.subject, text: mail.text, html: mail.html }),
      signal: AbortSignal.timeout(10_000),
    });
    const payload = await response.json().catch(() => null);
    if (!response.ok) {
      return { ok: false, error: `Resend ${response.status}: ${payload?.message ?? "error"}` };
    }
    return { ok: true, id: payload?.id };
  } catch (error) {
    return { ok: false, error: error instanceof Error ? error.message : "send failed" };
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

  let body: { application_ids?: unknown; assessment_id?: unknown; opens_at?: unknown; closes_at?: unknown; message?: unknown };
  try {
    body = await req.json();
  } catch {
    return Response.json({ message: "Invalid request." }, { status: 400 });
  }
  const ids = Array.isArray(body.application_ids) ? body.application_ids : [];
  const assessmentId = typeof body.assessment_id === "string" ? body.assessment_id : "";
  const opensAt = typeof body.opens_at === "string" && body.opens_at.trim() !== ""
    ? new Date(body.opens_at)
    : null;
  const closesAt = typeof body.closes_at === "string" ? new Date(body.closes_at) : new Date(NaN);
  const message = typeof body.message === "string" ? body.message.trim() : "";
  if (
    ids.length < 1 || ids.length > MAX_BATCH ||
    !ids.every((id) => typeof id === "string" && ID_PATTERN.test(id)) ||
    !ID_PATTERN.test(assessmentId) || Number.isNaN(closesAt.getTime()) ||
    (opensAt !== null && (Number.isNaN(opensAt.getTime()) || closesAt.getTime() < opensAt.getTime() + 30 * 60_000)) ||
    closesAt.getTime() < Date.now() + 30 * 60_000 || message.length < 1 || message.length > 3000
  ) {
    return Response.json({
      message: "Choose applicants, an exam, a valid exam window (at least 30 minutes) and a message.",
    }, { status: 400 });
  }

  try {
    const user = await fetch(new URL("/auth/v1/user", base), {
      headers: { apikey: anonKey, Authorization: `Bearer ${bearer}` },
      signal: AbortSignal.timeout(10_000),
    });
    const actor = (await user.json().catch(() => null))?.id;
    if (!user.ok || typeof actor !== "string") {
      throw new HttpError(401, "Sign in again to continue.");
    }

    const rows = await rpc<InviteRow[]>(base, anonKey, bearer, "authorize_exam_invitations", {
      p_application_ids: [...new Set(ids as string[])],
      p_assessment_id: assessmentId,
    });

    const gmailScriptUrl = Deno.env.get("GMAIL_SCRIPT_URL");
    const gmailScriptSecret = Deno.env.get("GMAIL_SCRIPT_SECRET");
    const brevoKey = Deno.env.get("BREVO_API_KEY");
    const resendKey = Deno.env.get("RESEND_API_KEY");
    const from = Deno.env.get("EMAIL_FROM");
    const downloadUrl = Deno.env.get("APP_DOWNLOAD_URL") || undefined;
    const results: InviteResult[] = [];

    for (const row of rows) {
      if (!row.ok || !row.applicant_email) {
        results.push({ application_id: row.application_id, ok: false, reason: row.reason ?? "Not available." });
        continue;
      }
      try {
        const password = temporaryPassword();
        let candidateId = row.candidate_id;
        if (!candidateId) {
          const [existing] = await rpc<{ user_id: string; account_type: string; is_hr: boolean }[]>(
            base, serviceKey, serviceKey, "find_account_by_email", { p_email: row.applicant_email },
          );
          if (existing && (existing.is_hr || existing.account_type !== "candidate")) {
            results.push({
              application_id: row.application_id,
              ok: false,
              reason: "This email belongs to a company account and cannot receive an exam login.",
            });
            continue;
          }
          candidateId = existing?.user_id ?? null;
        }
        if (candidateId) {
          await authAdmin(base, serviceKey, "PUT", `/${candidateId}`, { password });
        } else {
          candidateId = (await authAdmin(base, serviceKey, "POST", "", {
            email: row.applicant_email,
            password,
            email_confirm: true,
            app_metadata: { account_type: "candidate" },
            user_metadata: { full_name: row.applicant_name ?? "" },
          })).id;
        }

        const mail = buildEmail({
          name: row.applicant_name ?? "candidate",
          company: row.organization_name ?? "The recruitment team",
          jobTitle: row.job_title ?? "the role",
          examTitle: row.assessment_title ?? "Assessment",
          durationMinutes: row.duration_minutes ?? 0,
          opensAt: opensAt ? opensAt.toISOString() : null,
          closesAt: closesAt.toISOString(),
          message,
          login: row.applicant_email,
          password,
          downloadUrl,
        });
        const issued = await rpc<{ invitation_id: string; outbox_id: string }>(
          base, serviceKey, serviceKey, "issue_exam_invitation", {
            p_actor: actor,
            p_application_id: row.application_id,
            p_candidate_id: candidateId,
            p_assessment_id: assessmentId,
            p_opens_at: opensAt ? opensAt.toISOString() : null,
            p_closes_at: closesAt.toISOString(),
            p_subject: mail.subject,
            p_body_redacted: mail.redacted,
          },
        );

        let state: "sent" | "failed" | "notConfigured" = "notConfigured";
        let providerId: string | null = null;
        let error: string | null = null;
        if (gmailScriptUrl && gmailScriptSecret) {
          const sent = await sendEmailGmailScript(
            gmailScriptUrl,
            gmailScriptSecret,
            from,
            row.applicant_email,
            mail,
          );
          state = sent.ok ? "sent" : "failed";
          providerId = sent.id ?? null;
          error = sent.error ?? null;
        } else if (brevoKey && from) {
          const sent = await sendEmailBrevo(brevoKey, from, row.applicant_email, mail);
          state = sent.ok ? "sent" : "failed";
          providerId = sent.id ?? null;
          error = sent.error ?? null;
        } else if (resendKey && from) {
          const sent = await sendEmail(resendKey, from, row.applicant_email, mail);
          state = sent.ok ? "sent" : "failed";
          providerId = sent.id ?? null;
          error = sent.error ?? null;
        }
        await rpc(base, serviceKey, serviceKey, "record_email_delivery", {
          p_outbox_id: issued.outbox_id,
          p_state: state,
          p_provider_message_id: providerId,
          p_error: error,
        });
        results.push({
          application_id: row.application_id,
          ok: true,
          email_state: state,
          ...(state === "sent" ? {} : { login: row.applicant_email, temporary_password: password }),
        });
      } catch (error) {
        results.push({
          application_id: row.application_id,
          ok: false,
          reason: error instanceof HttpError ? error.message : "Could not create the invitation. Try again.",
        });
      }
    }
    return Response.json({ results }, { headers: { "Cache-Control": "no-store" } });
  } catch (error) {
    if (error instanceof HttpError) {
      return Response.json({ message: error.message }, { status: error.status });
    }
    return Response.json({ message: "The invitation service is unavailable." }, { status: 502 });
  }
}

if (import.meta.main) {
  Deno.serve(handle);
}
