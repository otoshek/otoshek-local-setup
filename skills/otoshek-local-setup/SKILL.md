---
name: otoshek-local-setup
description: >
  Set up a complete local development environment for an app deployed with Otoshek.
  Downloads the app from GitHub into the open folder, installs what is missing (GitHub CLI, mkcert, PostgreSQL,
  Python 3.13, Node.js, VS Code), configures HTTPS certificates, the database, credentials and Stripe data, checks that
  the app works, and adds a shortcut to the project folder that starts it with a double-click. Handles Django 5.2 and 6.1, with React
  pages or Django pages.
  Use when (1) setting up a computer to work on an Otoshek app, (2) the user says "set up my local
  environment" or "local setup", (3) the user wants to run their deployed Otoshek app locally.
  Skips whatever is already installed. Works on macOS, Windows and Ubuntu.
  Expects a GitHub repo URL as argument, e.g. "/otoshek-local-setup https://github.com/user/repo".
---

# Otoshek Local Setup

Get the user's deployed Otoshek app running on their own computer.

```
/otoshek-local-setup https://github.com/USER/REPO
```

The app goes **directly into the folder that is open**, so that the user can keep working in the same place afterwards. If
no URL was given, or it is still the example with `YOUR_USERNAME`, ask for it. The user finds it on their Otoshek dashboard: click
**Local Dev Setup** in the project, then **Copy** next to **Repository URL**.

## How to work

- **The user is probably not technical.** Say what you are doing in one plain sentence per step. When they must
  act, give numbered steps and wait. Don't show them command output unless something failed.
- **Order matters.** Everything that needs the user (Steps 1-4) comes first, so they can walk away after that.
- **Detect, don't assume.** Otoshek apps come in four versions, and Step 3 detects which one this is:

  | | React pages | Django pages |
  |---|---|---|
  | **Django 5.2** | open `https://localhost:5173` | open `https://localhost:8000` |
  | **Django 6.1** | open `https://localhost:5173` | open `https://localhost:8000` |

  The steps are the same for all four. Only the address changes, and PostgreSQL 15 or newer covers both Django versions.
- **Never handle secrets in the chat.** Don't ask the user to paste keys to you, don't read `.env.development`
  aloud, and don't print its values. The checks below only print variable names.
- **No terminal work for the user.** Run everything yourself. The only exception is a command that needs their password,
  because you can't answer password prompts: Step 1. Give it alone, on **one line**, in a code block marked `bash`. The
  Claude app then shows a small **▷** button on it. After that, the user must click **Type in terminal**: until then, the
  cursor stays in the chat, and they could type their password there by mistake. Always warn them about that.
- **Don't open VS Code** or any other developer tool in front of the user. It is installed for later.
- **Safe to run again.** Every step checks what already exists. Never drop or alter an existing database.

### State between commands

