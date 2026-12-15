"""Seed 8 temporary proctoring QA exams + student & HR logins on LOCAL Supabase.

Usage (from HiringManagementSystem/, with local Supabase + functions serve running):
    python tool/seed_proctoring_qa.py

Synthetic accounts on the local Docker stack only. Never runs against hosted
Supabase and never prints Supabase or Groq keys.
"""
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid

CMD = (
    "npx.cmd --yes supabase@3.5.0 status -o json"
    if os.name == "nt"
    else "npx --yes supabase@3.5.0 status -o json"
)
raw_status = subprocess.run(CMD, shell=True, capture_output=True, text=True, check=True).stdout
status = json.loads(raw_status[raw_status.index("{"):])
BASE = status["API_URL"].rstrip("/")
if not BASE.startswith("http://127.0.0.1"):
    sys.exit("Refusing to run against a non-local Supabase stack.")
ANON = status["PUBLISHABLE_KEY"]
SERVICE = status["SERVICE_ROLE_KEY"]

RUN = uuid.uuid4().hex[:4]
TEST_PASSWORD = "12345678"
HR_EMAIL = f"hr-qa-{RUN}@example.test"
HR_PASSWORD = TEST_PASSWORD
COMPANY_NAME = f"Proctor QA Lab {RUN}"
STUDENT_EMAIL = f"student-qa-{RUN}@example.test"
MIN_PDF = b"%PDF-1.4\n1 0 obj<<>>endobj\ntrailer<<>>\n%%EOF\n"

BASE_QUESTIONS = [
    {
        "section": "Core CS",
        "difficulty": "easy",
        "prompt": "Which HTTP status code means Unauthorized?",
        "options": ["200 OK", "401 Unauthorized", "404 Not Found", "500 Internal Server Error"],
        "correct_index": 1,
        "points": 2,
    },
    {
        "section": "Core CS",
        "difficulty": "easy",
        "prompt": "What is the time complexity of binary search on a sorted array of size n?",
        "options": ["O(1)", "O(log n)", "O(n)", "O(n log n)"],
        "correct_index": 1,
        "points": 2,
    },
    {
        "section": "Databases",
        "difficulty": "medium",
        "prompt": "Which SQL clause filters aggregated groups after GROUP BY?",
        "options": ["WHERE", "HAVING", "ORDER BY", "LIMIT"],
        "correct_index": 1,
        "points": 2,
    },
    {
        "section": "Mobile",
        "difficulty": "medium",
        "prompt": "On Android, which window flag blocks screenshots and screen recording?",
        "options": ["FLAG_FULLSCREEN", "FLAG_KEEP_SCREEN_ON", "FLAG_SECURE", "FLAG_DIM_BEHIND"],
        "correct_index": 2,
        "points": 2,
    },
    {
        "section": "Security",
        "difficulty": "easy",
        "prompt": "In PostgreSQL, what does RLS stand for?",
        "options": [
            "Relational Link Storage",
            "Row Level Security",
            "Remote Lock Service",
            "Read Log Snapshot",
        ],
        "correct_index": 1,
        "points": 2,
    },
]

