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

echo "setup: $pass passed, $fail failed"
[ "$fail" = 0 ]