Each Bash call starts a fresh shell: `cd`, `PATH` and variables are lost. Step 3 therefore saves the settings to
`<PROJECT_ROOT>/.git/otoshek-setup.env` (never committed, contains no secrets). From then on, start **every**
command with this line, written with the real absolute path:

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
```

It sets `PATH`, `PROJECT_ROOT`, `PKG`, `APP_URL`, `CERT_FILE`, `KEY_FILE` and later `PG_PORT` and `DB_NAME`, and moves
into the project. Being in the project folder is required: the app loads `.env.development` from the current folder.

### Which computer

- **Windows:** read [references/windows.md](references/windows.md) now and follow it **instead of** the steps below. The app is
  installed directly on Windows. Never suggest WSL, Ubuntu or a virtual machine.
- **Linux** (`uname -s` prints `Linux`): read [references/linux.md](references/linux.md) now. One script replaces Step 1, and Step 6 has
  its own command. Every other step works as written, with `BREW=/usr`.
- **Mac** (`uname -s` prints `Darwin`): follow the steps as written.

`<SKILL_DIR>` below is the folder that contains this file. `<PROJECT_ROOT>` is the absolute path of the open folder.

**Check the folder first**, before you install anything (Mac and Linux):

```bash
cd "<PROJECT_ROOT>" && bash "<SKILL_DIR>/scripts/get_app.sh" check https://github.com/USER/REPO
```

If it says `STOPPED`, don't move or delete anything. Ask the user to create a new empty folder, named like their app (`REPO`),
open it in Claude, and start the skill again there.

---

## Step 1: The password step (Mac)

```bash
bash "<SKILL_DIR>/scripts/mac-setup.sh" --check
```

`ready` also prints `BREW`: remember this path and go to Step 2. With `setup needed`, copy the script to a short path:

```bash
cp "<SKILL_DIR>/scripts/mac-setup.sh" ~/otoshek-setup.sh
```

Then write this to the user, with the command as its own code block marked `bash`:

> Your Mac needs two things that I can't install without your password: a tool that installs the other programs, and a
> certificate for your local app.
> 1. Click the small **▷** button on this command:
>
> ```bash
> bash ~/otoshek-setup.sh
> ```
>
> 2. Click **Type in terminal**, just below the command.
> 3. In the terminal that opens, type the password you use to log in to your Mac, and press Enter. Nothing appears while
>    you type. That's normal.
> 4. It can take 10 minutes. Near the end, your Mac may ask for the same password again in one or two separate windows. That's
>    for the certificate, so enter it there too.
> 5. When the terminal says **Done**, tell me here.
>
> **Type your password only in the terminal, never here in the chat.**
>
> If you don't see the ▷ button, copy the command, open the **Terminal** app, paste it and press Enter.

Then run the check again. If the script stopped, read the terminal panel if you have a tool for it. Otherwise ask for the last
lines. Remove `~/otoshek-setup.sh` at the end.

## Step 2: Get the app from GitHub

The repository is private. What matters is whether this computer can read **this repository**, not whether some
GitHub account is connected: `ssh -T git@github.com` can succeed with the wrong account.

If `git --version` fails, run `$BREW/bin/brew install git`.

**2a. Try the access that already exists.** Test the HTTPS form first:

```bash
GIT_TERMINAL_PROMPT=0 git ls-remote https://github.com/USER/REPO HEAD
```

If that fails, test SSH. Try `git@github.com:USER/REPO.git`, then the same with each GitHub alias listed in
`~/.ssh/config` (for example `git@github.com-work:USER/REPO.git`):

```bash
GIT_SSH_COMMAND="ssh -o BatchMode=yes -o StrictHostKeyChecking=accept-new" git ls-remote git@github.com:USER/REPO.git HEAD
```

The first address that prints a commit is `CLONE_URL`. Go to 2c.

**2b. If none works, connect GitHub in the browser.** This is the normal path on a new computer. No SSH key is needed.

```bash
export PATH="<BREW>/bin:$PATH"; command -v gh >/dev/null || brew install gh 2>&1 | tail -3
```

Start the sign-in as a **background** command, because it waits for the user:

```bash
export PATH="<BREW>/bin:$PATH"; gh auth login --hostname github.com --git-protocol https --web --scopes workflow </dev/null
```

Read its output after a few seconds. It shows a one-time code. **Don't open the page yourself**: it would cover the code before
the user can copy it. Tell the user, with the code in its own code block so that it has a copy button:

> 1. Copy this code:
>
>    ```
>    XXXX-XXXX
>    ```
>
> 2. Open https://github.com/login/device and sign in with **the GitHub account you used on Otoshek**. If you are asked where
>    links should open, choose your browser.
> 3. Paste the code, click **Continue**, then **Authorize**. I'll continue by myself.

When the command finishes, run `gh auth setup-git --hostname github.com` and repeat the HTTPS test from 2a. If the
repository is still not found, the user signed in with another account: show `gh auth status` and run 2b again.

**2c. Download it into the open folder.** If the app is already there, this changes nothing.

```bash
cd "<PROJECT_ROOT>" && bash "<SKILL_DIR>/scripts/get_app.sh" "<CLONE_URL>"
```

**2d. Make sure commits will work.** If `git -C "<PROJECT_ROOT>" config user.email` prints nothing, set an identity for
this project only. With `gh` signed in:

```bash
cd "<PROJECT_ROOT>" && export PATH="<BREW>/bin:$PATH" \
  && git config user.name "$(gh api user -q '.name // .login')" \
  && git config user.email "$(gh api user -q '"\(.id)+\(.login)@users.noreply.github.com"')"
