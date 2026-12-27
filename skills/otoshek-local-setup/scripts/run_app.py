"""Start the local Otoshek app: both servers, a small window with a Stop button, and the browser.

The desktop shortcut runs this file from <project>/.git/otoshek/, next to app.json, which shortcut.py writes.
    run_app.py           start the app; if it is already running, only open the browser
    run_app.py --check   start it, test four addresses, stop it, print the results
Uses only Python's standard library.
"""
import json
import os
import re
import signal
import socket
import ssl
import subprocess
import sys
import threading
import time
import traceback
import urllib.error
import urllib.parse
import urllib.request
import webbrowser
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parent.parent
APP = json.loads((HERE / "app.json").read_text(encoding="utf-8"))
WINDOWS, MAC = os.name == "nt", sys.platform == "darwin"
BACKEND_LOG, FRONTEND_LOG = HERE / "backend.log", HERE / "frontend.log"
SKIP = {".git", ".venv", "venv", "node_modules", "frontend", "__pycache__", "staticfiles", "media"}

STARTING = "Starting your app. This can take a minute."
RUNNING = "Your app is running at\n{url}\n\nKeep this window open while you work."
BUSY = ("Another program is already using this app's address.\n\nIf another Otoshek app is running, or if VS Code or your "
        "AI assistant started this one, stop it there. Then try again.")
NO_DATABASE = "The app's database isn't running.\n\nRestart your computer and try again."
FAILED = "Your app couldn't start.\n\nTell your AI assistant:\n“My app doesn't start. Read the logs in .git/otoshek”"
BROKEN = ("Your app has an error since the last change to the code.\n\nIt continues by itself when the code is fixed. Tell your AI "
          "assistant:\n“My app has an error. Read .git/otoshek/backend.log”")


def in_use(port):
    for family, address in ((socket.AF_INET, "127.0.0.1"), (socket.AF_INET6, "::1")):
        try:
            with socket.socket(family) as s:
                s.settimeout(1)
                if s.connect_ex((address, port)) == 0:
                    return True
        except OSError:
            pass
    return False


def status(url):
    """The HTTP status of a page, or 0 if there is no answer."""
    try:
        with urllib.request.urlopen(url, timeout=20, context=ssl._create_unverified_context()) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code
    except OSError:
        return 0


def warm_up():
    """Load the page's styles and scripts once, so that the browser doesn't show an unstyled page on the first start."""
    try:
        context = ssl._create_unverified_context()
        with urllib.request.urlopen(APP["url"], timeout=20, context=context) as r:
            page = r.read().decode("utf-8", "replace")
        for path in re.findall(r"""<(?:script|link)[^>]+(?:src|href)=["']([^"']+)["']""", page)[:20]:
            address = urllib.parse.urljoin(APP["url"], path)
            if urllib.parse.urlsplit(address).hostname == "localhost":
                status(address)
    except (OSError, ValueError):
        pass


def only_one():
    """An open file handle, or None if this app was already started. The lock disappears with the program."""
    f = open(HERE / "app.lock", "a+")
    try:
        if WINDOWS:
            import msvcrt
            f.seek(0)
            msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
        else:
            import fcntl
            fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return f
    except OSError:
        return None


