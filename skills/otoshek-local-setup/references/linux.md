# Linux (Ubuntu, Debian 13)

**Instead of Step 1**, one script installs everything: git, GitHub CLI, Python 3.13, Node.js, PostgreSQL, mkcert, a compiler
and VS Code. It needs the user's password, so they start it themselves. Is it needed?

```bash
bash "<SKILL_DIR>/scripts/linux-setup.sh" --check
```

If it says `ready`, go on with Step 2. With `setup needed`, copy it to a short path:

```bash
cp "<SKILL_DIR>/scripts/linux-setup.sh" ~/otoshek-setup.sh
```

Then write this to the user, with the command as its own code block marked `bash`:

> I need your password once, to install the tools for your app.
> 1. Click the small **▷** button on this command:
>
> ```bash
> bash ~/otoshek-setup.sh
> ```
>
> 2. Click **Type in terminal**, just below the command.
> 3. In the terminal that opens, type the password you use to log in to your computer, and press Enter. Nothing appears
>    while you type. That's normal.
> 4. It takes a few minutes. When it says **Done**, tell me here.
>
> **Type your password only in the terminal, never here in the chat.**
>
> If you don't see the ▷ button, copy the command, open the **Terminal** app, paste it with **Ctrl+Shift+V** and press Enter.

If it stops, read the terminal panel if you have a tool for it, or ask for the last lines. It is safe to run again after fixing the
cause.

Then continue with Step 2, using `BREW=/usr`. The `brew install` commands in the steps are skipped, because everything is
already installed. Don't install Homebrew. `open` works in every command that loads `otoshek-setup.env`; before Step 3a,
give the user the address instead.

**Instead of Step 6**, create the database with the user `otoshek`, which the script added to PostgreSQL:

```bash
. "<PROJECT_ROOT>/.git/otoshek-setup.env"
[ -z "$DB_NAME" ] || { echo "already set: $DB_NAME"; exit 0; }
read -r V PG_PORT <<<"$(pg_lsclusters -h | awk '$1>=15 {print $1, $3}' | sort -n | tail -1)"
export PGPASSWORD=otoshek PGUSER=otoshek PGHOST=localhost PGPORT="$PG_PORT"
pg_isready || { echo "PostgreSQL is not running: ask the user to run: sudo service postgresql start"; exit 1; }
BASE="local_$PKG"; DB_NAME="$BASE"; i=1
while psql -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname='$DB_NAME'" | grep -q 1; do i=$((i+1)); DB_NAME="${BASE}_$i"; done
createdb "$DB_NAME" && cat >> .git/otoshek-setup.env <<EOF
export PG_PORT="$PG_PORT" DB_USER=otoshek DB_PASSWORD=otoshek DB_NAME="$DB_NAME"
EOF
echo "database: $DB_NAME on port $PG_PORT (PostgreSQL $V)"
```

**Step 4** also adds the certificate to Firefox. If the user has Firefox open, ask them to close it completely and open it
again before they visit the app. Otherwise it shows a security warning.

**Step 10b:** the shortcut is a small file of its own type, because Ubuntu opens normal shortcuts inside folders as text. Add to the
message:

> If Firefox is already open, your app opens there in a new tab: click Firefox in the bar on the left.

If a window asks to choose a password for a "keyring", they can click **Cancel**. It appears on computers that
log in without a password.
