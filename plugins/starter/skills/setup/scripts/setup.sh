#!/bin/sh
# Opt-in user-scope Claude Code preferences.
# Args: workflows memory recap suggestions idlecompact style survey codemode adaptive skills builtins judge writingguard lengthguard bypass advisor chat coding writing
# Extra word: replace (with rule items only) overwrites a rule file you edited.
set -eu

dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
file=$dir/settings.json
src=$(cd "$(dirname "$0")" && pwd)/../assets/rules
names="workflows memory recap suggestions idlecompact style survey codemode adaptive skills builtins judge writingguard lengthguard bypass advisor chat coding writing"

# settings item: name -> "key value"
spec_of() {
  case $1 in
    workflows) echo "disableWorkflows true" ;;
    memory) echo "autoMemoryEnabled false" ;;
    recap) echo "awaySummaryEnabled false" ;;
    suggestions) echo "promptSuggestionEnabled false" ;;
    idlecompact) echo "idleCompaction false" ;;
    style) echo 'outputStyle "starter:ultra-concise"' ;;
    survey) echo 'env.CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY "1"' ;;
    codemode) echo 'env.CLAUDE_CODE_EXPERIMENTAL_CODE_MODE "1"' ;;
    adaptive) echo 'env.CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING "1"' ;;
    judge) echo 'env.STARTER_JUDGE "1"' ;;
    writingguard) echo 'env.STARTER_WRITING_GUARD "1"' ;;
    lengthguard) echo 'env.STARTER_LENGTH_GUARD "1"' ;;
    *) return 1 ;;
  esac
}

# rule item: name -> file name under assets/rules and under $dir/rules
rule_of() {
  case $1 in
    advisor|chat|coding|writing) echo "starter-$1.md" ;;
    *) return 1 ;;
  esac
}

# is_object: file holds a JSON object. get KEY: current value as JSON, or "unset".
# put KEY VALUE: rewrite the file with KEY set. Dotted KEY names a nested key; missing parents become objects.
is_object() {
  python3 -c 'import json,sys; assert isinstance(json.load(open(sys.argv[1], encoding="utf-8-sig")), dict)' "$file" 2>/dev/null
}
get() {
  python3 -c 'import json,sys; d=json.load(open(sys.argv[1], encoding="utf-8-sig"))
for k in sys.argv[2].split(".")[:-1]: d=d.get(k) if isinstance(d.get(k), dict) else {}
k=sys.argv[2].split(".")[-1]; print(json.dumps(d[k]) if k in d else "unset")' "$file" "$1"
}
put() {
  python3 -c 'import json,sys; r=d=json.load(open(sys.argv[1], encoding="utf-8-sig"))
for k in sys.argv[2].split(".")[:-1]: d[k]=d[k] if isinstance(d.get(k), dict) else {}; d=d[k]
d[sys.argv[2].split(".")[-1]]=json.loads(sys.argv[3]); open(sys.argv[1] + ".tmp", "w", encoding="utf-8", newline="\n").write(json.dumps(r, indent=2, ensure_ascii=False) + "\n")' "$file" "$1" "$2"
  mv "$file.tmp" "$file"
}

# shipped FILE NAME: FILE, CR removed, is a version of rule NAME listed in
# shipped.sha256. No sha256 tool or no list answers no, so the file is kept.
shipped() {
  if command -v sha256sum >/dev/null 2>&1; then h=$(tr -d '\r' < "$1" | sha256sum)
  elif command -v shasum >/dev/null 2>&1; then h=$(tr -d '\r' < "$1" | shasum -a 256)
  else return 1
  fi
  tr -d '\r' 2>/dev/null < "$src/shipped.sha256" | grep -qxF "${h%% *}  $2"
}
# install_rule NAME: copy asset to $dir/rules as LF. A file that differs is
# replaced only when it is a shipped version or the run says replace.
install_rule() {
  f=$(rule_of "$1")
  s=$src/$f
  t=$dir/rules/$f
  [ -f "$s" ] || { echo "missing asset: $s"; exit 1; }
  mkdir -p "$dir/rules"
  tr -d '\r' < "$s" > "$t.tmp"
  if [ -f "$t" ]; then
    if tr -d '\r' < "$t" | cmp -s - "$t.tmp"; then
      rm "$t.tmp"
      echo "already rule $t"
      return 0
    fi
    if [ $replace = 0 ] && ! shipped "$t" "$f"; then
      rm "$t.tmp"
      echo "kept edited rule $t"
      return 0
    fi
  fi
  mv "$t.tmp" "$t"
  echo "written rule $t"
}