class Servers:
    def __init__(self):
        self.backend = self.frontend = None

    def _start(self, command, folder, log):
        env = {**os.environ, "PYTHONUNBUFFERED": "1", "PYTHONUTF8": "1", "DJANGO_SETTINGS_MODULE": f"{APP['package']}.settings"}
        env["PATH"] = os.pathsep.join([str(Path(APP["node"]).parent), env.get("PATH", "")])
        options = {"creationflags": subprocess.CREATE_NO_WINDOW} if WINDOWS else {"start_new_session": True}
        with open(log, "wb") as out:
            return subprocess.Popen(command, cwd=folder, env=env, stdin=subprocess.DEVNULL, stdout=out, stderr=out, **options)

    def start_backend(self):
        # Twisted separates options with ":", so the one in "C:/" is escaped.
        key, cert = (APP[n].replace("\\", "/").replace(":", "\\:") for n in ("key", "cert"))
        python = PROJECT / (".venv/Scripts/python.exe" if WINDOWS else ".venv/bin/python")
        self.backend = self._start([str(python), "-m", "daphne", "-e", f"ssl:8000:interface=127.0.0.1:privateKey={key}:certKey={cert}",
                                    f"{APP['package']}.asgi:application"], PROJECT, BACKEND_LOG)

    def start_frontend(self):
        self.frontend = self._start([APP["node"], "node_modules/vite/bin/vite.js"], PROJECT / "frontend", FRONTEND_LOG)

    def start(self):
        self.start_backend()
        self.start_frontend()

    @staticmethod
    def _stop(process):
        if not process or process.poll() is not None:
            return
        if WINDOWS:
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)], capture_output=True,
                           creationflags=subprocess.CREATE_NO_WINDOW)
        else:
            os.killpg(process.pid, signal.SIGTERM)
            try:
                process.wait(6)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
        process.wait(10)

    def restart_backend(self):
        self._stop(self.backend)
        for _ in range(50):
            if not in_use(8000):
                break
            time.sleep(0.2)
        self.start_backend()

    def stop(self):
        self._stop(self.backend)
        self._stop(self.frontend)

    def wait_ready(self, seconds, stopping=lambda: False):
        end = time.time() + seconds
        while time.time() < end and not stopping():
            if self.backend.poll() is not None or self.frontend.poll() is not None:
                return False
            if in_use(8000) and in_use(5173) and status(APP["url"]):
                return True
            time.sleep(0.5)
        return False


def code_state():
    """Changes whenever a Python file or the credentials file changes."""
    found = {}
    for folder, folders, files in os.walk(PROJECT):
        folders[:] = [d for d in folders if d not in SKIP and not d.startswith(".")]
        for name in files:
            if name.endswith(".py") or name == ".env.development":
                path = os.path.join(folder, name)
                try:
                    found[path] = os.stat(path).st_mtime_ns
                except OSError:
                    pass
    return found


