"""Create the shortcut that starts the app: "Start <app>" in the project folder.

Run from the project folder. Needs PKG, APP_URL, CERT_FILE, KEY_FILE and PG_PORT. Safe to run again.
    shortcut.py --files   only write .git/otoshek, so that run_app.py --check works
The shortcut contains the full path of the project, so the user can move or copy it anywhere. The project folder itself must stay.
"""
import json
import os
import plistlib
import re
import shlex
import shutil
import subprocess
import sys
from pathlib import Path

SOURCE, PROJECT = Path(__file__).resolve().parent, Path.cwd()
HOME = PROJECT / ".git" / "otoshek"
WINDOWS, MAC = os.name == "nt", sys.platform == "darwin"

remote = subprocess.run(["git", "remote", "get-url", "origin"], capture_output=True, text=True).stdout.strip()
name = re.sub(r"\.git$", "", re.split(r"[/:\\]", remote.rstrip("/"))[-1]) or PROJECT.name
name = re.sub(r"[^\w .-]", "-", name)

HOME.mkdir(exist_ok=True)
for f in ("run_app.py", "window.js"):
    shutil.copyfile(SOURCE / f, HOME / f)
for f in ("app.png", "app.ico", "app.icns"):
    shutil.copyfile(SOURCE.parent / "assets" / f, HOME / f)
node = shutil.which("node")
if not node:
    sys.exit("node not found")
(HOME / "app.json").write_text(json.dumps({
    "name": name, "url": os.environ["APP_URL"], "package": os.environ["PKG"], "cert": os.environ["CERT_FILE"],
    "key": os.environ["KEY_FILE"], "database_port": os.environ["PG_PORT"], "node": node}, indent=2), encoding="utf-8")
if "--files" in sys.argv:
    sys.exit(0)

title, runner = f"Start {name}", HOME / "run_app.py"


def ignore(filename):
    exclude = PROJECT / ".git" / "info" / "exclude"
    exclude.parent.mkdir(exist_ok=True)
    lines = exclude.read_text(encoding="utf-8").splitlines() if exclude.is_file() else []
    if f"/{filename}" not in lines:
        exclude.write_text("\n".join([*lines, f"/{filename}", ""]), encoding="utf-8")


def free(folder, suffix, ours):
    """The path for the shortcut. A file with the same name that isn't this app's shortcut is never replaced."""
    for n in range(1, 50):
        path = folder / f"{title}{'' if n == 1 else f' {n}'}{suffix}"
        if not path.exists() or ours(path):
            return path
    sys.exit("no free name for the shortcut")


def mac_app(folder):
    marker = "Contents/Resources/project.txt"
    app = free(folder, ".app", lambda p: (p / marker).is_file() and (p / marker).read_text(encoding="utf-8") == str(PROJECT))
    if app.exists():
        shutil.rmtree(app)
    (app / "Contents/MacOS").mkdir(parents=True)
    (app / "Contents/Resources").mkdir()
    (app / marker).write_text(str(PROJECT), encoding="utf-8")
    shutil.copyfile(HOME / "app.icns", app / "Contents/Resources/app.icns")
    ident = re.sub(r"[^A-Za-z0-9-]", "-", name)
    (app / "Contents/Info.plist").write_bytes(plistlib.dumps({
        "CFBundleName": title, "CFBundleDisplayName": title, "CFBundleIdentifier": f"com.otoshek.local.{ident}",
        "CFBundleExecutable": "start", "CFBundleIconFile": "app", "CFBundlePackageType": "APPL", "CFBundleVersion": "1",
        "LSUIElement": True,
        # Without these, Apple Silicon Macs run a script like "start" as an Intel program, or ask to install Rosetta.
        "LSArchitecturePriority": ["arm64", "x86_64"], "LSRequiresNativeExecution": True}))
    # The app ends at once and leaves run_app.py running, so that a second click starts it again and opens the browser.
    start = app / "Contents/MacOS/start"
    python, script, log = (shlex.quote(str(p)) for p in (PROJECT / ".venv/bin/python", runner, HOME / "run.log"))
    message = shlex.quote('display alert "The project folder of this app was not found." message "If you moved or renamed it, move it back."')
    start.write_text(f"#!/bin/bash\n[ -f {script} ] || {{ osascript -e {message}; exit; }}\nnohup {python} {script} >{log} 2>&1 </dev/null &\n", encoding="utf-8")
    start.chmod(0o755)
    # Without a signature, macOS asks for access to the Desktop or Documents folder every time.
    subprocess.run(["codesign", "--force", "--sign", "-", str(app)], capture_output=True)
    return app


