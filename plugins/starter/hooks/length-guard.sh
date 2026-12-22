#!/bin/bash
# length-guard.sh: Stop hook. Flags a final reply that runs more than
# STARTER_LENGTH_GUARD_MAX lines (default 15) outside fenced code blocks. It
# blocks the stop once with a short note, so the reply stays as written and
# the next ones come back to the output style. Blank lines, code blocks,
# questions (a line ending in "?") and everything under a Questions heading
# do not count: error output keeps its full length under the style, and
# questions to the user are what a reply should end with.
#
# A stop that another Stop hook forced (stop_hook_active) is still measured,
# because the recap written after a hook's block is the reply most worth
# catching. Only the stop that follows this hook's own block passes, tracked
# by a per-session marker. Fails open on infrastructure errors.

set -uo pipefail

# starter: opt-in. Off unless /starter:setup item `lengthguard` set
# env.STARTER_LENGTH_GUARD="1" in settings.json.
[ "${STARTER_LENGTH_GUARD:-}" = 1 ] || exit 0

command -v jq >/dev/null 2>&1 || exit 0
INPUT=$(cat)

# jq.exe under Git Bash writes CRLF; strip it before comparing.
ACTIVE=$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false' 2>/dev/null | tr -d '\r')
SID=$(printf '%s' "$INPUT" | jq -r '.session_id // "none"' 2>/dev/null | tr -d '\r\n' | tr -c 'A-Za-z0-9_-' '_')
MARK="${TMPDIR:-/tmp}/starter-length-guard-$SID"
if [ "$ACTIVE" = true ] && [ -f "$MARK" ]; then rm -f "$MARK"; exit 0; fi
rm -f "$MARK"

LAST=$(printf '%s' "$INPUT" | jq -r '.last_assistant_message // empty' 2>/dev/null)
if [ -z "$LAST" ]; then
  TRANSCRIPT=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty' 2>/dev/null | tr -d '\r')
  { [ -n "$TRANSCRIPT" ] && [ -f "$TRANSCRIPT" ]; } || exit 0
  LAST=$(tail -n 400 "$TRANSCRIPT" | jq -rs '
    [ .[] | select(.type == "assistant") ] | last
    | (.message.content // [])
    | map(select(.type == "text") | .text) | join("\n")
  ' 2>/dev/null)
fi
LAST=$(printf '%s\n' "$LAST" | tr -d '\r')
[ -n "$LAST" ] || exit 0

MAX=${STARTER_LENGTH_GUARD_MAX:-15}
case $MAX in '' | *[!0-9]*) MAX=15 ;; esac

# Counted lines: outside fences, not blank, not a question (bold and trailing
# spaces ignored), and above any Questions heading.
COUNT=$(printf '%s\n' "$LAST" | awk '
  /^[[:space:]]*```/ { in_code = !in_code; next }
  in_code || asks { next }
  /^[[:space:]]*(#+[[:space:]]*|\*\*)Questions([^A-Za-z]|$)/ { asks = 1; next }
  { line = $0; gsub(/[*[:space:]]+$/, "", line) }
  line == "" || line ~ /\?$/ { next }
  { n++ }
  END { print n + 0 }
')
[ "${COUNT:-0}" -gt "$MAX" ] || exit 0

: > "$MARK" 2>/dev/null
REASON="Your last reply ran ${COUNT} lines outside code blocks and questions (limit ${MAX}). Leave it as it is: do not rewrite, repeat or summarize it, and add nothing now. Keep the next replies to the output style: result first, one line per fact. If the user asked for this length, or it carried error output or a warning, stop again unchanged."
jq -n --arg reason "$REASON" '{decision: "block", reason: $reason}'
