#!/bin/bash
# Installs the parts that need the Mac password: Homebrew and the local HTTPS certificate. Asks for the password once.
# The user runs this in the terminal panel or in the Terminal app. Safe to run again: it skips what is already there.
#   mac-setup.sh --check   only says whether it is needed, and where Homebrew is
set -euo pipefail
trap 'printf "\nSTOPPED at line %s. Copy the last lines above and give them to your AI assistant.\n" "$LINENO" >&2' ERR
say() { printf '\n==> %s\n' "$*"; }
brew_path() { for b in /opt/homebrew /usr/local; do if [ -x "$b/bin/brew" ]; then echo "$b/bin/brew"; return; fi; done; }
if [ "${1:-}" = --check ]; then
  trap - ERR; B=$(brew_path)
  if [ -n "$B" ] && M=$("$(dirname "$B")/mkcert" -CAROOT 2>/dev/null) && security verify-cert -c "$M/rootCA.pem" >/dev/null 2>&1; then
    echo "ready, BREW=$(dirname "$(dirname "$B")")"
  else echo "setup needed"; fi
  exit 0
fi

say "Type your Mac password, then press Enter. Nothing appears while you type."
sudo -v
# Keeps the password valid until this script ends, so that it is asked only once.
(while sleep 50; do sudo -n -v 2>/dev/null || exit; kill -0 $$ 2>/dev/null || exit; done) &
KEEP=$!; trap 'kill $KEEP 2>/dev/null || true' EXIT

if [ -z "$(brew_path)" ]; then
  say "Homebrew, which installs the other tools. This takes 5 to 10 minutes."
  curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o /tmp/otoshek-homebrew.sh
  NONINTERACTIVE=1 /bin/bash /tmp/otoshek-homebrew.sh
fi
eval "$("$(brew_path)" shellenv)"

say "The local HTTPS certificate"
command -v mkcert >/dev/null || brew install mkcert
mkcert -install

say "Done. Go back to the chat and say it's finished."
