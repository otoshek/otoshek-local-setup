# Windows

The app is installed directly on Windows. One script does the work, one step at a time. It works from PowerShell and from Git Bash, and
finds newly installed programs by itself, so Claude Code doesn't need a restart. Follow "How to work" in SKILL.md, then run
the steps below in order:

```
powershell -NoProfile -ExecutionPolicy Bypass -File "<SKILL_DIR>\scripts\windows.ps1" <step> <arguments>
```

Every step can be run again. `STOPPED:` explains what is wrong. Fix that before going on, and don't replace a step with your own
commands. Run `install`, `login`, `certificates` and `packages` as **background** commands, because they wait for the user or take
minutes.

## 0. The open folder: `folder https://github.com/USER/REPO "<open folder>"`

Run this before you install anything. If it says `STOPPED`, don't move or delete anything. Ask the user to create a new empty folder,
named like their app (`REPO`), open it in Claude, and start the skill again there.

## 1. Tools: `install`

Tell the user before you run it:

> I'm going to install the tools your app needs. Windows will ask **"Do you want to allow this app to make changes to your device?"**
> Click **Yes**. If you don't see the question, look for a flashing icon in the taskbar.
> A blue window then shows the progress for 5 to 10 minutes. It closes by itself.

It installs only what is missing: Git, GitHub CLI, Python 3.13, Node.js, PostgreSQL, mkcert and VS Code. It ends with `install ok`.

If PostgreSQL was already on the computer, the blue window may ask for its password: the one the user chose when they installed it.

## 2. The app from GitHub: `access`, `login`, `clone`

`access https://github.com/USER/REPO` prints `access ok` or `NO ACCESS`. With `NO ACCESS`, run `login` in the background. It opens
GitHub in the browser and prints a one-time code within a few seconds. Read the code from its output and tell the user:

> 1. In the page that just opened, sign in with **the GitHub account you used on Otoshek**.
> 2. Enter this code: `XXXX-XXXX`
> 3. Click **Authorize**. I'll continue by myself.

Then run `access` again. If there is still no access, they signed in with another account: run `login` again.

`clone https://github.com/USER/REPO "<open folder>"` puts the app directly into the open folder. This folder is `<PROJECT>` in the
next steps.

## 3. Credentials: `detect <PROJECT>`, `credentials <PROJECT>`, `check <PROJECT>`

`detect` prints the version of the app and the address to open. `credentials` opens an empty file in Notepad. Use the message and the
rules of Step 3b in SKILL.md (save with **Ctrl+S**). When the user is done, `check` prints which names are present, never the values.

## 4. Certificate: `certificates <PROJECT>`

Tell the user before you run it:

> Windows will ask **"Do you want to install this certificate?"** It was made on your computer, for your local app only.
> Click **Yes**. The window may open behind the others.

It must end with `TRUSTED`. `NOT TRUSTED` means that the user clicked No: explain, and run it again.

Tell the user that you need nothing more from them for now.

## 5. Everything else

Run these one after the other: `database <PROJECT>`, `configure <PROJECT>`, `packages <PROJECT>`, `content <PROJECT>`, then
`stripe <PROJECT>` if there is a Stripe key, and `verify <PROJECT>`.

- `configure` must print `config ok`. It changes the same three files as Step 7 in SKILL.md. In `.vscode/launch.json` it adds
  `"windows"` sections, which are ignored on other systems.
- `packages` takes several minutes.
- For the output of `stripe`, see Step 9 in SKILL.md.
- `verify` starts the app, checks four addresses and stops it. All four must be `200`. If not, read `backend.log` and
  `frontend.log` in the project's `.git\otoshek` folder.

## 6. Hand over: `shortcut <PROJECT>`

Always run this, without asking. It creates **Start REPO** in the project folder. Then give the user the message of
Step 10b in SKILL.md. Don't open VS Code.
