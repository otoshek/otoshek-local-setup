---
name: otoshek-local-setup
description: >
  Set up a complete Otoshek local development environment from scratch.
  Installs system dependencies (Homebrew, Git, SSH, mkcert, PostgreSQL, Python 3.13, Node.js),
  configures SSL certificates, creates databases, sets up Django backend and React frontend,
  and configures Stripe integration. Use when (1) setting up a new development machine for Otoshek,
  (2) user says "set up my local environment" or "local setup",
  (3) user wants to configure their machine to develop Otoshek locally.
  Supports macOS, Linux, and Windows. Auto-detects what is already installed and skips completed steps.
  Can optionally add a terminal shortcut to launch the project, only with the user's explicit consent.
  Expects a Git SSH repo URL as argument, e.g. "/otoshek-local-setup git@github.com:user/repo.git".
---

# Otoshek Local Setup

Set up a complete local development environment for the Otoshek project.

## Invocation

```
/otoshek-local-setup git@github.com:USER/REPO.git
```

The user should launch Claude from the parent directory where they want the project cloned. For example, if they run Claude from `~/Projects`, the repo will be cloned into `~/Projects/REPO/`.

## Strategy

1. Parse the repo URL from the skill arguments. If not provided, ask for it.
2. **Normalize the URL to SSH format.** The user may provide either format:
   - SSH: `git@github.com:USER/REPO.git` — use as-is
   - HTTPS: `https://github.com/USER/REPO` — convert to `git@github.com:USER/REPO.git`
   - Then check `~/.ssh/config` for a GitHub host alias (e.g., `Host github.com-work`). If an alias exists, replace `github.com` with the alias in the SSH URL (e.g., `git@github.com-work:USER/REPO.git`).
3. Derive `REPO_NAME` from the URL (last path segment without `.git`).
4. Set `PROJECT_ROOT` to `<CWD>/<REPO_NAME>` — this is the absolute path used for ALL file operations from step 3 onward.
5. Detect OS at start: run `uname -s` (Darwin = macOS, Linux = Linux). On Windows, check for `C:\Windows`.
6. For OS-specific install commands, read [references/os-commands.md](references/os-commands.md).
7. Execute steps sequentially. Check if each tool is already installed before installing. Report status as you go.
8. Pipe verbose install commands through `tail -10` to conserve context (e.g., `brew install postgresql@17 2>&1 | tail -10`). Always verify installation with a separate version check afterward.

## Claude Code Environment Constraints

Each Claude Code `Bash` tool call runs in a **fresh, non-login shell**. This has critical implications:

- **No persistent shell state** — `PATH` changes, virtual environment activations, environment variable exports, and `cd` all reset between Bash calls. You must re-establish state in every call.
- **No sudo access** — The skill cannot run commands that prompt for a password (e.g., Homebrew install, `mkcert -install`). If a step fails because a tool is missing, print the exact install command for the user to run, then wait for them to confirm before continuing.
- **Tool API constraints** — `AskUserQuestion` requires 2-4 options (always provide at least 2). `Write` and `Edit` tools require a `Read` first if the file may already exist.

### Shell Prefix Variables

Every Bash command that needs brew-installed tools, PostgreSQL CLI, or the Python venv must chain the relevant prefixes:

| Variable | Value (macOS) | Needed after |
|---|---|---|
| `BREW_PREFIX` | `eval "$(/opt/homebrew/bin/brew shellenv)" && ` | Step 1 |
| `PG_PATH` | `export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && ` | Step 4 |
| `VENV_ACTIVATE` | `source $PROJECT_ROOT/.venv/bin/activate && ` | Step 6 |

**Usage pattern:** `BREW_PREFIX` + `PG_PATH` + `VENV_ACTIVATE` + `<command>`

Example (Django management command):
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@17/bin:$PATH" && source $PROJECT_ROOT/.venv/bin/activate && python $PROJECT_ROOT/manage.py migrate
```

**Linux note:** `BREW_PREFIX` uses `eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"`. `PG_PATH` is not needed on Linux (`apt` puts `psql` in the system PATH).

## Workflow

### Step 1: Homebrew

Check: `brew --version`
- If found: set `BREW_PREFIX` and continue
- If not found: print the install command from references/os-commands.md and wait for the user to install it, then verify and continue
- Windows: inform user to use Chocolatey or WSL 2

