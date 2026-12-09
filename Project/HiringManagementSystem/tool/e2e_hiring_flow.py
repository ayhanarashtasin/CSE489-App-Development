"""End-to-end check of the public hiring flow against the LOCAL Supabase stack.

Usage (from HiringManagementSystem/, with `npx supabase start` running):
    python tool/e2e_hiring_flow.py

Uses synthetic accounts on the local stack only. Never point it at a hosted project.
Keys are read from `supabase status` and never printed.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid

status = json.loads(subprocess.run(
    "npx.cmd --yes supabase@3.5.0 status -o json" if os.name == "nt"
    else "npx --yes supabase@3.5.0 status -o json",
    shell=True, capture_output=True, text=True, check=True).stdout)
BASE = status["API_URL"]
if not BASE.startswith("http://127.0.0.1"):
    sys.exit("Refusing to run against a non-local stack.")
ANON = status["PUBLISHABLE_KEY"]
SERVICE = status["SERVICE_ROLE_KEY"]
RUN = uuid.uuid4().hex[:8]
checks = 0


def call(method, path, body=None, token=None, key=None, raw=None, content_type="application/json"):
    headers = {"apikey": key or ANON}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    data = raw if raw is not None else (json.dumps(body).encode() if body is not None else None)
    if data is not None:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(BASE + path, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=30) as res:
            payload = res.read()
            if "application/json" not in (res.headers.get("Content-Type") or ""):
                return res.status, payload
            text = payload.decode()
            return res.status, (json.loads(text) if text else None)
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


def rpc(name, body, token=None, key=None):
    return call("POST", f"/rest/v1/rpc/{name}", body, token=token, key=key)


def sign_in(email, password):
    code, body = call("POST", "/auth/v1/token?grant_type=password",
                      {"email": email, "password": password})
    return code, (body or {}).get("access_token") if isinstance(body, dict) else None


# 1. HR company sign-up
hr_email = f"hr-{RUN}@example.test"
code, body = call("POST", "/auth/v1/signup", {
    "email": hr_email, "password": "Hr-password-123",
    "data": {"full_name": "Test Recruiter", "company_name": f"Acme {RUN}"}})
expect(code == 200, "HR can sign up", body)
code, hr = sign_in(hr_email, "Hr-password-123")
expect(hr, "HR can sign in", code)
code, org = rpc("register_company", {"p_company_name": f"Acme {RUN}", "p_full_name": "Test Recruiter"}, hr)
expect(code == 200 and org["organization_id"].startswith("org_"), "register_company creates a company", org)
code, again = rpc("register_company", {"p_company_name": "Other", "p_full_name": "X Y"}, hr)
expect(again["organization_id"] == org["organization_id"], "register_company is idempotent", again)
code, members = call("GET", "/rest/v1/org_memberships?select=role,full_name", token=hr)
expect(members == [{"role": "hrManager", "full_name": "Test Recruiter"}], "HR is manager of the new company", members)

# 2. Job with a required form question
job_id = f"job_{RUN}"
draft = {"title": "Junior Analyst", "description": "Analyse data.", "category": "business",
         "requirements": [{"requirementId": "r1", "label": "SQL", "rubric": "internal rubric",
                           "type": "required", "order": 1}],
         "form_fields": [{"fieldId": "f1", "prompt": "Why us?", "type": "shortText", "required": True, "options": []}],
         "instructions": "Apply with your CV.",
         "application_deadline_utc": "2099-01-01T00:00:00Z"}
code, saved = rpc("change_recruitment_job", {"p_job_id": job_id, "p_action": "save",
                  "p_expected_version": None, "p_request_id": f"req_{RUN}_1", "p_draft": draft}, hr)
expect(code == 200, "HR creates a draft job", saved)
code, published = rpc("change_recruitment_job", {"p_job_id": job_id, "p_action": "publish",
                      "p_expected_version": saved["version"], "p_request_id": f"req_{RUN}_2"}, hr)
expect(code == 200 and published["status"] == "published", "HR publishes the job", published)

# 3. Anonymous job board and application
code, jobs = rpc("list_public_jobs", {"p_offset": 0})
mine = [j for j in jobs if j["job_id"] == job_id]
expect(code == 200 and mine and "rubric" not in json.dumps(mine[0]), "Anonymous users see the job without the rubric", mine)
applicant = f"student-{RUN}@example.test"
code, err = rpc("submit_public_application", {"p_job_id": job_id, "p_full_name": "Stu Dent",
                "p_email": applicant, "p_phone": "+880 1700 000000",
                "p_form_responses": {}, "p_consent": True})
expect(code == 400, "Required form answers are enforced", err)
code, started = rpc("submit_public_application", {"p_job_id": job_id, "p_full_name": "Stu Dent",
                    "p_email": applicant, "p_phone": "+880 1700 000000",
                    "p_form_responses": {"f1": "Great team"}, "p_consent": True})
expect(code == 200 and started["upload_path"].endswith(".pdf"), "Anonymous application starts", started)
app_id = started["application_id"]
pdf = b"%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n"
wrong_path = f"applications/{app_id}/{'0' * 64}.pdf"
code, body = call("POST", f"/storage/v1/object/cv-documents/{wrong_path}", raw=pdf,
                  content_type="application/pdf")
expect(code >= 400, "Upload without the token is rejected", body)
code, body = call("POST", f"/storage/v1/object/cv-documents/{started['upload_path']}", raw=pdf,
                  content_type="application/pdf")
expect(code == 200, "CV upload with the token succeeds", body)
code, done = rpc("finalize_public_application", {"p_application_id": app_id,
                 "p_upload_path": started["upload_path"], "p_file_name": "cv.pdf"})
expect(code == 200 and done["status"] == "submitted", "Application is submitted", done)
code, dup = rpc("submit_public_application", {"p_job_id": job_id, "p_full_name": "Stu Dent",
                "p_email": applicant.upper(), "p_phone": None,
                "p_form_responses": {"f1": "Again"}, "p_consent": True})
expect(code == 409, "Duplicate application for the same job and email is rejected", dup)
code, leak = call("GET", "/rest/v1/applications?select=application_id")
expect(code in (401, 403) or leak == [], "Anonymous users cannot read applications", leak)

# 4. HR review: list, CV access, shortlist, exam
code, applicants = rpc("list_job_applicants", {"p_job_id": job_id}, hr)
expect(code == 200 and applicants[0]["applicant_email"] == applicant, "HR sees the applicant", applicants)
code, cv = call("GET", f"/storage/v1/object/authenticated/cv-documents/{applicants[0]['cv_path']}", token=hr)
expect(code == 200, "HR can download the CV", code)
code, cv = call("GET", f"/storage/v1/object/authenticated/cv-documents/{applicants[0]['cv_path']}")
expect(code >= 400, "Anonymous users cannot download the CV", code)
code, decided = rpc("decide_application", {"p_application_id": app_id, "p_action": "shortlist",
                    "p_expected_version": applicants[0]["version"], "p_note": "Strong SQL"}, hr)
expect(code == 200 and decided["status"] == "approved", "HR shortlists the applicant", decided)
questions = [
    {"prompt": "2 + 2 = ?", "options": ["3", "4", "5"], "correct_index": 1, "points": 2},
    {"prompt": "SQL stands for?", "options": ["Structured Query Language", "Simple Query List"],
     "correct_index": 0, "points": 1},
]
code, exam = rpc("create_assessment", {"p_job_id": job_id, "p_title": "Analyst screening",
                 "p_instructions": "Answer all.", "p_duration_minutes": 10, "p_pass_percent": 60,
                 "p_questions": questions, "p_request_id": f"exam_{RUN}"}, hr)
expect(code == 200, "HR creates an exam", exam)
code, exams = rpc("list_job_assessments", {"p_job_id": job_id}, hr)
expect(exams[0]["question_count"] == 2 and exams[0]["total_points"] == 3, "Exam lists with totals", exams)

# 5. Invite through the Edge Function
closes = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + 3 * 86400))
code, invite = call("POST", "/functions/v1/invite-candidates", {
    "application_ids": [app_id], "assessment_id": exam["assessment_id"],
    "closes_at": closes, "message": "Congratulations, you are shortlisted."}, token=hr)
expect(code == 200 and invite["results"][0]["ok"], "Invitation is issued", invite)
result = invite["results"][0]
expect(result["email_state"] == "notConfigured" and result["temporary_password"],
       "Without Resend, the temporary login is returned once for HR", {k: v for k, v in result.items() if k != "temporary_password"})
password = result["temporary_password"]
code, outbox = call("POST", "/rest/v1/rpc/list_job_applicants", {"p_job_id": job_id}, token=hr)
expect(outbox[0]["status"] == "examInvited" and outbox[0]["email_state"] == "notConfigured",
       "Applicant shows as invited with email state", outbox[0]["status"])
code, stranger = call("POST", "/functions/v1/invite-candidates", {
    "application_ids": [app_id], "assessment_id": exam["assessment_id"],
    "closes_at": closes, "message": "x"})
expect(code == 401, "Invitations require a signed-in HR user", stranger)

# 6. Three sign-ins with the temporary password
tokens = []
for attempt in range(1, 4):
    code, tok = sign_in(applicant, password)
    expect(tok, f"Candidate sign-in {attempt} works", code)
    code, reg = rpc("register_candidate_login", {}, tok)
    expect(code == 200 and reg["logins_used"] == attempt, f"Sign-in {attempt} of 3 is counted", reg)
    tokens.append(tok)
code, reg = rpc("register_candidate_login", {}, tokens[0])
expect(code == 200 and reg["logins_used"] == 3, "Re-registering the same session does not count again", reg)
code, tok4 = sign_in(applicant, password)
code, refused = rpc("register_candidate_login", {}, tok4)
expect(code >= 400 and "3 times" in json.dumps(refused), "A fourth sign-in is refused", refused)
code, blocked = rpc("list_my_exams", {}, tok4)
expect(code >= 400, "The refused session cannot read exams", blocked)
candidate = tokens[-1]
code, hr_in = rpc("register_company", {"p_company_name": "Hack", "p_full_name": "Stu Dent"}, candidate)
expect(code >= 400, "Candidate accounts cannot register a company", hr_in)

# 7. Take the exam
code, my = rpc("list_my_exams", {}, candidate)
expect(code == 200 and len(my) == 1 and my[0]["attempt_id"] is None, "Candidate sees the invitation", my)
code, att = rpc("start_exam", {"p_invitation_id": my[0]["invitation_id"]}, candidate)
expect(code == 200 and len(att["questions"]) == 2, "Exam starts with two questions", att.get("attempt_id"))
expect("correct" not in json.dumps(att["questions"]), "Questions never include the answer key")
code, again = rpc("start_exam", {"p_invitation_id": my[0]["invitation_id"]}, candidate)
expect(again["attempt_id"] == att["attempt_id"], "Starting again resumes the same attempt")
by_prompt = {q["prompt"]: q for q in att["questions"]}
q1 = by_prompt["2 + 2 = ?"]
right = next(o["id"] for o in q1["options"] if o["text"] == "4")
code, saved = rpc("save_exam_answer", {"p_attempt_id": att["attempt_id"],
                  "p_question_id": q1["question_id"], "p_option_id": right}, candidate)
expect(code == 200 and saved["saved"], "Answer is saved", saved)
code, bad = rpc("save_exam_answer", {"p_attempt_id": att["attempt_id"],
                "p_question_id": q1["question_id"], "p_option_id": "o9"}, candidate)
expect(code == 400, "Invalid option is rejected", bad)
code, sub = rpc("submit_exam", {"p_attempt_id": att["attempt_id"]}, candidate)
expect(code == 200 and sub["state"] == "submitted" and sub["answered"] == 1, "Exam is submitted", sub)
code, late = rpc("save_exam_answer", {"p_attempt_id": att["attempt_id"],
                 "p_question_id": q1["question_id"], "p_option_id": right}, candidate)
expect(code == 409, "Answers after submission are rejected", late)
code, my = rpc("list_my_exams", {}, candidate)
expect(my[0]["result_released"] is False and my[0]["earned_units"] is None, "Result is withheld from the candidate", my)

# 8. HR results and release
code, rows = rpc("list_job_applicants", {"p_job_id": job_id}, hr)
expect(rows[0]["earned_units"] == 2 and rows[0]["max_units"] == 3 and rows[0]["passed"] is True,
       "HR sees the graded result (2/3, pass at 60%)", rows[0])
code, released = rpc("release_results", {"p_application_ids": [app_id]}, hr)
expect(code == 200 and released == 1, "HR releases the result", released)
code, my = rpc("list_my_exams", {}, candidate)
expect(my[0]["result_released"] and my[0]["earned_units"] == 2, "Candidate sees the released result", my)
code, inbox = call("GET", "/rest/v1/notifications?select=type", token=candidate)
types = sorted(n["type"] for n in inbox)
expect(types == ["examInvitation", "examSubmitted", "resultsReleased"], "Candidate inbox has the three notices", types)

# 9. Isolation: a second company cannot see the first company's applicant
other_email = f"hr2-{RUN}@example.test"
call("POST", "/auth/v1/signup", {"email": other_email, "password": "Hr-password-123"})
code, other = sign_in(other_email, "Hr-password-123")
rpc("register_company", {"p_company_name": "Other Co", "p_full_name": "Other Person"}, other)
code, denied = rpc("list_job_applicants", {"p_job_id": job_id}, other)
expect(code >= 400, "Another company cannot list these applicants", denied)
code, cv = call("GET", f"/storage/v1/object/authenticated/cv-documents/{applicants[0]['cv_path']}", token=other)
expect(code >= 400, "Another company cannot download the CV", code)

# 10. Resend issues a new password and resets the sign-in count
code, resend = call("POST", "/functions/v1/invite-candidates", {
    "application_ids": [app_id], "assessment_id": exam["assessment_id"],
    "closes_at": closes, "message": "Resend"}, token=hr)
expect(resend["results"][0]["ok"] is False and "already started" in resend["results"][0]["reason"],
       "Resend is refused after the exam was taken", resend)

print(f"\nAll {checks} checks passed.")