```

## Step 3: Detect the app and add its credentials

**3a. Detect and save the settings.** Replace the first two values:

```bash
PROJECT_ROOT="<PROJECT_ROOT>"; BREW="<BREW>"
cd "$PROJECT_ROOT" || exit 1
PKG=$(sed -nE "s/.*['\"]([A-Za-z0-9_]+)\.settings['\"].*/\1/p" manage.py | head -1)
APP_URL=$(sed -nE "s/^FRONTEND_URL *= *['\"]([^'\"]+)['\"].*/\1/p" "$PKG/settings.py" | head -1)
[ -n "$APP_URL" ] || APP_URL=https://localhost:5173
KEEP=$(grep " DB_NAME=" .git/otoshek-setup.env 2>/dev/null | tail -1)  # database from an earlier run
cat > .git/otoshek-setup.env <<EOF
export PROJECT_ROOT="$PROJECT_ROOT"
export BREW="$BREW"
export PKG="$PKG"
export APP_URL="$APP_URL"
export CERT_FILE="$HOME/certs/localhost+2.pem"
export KEY_FILE="$HOME/certs/localhost+2-key.pem"
export PATH="$BREW/bin:\$PATH:/Applications/Visual Studio Code.app/Contents/Resources/app/bin"
cd "\$PROJECT_ROOT"
EOF
[ "$(uname -s)" != Linux ] || cat "<SKILL_DIR>/scripts/linux-env.sh" >> .git/otoshek-setup.env
[ -z "$KEEP" ] || echo "$KEEP" >> .git/otoshek-setup.env
echo "project package: $PKG"; echo "open the app at: $APP_URL"
grep -iE '^django==' requirements.txt
grep -q django_vite "$PKG/settings.py" && echo "pages: Django" || echo "pages: React"
```

`APP_URL` is the only address to give the user. It is `https://localhost:8000` with Django pages and
`https://localhost:5173` with React pages. Both kinds of app run both servers.

**3b. Credentials.** On the Otoshek dashboard, **Local Dev Setup** in the user's project has a block called
`.env.development` with everything needed. The project's deployment page has the same button, called **View Local Dev Setup**.
The user may have saved the credentials to a file already.

Create the file if it doesn't exist, and open it in a text editor:

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
git check-ignore -q .env.development || echo ".env.development" >> .gitignore
[ -f .env.development ] || (umask 077; echo "# Paste your Otoshek credentials below this line, then save" > .env.development)
open -e .env.development
```

> I opened an empty file for your credentials. Please:
> 1. On your Otoshek dashboard, click **Local Dev Setup** in your project. Under **Local environment variables**, click **Copy** next
>    to `.env.development`. If you saved the credentials to a file when you deployed, you can copy everything from there instead.
> 2. Paste it into the file I opened, and save with **Cmd+S** (**Ctrl+S** on Windows and Linux).
> 3. Tell me when it's done. Don't paste the keys here in the chat.

Then check it. This prints names only:

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
for n in GOOGLE_CLIENT_ID GOOGLE_CLIENT_SECRET DEFAULT_FROM_EMAIL MAILJET_API_URL MJ_APIKEY_PUBLIC MJ_APIKEY_PRIVATE STRIPE_SECRET_KEY \
  STRIPE_STARTER_MONTHLY_PRICE_ID STRIPE_STARTER_YEARLY_PRICE_ID STRIPE_STANDARD_MONTHLY_PRICE_ID \
  STRIPE_STANDARD_YEARLY_PRICE_ID STRIPE_PREMIUM_MONTHLY_PRICE_ID STRIPE_PREMIUM_YEARLY_PRICE_ID; do
  v=$(sed -nE "s/^$n=[\"']?([^\"']*)[\"']?[[:space:]]*$/\1/p" .env.development | tail -1)
  case "$v" in ""|loading...|not-configured|error-fetching|your-*) echo "MISSING $n";; *) echo "ok      $n";; esac
done
grep -qE "^STRIPE_SECRET_KEY=[\"']?sk_live_" .env.development && echo "STOP: this is a live Stripe key"
sed -i.bak -E "s#^FRONTEND_URL=.*#FRONTEND_URL=\"$APP_URL\"#" .env.development && rm -f .env.development.bak
```

If something is missing, name it and ask the user to add it. They can continue without it, but say what won't work:
Google sign-in, emails, or the pricing page. Never continue with a live Stripe key: ask for the sandbox key, which starts
with `sk_test_`.

## Step 4: HTTPS certificates

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
command -v mkcert >/dev/null || brew install mkcert 2>&1 | tail -3
if [ ! -f "$CERT_FILE" ] || [ ! -f "$KEY_FILE" ] || ! openssl x509 -checkend 604800 -noout -in "$CERT_FILE" >/dev/null; then
  mkdir -p "$HOME/certs" && (cd "$HOME/certs" && mkcert -cert-file "$CERT_FILE" -key-file "$KEY_FILE" localhost 127.0.0.1 ::1 2>&1 | tail -3)
fi
[ "$(uname -s)" = Darwin ] || trust_in_browsers
if [ "$(uname -s)" = Darwin ]; then security verify-cert -c "$CERT_FILE"; else openssl verify -CApath /etc/ssl/certs "$CERT_FILE"; fi >/dev/null 2>&1 \
  && echo TRUSTED || echo "NOT TRUSTED"