Once Homebrew is confirmed present, set `BREW_PREFIX` for all subsequent commands (`eval "$(/opt/homebrew/bin/brew shellenv)" && ` on macOS, `eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)" && ` on Linux).

### Step 2: Git + SSH + Clone Repository

**Git:** Check `git --version`. If missing, install using OS-specific command from references/os-commands.md.

**SSH for GitHub:** Test the connection directly first — this is the most reliable signal:
```bash
ssh -T git@github.com 2>&1
```
- If output contains "successfully authenticated": SSH is working. Skip key generation entirely.
- If that fails, check for existing keys and config:
  - `ls ~/.ssh/*.pub` — look for ANY public keys (users often have custom names like `id_ed25519_work`, `id_ed25519_personal`, etc.)
  - `cat ~/.ssh/config` — check for GitHub host entries (e.g., `Host github.com` or aliases like `github.com-work`)
  - If keys and config exist but `ssh -T` failed, the issue is likely agent/config, not missing keys. Debug rather than regenerate.
- Only if NO keys exist at all:
  - Ask user for their email (use AskUserQuestion with at least 2 options, e.g., "Use detected Git email" / "Enter different email")
  - Run `ssh-keygen -t ed25519 -C "user_email"`
  - Start SSH agent and add key (OS-specific commands from references/os-commands.md)
  - Copy public key to clipboard (OS-specific)

**Only if a new key was generated — PAUSE for human action:**
> I've copied your SSH public key to the clipboard. Add it to GitHub:
> 1. Go to GitHub → Settings → SSH and GPG keys
> 2. Click "New SSH key", paste, and save
> 3. Tell me when done.

After any path above, verify: `ssh -T git@github.com`

**Clone:** Run `git clone <REPO_URL>` in the current working directory. This creates `<CWD>/<REPO_NAME>/`. Set `PROJECT_ROOT` to the absolute path of this directory. Confirm by checking that `$PROJECT_ROOT/manage.py` exists.

From this point forward, ALL file paths are absolute using `$PROJECT_ROOT`:
- `$PROJECT_ROOT/backend/settings.py`
- `$PROJECT_ROOT/.vscode/launch.json`
- `$PROJECT_ROOT/frontend/vite.config.js`
- `$PROJECT_ROOT/.env.development`
- `$PROJECT_ROOT/requirements.txt`
- etc.

**VS Code:** Check `code --version`
- If found: open the project with `code $PROJECT_ROOT`
- If not found: ask the user if they want to install it (VS Code is used later for debugging with F5).
  - If yes, install (OS-specific, see references/os-commands.md), then open with `code $PROJECT_ROOT`
  - If no: skip. The user can use their preferred editor. Note that launch.json and F5 instructions later assume VS Code.

### Step 3: mkcert + SSL Certificates

Check: `eval "$(/opt/homebrew/bin/brew shellenv)" && mkcert -version`
- If not found: install using OS-specific command from references/os-commands.md

Install the local CA (requires password — if it fails, print the command and ask the user to run it):
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && mkcert -install 2>&1 | tail -5
```

**Check for existing certificates** before generating:
```bash
CERT_FILE=~/certs/localhost+2.pem
KEY_FILE=~/certs/localhost+2-key.pem
```

- If both files exist, check expiry:
  ```bash
  openssl x509 -enddate -noout -in ~/certs/localhost+2.pem
  ```
  - If not yet expired: skip generation, reuse existing certs.
  - If expired: regenerate (see below).
- If either file is missing: generate (see below).

**Generate certificates** (only if missing or expired):
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && mkdir -p ~/certs && cd ~/certs && mkcert localhost 127.0.0.1 ::1
```

Get absolute cert paths:
```bash
CERT_FILE=$(realpath ~/certs/localhost+2.pem)
KEY_FILE=$(realpath ~/certs/localhost+2-key.pem)
```

**Configure settings.json:** First **Read** `$PROJECT_ROOT/.vscode/settings.json` (it may already exist). Then create or update it to prevent Python from auto-activating the venv in integrated terminals (which breaks the frontend terminal):
```json
{
  "python.terminal.activateEnvironment": false,
  "python.terminal.activateEnvInCurrentTerminal": false
}
```

