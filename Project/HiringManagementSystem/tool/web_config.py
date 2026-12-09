"""Writes web/config.js with the public Supabase URL and publishable key.

    python tool/web_config.py hosted   # from .env (SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY)
    python tool/web_config.py local    # from `supabase status` (local Docker stack)

Never writes secret keys.
"""
import json
import os
import subprocess
import sys

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
mode = sys.argv[1] if len(sys.argv) > 1 else "hosted"

if mode == "local":
    out = subprocess.run("npx.cmd --yes supabase@3.5.0 status -o json" if os.name == "nt"
                         else "npx --yes supabase@3.5.0 status -o json",
                         shell=True, capture_output=True, text=True, check=True, cwd=root).stdout
    info = json.loads(out)
    url, key = info["API_URL"], info["PUBLISHABLE_KEY"]
else:
    values = {}
    for line in open(os.path.join(root, ".env"), encoding="utf-8"):
        if "=" in line and not line.lstrip().startswith("#"):
            name, _, value = line.partition("=")
            values[name.strip()] = value.strip().strip('"').strip("'")
    url, key = values.get("SUPABASE_URL", ""), values.get("SUPABASE_PUBLISHABLE_KEY", "")

if not url or not key.startswith("sb_publishable_"):
    sys.exit("Need a project URL and a public sb_publishable_ key.")
with open(os.path.join(root, "web", "config.js"), "w", encoding="utf-8") as handle:
    handle.write("window.APP_CONFIG = " + json.dumps({"supabaseUrl": url, "publishableKey": key}, indent=2) + ";\n")
print(f"web/config.js written for {mode}: {url}")