```

If it says `NOT TRUSTED`, repeat the password step: Step 1, or the script in the Linux reference. Then run the block again.

Tell the user that you need nothing more from them for now, and that the rest takes several minutes.

## Step 5: Tools

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
command -v python3.13 >/dev/null || brew install python@3.13 2>&1 | tail -3
node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit((a==20&&b>=19)||(a==22&&b>=12)||a>22?0:1)' 2>/dev/null \
  || brew install node 2>&1 | tail -3
command -v code >/dev/null || brew install --cask visual-studio-code 2>&1 | tail -3
code --install-extension ms-python.python --install-extension ms-python.debugpy 2>&1 | tail -2
python3.13 --version; node --version; code --version | head -1
```

- Node must be 20.19+, 22.12+ or newer. If the version printed is still too old, another Node (often nvm) comes first on
  the path: ask the user before changing it.
- If the user already uses another editor and doesn't want VS Code, skip it. The app doesn't need it.

## Step 6: PostgreSQL (Mac)

On Linux, use the command in the reference file instead.

Use version **15 or newer**. Django 6.1 refuses version 14. A computer can have several versions at once, each on its own
port, so find a suitable server and use **its** port.

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
for v in 18 17 16 15; do
  [ -x "$BREW/opt/postgresql@$v/bin/psql" ] || continue
  echo "found $v, port: $(sed -n 4p "$BREW/var/postgresql@$v/postmaster.pid" 2>/dev/null || echo 'not running')"
done
lsof -nP -iTCP:5432 -sTCP:LISTEN >/dev/null 2>&1 && echo "5432: in use" || echo "5432: free"
```

- **Found and running:** use the newest one, with the port shown.
- **Found, not running:** start it with `brew services start postgresql@<V>`.
- **None found:** `brew install postgresql@17 2>&1 | tail -3`, then start it. If 5432 is in use by an older version, leave
  that one alone and give the new server another port **before** starting it:
  ```bash
  . "<PROJECT_ROOT>/.git/otoshek-setup.env"; echo "port = 5433" >> "$BREW/var/postgresql@17/postgresql.conf"
  ```

Create the database, with the version and port you chose:

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
PG_BIN="$BREW/opt/postgresql@<V>/bin"; PG_PORT=<PORT>; export PATH="$PG_BIN:$PATH" PGHOST=localhost PGPORT="$PG_PORT"
for i in 1 2 3 4 5 6 7 8 9 10; do pg_isready -q && break; sleep 1; done; pg_isready || exit 1
psql -d postgres -tAc "SELECT 1 FROM pg_roles WHERE rolname='postgres'" | grep -q 1 || createuser -s postgres
BASE="local_$PKG"; DB_NAME="$BASE"; i=1
while psql -U postgres -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'" | grep -q 1; do i=$((i+1)); DB_NAME="${BASE}_$i"; done
createdb -U postgres -O postgres "$DB_NAME" && cat >> .git/otoshek-setup.env <<EOF
export PATH="$PG_BIN:\$PATH" PG_PORT="$PG_PORT" DB_NAME="$DB_NAME"
EOF
echo "database: $DB_NAME on port $PG_PORT"
```

If `otoshek-setup.env` already has a `DB_NAME` from an earlier run, keep that database and skip this block.

## Step 7: Point the app to this computer

Three files contain settings for the local computer: the database in `<PKG>/settings.py`, and the certificate paths in
`frontend/vite.config.ts` and `.vscode/launch.json` (apps ship with paths from another computer). They are in the same
place in all four versions of the app. Production doesn't use these values, so they are safe to commit.

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
python3.13 "<SKILL_DIR>/scripts/configure.py" && git diff --stat
```

If it reports a problem, the app is older or was modified. Read the file it names and make the same change by hand:
`DATABASES` must use `DB_NAME`, `localhost`, `PG_PORT`, and user `postgres` with an empty password (on Linux: user and
password `otoshek`), and every certificate path must be
`KEY_FILE` or `CERT_FILE`. If `launch.json` is missing, or doesn't start the backend with `daphne` (other commands don't
support the chat assistant's WebSocket), replace it with this version and the real values:

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "Backend",
      "type": "debugpy",
      "request": "launch",
      "python": "${workspaceFolder}/.venv/bin/python",
      "module": "daphne",
      "args": ["-e", "ssl:8000:privateKey=KEY_FILE:certKey=CERT_FILE", "PKG.asgi:application"],
      "django": true,
      "justMyCode": true,
      "env": { "PYTHONUNBUFFERED": "1", "DJANGO_SETTINGS_MODULE": "PKG.settings" },
      "cwd": "${workspaceFolder}",
      "console": "integratedTerminal"
    },
    {
      "name": "Frontend",
      "type": "node-terminal",
      "request": "launch",
      "command": "npm run dev",
      "cwd": "${workspaceFolder}/frontend"
    }
  ],
  "compounds": [
    { "name": "Backend + Frontend", "configurations": ["Backend", "Frontend"], "stopAll": true }
  ]
}
```