**Configure launch.json:** First **Read** `$PROJECT_ROOT/.vscode/launch.json` (it may already exist). Then create or update it. Include both backend and frontend configs, plus a compound to launch both with a single F5:
```json
{
    "version": "0.2.0",
    "configurations": [
      {
        "name": "Django_server",
        "type": "debugpy",
        "request": "launch",
        "python": "${workspaceFolder}/.venv/bin/python",
        "program": "manage.py",
        "args": [
          "runserver_plus",
          "localhost:8000",
          "--cert-file",
          "$CERT_FILE",
          "--key-file",
          "$KEY_FILE"
        ],
        "django": true,
        "justMyCode": true,
        "env": { "PYTHONUNBUFFERED": "1" },
        "cwd": "${workspaceFolder}",
        "console": "integratedTerminal"
      },
      {
        "name": "Frontend_Dev",
        "type": "pwa-node",
        "request": "launch",
        "runtimeExecutable": "npm",
        "runtimeArgs": ["run", "dev"],
        "cwd": "${workspaceFolder}/frontend",
        "console": "integratedTerminal",
        "skipFiles": ["<node_internals>/**"]
      }
    ],
    "compounds": [
      {
        "name": "Django + Frontend",
        "configurations": [
          "Django_server",
          "Frontend_Dev"
        ],
        "stopAll": true
      }
    ]
}
```
The user can select "Django + Frontend" from the debug dropdown to start both servers at once. Each opens in its own integrated terminal.

**Configure vite.config.js:** **Read** `$PROJECT_ROOT/frontend/vite.config.js` first, then **Edit** the `https` section:
```javascript
https: {
  key: fs.readFileSync(path.resolve(__dirname, '$KEY_FILE')),
  cert: fs.readFileSync(path.resolve(__dirname, '$CERT_FILE')),
},
```

### Step 4: PostgreSQL

**Check version:** `eval "$(/opt/homebrew/bin/brew shellenv)" && psql --version`
- Versions 14-17: usable, skip install. Note the major version number (e.g., 14, 17).
- Version 13 or older: recommend installing 17
- Not found: install PostgreSQL 17:
  ```bash
  eval "$(/opt/homebrew/bin/brew shellenv)" && brew install postgresql@17 2>&1 | tail -10
  ```

After install (or if already installed), define `PG_PATH` using the detected version. All subsequent `psql`, `createdb`, and `pg_isready` commands must be prefixed with both `BREW_PREFIX` and `PG_PATH`.

**Check if already running:**
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && pg_isready -q
```
- If ready: skip starting the service
- If not ready, start using the **installed** version (not hardcoded 17):
  ```bash
  eval "$(/opt/homebrew/bin/brew shellenv)" && brew services start postgresql@<INSTALLED_VERSION> 2>&1 | tail -5
  ```
  - Linux: `sudo systemctl start postgresql` (user must run manually)
- Verify after starting:
  ```bash
  eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && pg_isready -q
  ```

> Replace `<VERSION>` with the actual detected PostgreSQL major version throughout this step.

**Create superuser:**
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && createuser -s postgres 2>/dev/null || true
```

**Create a fresh database.** Never drop or modify existing databases.
Pick a unique name by checking what already exists:
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && DB_NAME="local_otoshek" && while psql -U postgres -tAc "SELECT 1 FROM pg_database WHERE datname = '$DB_NAME'" | grep -q 1; do DB_NAME="local_otoshek_$((++i))"; done && createdb -U postgres -O postgres "$DB_NAME" && echo "Created database: $DB_NAME"
```
Remember the final `DB_NAME` — use it in Step 5 when configuring `settings.py`.
Tell the user which database name was created (especially if it wasn't the default).
- Verify:
  ```bash
  eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && psql -U postgres -tAc "SELECT datname FROM pg_database WHERE datname = '$DB_NAME'"
  ```

### Step 5: Configure Django Database

**Read** `$PROJECT_ROOT/backend/settings.py` first, then **Edit** the DATABASES section — use the `$DB_NAME` from Step 4:
```python
DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': '$DB_NAME',  # use the actual name created in Step 4
        'USER': 'postgres',
        'PASSWORD': '',
        'HOST': 'localhost',
        'PORT': '5432',
        'OPTIONS': {'sslmode': 'disable'},
    }
}
```

### Step 6: Python 3.13 + Virtual Environment

Check: `eval "$(/opt/homebrew/bin/brew shellenv)" && python3.13 --version`
- If not found: install using OS-specific command from references/os-commands.md

Create venv and install deps:
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && python3.13 -m venv $PROJECT_ROOT/.venv
```

