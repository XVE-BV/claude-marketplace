#!/bin/sh
# setup.test.sh: /starter:setup's setup.sh against a scratch CLAUDE_CONFIG_DIR.
# Run: sh plugins/starter/tests/setup.test.sh
set -u
SETUP="$(cd "$(dirname "$0")/.." && pwd)/skills/setup/scripts/setup.sh"
pass=0 fail=0
check() { # name, expected substring, actual output
  case $3 in *"$2"*) pass=$((pass + 1)); echo "ok   $1" ;; *) fail=$((fail + 1)); echo "FAIL $1: wanted [$2] in:"; echo "$3" ;; esac
}
fresh() { CLAUDE_CONFIG_DIR=$(mktemp -d); export CLAUDE_CONFIG_DIR; }

fresh
check "bypass alone is refused" "refused bypass: judge is not on" "$(sh "$SETUP" bypass)"
check "bypass alone writes no defaultMode" "unset" "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("permissions",{}).get("defaultMode","unset"))' "$CLAUDE_CONFIG_DIR/settings.json")"

out=$(sh "$SETUP" judge bypass adaptive writingguard lengthguard codemode)
check "judge writes the overlay" "written overlay" "$out"
check "judge sets its env switch" 'written env.STARTER_JUDGE="1"' "$out"
check "adaptive thinking off" 'written env.CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING="1"' "$out"
check "writing guard on" 'written env.STARTER_WRITING_GUARD="1"' "$out"
check "length guard on" 'written env.STARTER_LENGTH_GUARD="1"' "$out"
check "bypass after a live probe" 'written permissions.defaultMode="bypassPermissions"' "$out"
out=$(sh "$SETUP" judge bypass)
check "rerun keeps the overlay" "already overlay" "$out"
check "rerun bypass is idempotent" 'already permissions.defaultMode="bypassPermissions"' "$out"

fresh
printf 'top\n<!-- BEGIN core:guidelines -->\nX\n<!-- END core:guidelines -->\nbottom\n' > "$CLAUDE_CONFIG_DIR/CLAUDE.md"
printf '{"enabledPlugins": {"core@claudecode-jev-marketplace": true}}\n' > "$CLAUDE_CONFIG_DIR/settings.json"
check "fence kept while core is enabled" "skipped rules" "$(sh "$SETUP" advisor)"
printf '{"enabledPlugins": {"core@claudecode-jev-marketplace": false}}\n' > "$CLAUDE_CONFIG_DIR/settings.json"
out=$(sh "$SETUP" advisor)
check "fence removed once core is off" "removed core:guidelines block" "$out"
check "rule file written in its place" "written rule" "$out"
check "rest of CLAUDE.md kept" "top
bottom" "$(cat "$CLAUDE_CONFIG_DIR/CLAUDE.md")"

fresh
sh "$SETUP" judge >/dev/null
check "judge without memory disables the memory rules" '"memory"' "$(cat "$CLAUDE_CONFIG_DIR/judge-rules.json")"
check "memory item lifts them" "judge memory rules on" "$(sh "$SETUP" memory)"
check "overlay no longer disables memory" '"disable": []' "$(cat "$CLAUDE_CONFIG_DIR/judge-rules.json")"
fresh
sh "$SETUP" memory judge >/dev/null
check "memory and judge together keep the rules on" '"disable": []' "$(cat "$CLAUDE_CONFIG_DIR/judge-rules.json")"