The script also adds the chat assistant's local address to `frontend/.env.local`.

## Step 8: Install the app

`psycopg2` is compiled during the install and needs PostgreSQL's `pg_config`, which Step 6 put on the path.

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
command -v pg_config || exit 1
[ -x .venv/bin/python ] || python3.13 -m venv .venv
.venv/bin/pip install -r requirements.txt > .git/otoshek-pip.log 2>&1; echo "python packages: exit $?"; grep -iE "^error|Error:" .git/otoshek-pip.log | head -5
```

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
cd frontend && npm ci 2>&1 | tail -5
```

If there is no `package-lock.json`, use `npm install`. These two commands can run at the same time.

## Step 9: Database content

**Tables and admin user:**

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
.venv/bin/python manage.py migrate 2>&1 | tail -3
.venv/bin/python "<SKILL_DIR>/scripts/seed.py" admin 2>&1 | tail -1
```

**Stripe.** Skip if `STRIPE_SECRET_KEY` is missing. The key is read from `.env.development`; never write it in a command.

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
.venv/bin/python "<SKILL_DIR>/scripts/seed.py" stripe 2>&1 | tail -25
```

- `(no results)` for customers, payment methods or subscriptions is normal on a new account.
- `MISS` means the price IDs and the secret key come from different Stripe accounts. The pricing page will be empty until
  both come from the same deployment.
- `OLD` means the price is archived in Stripe, usually because a newer deployment replaced the plans. The pricing page then
  shows sample plans with "Plan not available". Ask the user to copy the `.env.development` block again from **Local Dev
  Setup** on their Otoshek dashboard, paste it over the old one in the file, and save. Restore the local values that the setup
  changed in that file, then run this step again.

## Step 10: Check that it works, then hand over

**10a. Test it yourself first.** This starts the app, opens four addresses, and stops it. Don't tell the user it works until
this passes. It can take two minutes.

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
.venv/bin/python "<SKILL_DIR>/scripts/shortcut.py" --files && .venv/bin/python .git/otoshek/run_app.py --check
```

All four must be `200`. On failure, read `backend.log` and `frontend.log` in `.git/otoshek` and fix the cause. If a port is
busy, another app is running: ask the user to stop it. Don't stop programs you didn't start.

**10b. Create the shortcut.** Always do this, without asking:

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
.venv/bin/python "<SKILL_DIR>/scripts/shortcut.py"; rm -f ~/otoshek-setup.sh
```

It creates **Start REPO** in the project folder. Tell the user, with the real values:

> Your app is ready on your computer.
> 1. Open your project folder and double-click **Start REPO**. You can move or copy this shortcut anywhere, for example to your
>    Desktop. Leave the project folder itself where it is.
> 2. A small window opens. The first start can take a minute, then your app opens in your browser.
> 3. Keep the small window open while you work. Click **Stop the app** when you're done.
>
> Try signing in with Google, then open the pricing page.
>
> **To work on your idea**, stay here and describe what you want to change. You are already in your project's folder. Changes
> appear in the browser by themselves or after you refresh the page.
> Your changes stay on your computer until you push them to GitHub. **Pushing updates your live app.**

If the project is in Documents, Desktop or Downloads on a Mac, add: "The first time, your Mac asks if **python3.13** can access that
folder. That's your app starting. Click **Allow**."

Also mention:
- The app's address is `<APP_URL>`. It must start with `https://`.
- The admin page is `https://localhost:8000/admin` (user `admin`, password `admin1234`, on this computer only).
- The chat assistant needs an AI provider key, such as `OPENAI_API_KEY`, in `.env.development`. It is off by default so
  that they can first give it their own content.
- Locally, Stripe events such as cancellations made in Stripe don't reach the app unless they set up the Stripe CLI. The
  project explains it in `docs/LOCAL_SETUP_MANUAL.md`.

If they ask about VS Code: it is installed, and **F5** with **Backend + Frontend** starts the app there. Use either VS Code or the
shortcut, not both at the same time.