```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && source $PROJECT_ROOT/.venv/bin/activate && pip install -r $PROJECT_ROOT/requirements.txt 2>&1 | tail -10
```

> **From this point forward**, prepend `VENV_ACTIVATE` (`source $PROJECT_ROOT/.venv/bin/activate && `) to every Python/pip/Django command. On Windows use `$PROJECT_ROOT\.venv\Scripts\activate` instead.

### Step 7: Apply Migrations

```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && source $PROJECT_ROOT/.venv/bin/activate && python $PROJECT_ROOT/manage.py migrate
```
> Replace `<VERSION>` with the actual PostgreSQL version detected in Step 4.

### Step 8: Create Django Superuser

This step is fully automated. Create a superuser with simple credentials for local development:
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && source $PROJECT_ROOT/.venv/bin/activate && python $PROJECT_ROOT/manage.py shell -c "
from django.contrib.auth import get_user_model
User = get_user_model()
if not User.objects.filter(username='admin').exists():
    User.objects.create_superuser(username='admin', email='admin@example.com', password='admin1234')
    print('Superuser created: admin / admin1234')
else:
    print('Superuser already exists')
"
```
> Replace `<VERSION>` with the actual PostgreSQL version detected in Step 4.

Tell the user: admin panel is at https://localhost:8000/admin (credentials: `admin` / `admin1234`).

### Step 9: Configure Environment Variables

**PAUSE — Human action required:**
Ask the user to provide their credentials. They need to provide ALL of the following:
- Google OAuth Client ID and Secret
- Mailjet API keys and sender email
- Stripe Price IDs (6 values)
- Stripe test secret key (starts with `sk_test_`)

LLM API keys (OpenAI or Google) are **optional at this stage** — see the note below.

Tell the user where to find each value:
- **Google OAuth**: Google Cloud Console credentials (configured during infra setup)
- **Email**: Mailjet API credentials (configured during infra setup)
- **Stripe Price IDs**: Shown during deployment output, or in the deployment dashboard details
- **Stripe test secret key**: Stripe Dashboard → Developers → API keys → Secret key (test mode)
- **OpenAI API key**: platform.openai.com → API keys
- **Google Gemini API key**: aistudio.google.com → Get API key

Create `$PROJECT_ROOT/.env.development` with their values:

```bash
# Backend and Frontend URLs
FRONTEND_URL="https://localhost:5173"
BACKEND_URL="https://localhost:8000"

# Django Superuser (local dev only)
DJANGO_SUPERUSER_USERNAME=admin
DJANGO_SUPERUSER_EMAIL=admin@example.com
DJANGO_SUPERUSER_PASSWORD=admin1234

# Google OAuth
GOOGLE_CLIENT_ID=
GOOGLE_CLIENT_SECRET=

# Email Configuration
DEFAULT_FROM_EMAIL=
MAILJET_API_URL=https://api.mailjet.com/v3.1/
MJ_APIKEY_PUBLIC=
MJ_APIKEY_PRIVATE=

# Stripe Price IDs
STRIPE_PREMIUM_MONTHLY_PRICE_ID=
STRIPE_PREMIUM_YEARLY_PRICE_ID=
STRIPE_STANDARD_MONTHLY_PRICE_ID=
STRIPE_STANDARD_YEARLY_PRICE_ID=
STRIPE_STARTER_MONTHLY_PRICE_ID=
STRIPE_STARTER_YEARLY_PRICE_ID=

# SEO — set to true when ready for search engines to index your site
# Switches robots.txt from Disallow: / to Allow: / and adds a sitemap reference
SEO_ENABLED=

