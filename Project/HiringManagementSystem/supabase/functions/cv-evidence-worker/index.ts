// Server-side Groq CV Evidence Worker (A045 contract).
// Security & fairness guarantees:
// - Never receives raw PDFs, secrets, exam content, or monitoring sensor data.
// - Sends ONLY redacted page-labeled text and job rubric to Groq with tools disabled.
// - Independently validates JSON schema and verbatim excerpt presence on cited page.
// - Discards stale outputs if CV version changed; failures keep manual review available.
// - Never assigns suitability scores or makes hiring decisions. (Form-link screening with
//   match scores lives in screen-application and follows D024 in workflow.md.)

export interface PageText {
  pageNumber: number;
  text: string;
}

export interface EvidenceRef {
  documentId: string;
  cvVersion: number;
  pageNumber: number;
  excerpt: string;
}

export interface RequirementFinding {
  requirementId: string;
  status: "evidenced" | "mentioned" | "notFound" | "needsReview";
  explanation: string;
  evidence: EvidenceRef[];
}

const VALID_STATUSES = new Set([
  "evidenced",
  "mentioned",
  "notFound",
  "needsReview",
]);

export function verifyGroqFindings(
  rawFindings: unknown,
  pages: PageText[],
  expectedDocumentId: string,
  expectedCvVersion: number,
): RequirementFinding[] | null {
  if (!Array.isArray(rawFindings)) return null;
  const pageMap = new Map<number, string>();
  for (const p of pages) {
    pageMap.set(p.pageNumber, p.text.toLowerCase());
  }

  const verified: RequirementFinding[] = [];
  for (const item of rawFindings) {
    if (!item || typeof item !== "object") return null;
    const obj = item as Record<string, unknown>;
    const reqId = typeof obj.requirementId === "string" ? obj.requirementId : "";
    const status = typeof obj.status === "string" ? obj.status : "";
    const explanation =
      typeof obj.explanation === "string" ? obj.explanation.trim() : "";
    if (!reqId || !VALID_STATUSES.has(status) || !explanation) return null;

    const rawEv = Array.isArray(obj.evidence) ? obj.evidence : [];
    const verifiedEv: EvidenceRef[] = [];
    for (const ev of rawEv) {
      if (!ev || typeof ev !== "object") return null;
      const e = ev as Record<string, unknown>;
      const pageNum = typeof e.pageNumber === "number" ? e.pageNumber : -1;
      const excerpt = typeof e.excerpt === "string" ? e.excerpt.trim() : "";
      const pageContent = pageMap.get(pageNum);
      if (!pageContent || !excerpt) return null;
      // Independent verification: cited excerpt must actually appear on cited page!
      if (!pageContent.includes(excerpt.toLowerCase())) return null;
      verifiedEv.push({
        documentId: expectedDocumentId,
        cvVersion: expectedCvVersion,
        pageNumber: pageNum,
        excerpt,
      });
    }
    if ((status === "evidenced" || status === "mentioned") && verifiedEv.length === 0) {
      return null;
    }
    verified.push({
      requirementId: reqId,
      status: status as RequirementFinding["status"],
      explanation,
      evidence: verifiedEv,
    });
  }
  return verified;
}

Deno.serve(async (req: Request): Promise<Response> => {
  if (req.method !== "POST") {
    return Response.json({ code: "METHOD_NOT_ALLOWED" }, { status: 405 });
  }
  const groqKey = Deno.env.get("GROQ_API_KEY");
  if (!groqKey) {
    // Safe fallback: manual review remains available even when provider is disabled.
    return Response.json(
      {
        code: "PROVIDER_DISABLED",
        message: "Groq evidence drafting is disabled; manual HR review remains available.",
      },
      { status: 503 },
    );
  }
  return Response.json(
    {
      code: "STAGING_GATE_REQUIRED",
      message:
        "Live Groq invocation requires owner privacy/model sign-off and rotated staging secret (A045).",
    },
    { status: 501 },
  );
});