EXAM_SPECS = [
    {
        "job_title": "01 · Full AI Proctoring QA",
        "exam_title": "01 · Full AI Proctoring (45s/Q · 2 Warnings)",
        "duration_minutes": 30,
        "negative_marking_units": 0,
        "instructions": (
            "Full AI proctoring active: front camera (YOLOX-Nano + snapshots), "
            "microphone (Silero VAD + Groq Whisper), 45s per-question timer, "
            "and auto-submit after 2 app-switch warnings (3rd leave ends exam)."
        ),
        "proctoring_config": {
            "camera_required": True,
            "snapshot_on_violation": True,
            "mic_required": True,
            "voice_transcription": True,
            "auto_submit_on_violation": True,
            "max_app_switches": 2,
            "question_seconds": 45,
        },
        "verify": "Device detected, Multiple humans, Voice, 45s/Q timer, 2 warnings + 3rd leave auto-end",
    },
    {
        "job_title": "02 · Fast 15s Per-Q Auto-Next QA",
        "exam_title": "02 · Fast Per-Q Timer (15s/Q · Auto-Next)",
        "duration_minutes": 15,
        "negative_marking_units": 0,
        "instructions": (
            "Fast 15-second per-question timer: wait 15s to verify automatic "
            "advance to the next question, or tap Skip / answer + Next early."
        ),
        "proctoring_config": {
            "camera_required": True,
            "snapshot_on_violation": True,
            "mic_required": True,
            "voice_transcription": True,
            "auto_submit_on_violation": True,
            "max_app_switches": 2,
            "question_seconds": 15,
        },
        "verify": "15s countdown auto-advances Q1..Q5 and auto-submits on last Q; Skip & Next work early",
    },
    {
        "job_title": "03 · Zero-Tolerance Proctoring QA",
        "exam_title": "03 · Zero-Tolerance (45s/Q · 0 Warnings)",
        "duration_minutes": 20,
        "negative_marking_units": 0,
        "instructions": (
            "Zero-tolerance mode: leaving the app, split-screen, or attempting a "
            "screenshot immediately auto-submits the exam on the first violation."
        ),
        "proctoring_config": {
            "camera_required": True,
            "snapshot_on_violation": True,
            "mic_required": True,
            "voice_transcription": True,
            "auto_submit_on_violation": True,
            "max_app_switches": 0,
            "question_seconds": 45,
        },
        "verify": "Immediate auto-submit on 1st app leave, split-screen, or screenshot attempt",
    },
    {
        "job_title": "04 · Strict 1-Warning QA",
        "exam_title": "04 · Strict 1-Warning Limit (45s/Q)",
        "duration_minutes": 20,
        "negative_marking_units": 0,
        "instructions": (
            "Strict 1-warning mode: first app leave shows a final warning dialog on "
            "return; second app leave automatically submits the exam."
        ),
        "proctoring_config": {
            "camera_required": True,
            "snapshot_on_violation": True,
            "mic_required": True,
            "voice_transcription": True,
            "auto_submit_on_violation": True,
            "max_app_switches": 1,
            "question_seconds": 45,
        },
        "verify": "1 warning dialog (Return to exam stays on exam), then auto-submit on 2nd leave",
    },
    {
        "job_title": "05 · Phone & Human Vision QA",
        "exam_title": "05 · Phone & Human Vision Only (45s/Q · No Mic)",
        "duration_minutes": 25,
        "negative_marking_units": 0,
        "instructions": (
            "Camera-only proctoring: hold up a phone or bring a 2nd person in frame "
            "to verify live Device detected & Multiple humans detected banners."
        ),
        "proctoring_config": {
            "camera_required": True,
            "snapshot_on_violation": True,
            "mic_required": False,
            "voice_transcription": False,
            "auto_submit_on_violation": False,
            "max_app_switches": 3,
            "question_seconds": 45,
        },
        "verify": "Live Device detected & Multiple humans detected alerts + snapshots (no mic prompt)",
    },
    {
        "job_title": "06 · Voice & Whisper Only QA",
        "exam_title": "06 · Voice & Whisper Only (45s/Q · No Camera)",
        "duration_minutes": 25,
        "negative_marking_units": 0,
        "instructions": (
            "Microphone-only proctoring: speak aloud for 3-5 seconds to test Silero "
            "VAD Voice detected alert and live Groq Whisper transcription."
        ),
        "proctoring_config": {
            "camera_required": False,
            "snapshot_on_violation": False,
            "mic_required": True,
            "voice_transcription": True,
            "auto_submit_on_violation": False,
            "max_app_switches": 3,
            "question_seconds": 45,
        },
        "verify": "Voice detected banner + Groq Whisper transcript in HR Integrity Verify (no camera)",
    },
    {
        "job_title": "07 · VAD Metadata Only QA",
        "exam_title": "07 · VAD Speech Log Only (45s/Q · No Whisper)",
        "duration_minutes": 20,
        "negative_marking_units": 0,
        "instructions": (
            "VAD metadata-only mode: speech is detected and logged as speechActivity "
            "without sending audio clips to Groq Whisper."
        ),
        "proctoring_config": {
            "camera_required": False,
            "snapshot_on_violation": False,
            "mic_required": True,
            "voice_transcription": False,
            "auto_submit_on_violation": False,
            "max_app_switches": 3,
            "question_seconds": 45,
        },
        "verify": "Silero VAD logs metadata-only speechActivity without Whisper transcript",
    },
    {
        "job_title": "08 · Log-Only + Negative Marking QA",
        "exam_title": "08 · Log-Only Full Sensors + Neg Mark (45s/Q)",
        "duration_minutes": 25,
        "negative_marking_units": 1,
        "instructions": (
            "Full sensors with log-only app switching (never auto-submits) and -1 "
            "negative marking per wrong answer (2 pts right, -1 pt wrong). AI flags "
            "never deduct marks."
        ),
        "proctoring_config": {
            "camera_required": True,
            "snapshot_on_violation": True,
            "mic_required": True,
            "voice_transcription": True,
            "auto_submit_on_violation": False,
            "max_app_switches": 5,
            "question_seconds": 45,
        },
        "verify": "Unlimited app-leave logging (no auto-end) + -1 wrong-answer penalty only",
    },
    {
        "job_title": "09 · Secure Window Baseline QA",
        "exam_title": "09 · Secure Window Baseline (30s/Q · No Sensors)",
        "duration_minutes": 20,
        "negative_marking_units": 0,
        "instructions": (
            "Baseline secure window: no camera or microphone prompts, 30s per question. "
            "Verifies FLAG_SECURE screenshot blocking and app-background logging."
        ),
        "proctoring_config": {
            "camera_required": False,
            "snapshot_on_violation": False,
            "mic_required": False,
            "voice_transcription": False,
            "auto_submit_on_violation": False,
            "max_app_switches": 3,
            "question_seconds": 30,
        },
        "verify": "Skips camera/mic preflight; 30s/Q timer + FLAG_SECURE + app-leave logging",
    },
    {
        "job_title": "10 · Full-Timer Untimed Per-Q QA",
        "exam_title": "10 · Full Exam Timer Only (No Per-Q Limit)",
        "duration_minutes": 30,
        "negative_marking_units": 0,
        "instructions": (
            "Per-question timer disabled (0s); full 30-minute exam timer with full "
            "camera + voice proctoring and Skip/Next navigation."
        ),
        "proctoring_config": {
            "camera_required": True,
            "snapshot_on_violation": True,
            "mic_required": True,
            "voice_transcription": True,
            "auto_submit_on_violation": True,
            "max_app_switches": 2,
            "question_seconds": 0,
        },
        "verify": "Per-question timer hidden; overall 30m timer + full AI proctoring active",
    },
]


