#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

exec python3 -c '
import json
import os
import shutil
import subprocess
import sys

verify_script = sys.argv[1]

try:
    raw = sys.stdin.read()
    payload = json.loads(raw) if raw.strip() else {}
except Exception:
    print("{}")
    sys.exit(0)

if payload.get("error"):
    print("{}")
    sys.exit(0)

tool_call = payload.get("toolCall") or {}
args = tool_call.get("args") or {}

target_path = None
for key in ("Path", "path", "TargetFile", "file_path"):
    val = args.get(key)
    if isinstance(val, str) and val.strip():
        target_path = val.strip()
        break

if not target_path or not os.path.isfile(target_path):
    print("{}")
    sys.exit(0)

norm_path = os.path.abspath(target_path)
if "/.agents/" in norm_path or "/.godot/" in norm_path:
    print("{}")
    sys.exit(0)

_, ext = os.path.splitext(norm_path)
if ext.lower() not in (".gd", ".tscn", ".gdshader"):
    print("{}")
    sys.exit(0)

if not shutil.which("godot"):
    print("{}")
    sys.exit(0)

def find_project_root(start_dir: str):
    cur = os.path.abspath(start_dir)
    while True:
        if os.path.isfile(os.path.join(cur, "project.godot")):
            return cur
        parent = os.path.dirname(cur)
        if parent == cur:
            return None
        cur = parent

project_root = find_project_root(os.path.dirname(norm_path))
if not project_root:
    for ws in payload.get("workspacePaths") or []:
        if isinstance(ws, str) and os.path.isdir(ws):
            project_root = find_project_root(ws)
            if project_root:
                break

if not project_root:
    print("{}")
    sys.exit(0)

env = os.environ.copy()
env["SPF_PROJECT_ROOT"] = project_root

proc = subprocess.run(
    [verify_script, norm_path],
    capture_output=True,
    text=True,
    env=env,
    timeout=18,
)

if proc.returncode == 0:
    print("{}")
    sys.exit(0)

combined = "\n".join(part for part in (proc.stdout, proc.stderr) if part).splitlines()
err_lines = []
for line in combined:
    if any(tok in line for tok in ("SCRIPT ERROR:", "Parse Error:", "Compile Error:", "ERROR:", "VERIFY_FAIL", "at:")):
        err_lines.append(line)

if not err_lines:
    err_lines = combined[-20:]

summary = "\n".join(err_lines[:30])
msg = (
    f"Edit applied to {target_path}, BUT automated Godot 4.7 headless verification FAILED:\n"
    f"{summary}\n"
    "Fix these Godot errors before continuing."
)
print(json.dumps({"overwriteResult": msg}))
' "$SCRIPT_DIR/verify_project.sh"
