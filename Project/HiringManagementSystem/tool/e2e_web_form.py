"""Browser end-to-end test of the public application page (LOCAL stack only).

Prerequisites: supabase start, functions serve with supabase/functions/.env.test,
`npm install` in tool/web_e2e. Run: python tool/e2e_web_form.py
Serves web/ on :8787, drives headless Chrome (puppeteer-core), then checks the
database and the AI screening result.
"""
import json
import os
import subprocess
import sys
import time
import urllib.request
import uuid

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import mock_groq  # noqa: E402
import serve_web  # noqa: E402

subprocess.run([sys.executable, os.path.join(HERE, "web_config.py"), "local"], check=True)
config = open(os.path.join(ROOT, "web", "config.js"), encoding="utf-8").read()
BASE = json.loads(config[config.index("{"):config.rindex("}") + 1])["supabaseUrl"]
KEY = json.loads(config[config.index("{"):config.rindex("}") + 1])["publishableKey"]
if not BASE.startswith("http://127.0.0.1"):
    sys.exit("Refusing to run against a non-local stack.")
RUN = uuid.uuid4().hex[:8]
checks = 0


def expect(condition, label, detail=None):
    global checks
    checks += 1
    if not condition:
        sys.exit(f"FAIL {checks}: {label}\n  {detail}")
    print(f"ok {checks} - {label}")


def call(method, path, body=None, token=None):
    headers = {"apikey": KEY, "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(BASE + path, json.dumps(body).encode() if body is not None else None, headers, method=method)
    with urllib.request.urlopen(req, timeout=60) as res:
        data = res.read()
        return json.loads(data) if data else None


def rpc(name, body, token=None):
    return call("POST", f"/rest/v1/rpc/{name}", body, token)


def psql(sql):
    out = subprocess.run(["docker", "exec", "-i", "supabase_db_hiring-management-system", "psql", "-U", "postgres",
                          "-d", "postgres", "-At", "-c", sql], capture_output=True, text=True, check=True)
    return out.stdout.strip()


def browser(mode, url, email=None):
    env = {**os.environ, "WEB_URL": url, "MODE": mode, "CV_PATH": os.path.join(ROOT, "supabase/tests/fixtures/cv_text.pdf"),
           "SHOT": os.path.join(os.environ.get("TEMP", "."), f"web_{mode}.png")}
    if email:
        env["EMAIL"] = email
    out = subprocess.run(["node", "test.mjs"], cwd=os.path.join(HERE, "web_e2e"), env=env, capture_output=True, text=True, timeout=180)
    if out.returncode != 0:
        sys.exit(f"browser test crashed: {out.stderr[-600:]}")
    return json.loads(out.stdout.strip().splitlines()[-1])


mock_groq.start()
web = serve_web.serve(8787)
import threading  # noqa: E402
threading.Thread(target=web.serve_forever, daemon=True).start()

# Company, job and an open form
email = f"web-hr-{RUN}@example.test"
call("POST", "/auth/v1/signup", {"email": email, "password": "Hr-password-123"})
token = call("POST", "/auth/v1/token?grant_type=password", {"email": email, "password": "Hr-password-123"})["access_token"]
rpc("register_company", {"p_company_name": f"WebCo {RUN}", "p_full_name": "Web Recruiter"}, token)
job = f"job_web_{RUN}"
draft = {"title": "Data Analyst", "description": "Analyse data.", "category": "technical",
         "requirements": [{"requirementId": "r1", "label": "SQL", "rubric": "SQL use", "type": "required", "order": 1},
                          {"requirementId": "r2", "label": "Python", "rubric": "Python use", "type": "required", "order": 2}],
         "form_fields": [], "instructions": "", "application_deadline_utc": "2099-01-01T00:00:00Z"}
saved = rpc("change_recruitment_job", {"p_job_id": job, "p_action": "save", "p_expected_version": None,
            "p_request_id": f"req_{job}_1", "p_draft": draft}, token)
rpc("change_recruitment_job", {"p_job_id": job, "p_action": "publish", "p_expected_version": saved["version"],
    "p_request_id": f"req_{job}_2"}, token)
fields = [
    {"fieldId": "university", "kind": "select", "label": "University", "required": True,
     "options": ["Example University", "Other University"], "semantic": "university"},
    {"fieldId": "cgpa", "kind": "number", "label": "CGPA", "required": True, "semantic": "cgpa", "max": 4},
    {"fieldId": "degree", "kind": "text", "label": "Degree", "required": False, "semantic": "degree"},
    {"fieldId": "cover", "kind": "longText", "label": "Why this role?", "required": True},
    {"fieldId": "relocate", "kind": "yesNo", "label": "Can you relocate?", "required": True},
]
form = rpc("save_application_form", {"p_job_id": job, "p_title": "Data Analyst application", "p_intro": "Tell us about you.",
           "p_fields": fields, "p_screening": {"minCgpa": 3.0, "universities": ["Example University"], "passScore": 60,
                                               "autoShortlist": True}}, token)
rpc("set_form_open", {"p_job_id": job, "p_open": True}, token)
url = f"http://127.0.0.1:8787/f/{form['slug']}"

r = browser("invalid", url)
expect(r["h1"] == "Data Analyst application", "The page renders the HR-built form", r)
expect(len(r["emptyErrors"]) >= 6, "Submitting an empty form shows validation errors", r["emptyErrors"])
expect(r["focusId"] == "f_fullName", "Focus moves to the first invalid field", r["focusId"])
expect(psql(f"select count(*) from public.applications where job_id = '{job}'") == "0", "Nothing is sent when the form is invalid")

applicant = f"browser-{RUN}@example.test"
r = browser("fill", url, applicant)
expect(r.get("finalH1") == "Application received" and not r.get("banner"), "A student can fill the form, upload a CV and submit", r)
expect(r["errorsAfterFill"] == [], "Validation messages disappear once the fields are filled", r["errorsAfterFill"])
expect(r["problems"] == [], "No console errors, CSP issues or failed requests", r["problems"])
row = psql(f"select status, applicant_name, form_responses->>'university', form_responses->>'cgpa', form_id is not null "
           f"from public.applications where job_id = '{job}' and applicant_email = '{applicant}'")
expect(row.split("|", 1)[0] in ("submitted", "approved") and row.endswith("|Browser Tester|Example University|3.7|t"),
       "The application is stored with the answers", row)

app_id = psql(f"select application_id from public.applications where job_id = '{job}' and applicant_email = '{applicant}'")
for _ in range(40):
    state = psql(f"select status || '|' || coalesce(score::text,'') from public.application_screenings where application_id = '{app_id}'")
    if state.startswith("done"):
        break
    time.sleep(1)
expect(state == "done|100", "The page's background call triggered AI screening (score 100)", state)
expect(psql(f"select status || '|' || shortlist_source from public.applications where application_id = '{app_id}'") == "approved|ai",
       "The applicant was shortlisted by the AI rules")

r = browser("fill", url, applicant)
expect("already applied" in (r.get("banner") or ""), "Applying twice with the same email shows a clear message", r.get("banner"))

rpc("set_form_open", {"p_job_id": job, "p_open": False}, token)
r = browser("closed", url)
expect("Applications are closed" in r["body"], "A closed link tells the student applications are closed", r["body"])
r = browser("closed", "http://127.0.0.1:8787/f/000000000000")
expect(r["h1"] == "Link not found", "An unknown link says so", r)
r = browser("closed", "http://127.0.0.1:8787/")
expect(r["h1"] == "Open your application link", "The root page explains how to apply", r)
print(f"\nAll {checks} checks passed.")