def call(
    method,
    path,
    body=None,
    token=None,
    key=None,
    raw=None,
    content_type="application/json",
    extra_headers=None,
):
    headers = {"apikey": key or ANON}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if extra_headers:
        headers.update(extra_headers)
    data = (
        raw
        if raw is not None
        else (json.dumps(body).encode() if body is not None else None)
    )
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


def rpc(name, body, token=None, key=None):
    return call("POST", f"/rest/v1/rpc/{name}", body, token=token, key=key)


def must(condition, label, detail=None):
    if not condition:
        sys.exit(f"FAIL: {label}\n  {detail}")


def sign_in(email, password):
    code, body = call(
        "POST",
        "/auth/v1/token?grant_type=password",
        {"email": email, "password": password},
    )
    return code, (body or {}).get("access_token") if isinstance(body, dict) else None


def main():
    # 1. Create synthetic HR manager & company
    code, body = call(
        "POST",
        "/auth/v1/signup",
        {
            "email": HR_EMAIL,
            "password": HR_PASSWORD,
            "data": {"full_name": "Proctor QA Reviewer", "company_name": COMPANY_NAME},
        },
    )
    must(code == 200, "HR signup", body)
    code, hr_token = sign_in(HR_EMAIL, HR_PASSWORD)
    must(hr_token, "HR sign-in", code)
    code, org = rpc(
        "register_company",
        {"p_company_name": COMPANY_NAME, "p_full_name": "Proctor QA Reviewer"},
        hr_token,
    )
    must(code == 200 and org["organization_id"].startswith("org_"), "register_company", org)

    closes_at = time.strftime(
        "%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() + 7 * 86400)
    )
    student_password = None
    first_job_id = None

    # 2. Create 8 published jobs, applications, assessments & invitations
    for idx, spec in enumerate(EXAM_SPECS, start=1):
        job_id = f"job_qa_{RUN}_{idx:02d}"
        if first_job_id is None:
            first_job_id = job_id
        draft = {
            "title": spec["job_title"],
            "description": spec["instructions"],
            "category": "technical",
            "requirements": [
                {
                    "requirementId": "r1",
                    "label": "Android proctoring QA",
                    "rubric": "Synthetic QA rubric",
                    "type": "required",
                    "order": 1,
                }
            ],
            "form_fields": [],
            "instructions": "Synthetic QA job for cheating detection verification.",
            "application_deadline_utc": "2099-01-01T00:00:00Z",
        }
        code, saved = rpc(
            "change_recruitment_job",
            {
                "p_job_id": job_id,
                "p_action": "save",
                "p_expected_version": None,
                "p_request_id": f"req_qa_{RUN}_{idx:02d}_save",
                "p_draft": draft,
            },
            hr_token,
        )
        must(code == 200, f"save job {idx}", saved)

        code, pub = rpc(
            "change_recruitment_job",
            {
                "p_job_id": job_id,
                "p_action": "publish",
                "p_expected_version": saved["version"],
                "p_request_id": f"req_qa_{RUN}_{idx:02d}_pub",
            },
            hr_token,
        )
        must(code == 200 and pub["status"] == "published", f"publish job {idx}", pub)

        code, started = rpc(
            "submit_public_application",
            {
                "p_job_id": job_id,
                "p_full_name": "QA Student",
                "p_email": STUDENT_EMAIL,
                "p_phone": "+880 1700 000001",
                "p_form_responses": {},
                "p_consent": True,
            },
        )
        must(code == 200, f"submit application {idx}", started)
        app_id = started["application_id"]

        code, up = call(
            "POST",
            f"/storage/v1/object/cv-documents/{started['upload_path']}",
            raw=MIN_PDF,
            content_type="application/pdf",
        )
        must(code == 200, f"upload CV {idx}", up)

        code, fin = rpc(
            "finalize_public_application",
            {
                "p_application_id": app_id,
                "p_upload_path": started["upload_path"],
                "p_file_name": "qa_cv.pdf",
            },
        )
        must(code == 200 and fin["status"] == "submitted", f"finalize application {idx}", fin)

        # Local-only: backdate created_at >1h so >5 QA applications for the same email
        # do not trip the production 5-per-hour public submission rate limit.
        two_hours_ago = time.strftime(
            "%Y-%m-%dT%H:%M:%SZ", time.gmtime(time.time() - 7200)
        )
        code, aged = call(
            "PATCH",
            f"/rest/v1/applications?application_id=eq.{app_id}",
            body={"created_at": two_hours_ago},
            token=SERVICE,
            key=SERVICE,
            extra_headers={"Prefer": "return=minimal"},
        )
        must(code in (200, 204), f"backdate QA application {idx}", aged)

        code, applicants = rpc("list_job_applicants", {"p_job_id": job_id}, hr_token)
        must(code == 200 and len(applicants) == 1, f"list applicants {idx}", applicants)

        code, decided = rpc(
            "decide_application",
            {
                "p_application_id": app_id,
                "p_action": "shortlist",
                "p_expected_version": applicants[0]["version"],
                "p_note": "Shortlisted for proctoring QA.",
            },
            hr_token,
        )
        must(code == 200 and decided["status"] == "approved", f"shortlist {idx}", decided)

        code, exam = rpc(
            "create_assessment",
            {
                "p_job_id": job_id,
                "p_title": spec["exam_title"],
                "p_instructions": spec["instructions"],
                "p_duration_minutes": spec["duration_minutes"],
                "p_pass_percent": 60,
                "p_questions": BASE_QUESTIONS,
                "p_request_id": f"asm_qa_{RUN}_{idx:02d}",
                "p_opens_at": None,
                "p_closes_at": closes_at,
                "p_negative_marking_units": spec["negative_marking_units"],
                "p_proctoring_config": spec["proctoring_config"],
            },
            hr_token,
        )
        must(code == 200, f"create assessment {idx}", exam)

        code, invite = call(
            "POST",
            "/functions/v1/invite-candidates",
            {
                "application_ids": [app_id],
                "assessment_id": exam["assessment_id"],
                "closes_at": closes_at,
                "message": f"QA invitation for {spec['exam_title']}.",
            },
            token=hr_token,
        )
        must(
            code == 200 and invite["results"][0]["ok"],
            f"invite candidate {idx}",
            invite,
        )
        student_password = invite["results"][0].get("temporary_password")
        must(bool(student_password), f"temporary_password returned {idx}", invite)

    # 3. Local-only: set constant QA password and raise logins_allowed to 10
    code, found = rpc(
        "find_account_by_email",
        {"p_email": STUDENT_EMAIL},
        token=SERVICE,
        key=SERVICE,
    )
    must(code == 200 and found and found[0]["user_id"], "find_account_by_email", found)
    candidate_id = found[0]["user_id"]

    code, pwd_res = call(
        "PUT",
        f"/auth/v1/admin/users/{candidate_id}",
        body={"password": TEST_PASSWORD},
        token=SERVICE,
        key=SERVICE,
    )
    must(code == 200, "set constant QA student password", pwd_res)
    student_password = TEST_PASSWORD

    code, patched = call(
        "PATCH",
        f"/rest/v1/candidate_credentials?user_id=eq.{candidate_id}",
        body={"logins_allowed": 10},
        token=SERVICE,
        key=SERVICE,
        extra_headers={"Prefer": "return=minimal"},
    )
    must(code in (200, 204), "raise logins_allowed to 10", patched)

    # 4. End-to-end verification (student sign-in + 8 exams + HR proctoring RPC)
    code, student_token = sign_in(STUDENT_EMAIL, student_password)
    must(student_token, "student sign-in verification", code)

    code, reg = rpc("register_candidate_login", {}, student_token)
    must(code == 200 and reg["logins_allowed"] == 10, "register_candidate_login", reg)

    code, my_exams = rpc("list_my_exams", {}, student_token)
    must(
        code == 200
        and len(my_exams) == len(EXAM_SPECS)
        and all(e["attempt_id"] is None for e in my_exams),
        "list_my_exams returns all 8 unstarted exams",
        f"code={code}, count={len(my_exams) if isinstance(my_exams, list) else my_exams}",
    )

    code, summary = rpc("list_job_proctoring_summary", {"p_job_id": first_job_id}, hr_token)
    must(code == 200, "list_job_proctoring_summary", summary)

    # Reset verification login row so the user starts with 0 / 10 sign-ins used
    code, cleared = call(
        "DELETE",
        f"/rest/v1/candidate_logins?user_id=eq.{candidate_id}",
        token=SERVICE,
        key=SERVICE,
        extra_headers={"Prefer": "return=minimal"},
    )
    must(code in (200, 204), "reset verification candidate_logins", cleared)

    # 5. Print credentials and exam checklist
    print("=" * 72)
    print(f"LOCAL PROCTORING QA SEED COMPLETE ({len(EXAM_SPECS)}/{len(EXAM_SPECS)} exams verified)")
    print("=" * 72)
    print(f"Company          : {COMPANY_NAME}")
    print(f"Student Email    : {STUDENT_EMAIL}")
    print(f"Student Password : {student_password}   (10 sign-ins allowed, 0 used)")
    print(f"HR Email         : {HR_EMAIL}")
    print(f"HR Password      : {HR_PASSWORD}")
    print(f"Window Closes    : {closes_at}")
    print("-" * 72)
    for spec in EXAM_SPECS:
        cfg = spec["proctoring_config"]
        print(
            f"- {spec['exam_title']} ({spec['duration_minutes']}m, q={cfg['question_seconds']}s, neg=-{spec['negative_marking_units']})"
        )
        print(
            f"  cam={cfg['camera_required']} snap={cfg['snapshot_on_violation']} "
            f"mic={cfg['mic_required']} whisper={cfg['voice_transcription']} "
            f"autoEnd={cfg['auto_submit_on_violation']} maxLeave={cfg['max_app_switches']}"
        )
        print(f"  test: {spec['verify']}")
    print("=" * 72)


if __name__ == "__main__":
    main()