# ---------------------------------------------------------------- windows: show(state, text), run() until the user stops
class MacWindow:
    """A native window drawn by window.js. It reads its text from a file."""

    def __init__(self):
        self.file, self.closed = HERE / "window.txt", False
        self.show("wait", STARTING)
        self.process = subprocess.Popen(["/usr/bin/osascript", "-l", "JavaScript", str(HERE / "window.js"), str(self.file),
                                         APP["name"], APP["url"], str(HERE / "app.png")],
                                        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def show(self, state, text):
        new = self.file.with_suffix(".new")
        new.write_text(f"{state}\n{text}", encoding="utf-8")
        os.replace(new, self.file)

    def run(self):
        self.process.wait()

    def close(self):
        if self.process.poll() is None:
            self.process.terminate()


class LinuxWindow:
    """GNOME's own dialogs. Each new text replaces the dialog."""

    def __init__(self):
        self.current, self.process, self.changed, self.closed = ("wait", STARTING), None, True, False

    def show(self, state, text):
        self.current, self.changed = (state, text), True

    def run(self):
        while not self.closed:
            self.changed, (state, text) = False, self.current
            command = ["zenity", "--title", APP["name"], "--width", "420", "--no-markup", "--text", text]
            if state == "run":
                command += ["--question", "--ok-label", "Open in browser", "--cancel-label", "Stop the app"]
            else:
                command += ["--info", "--ok-label", "Close" if state == "error" else "Stop the app"]
            self.process = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            while self.process.poll() is None and not self.changed and not self.closed:
                time.sleep(0.2)
            if self.process.poll() is None:
                self.process.terminate()
                self.process.wait()
            elif state == "run" and self.process.returncode == 0:
                webbrowser.open(APP["url"])
            elif not self.changed:
                return

    def close(self):
        self.closed = True


class WindowsWindow:
    def __init__(self):
        import ctypes
        import tkinter
        from tkinter import ttk
        try:
            ctypes.windll.shcore.SetProcessDpiAwareness(1)
            ctypes.windll.shell32.SetCurrentProcessExplicitAppUserModelID("otoshek.local." + APP["name"])
        except (AttributeError, OSError):
            pass
        self.root = tkinter.Tk()
        self.root.title(APP["name"])
        self.root.iconbitmap(str(HERE / "app.ico"))
        self.root.resizable(False, False)
        scale = self.root.winfo_fpixels("1i") / 96
        frame = ttk.Frame(self.root, padding=int(24 * scale))
        frame.pack()
        self.label = ttk.Label(frame, text=STARTING, font=("Segoe UI", 11), wraplength=int(380 * scale), width=46)
        self.label.pack(anchor="w")
        buttons = ttk.Frame(frame)
        buttons.pack(anchor="e", pady=(int(20 * scale), 0))
        self.open = ttk.Button(buttons, text="Open in browser", command=lambda: webbrowser.open(APP["url"]))
        self.stop = ttk.Button(buttons, text="Stop the app", command=self.root.destroy)
        self.stop.pack(side="right")
        self.next, self.closed = None, False
        self.root.after(200, self._update)

    def _update(self):
        if self.closed:
            self.root.destroy()
            return
        if self.next:
            (state, text), self.next = self.next, None
            self.label.configure(text=text)
            self.stop.configure(text="Close" if state == "error" else "Stop the app")
            if state == "run":
                self.open.pack(side="right", padx=(0, 8))
            else:
                self.open.pack_forget()
        self.root.after(200, self._update)

    def show(self, state, text):
        self.next = (state, text)

    def run(self):
        self.root.mainloop()

    def close(self):
        self.closed = True


def main():
    lock = only_one()
    if not lock:
        webbrowser.open(APP["url"])
        return
    window = (WindowsWindow if WINDOWS else MacWindow if MAC else LinuxWindow)()
    servers, stopping = Servers(), threading.Event()

    def work():
        try:
            watch()
        except Exception:
            traceback.print_exc()
            servers.stop()
            window.show("error", FAILED)

    def watch():
        if in_use(8000) or in_use(5173):
            return window.show("error", BUSY)
        if not in_use(int(APP["database_port"])):
            return window.show("error", NO_DATABASE)
        before = code_state()
        servers.start()
        if not servers.wait_ready(120, stopping.is_set):
            if not stopping.is_set():
                servers.stop()
                window.show("error", FAILED)
            return
        warm_up()
        window.show("run", RUNNING.format(url=APP["url"]))
        webbrowser.open(APP["url"])
        healthy = True
        while not stopping.wait(1):
            now = code_state()
            if now != before:
                # An AI assistant often changes several files in a row. Wait until it pauses.
                while not stopping.wait(1.5):
                    before, now = now, code_state()
                    if now == before:
                        break
                if stopping.is_set():
                    return
                servers.restart_backend()
                healthy = None
            if servers.frontend.poll() is not None and not stopping.wait(3):
                servers.start_frontend()
            if servers.backend.poll() is not None:
                works = False
            elif healthy is None and in_use(8000):
                works = status("https://localhost:8000/admin/login/") < 500  # Django reads the page files on the first visit
            else:
                works = healthy
            if works is not healthy:
                window.show(*(("run", RUNNING.format(url=APP["url"])) if works else ("problem", BROKEN)))
                healthy = works

    if not WINDOWS:
        for name in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
            signal.signal(name, lambda *_: window.close())
    thread = threading.Thread(target=work, daemon=True)
    thread.start()
    try:
        window.run()
    finally:
        stopping.set()
        thread.join(15)
        servers.stop()


def check():
    if in_use(8000) or in_use(5173):
        sys.exit("PORT 8000 OR 5173 IS BUSY: another app is running")
    servers, bad = Servers(), False
    servers.start()
    try:
        servers.wait_ready(120)
        for url in (APP["url"] + "/", APP["url"] + "/pricing", "https://localhost:8000/admin/login/", "https://localhost:8000/user/pricing"):
            code = status(url)
            bad |= code != 200
            print(code, url)
    finally:
        servers.stop()
    time.sleep(1)
    for port in (8000, 5173):
        print("port", port, "still busy" if in_use(port) else "free")
    sys.exit("NOT OK: read backend.log and frontend.log in .git/otoshek" if bad else 0)


if __name__ == "__main__":
    check() if "--check" in sys.argv else main()
