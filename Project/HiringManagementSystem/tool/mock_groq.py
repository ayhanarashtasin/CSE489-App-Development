"""Deterministic stand-in for the Groq chat-completions API (tests only).

The screen-application Edge Function is started with
GROQ_BASE_URL=http://host.docker.internal:9911/openai/v1 (see
supabase/functions/.env.test), so no CV text ever leaves the machine.

Behaviour per requirement label, mimicking a careful model:
  * label appears in the CV text -> "evidenced" with a verbatim excerpt
  * label contains FABRICATE      -> "evidenced" with an excerpt that is NOT in the CV
  * otherwise                      -> "notFound"
Control: POST /__fail {"count": n} makes the next n calls return HTTP 500.
         GET /__calls returns the request bodies received so far.
"""
import json
import re
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = 9911
state = {"calls": [], "fail": 0}


def excerpt_for(label: str, pages: list) -> tuple:
    needle = label.lower()
    for item in pages:
        text = item["text"]
        index = text.lower().find(needle)
        if index >= 0:
            start = max(text.rfind("\n", 0, index) + 1, index - 60)
            end = text.find("\n", index)
            end = len(text) if end < 0 else min(end, index + 120)
            return text[start:end].strip(), item["page"]
    return "", 0


def reply_for(user_content: dict) -> dict:
    pages = user_content["cv_pages"]
    findings = []
    for req in user_content["requirements"]:
        label = req["label"]
        if "FABRICATE" in label:
            findings.append({
                "requirementId": req["requirementId"], "status": "evidenced",
                "explanation": "Strong evidence.", "excerpt": "Led a team of fifty engineers at Imaginary Corp",
                "page": 1,
            })
            continue
        quote, page = excerpt_for(label, pages)
        if quote:
            findings.append({
                "requirementId": req["requirementId"], "status": "evidenced",
                "explanation": f"The CV shows {label} in use.", "excerpt": quote, "page": page,
            })
        else:
            findings.append({
                "requirementId": req["requirementId"], "status": "notFound",
                "explanation": "Not mentioned in the CV text.", "excerpt": "", "page": 0,
            })
    return {
        "profile": {
            "summary": "Mock summary.",
            "education": [{"institution": "Example University", "degree": "BSc", "field": "CSE", "endYear": 2025, "gpa": "3.6"}],
            "skills": ["SQL", "Python"],
            "experience": [{"title": "Intern", "organization": "Acme", "months": 3}],
            "projects": [{"name": "Sales Forecast", "summary": "Forecasting."}],
            "certifications": [], "languages": ["English"],
        },
        "requirements": findings,
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, *args):  # silence
        pass

    def _send(self, code, payload):
        data = json.dumps(payload).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/__calls":
            self._send(200, state["calls"])
        else:
            self._send(404, {})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or b"{}")
        if self.path == "/__fail":
            state["fail"] = int(body.get("count", 1))
            return self._send(200, {"ok": True})
        if self.path == "/__reset":
            state["calls"].clear()
            state["fail"] = 0
            return self._send(200, {"ok": True})
        if not self.path.endswith("/chat/completions"):
            return self._send(404, {})
        state["calls"].append(body)
        if state["fail"] > 0:
            state["fail"] -= 1
            return self._send(500, {"error": "mock failure"})
        user = json.loads(body["messages"][1]["content"])
        content = json.dumps(reply_for(user))
        self._send(200, {
            "choices": [{"message": {"role": "assistant", "content": content}}],
            "usage": {"total_tokens": 100},
        })


def start() -> HTTPServer:
    server = HTTPServer(("0.0.0.0", PORT), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return server


if __name__ == "__main__":
    start()
    print(f"mock Groq on :{PORT}")
    threading.Event().wait()
