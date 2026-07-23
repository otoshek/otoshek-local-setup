#!/bin/bash
# Installs the otoshek-local-setup skill globally for Claude Code.
#
# This SYMLINKS the version-controlled skill into ~/.claude/skills so Claude Code
# always runs the exact files in this repo. Edits here are live immediately —
# no re-install needed. Run this once after cloning the repo.
#
# Usage: ./install.sh

SKILL_SRC="$(cd "$(dirname "$0")/skills/otoshek-local-setup" && pwd)"
SKILL_DEST="$HOME/.claude/skills/otoshek-local-setup"

mkdir -p "$(dirname "$SKILL_DEST")"
rm -rf "$SKILL_DEST"
ln -s "$SKILL_SRC" "$SKILL_DEST"
echo "Skill symlinked: $SKILL_DEST -> $SKILL_SRC"
