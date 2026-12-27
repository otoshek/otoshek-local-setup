"""Point an Otoshek app to this computer: database, certificate paths and VS Code launch settings.

Run from the project folder. Needs PKG, DB_NAME, PG_PORT, CERT_FILE and KEY_FILE; DB_USER and DB_PASSWORD are optional.
"""
import json
import os
import re
import sys
from pathlib import Path

env, problems, windows = os.environ, [], os.name == "nt"
key_file, cert_file = (env[n].replace("\\", "/") for n in ("KEY_FILE", "CERT_FILE"))


def edit(path, change):
    path = Path(path)
    if not path.is_file():
        problems.append(f"{path}: file not found")
        return
    raw = path.read_bytes().decode("utf-8")
    path.write_bytes(change(path, raw).encode("utf-8"))


def database(path, text):
    start = text.find("DATABASES = {")
    end = text.find("\n}", start)
    if start < 0 or end < 0:
        problems.append(f"{path}: DATABASES not found")
        return text
    block = text[start:end]
    values = {"NAME": env["DB_NAME"], "USER": env.get("DB_USER", "postgres"), "PASSWORD": env.get("DB_PASSWORD", ""),
              "HOST": "localhost", "PORT": env["PG_PORT"]}
    for key, value in values.items():
        block, n = re.subn(rf"(['\"]{key}['\"]\s*:\s*)['\"][^'\"]*['\"]", lambda m: f"{m[1]}'{value}'", block, count=1)
        if n != 1:
            problems.append(f"{path}: {key} not found in DATABASES")
    return text[:start] + block + text[end:]


def certificates(path, text):
    text, keys = re.subn(r"(?:[A-Za-z]:)?/[^'\":]*localhost\+2-key\.pem", lambda m: key_file, text)
    text, certs = re.subn(r"(?:[A-Za-z]:)?/[^'\":]*localhost\+2\.pem", lambda m: cert_file, text)
    if not keys or not certs:
        problems.append(f"{path}: certificate paths not found")
    return text


def windows_launch(path, text):
    """Add "windows" sections, which VS Code uses only on Windows. The Mac and Linux settings stay as they are."""
    try:
        data = json.loads(text)
        configs = data["configurations"]
        backend = next(c for c in configs if c.get("module") == "daphne")
        frontend = next(c for c in configs if "npm" in c.get("command", ""))
    except (ValueError, KeyError, StopIteration):
        problems.append(f"{path}: Backend or Frontend configuration not found")
        return text
    # Twisted separates options with ":", so the one in "C:/" is escaped.
    key, cert = (p.replace(":", "\\:") for p in (key_file, cert_file))
    backend["windows"] = {
        "python": "${workspaceFolder}\\.venv\\Scripts\\python.exe",
        "args": ["-e", f"ssl:8000:interface=127.0.0.1:privateKey={key}:certKey={cert}", backend["args"][-1]],
        "env": {**backend.get("env", {}), "PYTHONUTF8": "1"},
    }
    # Windows blocks npm's PowerShell script by default. npm.cmd always works.
    frontend["windows"] = {"command": re.sub(r"\bnpm\b(?!\.cmd)", "npm.cmd", frontend["command"])}
    return json.dumps(data, indent=2) + "\n"


edit(f"{env['PKG']}/settings.py", database)
vite = next((f for f in ("frontend/vite.config.ts", "frontend/vite.config.js") if Path(f).is_file()), "frontend/vite.config.ts")
edit(vite, certificates)
launch = Path(".vscode/launch.json")
edit(launch, windows_launch if windows else certificates)
if launch.is_file() and "daphne" not in launch.read_text(encoding="utf-8"):
    problems.append(f"{launch}: does not start the backend with daphne")

local = Path("frontend/.env.local")
lines = local.read_text(encoding="utf-8") if local.is_file() else ""
if not re.search(r"^VITE_WEBSOCKET_URL_LOCAL=", lines, re.M):
    if lines and not lines.endswith("\n"):
        lines += "\n"
    local.write_text(lines + "VITE_WEBSOCKET_URL_LOCAL=wss://localhost:8000\n", encoding="utf-8")

print("\n".join(problems) or "config ok")
sys.exit(bool(problems))
