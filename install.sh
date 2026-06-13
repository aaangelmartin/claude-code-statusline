#!/bin/sh
# One-shot installer for the Claude Code two-column status line.
#
#   sh install.sh
#   # then restart Claude Code
#
# Copies statusline-command.sh to ~/.claude/ and enables it in settings.json
# (merging, never clobbering your existing settings). Requires jq.
set -e

SRC_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
CLAUDE_DIR="$HOME/.claude"
SCRIPT="$CLAUDE_DIR/statusline-command.sh"
SETTINGS="$CLAUDE_DIR/settings.json"

command -v jq >/dev/null 2>&1 || {
  echo "✗ jq is required (macOS: brew install jq, Debian/Ubuntu: apt install jq)." >&2
  exit 1
}

mkdir -p "$CLAUDE_DIR"
cp "$SRC_DIR/statusline-command.sh" "$SCRIPT"
chmod +x "$SCRIPT"
echo "✓ installed $SCRIPT"

tmp="$SETTINGS.tmp.$$"
if [ -f "$SETTINGS" ]; then
  jq '.statusLine = {"type":"command","command":"sh ~/.claude/statusline-command.sh"}' \
    "$SETTINGS" > "$tmp" && mv "$tmp" "$SETTINGS"
else
  echo '{"statusLine":{"type":"command","command":"sh ~/.claude/statusline-command.sh"}}' \
    | jq . > "$SETTINGS"
fi
echo "✓ enabled statusLine in $SETTINGS"
echo
echo "Done — restart Claude Code to see it."