# LLM API Keys (optional — see note below)
OPENAI_API_KEY=
GOOGLE_API_KEY=
```

**Note on LLM API keys:** If neither `OPENAI_API_KEY` nor `GOOGLE_API_KEY` is set, the app's chat assistant will not work. This is intentional — the chat is designed to be grounded on information specific to the product being built, so it should be configured deliberately rather than working out of the box with a generic model. The same applies to the deployed app: no LLM key is set in production by default.

You are not limited to OpenAI or Google. The app uses LangChain, which supports a wide range of model providers (Anthropic, Mistral, Ollama, etc.). LangChain's documentation makes it straightforward to swap in any supported model. To enable the chat assistant, add the appropriate API key and update the model configuration when you're ready.

Verify `.env.development` is listed in `$PROJECT_ROOT/.gitignore`.

### Step 10: Insert Stripe API Key and Sync Data

This step is fully automated — no human action needed.

**Insert the Stripe test key into the database** using the `sk_test_` key from step 9. The database is always fresh (created in Step 4), so insert directly without checking:
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && source $PROJECT_ROOT/.venv/bin/activate && python $PROJECT_ROOT/manage.py shell -c "
from djstripe.models import APIKey
stripe_key = 'sk_test_...'  # use the actual key from step 9
is_test = 'sk_test_' in stripe_key
APIKey.objects.create(
    secret=stripe_key,
    livemode=not is_test
)
print('API key added successfully')
"
```
> Replace `<VERSION>` with the actual PostgreSQL version detected in Step 4.

**Sync Stripe data:**
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && source $PROJECT_ROOT/.venv/bin/activate && python $PROJECT_ROOT/manage.py djstripe_sync_models product price customer subscription WebhookEndpoint 2>&1 | tail -20
```

This pulls products, prices, customers, subscriptions, and webhook endpoints from Stripe test mode into the local database.

> **Do NOT add `plan` to this command.** dj-stripe 2.10+ removed the `Plan` model, and including it aborts the
> whole sync with `CommandError: Unknown model: djstripe.plan` — nothing gets synced. Prices replaced Plans.

A fresh Stripe test account normally reports `(no results)` for Customer and Subscription. That is expected,
not a failure — only Product, Price, and WebhookEndpoint should return rows.

**Verify the price IDs actually match.** A sync can succeed while `.env.development` still holds price IDs from a
different Stripe account, which silently breaks the pricing page. Confirm every configured ID exists in the synced data:
```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && export PATH="/opt/homebrew/opt/postgresql@<VERSION>/bin:$PATH" && source $PROJECT_ROOT/.venv/bin/activate && cd $PROJECT_ROOT && python manage.py shell -c "
import os
from djstripe.models import Price
db = {p.id: p for p in Price.objects.all()}
names = ['STRIPE_STARTER_MONTHLY_PRICE_ID','STRIPE_STARTER_YEARLY_PRICE_ID','STRIPE_STANDARD_MONTHLY_PRICE_ID','STRIPE_STANDARD_YEARLY_PRICE_ID','STRIPE_PREMIUM_MONTHLY_PRICE_ID','STRIPE_PREMIUM_YEARLY_PRICE_ID']
ok = True
for n in names:
    pid = os.environ.get(n, '').strip()
    p = db.get(pid)
    if p:
        print('OK   %-34s %s %s/%s' % (n, p.unit_amount / 100, p.currency.upper(), p.recurring.get('interval')))
    else:
        ok = False
        print('MISS %-34s %s  <-- not in synced prices' % (n, pid))
print('all match:', ok, '| prices in DB:', len(db))
"
```
If any line says `MISS`, the price ID in `.env.development` belongs to a different Stripe account — get the correct
IDs from the deployment output before continuing.

### Step 11: Node.js + Frontend Dependencies

Check: `node --version` (v18+ recommended)
- If not found: install using OS-specific command from references/os-commands.md

```bash
eval "$(/opt/homebrew/bin/brew shellenv)" && cd $PROJECT_ROOT/frontend && npm install
```

Create `$PROJECT_ROOT/frontend/.env.local`. This holds the required local WebSocket URL plus optional feature variables (commented out — uncomment when ready to use). The block below is **safe to run more than once**: it only creates the file if missing, and only appends the WebSocket line if it isn't already set, so any values the user added are preserved.

```bash
ENV_LOCAL="$PROJECT_ROOT/frontend/.env.local"

# Create with optional feature flags only if the file doesn't exist yet
# (re-running the skill must not clobber values the user added).
if [ ! -f "$ENV_LOCAL" ]; then
  cat > "$ENV_LOCAL" << 'EOF'
# Analytics — Google Analytics + Microsoft Clarity via Google Tag Manager
# Get your GTM container ID from tagmanager.google.com
# Setting this activates tracking scripts and shows the cookie consent banner
# VITE_GTM_ID=GTM-XXXXXXX

