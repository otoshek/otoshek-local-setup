#!/bin/bash
# Puts the app into the current folder, the one the user opened. Mac and Linux.  get_app.sh check | get_app.sh <GitHub address>
# "git clone" refuses a folder that already has a .claude folder in it, so this does the same in separate steps.
set -u
stop() { echo "STOPPED: $*"; exit 1; }
repo() { basename "${1%/}" .git | tr '[:upper:]' '[:lower:]'; }
# Without a .git folder, git isn't called: on a new Mac, that would open a window that offers developer tools.
have=""; [ -d .git ] && have=$(git remote get-url origin 2>/dev/null)
if [ "$1" = check ]; then url="${2:-}"; else url="$1"; fi

if [ -n "$have" ]; then
  [ "$(repo "$have")" = "$(repo "$url")" ] || stop "this folder contains another project: $have"
  if git rev-parse -q --verify HEAD >/dev/null; then echo "the app is already in this folder"; exit 0; fi
elif [ -d .git ] && git rev-parse -q --verify HEAD >/dev/null; then
  stop "this folder contains another project"
else
  others=$(ls -A | grep -vxE '\.git|\.claude|\.codex|\.agents|\.DS_Store|\.localized|\.env\.development' | head -5)
  [ -z "$others" ] || stop "this folder is not empty: $(echo "$others" | tr '\n' ',' | sed 's/,$//; s/,/, /g')"
fi
[ "$1" = check ] && { echo "folder ok: $PWD"; exit 0; }

[ -d .git ] || git init -q
[ -n "$have" ] && git remote set-url origin "$url" || git remote add origin "$url"
git fetch -q origin && git remote set-head origin -a >/dev/null || stop "the download failed"
branch=$(git symbolic-ref --short refs/remotes/origin/HEAD) && git checkout -q -B "${branch#origin/}" -t "$branch" || stop "could not write the files"
[ -f manage.py ] || stop "this is not an Otoshek app"
echo "app downloaded into $PWD"