# Live hooks: off without their switch, on with it. The overlay comes from this
# scratch config dir, so the memory rule obeys the disable written above.
HOOKS="$(cd "$(dirname "$0")/../hooks" && pwd)"
MEM='{"tool_name":"Write","tool_input":{"file_path":"/u/.claude/projects/p/memory/n.md","content":"x"}}'
printf '%s' "$MEM" | STARTER_JUDGE=1 bash "$HOOKS/judge-hook.sh" >/dev/null 2>&1; check "memory write denied when memory is off" "2" "$?"
fresh
sh "$SETUP" judge >/dev/null
printf '%s' "$MEM" | STARTER_JUDGE=1 bash "$HOOKS/judge-hook.sh" >/dev/null 2>&1; check "memory write allowed while memory is on" "0" "$?"
STARTER_JUDGE= bash "$HOOKS/judge-hook.sh" < "$HOOKS/probe-payload.json" >/dev/null 2>&1; check "judge off without its switch" "0" "$?"
STARTER_JUDGE=1 bash "$HOOKS/judge-hook.sh" < "$HOOKS/probe-payload.json" >/dev/null 2>&1; check "judge denies the probe when on" "2" "$?"
# The vocabulary scan needs 150+ new words of prose.
WORDS=$(i=0; while [ $i -lt 40 ]; do printf 'we delve into it '; i=$((i + 1)); done)
WG='{"tool_name":"Write","tool_input":{"file_path":"/tmp/n.md","content":"'"$WORDS"'"}}'
out=$(printf '%s' "$WG" | STARTER_WRITING_GUARD= bash "$HOOKS/writing-guard.sh" 2>&1); check "writing-guard off without its switch" "[0:]" "[$?:$out]"
out=$(printf '%s' "$WG" | STARTER_WRITING_GUARD=1 bash "$HOOKS/writing-guard.sh" 2>&1); check "writing-guard flags tells when on" "delve" "$out"
# length-guard: 20 prose lines, against the 15-line default.
LG="$HOOKS/length-guard.sh"
long=$(i=0; while [ $i -lt 20 ]; do printf 'fact %s\n' $i; i=$((i + 1)); done)
stop() { jq -nc --arg m "$1" --argjson a "${2:-false}" --arg s "lg-test-$$" '{session_id: $s, last_assistant_message: $m, stop_hook_active: $a}'; }
out=$(stop "$long" | STARTER_LENGTH_GUARD= bash "$LG" 2>&1); check "length-guard off without its switch" "[0:]" "[$?:$out]"
out=$(stop "$long" | STARTER_LENGTH_GUARD=1 bash "$LG" 2>&1); check "length-guard blocks a long reply" '"decision": "block"' "$out"
check "length-guard names the count" "ran 20 lines" "$out"
out=$(stop "$long" true | STARTER_LENGTH_GUARD=1 bash "$LG" 2>&1); check "length-guard passes the stop after its own block" "[0:]" "[$?:$out]"
out=$(stop "$long" true | STARTER_LENGTH_GUARD=1 bash "$LG" 2>&1); check "length-guard measures a stop another hook forced" '"decision": "block"' "$out"
stop ok true | STARTER_LENGTH_GUARD=1 bash "$LG" >/dev/null 2>&1
out=$(stop "$(printf '%s\nWhich one?' "$long")" | STARTER_LENGTH_GUARD=1 bash "$LG" 2>&1); check "length-guard still flags a long reply that asks" '"decision": "block"' "$out"
stop ok true | STARTER_LENGTH_GUARD=1 bash "$LG" >/dev/null 2>&1
asks=$(printf 'line\n%.0s' 1 2 3 4 5 6 7 8 9 10; printf '## Questions\n'; printf 'context for it\n%.0s' 1 2 3 4 5 6 7 8; printf 'Which one?')
out=$(stop "$asks" | STARTER_LENGTH_GUARD=1 bash "$LG" 2>&1); check "length-guard skips the Questions block" "[0:]" "[$?:$out]"
out=$(stop "$(printf 'ok\n```\n%s\n```' "$long")" | STARTER_LENGTH_GUARD=1 bash "$LG" 2>&1); check "length-guard ignores code blocks" "[0:]" "[$?:$out]"
out=$(stop "$long" | STARTER_LENGTH_GUARD=1 STARTER_LENGTH_GUARD_MAX=25 bash "$LG" 2>&1); check "length-guard honours its limit" "[0:]" "[$?:$out]"
TR=$(mktemp)
jq -nc --arg t "$long" '{type: "assistant", message: {content: [{type: "text", text: $t}]}}' > "$TR"
out=$(jq -nc --arg p "$TR" '{transcript_path: $p}' | STARTER_LENGTH_GUARD=1 bash "$LG" 2>&1); check "length-guard falls back to the transcript" "ran 20 lines" "$out"
rm -f "$TR" "${TMPDIR:-/tmp}/starter-length-guard-none" "${TMPDIR:-/tmp}/starter-length-guard-lg-test-$$"

fresh
printf '{"skillOverrides": {"loop": "on"}}\n' > "$CLAUDE_CONFIG_DIR/settings.json"
out=$(sh "$SETUP" skills)
check "skills hides a bundled skill" 'written skillOverrides.dataviz="user-invocable-only"' "$out"
check "skills keeps an existing override" 'already skillOverrides.loop="on"' "$out"
check "skills handles namespaced names" 'written skillOverrides.anthropic-skills:pptx' "$out"

fresh
out=$(sh "$SETUP" builtins)
check "builtins turns telemetry off" 'written enabledPlugins.cc-plugin-telemetry@builtin=false' "$out"
check "builtins rerun is idempotent" 'already enabledPlugins.cc-plugin-plugin-authoring@builtin=false' "$(sh "$SETUP" builtins)"