# SEO — removes noindex from all pages and enables per-page titles/descriptions
# Must also set SEO_ENABLED=true in .env.development (controls robots.txt)
# VITE_SEO_ENABLED=true
EOF
fi

# Ensure the required local assistant WebSocket URL is present (idempotent).
# The local backend serves HTTPS on :8000, so the assistant WebSocket must use
# wss://. Without this the frontend runtime falls back to ws://localhost:8000,
# which cannot connect to the TLS-enabled backend — the chat message shows in the
# UI but fails to send. Production uses a same-origin wss:// and does not need this.
if ! grep -q '^VITE_WEBSOCKET_URL_LOCAL=' "$ENV_LOCAL"; then
  printf '\n# Assistant WebSocket — local backend serves HTTPS on :8000, so wss:// is required.\nVITE_WEBSOCKET_URL_LOCAL=wss://localhost:8000\n' >> "$ENV_LOCAL"
fi
```

Do NOT run `npm run dev` here — the frontend dev server is launched automatically via the "Django + Frontend" compound in launch.json (Step 3).

### Step 12: Verify

Tell the user:
> Setup complete! To start developing:
> 1. Open the project in VS Code: `code $PROJECT_ROOT`
> 2. **Important:** Select **"Django + Frontend"** from the debug dropdown (top of the Run and Debug sidebar). By default VS Code selects "Django_server" only — you must switch to the compound once. VS Code will remember your selection for subsequent launches.
> 3. Press **F5** — this launches both the Django backend and the frontend dev server in separate integrated terminals
> 4. Open https://localhost:5173 (must use `https://`, not `http://`)
> 5. You should see the application interface
> 6. Try signing in with Google OAuth and testing subscription features

Then offer the optional terminal shortcut in Step 13 — ask, do not assume.

### Step 13: Optional CLI Shortcut

**This step is OPTIONAL and requires explicit consent. Never create the shortcut unless the user asks for it.**

Offer it once, then respect the answer:

> Optionally, I can add a terminal shortcut so you can start both servers by typing a single word from
> anywhere — no VS Code needed. It runs the backend and frontend together and stops both with Ctrl-C.
> Want one? If so, what should it be called?

Use `AskUserQuestion` with at least two options (e.g. "Yes, add a shortcut" / "No thanks"). If the user
declines, skip the rest of this step entirely and do not bring it up again.

#### 13a. Validate the requested name

Once the user supplies a name, **verify it before writing anything**. Run in a login shell so aliases,
functions, and the full `PATH` are all loaded:

```bash
zsh -lic 'NAME=<name>; command -v "$NAME" 2>&1 || echo FREE' 2>/dev/null
```

Reject the name and ask for another if **any** of these is true:

1. **Already taken** — `command -v` resolves to a binary, alias, function, or builtin.
2. **Reserved/common command** — even if not currently installed, refuse names that collide with standard
   tooling the user may install later: `git ls cd rm mv cp sudo su kill ssh scp npm npx node python pip brew
   docker code open curl wget make cat echo env export source exit man ps df du tar zip find grep sed awk
   chmod chown ln mkdir touch head tail diff which type date clear vi vim nano psql createdb dropdb celery
   django-admin serve start stop run build deploy install update upgrade test`.
3. **Dangerously similar to a destructive command** — reject anything within one character of `rm`, `mv`,
   `dd`, `su`, `sudo`, `kill`, `shutdown`, `reboot`, `mkfs`, `fdisk`. A shortcut named `rn` or `sudp` turns a
   typo into a launch, and worse, trains the muscle memory that lives next to `rm`.
4. **Single character** — too likely to collide with a personal alias the user forgot about.
5. **Not a valid shell identifier** — must match `^[a-zA-Z_][a-zA-Z0-9_-]*$`.

Tell the user *why* a name was rejected and ask for another. Do not silently pick a different name yourself.

#### 13b. Detect what the project actually runs

Do not assume module names — generated projects differ. Derive them:

```bash
# Django settings module, e.g. "sme_automation.settings" -> project package is "sme_automation"
grep -o "DJANGO_SETTINGS_MODULE['\"], *['\"][^'\"]*" $PROJECT_ROOT/manage.py | sed "s/.*['\"]//"
# Celery present?
ls $PROJECT_ROOT/*/celery.py 2>/dev/null || echo "no celery"
```

