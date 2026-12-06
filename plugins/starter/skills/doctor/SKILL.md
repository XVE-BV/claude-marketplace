---
name: doctor
description: Read-only health check of the starter install. Proves the judge-hook gate by running it, flags bypassPermissions without a live judge, checks the overlay, the guard switches, leftover core/core-claude wiring and duplicate guidelines. Use when hooks look inert, after a plugin update, or before trusting bypass mode. Writes nothing.
disable-model-invocation: true
---

Run this block with Bash, then report each line. Any line starting `PROBLEM` goes first, with its fix; `ok` lines go in one short list. Change nothing.

```bash
D="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; S="$D/settings.json"; P="${CLAUDE_PLUGIN_ROOT}"
command -v jq >/dev/null 2>&1 || { echo 'PROBLEM jq missing: the judge-hook needs it (brew install jq, apt install jq, winget install jqlang.jq)'; exit 0; }
[ -f "$S" ] || { echo "PROBLEM no $S: run /starter:setup"; exit 0; }
jq -e 'type == "object"' "$S" >/dev/null 2>&1 || { echo "PROBLEM $S is not a JSON object"; exit 0; }
on() { [ "$(jq -r --arg k "$1" '.env[$k] // ""' "$S")" = 1 ]; }
jq -e '(.enabledPlugins // {}) | to_entries | any((.key | startswith("starter@")) and .value == true)' "$S" >/dev/null 2>&1 \
  && echo 'ok starter plugin enabled' || echo 'PROBLEM starter plugin not enabled in settings.json: its hooks do not run'
if on STARTER_JUDGE; then
  STARTER_JUDGE=1 bash "$P/hooks/judge-hook.sh" < "$P/hooks/probe-payload.json" >/dev/null 2>&1
  [ $? = 2 ] && echo 'ok judge on and LIVE (denied the probe end to end)' \
    || echo 'PROBLEM judge switched on but did not deny the probe: check jq and that the overlay does not disable privilege.sudo'
else
  echo 'ok judge off (item judge not selected)'
fi
if [ "$(jq -r '.permissions.defaultMode // ""' "$S")" = bypassPermissions ]; then
  on STARTER_JUDGE && echo 'ok bypassPermissions on, gated by the judge' \
    || echo 'PROBLEM bypassPermissions is on with the judge OFF: nothing gates tool calls. Run /starter:setup judge, or remove permissions.defaultMode'
fi
on STARTER_WRITING_GUARD && echo 'ok writing-guard on' || echo 'ok writing-guard off'
O="$D/judge-rules.json"
if [ -f "$O" ]; then
  jq -e 'type == "object"' "$O" >/dev/null 2>&1 && echo "ok overlay $O parses ($(jq '(.rules // []) | length' "$O") local rules, disable: $(jq -c '.disable // []' "$O"))" \
    || echo "PROBLEM overlay $O is not valid JSON: the judge ignores it until fixed"
fi
jq -e '(.enabledPlugins // {}) | to_entries | any(((.key | split("@")[0]) == "core" or (.key | split("@")[0]) == "core-claude") and .value == true)' "$S" >/dev/null 2>&1 \
  && echo 'PROBLEM core or core-claude is still enabled: a second judge fires on every call. Uninstall it' || echo 'ok no core/core-claude beside starter'
jq -e '.statusLine.command // "" | test("core-hud")' "$S" >/dev/null 2>&1 && echo 'PROBLEM statusLine still runs the retired core-hud.sh: remove statusLine' || true
if [ -f "$D/CLAUDE.md" ] && grep -q 'BEGIN core:guidelines' "$D/CLAUDE.md"; then
  ls "$D"/rules/starter-*.md >/dev/null 2>&1 && echo 'PROBLEM guidelines load twice: CLAUDE.md core:guidelines block AND rules/starter-*.md. Rerun /starter:setup with the rule items to drop the block' \
    || echo 'PROBLEM CLAUDE.md still holds the old core:guidelines block: rerun /starter:setup with the rule items to move it to rule files'
fi
```