# Rule files: a shipped version is replaced, a file you edited is kept.
# fixtures/starter-chat-old.md is the chat rule as first shipped.
SRC="$(cd "$(dirname "$0")/../skills/setup/assets/rules" && pwd)"
OLD="$(cd "$(dirname "$0")/fixtures" && pwd)/starter-chat-old.md"
same() { cmp -s "$1" "$2" && echo same || echo differs; }
crlf() { awk '{printf "%s\r\n", $0}' "$1"; }
sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; }
for a in "$SRC"/starter-*.md; do
  line="$(tr -d '\r' < "$a" | sha | cut -d' ' -f1)  ${a##*/}"
  check "hash list holds the current ${a##*/}" "[0]" "[$(tr -d '\r' < "$SRC/shipped.sha256" | grep -qxF "$line"; echo $?)]"
done

fresh
R=$CLAUDE_CONFIG_DIR/rules
check "missing rule file is written" "written rule $R/starter-advisor.md" "$(sh "$SETUP" advisor)"
check "current rule file is left" "already rule $R/starter-advisor.md" "$(sh "$SETUP" advisor)"
cp "$OLD" "$R/starter-chat.md"
check "older shipped file is replaced" "written rule $R/starter-chat.md" "$(sh "$SETUP" chat)"
check "it now matches the asset" "same" "$(same "$R/starter-chat.md" "$SRC/starter-chat.md")"
crlf "$OLD" > "$R/starter-chat.md"
check "older shipped file with CRLF is replaced" "written rule" "$(sh "$SETUP" chat)"
crlf "$SRC/starter-chat.md" > "$R/starter-chat.md"
check "current file with CRLF is left" "already rule" "$(sh "$SETUP" chat)"

echo "my own line" >> "$R/starter-advisor.md"
cp "$R/starter-advisor.md" "$CLAUDE_CONFIG_DIR/mine"
out=$(sh "$SETUP" advisor coding; echo "rc=$?")
check "edited file is reported as kept" "kept edited rule $R/starter-advisor.md" "$out"
check "a missing item in the same run is written" "written rule $R/starter-coding.md" "$out"
check "a kept file is not an error" "rc=0" "$out"
check "edited file is byte for byte untouched" "same" "$(same "$R/starter-advisor.md" "$CLAUDE_CONFIG_DIR/mine")"
check "no temp file left" "[]" "[$(ls "$R" | grep '\.tmp$')]"
check "a kept file is kept again" "kept edited rule" "$(sh "$SETUP" advisor)"
crlf "$CLAUDE_CONFIG_DIR/mine" > "$R/starter-advisor.md"
cp "$R/starter-advisor.md" "$CLAUDE_CONFIG_DIR/mine"
check "edited CRLF file is kept" "kept edited rule" "$(sh "$SETUP" advisor)"
check "edited CRLF file is untouched" "same" "$(same "$R/starter-advisor.md" "$CLAUDE_CONFIG_DIR/mine")"
cp "$SRC/starter-advisor.md" "$R/starter-writing.md"
check "another rule's hash does not count" "kept edited rule" "$(sh "$SETUP" writing)"
check "replace overwrites an edited file" "written rule $R/starter-advisor.md" "$(sh "$SETUP" replace advisor)"
check "replaced file matches the asset" "same" "$(same "$R/starter-advisor.md" "$SRC/starter-advisor.md")"
check "replace leaves a current file" "already rule" "$(sh "$SETUP" replace advisor)"

fresh
for args in "replace" "replace judge" "replace advisor nonsense"; do
  # shellcheck disable=SC2086
  out=$(sh "$SETUP" $args; echo "rc=$?")
  check "'$args' exits 2" "rc=2" "$out"
done
check "a refused replace writes nothing" "[]" "[$(ls "$CLAUDE_CONFIG_DIR")]"

# Without a sha256 tool or a hash list, a file that differs is kept.
fresh
R=$CLAUDE_CONFIG_DIR/rules
mkdir -p "$R"
cp "$OLD" "$R/starter-chat.md"
BIN=$(mktemp -d)
for t in tr cmp rm mv mkdir dirname grep awk; do ln -s "$(command -v $t)" "$BIN/$t"; done
check "no sha tool keeps a differing file" "kept edited rule" "$(PATH=$BIN "$(command -v sh)" "$SETUP" chat 2>&1)"
check "no sha tool: the file is untouched" "same" "$(same "$R/starter-chat.md" "$OLD")"
COPY=$(mktemp -d)
cp -R "$(dirname "$0")/../skills" "$(dirname "$0")/../hooks" "$COPY/"
rm -f "$COPY/skills/setup/assets/rules/shipped.sha256"
check "no hash list keeps a differing file" "kept edited rule" "$(sh "$COPY/skills/setup/scripts/setup.sh" chat 2>&1)"
check "no hash list: the file is untouched" "same" "$(same "$R/starter-chat.md" "$OLD")"

echo "setup: $pass passed, $fail failed"
[ "$fail" = 0 ]
