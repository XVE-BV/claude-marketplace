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

out=$(sh "$SETUP" judge bypass adaptive writingguard codemode)
check "judge writes the overlay" "written overlay" "$out"
check "judge sets its env switch" 'written env.STARTER_JUDGE="1"' "$out"
check "adaptive thinking off" 'written env.CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING="1"' "$out"
check "writing guard on" 'written env.STARTER_WRITING_GUARD="1"' "$out"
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

echo "setup: $pass passed, $fail failed"
[ "$fail" = 0 ]
