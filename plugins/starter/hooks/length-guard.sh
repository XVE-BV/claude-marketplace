#!/bin/bash
# length-guard.sh: Stop hook. Flags a final reply that runs more than
# STARTER_LENGTH_GUARD_MAX lines (default 15) outside fenced code blocks and
# asks the user nothing. It blocks the stop once with a short note, so the
# reply stays as written and the next ones come back to the output style; a
# second stop in the same turn (stop_hook_active) always passes. Blank lines
# and code blocks do not count, since error output and failing tests keep
# their full length under the style. Fails open on infrastructure errors.

set -uo pipefail

# starter: opt-in. Off unless /starter:setup item `lengthguard` set
# env.STARTER_LENGTH_GUARD="1" in settings.json.
[ "${STARTER_LENGTH_GUARD:-}" = 1 ] || exit 0

command -v jq >/dev/null 2>&1 || exit 0
INPUT=$(cat)

# jq.exe under Git Bash writes CRLF; strip it before comparing.
ACTIVE=$(printf '%s' "$INPUT" | jq -r '.stop_hook_active // false' 2>/dev/null | tr -d '\r')
[ "$ACTIVE" = true ] && exit 0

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

# Prose lines: outside fences, not blank. A prose line ending in "?" (bold
# and trailing spaces ignored) is a question to the user, and a reply that
# asks one may carry the context it needs.
read -r LINES ASKS <<EOF
$(printf '%s\n' "$LAST" | awk '
  /^[[:space:]]*```/ { in_code = !in_code; next }
  in_code { next }
  { line = $0; gsub(/[*[:space:]]+$/, "", line) }
  line == "" { next }
  { n++ }
  line ~ /\?$/ { q++ }
  END { print n + 0, q + 0 }
')
EOF
[ "${ASKS:-0}" -gt 0 ] && exit 0
[ "${LINES:-0}" -gt "$MAX" ] || exit 0

REASON="Your last reply ran ${LINES} lines outside code blocks (limit ${MAX}) and asked nothing. Leave it as it is: do not rewrite, repeat or summarize it, and add nothing now. Keep the next replies to the output style: result first, one line per fact. If the user asked for this length, or it carried error output or a warning, stop again unchanged."
jq -n --arg reason "$REASON" '{decision: "block", reason: $reason}'
