"""End-to-end check of shareable application forms + AI screening (LOCAL stack only).

Prerequisites (from HiringManagementSystem/):
    npx supabase start
    npx supabase functions serve --no-verify-jwt --env-file supabase/functions/.env.test
    python tool/e2e_forms_flow.py

A mock Groq server (tool/mock_groq.py) replaces the AI provider, so no CV text
leaves the machine. Uses synthetic data and synthetic CV PDFs only.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid

sys.path.insert(0, os.path.dirname(__file__))
import mock_groq  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
status = json.loads(subprocess.run(
    "npx.cmd --yes supabase@3.5.0 status -o json" if os.name == "nt"
    else "npx --yes supabase@3.5.0 status -o json",
    shell=True, capture_output=True, text=True, check=True).stdout)
BASE = status["API_URL"]
if not BASE.startswith("http://127.0.0.1"):
    sys.exit("Refusing to run against a non-local stack.")
ANON = status["PUBLISHABLE_KEY"]
RUN = uuid.uuid4().hex[:8]
checks = 0
CV_TEXT = open(os.path.join(ROOT, "supabase/tests/fixtures/cv_text.pdf"), "rb").read()
CV_IMAGE = open(os.path.join(ROOT, "supabase/tests/fixtures/cv_image_only.pdf"), "rb").read()


def call(method, path, body=None, token=None, raw=None, content_type="application/json"):
    headers = {"apikey": ANON}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    if data is not None:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=120) as res:
            payload = res.read()
            if "application/json" not in (res.headers.get("Content-Type") or ""):
                return res.status, payload
            return res.status, (json.loads(payload) if payload else None)
    except urllib.error.HTTPError as err:
        text = err.read().decode()
        try:
            return err.code, json.loads(text)
        except ValueError:
            return err.code, text


def expect(condition, label, detail=None):
    global checks
    checks += 1
    if not condition:
        sys.exit(f"FAIL {checks}: {label}\n  {detail}")
    print(f"ok {checks} - {label}")


def rpc(name, body, token=None):
    return call("POST", f"/rest/v1/rpc/{name}", body, token=token)


def sign_up_hr(prefix, company):
    email = f"{prefix}-{RUN}@example.test"
    call("POST", "/auth/v1/signup", {"email": email, "password": "Hr-password-123"})
    code, body = call("POST", "/auth/v1/token?grant_type=password",
                      {"email": email, "password": "Hr-password-123"})
    token = body["access_token"]
    rpc("register_company", {"p_company_name": company, "p_full_name": "Test Recruiter"}, token)
    return token


def psql(sql):
    out = subprocess.run(
        ["docker", "exec", "-i", "supabase_db_hiring-management-system", "psql", "-U", "postgres",
         "-d", "postgres", "-At", "-c", sql], capture_output=True, text=True)
    if out.returncode != 0:
        sys.exit(f"psql failed: {out.stderr}")
    return out.stdout.strip()


def make_job(token, job_id, title, requirements):
    draft = {"title": title, "description": "Analyse data and present insights.", "category": "technical",
             "requirements": [{"requirementId": f"r{i}", "label": label, "rubric": f"Evidence of {label}",
                               "type": kind, "order": i} for i, (label, kind) in enumerate(requirements, 1)],
             "form_fields": [], "instructions": "Apply with the link.",
             "application_deadline_utc": "2099-01-01T00:00:00Z"}
    code, saved = rpc("change_recruitment_job", {"p_job_id": job_id, "p_action": "save",
                      "p_expected_version": None, "p_request_id": f"req_{job_id}_1", "p_draft": draft}, token)
    assert code == 200, saved
    code, pub = rpc("change_recruitment_job", {"p_job_id": job_id, "p_action": "publish",
                    "p_expected_version": saved["version"], "p_request_id": f"req_{job_id}_2"}, token)
    assert code == 200, pub


FIELDS = [
    {"fieldId": "university", "kind": "select", "label": "University", "required": True,
     "options": ["Example University", "Other University"], "semantic": "university"},
    {"fieldId": "cgpa", "kind": "number", "label": "CGPA", "required": True, "semantic": "cgpa", "max": 4},
    {"fieldId": "degree", "kind": "text", "label": "Degree", "required": False, "semantic": "degree"},
    {"fieldId": "linkedin", "kind": "url", "label": "LinkedIn profile", "required": False, "semantic": "linkedin"},
    {"fieldId": "cover", "kind": "longText", "label": "Why this role?", "required": True, "semantic": "coverNote"},
    {"fieldId": "relocate", "kind": "yesNo", "label": "Can you relocate?", "required": True},
]
RULES = {"minCgpa": 3.0, "universities": ["Example University"], "universityRule": "preferred",
         "passScore": 60, "autoShortlist": True}


def apply(slug, name, email, uni="Example University", cgpa=3.62, cv=CV_TEXT, phone="+880 1700 000000"):
    code, started = rpc("submit_form_application", {
        "p_slug": slug, "p_full_name": name, "p_email": email, "p_phone": phone,
        "p_responses": {"university": uni, "cgpa": cgpa, "cover": "I enjoy data work.", "relocate": True},
        "p_consent": True})
    assert code == 200, started
    code, body = call("POST", f"/storage/v1/object/cv-documents/{started['upload_path']}", raw=cv,
                      content_type="application/pdf")
    assert code == 200, body
    code, done = rpc("finalize_form_application", {"p_application_id": started["application_id"],
                     "p_upload_path": started["upload_path"], "p_file_name": "cv.pdf"})
    assert code == 200, done
    return started["application_id"]


def trigger(application_id, wait=True):
    """The public trigger acknowledges at once; screening finishes in the background."""
    result = call("POST", "/functions/v1/screen-application", {"application_id": application_id})
    if wait:
        for _ in range(60):
            state = psql(f"select status from public.application_screenings where application_id = '{application_id}'")
            if state not in ("queued", "processing"):
                break
            time.sleep(1)
    else:
        time.sleep(3)
    return result


def screening(token, application_id):
    code, body = rpc("get_application_screening", {"p_application_id": application_id}, token)
    assert code == 200, body
    return body


def applicant_row(token, job_id, application_id):
    code, rows = rpc("list_job_applicants", {"p_job_id": job_id}, token)
    assert code == 200, rows
    return next(r for r in rows if r["application_id"] == application_id)


mock_groq.start()
call_count = lambda: len(mock_groq.state["calls"])  # noqa: E731

# ---------------------------------------------------------------------------
# 1. Company, job and form builder
# ---------------------------------------------------------------------------
hr = sign_up_hr("forms-hr", f"Acme {RUN}")
other = sign_up_hr("forms-other", f"Other {RUN}")
job_a = f"job_a_{RUN}"
make_job(hr, job_a, "Data Analyst", [("SQL", "required"), ("Python", "required"),
                                      ("Power BI", "preferred"), ("Kubernetes", "preferred")])

code, bad = rpc("save_application_form", {"p_job_id": job_a, "p_title": "Apply", "p_intro": "",
                "p_fields": FIELDS, "p_screening": RULES}, other)
expect(code >= 400, "Another company cannot create a form for this job", bad)


def invalid(label, fields=None, screening_rules=None, title="Data Analyst form"):
    c, b = rpc("save_application_form", {"p_job_id": job_a, "p_title": title, "p_intro": "",
               "p_fields": FIELDS if fields is None else fields,
               "p_screening": RULES if screening_rules is None else screening_rules}, hr)
    expect(c == 400, label, b)


invalid("Reserved built-in field IDs are rejected",
        fields=[{"fieldId": "email", "kind": "text", "label": "Email", "required": True}])
invalid("Duplicate field IDs are rejected",
        fields=[{"fieldId": "a1", "kind": "text", "label": "A"}, {"fieldId": "A1", "kind": "text", "label": "B"}])
invalid("A CGPA question must be a number",
        fields=[{"fieldId": "cgpa", "kind": "text", "label": "CGPA", "semantic": "cgpa"}])
invalid("A dropdown needs at least two options",
        fields=[{"fieldId": "pick", "kind": "select", "label": "Pick", "options": ["only"]}])
invalid("Minimum CGPA requires a CGPA question", fields=[], screening_rules={"minCgpa": 3.0})
invalid("A university list requires a University question", fields=[],
        screening_rules={"universities": ["Example University"]})
invalid("Pass mark must be 0-100", screening_rules={"passScore": 150})
invalid("Minimum CGPA cannot exceed the CGPA scale", screening_rules={"minCgpa": 4.5})
invalid("The form needs a title", title="x")

code, form = rpc("save_application_form", {"p_job_id": job_a, "p_title": "Data Analyst application",
                 "p_intro": "Tell us about yourself.", "p_fields": FIELDS, "p_screening": RULES}, hr)
expect(code == 200 and len(form["slug"]) == 12 and form["is_open"] is False, "HR saves the form (link not open yet)", form)
slug_a = form["slug"]
expect(form["fields"][1]["max"] == 4 and form["fields"][1]["min"] == 0, "CGPA field is normalised to 0-4")
code, mine = rpc("get_application_form", {"p_job_id": job_a}, hr)
expect(code == 200 and mine["slug"] == slug_a, "HR can read the form back", mine)
code, theirs = rpc("get_application_form", {"p_job_id": job_a}, other)
expect(code >= 400, "Another company cannot read the form", theirs)

# ---------------------------------------------------------------------------
# 2. Public form
# ---------------------------------------------------------------------------
code, pub = rpc("get_public_form", {"p_slug": slug_a})
expect(code == 200 and pub["accepting"] is False, "A closed link shows the form but is not accepting", pub)
code, refused = rpc("submit_form_application", {"p_slug": slug_a, "p_full_name": "Closed Test",
                    "p_email": "closed@example.test", "p_phone": None,
                    "p_responses": {"university": "Example University", "cgpa": 3.5, "cover": "x y z", "relocate": True},
                    "p_consent": True})
expect(code == 404, "A closed form refuses submissions", refused)
code, unknown = rpc("get_public_form", {"p_slug": "0" * 12})
expect(code == 404, "An unknown link is not found", unknown)

code, opened = rpc("set_form_open", {"p_job_id": job_a, "p_open": True}, hr)
expect(code == 200 and opened["is_open"] is True, "HR opens the link", opened)
code, pub = rpc("get_public_form", {"p_slug": slug_a})
text = json.dumps(pub)
expect(pub["accepting"] is True and "rubric" not in text and "passScore" not in text
       and "minCgpa" not in text and "Evidence of" not in text,
       "The public form hides rubrics and screening rules", text[:300])
expect("AI service" in pub["consent_text"] and "People, not AI" in pub["consent_text"],
       "Consent text discloses AI analysis and human decisions")
expect([r["label"] for r in pub["requirements"]] == ["SQL", "Python", "Power BI", "Kubernetes"],
       "Public form lists requirement labels only")


def submit(responses, consent=True, email="v@example.test"):
    return rpc("submit_form_application", {"p_slug": slug_a, "p_full_name": "Val Idate", "p_email": email,
               "p_phone": None, "p_responses": responses, "p_consent": consent})


good = {"university": "Example University", "cgpa": 3.5, "cover": "Because I like data.", "relocate": True}
expect(submit({k: v for k, v in good.items() if k != "cover"})[0] == 400, "A required question must be answered")
expect(submit({**good, "cgpa": 4.5})[0] == 400, "CGPA above the scale is rejected")
expect(submit({**good, "cgpa": "abc"})[0] == 400, "CGPA must be numeric")
expect(submit({**good, "university": "Nowhere College"})[0] == 400, "A dropdown value must be one of the options")
expect(submit({**good, "linkedin": "javascript:alert(1)"})[0] == 400, "Links must be http(s)")
expect(submit({**good, "relocate": "yes"})[0] == 400, "Yes/No must be a boolean")
expect(submit(good, consent=False)[0] == 400, "Consent is required")

# ---------------------------------------------------------------------------
# 3. Screening: strong applicant is scored and auto-shortlisted
# ---------------------------------------------------------------------------
mock_groq.state["calls"].clear()
app1 = apply(slug_a, "Rahim Uddin", "rahim@example.test")
expect(screening(hr, app1)["status"] == "queued", "A finished application is queued for screening")
row = applicant_row(hr, job_a, app1)
expect(row["status"] == "submitted" and row["screening_status"] == "queued", "It waits in New until screened", row)

code, res = trigger(app1)
expect(code == 200 and res.get("ok") is True, "The public trigger returns ok", res)
s1 = screening(hr, app1)
expect(s1["status"] == "done" and s1["score"] == 92 and s1["recommendation"] == "shortlist",
       "Rahim scores 92 (requirements 7/8, CGPA and university pass)", {k: s1[k] for k in ("status", "score", "recommendation", "error")})
by_label = {f["label"]: f for f in s1["findings"]}
expect(by_label["SQL"]["status"] == "evidenced" and by_label["SQL"]["excerpt"] and by_label["SQL"]["page"] >= 1,
       "SQL is evidenced with a verified excerpt", by_label["SQL"])
expect(by_label["Kubernetes"]["status"] == "notFound" and by_label["Kubernetes"]["excerpt"] is None,
       "A missing skill is 'not found', not a negative finding", by_label["Kubernetes"])
expect({r["rule"]: r["passed"] for r in s1["rules"]} == {"minCgpa": True, "university": True}, "HR rules were applied", s1["rules"])
expect(s1["profile"]["education"][0]["institution"] and "SQL" in s1["profile"]["skills"], "A structured CV profile is stored")
row = applicant_row(hr, job_a, app1)
expect(row["status"] == "approved" and row["shortlist_source"] == "ai" and row["match_score"] == 92,
       "At or above the pass mark the applicant is shortlisted (source: ai)", row)

sent = json.dumps(mock_groq.state["calls"][-1])
expect(call_count() == 1, "Exactly one AI call was made")
expect(all(x not in sent for x in ["rahim@example.test", "+880 1700", "Rahim", "Uddin", "linkedin.com/in/rahim"]),
       "Name, email, phone and links are redacted before reaching the AI", [x for x in ["rahim@example.test", "880", "Rahim", "linkedin.com"] if x in sent])
expect("[email]" in sent and "[name]" in sent and "[phone]" in sent, "Redaction placeholders are present")
expect("Example University" in sent and "SQL" in sent, "The CV content itself is sent")

code, again = trigger(app1, wait=False)
expect(code == 200 and call_count() == 1, "Triggering again does not screen twice")

# ---------------------------------------------------------------------------
# 4. Weak applicant, unreadable CV, AI never declines
# ---------------------------------------------------------------------------
app2 = apply(slug_a, "Karim Ali", "karim@example.test", uni="Other University", cgpa=2.1)
trigger(app2)
s2 = screening(hr, app2)
expect(s2["status"] == "done" and s2["score"] == 58 and s2["recommendation"] == "review",
       "Karim scores 58 (below the pass mark of 60) and is flagged for review", {k: s2[k] for k in ("score", "recommendation")})
row = applicant_row(hr, job_a, app2)
expect(row["status"] == "submitted" and row["shortlist_source"] is None, "Below the pass mark stays in New", row)
expect({r["rule"]: r["passed"] for r in s2["rules"]} == {"minCgpa": False, "university": False}, "Failed rules are listed", s2["rules"])

before = call_count()
app3 = apply(slug_a, "Scan Ned", "scan@example.test", cv=CV_IMAGE)
trigger(app3)
s3 = screening(hr, app3)
expect(s3["status"] == "unreadable" and s3["score"] is None and s3["recommendation"] == "review",
       "An image-only CV is 'unreadable' and goes to manual review", {k: s3[k] for k in ("status", "score", "error")})
expect(call_count() == before, "No AI call is made for an unreadable CV")
expect(applicant_row(hr, job_a, app3)["status"] == "submitted", "Unreadable CVs are never auto-shortlisted")

# ---------------------------------------------------------------------------
# 5. Fabricated quotes, auto-shortlist switch, retry
# ---------------------------------------------------------------------------
job_b = f"job_b_{RUN}"
make_job(hr, job_b, "Backend Engineer", [("SQL", "required"), ("FABRICATE leadership", "required")])
code, form_b = rpc("save_application_form", {"p_job_id": job_b, "p_title": "Backend application", "p_intro": "",
                   "p_fields": FIELDS, "p_screening": {**RULES, "minCgpa": None, "universities": [],
                                                       "autoShortlist": False, "passScore": 60}}, hr)
expect(code == 200 and form_b["screening"]["autoShortlist"] is False, "A form can switch auto-shortlist off", form_b)
rpc("set_form_open", {"p_job_id": job_b, "p_open": True}, hr)
slug_b = form_b["slug"]
app4 = apply(slug_b, "Fab Test", "fab@example.test")
trigger(app4)
s4 = screening(hr, app4)
fab = next(f for f in s4["findings"] if f["label"].startswith("FABRICATE"))
expect(fab["status"] == "needsReview" and fab["excerpt"] is None,
       "A quote that is not in the CV is dropped and the claim downgraded", fab)
expect(s4["score"] == 63 and s4["recommendation"] == "shortlist", "Score uses the downgraded finding (63)", {k: s4[k] for k in ("score", "recommendation")})
expect(applicant_row(hr, job_b, app4)["status"] == "submitted",
       "With auto-shortlist off, the recommendation does not move the applicant")

app5 = apply(slug_a, "Retry Rita", "rita@example.test")
urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:9911/__fail", json.dumps({"count": 2}).encode(),
                                              {"Content-Type": "application/json"}, method="POST"))
trigger(app5)
s5 = screening(hr, app5)
expect(s5["status"] == "failed" and s5["attempts"] == 1 and s5["error"], "A provider outage leaves the screening 'failed' (retryable)", {k: s5[k] for k in ("status", "attempts", "error")})
code, retry = call("POST", "/functions/v1/screen-application", {"job_id": job_a, "retry": True}, token=hr)
expect(code == 200 and any(r["application_id"] == app5 and r["status"] == "done" for r in retry["results"]),
       "HR can retry failed screenings with their own login", retry)
expect(screening(hr, app5)["status"] == "done", "The retried screening completes")

# ---------------------------------------------------------------------------
# 6. Abuse caps and access control
# ---------------------------------------------------------------------------
app6 = apply(slug_a, "Old Olga", "olga@example.test")
psql(f"update public.applications set submitted_at = now() - interval '2 hours' where application_id = '{app6}'")
before = call_count()
trigger(app6, wait=False)
expect(screening(hr, app6)["status"] == "queued" and call_count() == before,
       "The anonymous trigger ignores applications older than 30 minutes")
code, out = call("POST", "/functions/v1/screen-application", {"application_id": "bad id!"})
expect(code == 400, "The trigger validates its input", out)
code, out = call("POST", "/functions/v1/screen-application", {"job_id": job_a}, token=other)
expect(code >= 400, "Another company's HR cannot trigger screening of this job", out)

expect(rpc("get_application_screening", {"p_application_id": app1})[0] >= 400, "Anonymous users cannot read screenings")
expect(rpc("get_application_screening", {"p_application_id": app1}, other)[0] >= 400, "Another company cannot read screenings")
expect(call("GET", "/rest/v1/application_screenings?select=score")[0] in (401, 403), "The screenings table is closed to anonymous users")
expect(rpc("claim_screening", {"p_application_id": app6, "p_public": False}, hr)[0] >= 400, "HR users cannot call the service-only claim function")
expect(rpc("complete_screening", {"p_application_id": app1, "p_status": "done", "p_profile": None, "p_findings": None,
                                  "p_rules": None, "p_score": 100, "p_model": "x", "p_error": None, "p_text_chars": 1}, hr)[0] >= 400,
       "HR users cannot write screening results")

form_b_id = psql(f"select form_id from public.application_forms where slug = '{slug_b}'")
psql("insert into public.applications (application_id, job_id, job_version, status, applicant_email, applicant_name, form_id, created_at) "
     f"select 'app_fill_{RUN}_' || g, '{job_b}', 1, 'draft', 'fill' || g || '@example.test', 'Filler', '{form_b_id}', now() "
     "from generate_series(1, 150) g")
code, capped = rpc("submit_form_application", {"p_slug": slug_b, "p_full_name": "Cap Test", "p_email": "cap@example.test",
                   "p_phone": None, "p_responses": good, "p_consent": True})
expect(code == 429, "A public link has an hourly cap on new applications", capped)

declined = psql(f"select count(*) from public.applications where form_id is not null and status = 'declined' and job_id in ('{job_a}','{job_b}')")
expect(declined == "0", "The AI never declined anyone")
audit = psql("select count(*) from public.audit_events where action = 'aiShortlist'")
expect(int(audit) >= 1, "AI shortlists are audited")

print(f"\nAll {checks} checks passed.")