- **Celery**: include a worker process only if a `celery.py` exists in the project package.
- **`REDIS_URL`**: set it only if the project actually needs Redis *and* a local Redis is running
  (`redis-cli ping`). Most generated apps fall back to `InMemoryChannelLayer` when it is unset — exporting a
  URL that points at a Redis that is not running **breaks the assistant WebSocket**. When in doubt, leave it unset.
- If the user has other project launchers using Redis, give this one a **different Redis DB number** to avoid
  cross-project key collisions.

#### 13c. Write the function

Back up the shell config first, then append. Use `~/.zshrc` for zsh, `~/.bashrc` for bash (check `$SHELL`):

```bash
cp ~/.zshrc ~/.zshrc.bak-$(date +%Y%m%d-%H%M%S)
```

Append a function named after the user's chosen name (`<NAME>`), substituting the detected
`<PROJECT_PACKAGE>`, `$PROJECT_ROOT`, and cert paths:

```bash
# <APP_NAME> local launcher
<NAME>() {
  local root_dir="$PROJECT_ROOT"
  local python_bin="$root_dir/.venv/bin/python"
  local app_name="<APP_NAME>"
  local frontend_url="https://localhost:5173"
  local backend_pid=""
  local frontend_pid=""

  if [[ ! -x "$python_bin" ]]; then
    echo "$app_name: venv not found at $python_bin" >&2
    return 1
  fi

  cd "$root_dir" || return

  _<NAME>_cleanup() {
    trap - INT TERM EXIT
    if [[ -n "$frontend_pid" ]] && kill -0 "$frontend_pid" 2>/dev/null; then
      kill "$frontend_pid" 2>/dev/null || true
    fi
    if [[ -n "$backend_pid" ]] && kill -0 "$backend_pid" 2>/dev/null; then
      kill "$backend_pid" 2>/dev/null || true
    fi
    wait 2>/dev/null || true
  }

  trap _<NAME>_cleanup INT TERM EXIT

  echo "Starting $app_name backend..."
  (
    cd "$root_dir"
    export PYTHONUNBUFFERED=1
    export DJANGO_SETTINGS_MODULE="<PROJECT_PACKAGE>.settings"
    exec "$python_bin" -m daphne -e "ssl:8000:privateKey=$KEY_FILE:certKey=$CERT_FILE" <PROJECT_PACKAGE>.asgi:application
  ) &
  backend_pid=$!

  echo "Starting $app_name frontend..."
  (
    cd "$root_dir/frontend"
    exec npm run dev
  ) &
  frontend_pid=$!

  echo "$app_name frontend running on $frontend_url"
  echo "Admin: https://localhost:8000/admin (admin / admin1234)"
  echo "Press Ctrl-C to stop backend and frontend."

  sleep 3
  open "$frontend_url" >/dev/null 2>&1 || true

  wait "$backend_pid" "$frontend_pid"
}
```

Notes:
- On **Linux**, replace `open` with `xdg-open`.
- On **Windows**, skip this step — offer a `.bat` file or a PowerShell function in `$PROFILE` instead, and
  only if the user wants one.
- If the project has Celery, add a third background block (`-m celery -A <PROJECT_PACKAGE> worker -l info`)
  and include its PID in the cleanup and the final `wait`.

#### 13d. Verify it works

Do not tell the user it works until these all pass:

```bash
# 1. Syntax is valid — a broken rc file breaks every new terminal
zsh -n ~/.zshrc && echo "SYNTAX OK"
# 2. The name resolves in a fresh login shell
zsh -lic 'type <NAME>' 2>/dev/null
```

Then launch it, confirm both ports answer, and confirm **Ctrl-C cleanup releases both ports** (a launcher
that leaks processes will block the next run and F5):

```bash
curl -s -o /dev/null -w "backend=%{http_code}\n" --max-time 3 https://localhost:8000/admin/login/
curl -s -o /dev/null -w "frontend=%{http_code}\n" --max-time 3 https://localhost:5173/
pkill -INT -f "<NAME>"; sleep 4
lsof -nP -iTCP:8000 -sTCP:LISTEN >/dev/null 2>&1 || echo "8000 free"
lsof -nP -iTCP:5173 -sTCP:LISTEN >/dev/null 2>&1 || echo "5173 free"
```

Stop the servers when done so the ports are free for F5, and tell the user the function only takes effect in
**new** terminal tabs — for an already-open one they must run `source ~/.zshrc` first.