[ $# -gt 0 ] || { echo "usage: setup.sh $names"; exit 2; }
settings=0
ruleitems=0
replace=0
for name in "$@"; do
  if spec_of "$name" >/dev/null 2>&1 || [ "$name" = bypass ] || [ "$name" = skills ] || [ "$name" = builtins ]; then settings=1
  elif rule_of "$name" >/dev/null 2>&1; then ruleitems=1
  elif [ "$name" = replace ]; then replace=1
  else echo "unknown name: $name ($names)"; exit 2
  fi
done
[ $replace = 0 ] || [ $ruleitems = 1 ] || { echo "usage: setup.sh replace RULE... (advisor chat coding writing)"; exit 2; }

if [ $settings = 1 ]; then
  python3 -c 'pass' >/dev/null 2>&1 || { echo "needs python3: xcode-select --install (macOS), apt install python3 (Linux)"; exit 1; }
  if [ -f "$file" ]; then
    [ -s "$file" ] && ! is_object && { echo "invalid JSON object: $file"; exit 1; }
    [ -s "$file" ] || printf '{}\n' > "$file"
  else
    mkdir -p "$dir"
    printf '{}\n' > "$file"
    echo "created $file"
  fi
fi

# A core:guidelines block in CLAUDE.md (left by the retired core / core-claude
# setups) holds the same guidance. While one of those plugins is still enabled it
# owns the block, so rule items are skipped; otherwise the block is cut out
# and the rule files replace it. No backup file is written.
skip_rules=0
if [ $ruleitems = 1 ] && [ -f "$dir/CLAUDE.md" ] && grep -q 'BEGIN core:guidelines' "$dir/CLAUDE.md"; then
  if [ -f "$file" ] && python3 -c 'import json,sys; e=json.load(open(sys.argv[1], encoding="utf-8-sig")).get("enabledPlugins") or {}; sys.exit(0 if any(v and k.split("@")[0] in ("core","core-claude") for k,v in e.items()) else 1)' "$file" 2>/dev/null; then
    echo "skipped rules: CLAUDE.md has core:guidelines and core or core-claude is still enabled"
    skip_rules=1
  else
    awk '/<!-- BEGIN core:guidelines -->/{s=1} !s{print} /<!-- END core:guidelines -->/{s=0; next}' "$dir/CLAUDE.md" > "$dir/CLAUDE.md.tmp"
    mv "$dir/CLAUDE.md.tmp" "$dir/CLAUDE.md"
    echo "removed core:guidelines block from $dir/CLAUDE.md"
  fi
fi

hooks=$(cd "$(dirname "$0")/../../../hooks" && pwd)
# write_overlay MEMOFF: empty judge-rules.json overlay, only when absent. The
# shipped "memory" rules deny writes into Claude's memory folders; they belong
# to the memory item, so a fresh overlay disables them unless memory is off.
write_overlay() {
  o=$dir/judge-rules.json
  if [ -f "$o" ]; then echo "already overlay $o"; return 0; fi
  if [ "$1" = 1 ]; then d='[]'; else d='["memory"]'; fi
  printf '%s\n' '{"_comment": "Local overlay for the starter judge. The complete ruleset ships with the plugin (hooks/judge-rules.json); this file only customizes it. rules: local additions, evaluated first. only: keep just these shipped ids or _category values. disable: drop these (\"memory\" stays here until /starter:setup memory turns auto memory off). override: rule id -> partial rule, shallow-merged in place.", "rules": [], "only": [], "disable": '"$d"', "override": {}}' > "$o"
  echo "written overlay $o"
}
# memory_rules_on: memory item lifts the "memory" disable from an existing overlay.
memory_rules_on() {
  o=$dir/judge-rules.json
  [ -f "$o" ] || return 0
  python3 -c 'import json,sys; p=sys.argv[1]; d=json.load(open(p, encoding="utf-8-sig"))
if "memory" not in (d.get("disable") or []): sys.exit(1)
d["disable"]=[x for x in d["disable"] if x!="memory"]; open(p,"w",encoding="utf-8",newline="\n").write(json.dumps(d, indent=2, ensure_ascii=False)+"\n")' "$o" 2>/dev/null && echo "judge memory rules on in $o" || true
}
# skills: bundled skills most sessions never call leave the per-session skill
# listing (skillOverrides NAME = "user-invocable-only"); their /commands stay.
# Only names not already overridden are written, so a choice you made stays.
hidden_skills="dataviz schedule loop keybindings-help fewer-permission-prompts claude-approvals plugin-authoring init security-review anthropic-skills:built-in-browser anthropic-skills:chrome-browser anthropic-skills:computer-use anthropic-skills:deep-research anthropic-skills:docs anthropic-skills:docx anthropic-skills:google-workspace anthropic-skills:import-memory anthropic-skills:morning anthropic-skills:pdf anthropic-skills:pptx anthropic-skills:skill-creator anthropic-skills:xlsx"
set_skills() {
  for s in $hidden_skills; do
    cur=$(get "skillOverrides.$s")
    if [ "$cur" = unset ]; then put "skillOverrides.$s" '"user-invocable-only"'; echo "written skillOverrides.$s=\"user-invocable-only\""
    else echo "already skillOverrides.$s=$cur"; fi
  done
}
# builtins: Claude Code's built-in plugins that give a session nothing:
# telemetry (lets plugins send analytics) and plugin-authoring (a skill for
# writing Claude Code plugins). enabledPlugins NAME = false; an explicit value
# already set is left alone.
off_builtins="cc-plugin-telemetry@builtin cc-plugin-plugin-authoring@builtin"
set_builtins() {
  for b in $off_builtins; do
    cur=$(get "enabledPlugins.$b")
    if [ "$cur" = unset ]; then put "enabledPlugins.$b" false; echo "written enabledPlugins.$b=false"
    else echo "already enabledPlugins.$b=$cur"; fi
  done
}
# bypass: only on top of a live judge. Needs env.STARTER_JUDGE="1" in settings
# and a real deny from the hook on the shipped probe.
set_bypass() {
  if [ "$(get env.STARTER_JUDGE)" != '"1"' ]; then echo "refused bypass: judge is not on (select judge too)"; return 0; fi
  command -v jq >/dev/null 2>&1 || { echo "refused bypass: the judge needs jq"; return 0; }
  STARTER_JUDGE=1 bash "$hooks/judge-hook.sh" < "$hooks/probe-payload.json" >/dev/null 2>&1 && rc=0 || rc=$?
  if [ "$rc" != 2 ]; then echo "refused bypass: judge probe did not deny (exit $rc)"; return 0; fi
  if [ "$(get permissions.defaultMode)" = '"bypassPermissions"' ]; then echo 'already permissions.defaultMode="bypassPermissions"'; return 0; fi
  put permissions.defaultMode '"bypassPermissions"'
  echo 'written permissions.defaultMode="bypassPermissions"'
}

for name in "$@"; do
  [ "$name" = bypass ] && continue
  [ "$name" = replace ] && continue
  if [ "$name" = skills ]; then set_skills; continue; fi
  if [ "$name" = builtins ]; then set_builtins; continue; fi
  if [ "$name" = judge ]; then
    memoff=0
    case " $* " in *" memory "*) memoff=1 ;; esac
    [ -f "$file" ] && [ "$(get autoMemoryEnabled)" = false ] && memoff=1
    write_overlay $memoff
  fi
  [ "$name" = memory ] && memory_rules_on
  if spec=$(spec_of "$name" 2>/dev/null); then
    key=${spec% *}
    val=${spec#* }
    if [ "$(get "$key")" = "$val" ]; then
      echo "already $key=$val"
      continue
    fi
    put "$key" "$val"
    echo "written $key=$val"
  else
    [ $skip_rules = 1 ] && continue
    install_rule "$name"
  fi
done

# bypass last, so a judge item in the same run counts.
for name in "$@"; do [ "$name" = bypass ] && set_bypass; done
exit 0
