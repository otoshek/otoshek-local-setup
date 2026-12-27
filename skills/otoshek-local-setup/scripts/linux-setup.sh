#!/usr/bin/env bash
# Installs everything an Otoshek app needs on Ubuntu or Debian 13.
# The user runs this in the terminal panel or in the Terminal app, because it asks for their password.
# Safe to run again: it skips what is already there and never changes existing databases or users.
#   linux-setup.sh --check   only says whether it is needed
set -euo pipefail

node_ok() { command -v npm >/dev/null && node -e 'const [a,b]=process.versions.node.split(".").map(Number);process.exit((a==20&&b>=19)||(a==22&&b>=12)||a>22?0:1)' 2>/dev/null; }
newest_pg() { pg_lsclusters -h 2>/dev/null | awk '$1>=15 {print $1, $2, $3, $4}' | sort -n | tail -1; }
if [ "${1:-}" = --check ]; then
  missing=""
  for c in git gh curl lsof openssl gcc mkcert certutil python3.13 pg_config code zenity; do command -v $c >/dev/null || missing="$missing $c"; done
  dpkg -s python3.13-venv >/dev/null 2>&1 || missing="$missing venv"
  node_ok || missing="$missing node"
  read -r _ _ port state <<<"$(newest_pg)" || true
  { [ "${state:-}" = online ] && PGPASSWORD=otoshek psql -h localhost -p "$port" -U otoshek -d postgres -w -tAc 'SELECT 1' >/dev/null 2>&1; } || missing="$missing database"
  ls /usr/local/share/ca-certificates/mkcert*.crt >/dev/null 2>&1 || missing="$missing certificate"
  if [ -z "$missing" ]; then echo ready; else echo "setup needed:$missing"; fi
  exit 0
fi

say() { printf '\n==> %s\n' "$*"; }
fail() { printf '\nSTOPPED: %s\n' "$*" >&2; exit 1; }
trap 'printf "\nSTOPPED at line %s. Copy the last lines above and give them to Claude.\n" "$LINENO" >&2' ERR

[ "$(id -u)" -ne 0 ] || fail "Run this without sudo. It asks for your password when needed."
command -v apt-get >/dev/null || fail "This script supports Ubuntu and Debian only."
. /etc/os-release
apt_install() { sudo DEBIAN_FRONTEND=noninteractive apt-get -o DPkg::Lock::Timeout=600 install -y -q "$@"; }
apt_update() { sudo apt-get -o DPkg::Lock::Timeout=600 update -q; }
candidate() { apt-cache policy "$1" 2>/dev/null | sed -nE 's/ *Candidate: ([0-9].*)/\1/p'; }

say "Basic tools (enter your password if asked: nothing appears while you type)"
apt_update
apt_install ca-certificates curl git gh lsof openssl build-essential mkcert libnss3-tools zenity shared-mime-info desktop-file-utils

say "Python 3.13"
if ! command -v python3.13 >/dev/null || ! dpkg -s python3.13-venv >/dev/null 2>&1; then
  if [ -z "$(candidate python3.13-venv)" ]; then
    [ "$ID" = ubuntu ] || fail "Python 3.13 is not available for $PRETTY_NAME."
    apt_install software-properties-common
    sudo add-apt-repository -y ppa:deadsnakes/ppa
    apt_update
  fi
  apt_install python3.13 python3.13-venv python3.13-dev
fi

say "Node.js"
if ! node_ok; then
  curl -fsSL https://deb.nodesource.com/setup_24.x -o /tmp/nodesource_setup.sh
  sudo bash /tmp/nodesource_setup.sh
  apt_install nodejs
fi

say "PostgreSQL"
if [ -z "$(newest_pg)" ]; then
  apt_install postgresql-common
  offered=$(candidate postgresql | cut -d+ -f1)
  if [ "${offered:-0}" -ge 15 ]; then
    apt_install postgresql
  else
    sudo /usr/share/postgresql-common/pgdg/apt.postgresql.org.sh -y
    apt_install postgresql-17
  fi
fi
apt_install libpq-dev
read -r PG_V PG_CLUSTER PG_PORT PG_STATE <<<"$(newest_pg)"
[ "$PG_STATE" = online ] || sudo pg_ctlcluster "$PG_V" "$PG_CLUSTER" start
# A separate user for local Otoshek databases, so that existing users keep their passwords.
sudo -u postgres psql -p "$PG_PORT" -d postgres -v ON_ERROR_STOP=1 -q <<'SQL'
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'otoshek') THEN
    CREATE ROLE otoshek LOGIN CREATEDB PASSWORD 'otoshek';
  END IF;
END $$;
SQL

say "HTTPS certificates"
# Chrome and Edge on Linux read this store, which doesn't exist until their first start.
if [ ! -d "$HOME/.pki/nssdb" ]; then
  mkdir -p "$HOME/.pki/nssdb" && certutil -N -d "sql:$HOME/.pki/nssdb" --empty-password
fi
mkcert -install

if ! command -v code >/dev/null; then
  say "Visual Studio Code"
  case "$(dpkg --print-architecture)" in amd64) a=x64;; arm64) a=arm64;; *) fail "VS Code is not available for this processor.";; esac
  curl -fsSL "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-$a" -o /tmp/vscode.deb
  apt_install /tmp/vscode.deb
fi

say "Done. PostgreSQL $PG_V is on port $PG_PORT. Go back to Claude and say it's finished."