def windows_link(folder):
    script = """
$ErrorActionPreference = 'Stop'
$l = (New-Object -ComObject WScript.Shell).CreateShortcut($env:LINK)
if ($env:MODE -eq 'read') { $l.Arguments; exit }
$l.TargetPath = $env:TARGET; $l.Arguments = $env:ARGUMENTS; $l.WorkingDirectory = $env:FOLDER; $l.IconLocation = $env:ICON
$l.Description = 'Start the app and open it in the browser'; $l.Save()
"""
    arguments = f'"{runner}"'

    def powershell(link, mode):
        env = {**os.environ, "LINK": str(link), "MODE": mode, "TARGET": str(PROJECT / ".venv/Scripts/pythonw.exe"),
               "ARGUMENTS": arguments, "FOLDER": str(PROJECT), "ICON": f"{HOME / 'app.ico'},0"}
        r = subprocess.run(["powershell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", script], env=env,
                           capture_output=True, text=True, encoding="oem", errors="replace")
        if r.returncode:
            sys.exit(f"shortcut failed: {r.stderr.strip()[-400:]}")
        return r.stdout.strip()

    link = free(folder, ".lnk", lambda p: powershell(p, "read").lower() == arguments.lower())
    powershell(link, "write")
    return link


OPENER = """import pathlib, subprocess, sys
here = pathlib.Path(__file__).parent
lines = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8").splitlines()
project = lines[1] if len(lines) > 1 else ""
# Only start projects that the setup added on this computer, never a path from a file that someone sent.
known = project in (here / "projects.txt").read_text(encoding="utf-8").splitlines()
python, runner = pathlib.Path(project, ".venv/bin/python"), pathlib.Path(project, ".git/otoshek/run_app.py")
if known and python.exists() and runner.exists():
    subprocess.Popen([str(python), str(runner)], start_new_session=True)
else:
    text = "The project folder of this app was not found. If you moved or renamed it, move it back:\\n\\n" + project
    subprocess.run(["zenity", "--error", "--no-markup", "--title=Otoshek", "--width=420", "--text=" + text])
"""


def linux_file(folder):
    """Ubuntu opens a normal shortcut (.desktop) inside a folder as text, so this is a small file of our own type."""
    data = Path.home() / ".local/share"
    base = data / "otoshek"
    for d in (base, data / "applications", data / "mime/packages", data / "icons/hicolor/256x256/mimetypes"):
        d.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(HOME / "app.png", base / "app.png")
    shutil.copyfile(HOME / "app.png", data / "icons/hicolor/256x256/mimetypes/application-x-otoshek-app.png")
    (base / "open.py").write_text(OPENER, encoding="utf-8")
    projects = base / "projects.txt"
    known = projects.read_text(encoding="utf-8").splitlines() if projects.exists() else []
    if str(PROJECT) not in known:
        projects.write_text("\n".join(known + [str(PROJECT)]) + "\n", encoding="utf-8")
    (data / "mime/packages/otoshek.xml").write_text(
        '<?xml version="1.0"?>\n<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">\n'
        '<mime-type type="application/x-otoshek-app"><comment>Otoshek app</comment>'
        '<generic-icon name="application-x-otoshek-app"/>'  # otherwise a copied shortcut shows a blank page
        '<magic priority="90"><match type="string" offset="0" value="[Otoshek app]"/></magic></mime-type>\n</mime-info>\n',
        encoding="utf-8")
    (data / "applications/otoshek-open.desktop").write_text(
        f'[Desktop Entry]\nType=Application\nName=Otoshek app\nExec=/usr/bin/python3 "{base / "open.py"}" %f\n'
        f"Icon={base / 'app.png'}\nMimeType=application/x-otoshek-app;\nNoDisplay=true\nTerminal=false\n"
        "StartupWMClass=zenity\n", encoding="utf-8")  # the small window gets the app's icon in the dock
    subprocess.run(["update-mime-database", str(data / "mime")], check=True)
    subprocess.run(["update-desktop-database", str(data / "applications")], check=True)
    text = f"[Otoshek app]\n{PROJECT}\n"
    file = free(folder, "", lambda p: p.is_file() and p.read_text(encoding="utf-8", errors="replace") == text)
    file.write_text(text, encoding="utf-8")
    subprocess.run(["gio", "set", "-t", "string", str(file), "metadata::custom-icon", (base / "app.png").as_uri()], capture_output=True)
    return file


ignore(".claude/settings.local.json")  # Claude's settings for this computer
made = (windows_link if WINDOWS else mac_app if MAC else linux_file)(PROJECT)
ignore(made.name)
print("shortcut:", made)
