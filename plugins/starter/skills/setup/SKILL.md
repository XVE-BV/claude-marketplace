---
name: setup
description: Opt-in user-scope Claude Code setup that turns off auto memory, adaptive thinking, workflows, session recap, prompt suggestions, idle compaction and feedback survey, turns on Code Mode, picks the ultra-concise output style, turns on the judge-hook safety gate, writing-guard and length-guard, optionally bypassPermissions behind the judge, and installs guideline rules. Use when setting up Claude Code on a new machine or when asked to run starter setup. Permissions only through the bypass item.
disable-model-invocation: true
---

Never write key or rule file for unselected item; unselected items stay untouched, never set to opposite value. Every other settings key stays untouched.

Items, each opt-in, nothing preselected, names exactly as listed. Second question is multi-select over `idlecompact`, `style`, `survey` and `codemode`. Third question is multi-select over `judge`, `writingguard`, `bypass` and `adaptive`. Fifth question is multi-select over `skills`, `builtins` and `lengthguard`; questions 4 and 5 go in a second AskUserQuestion call, since one call holds four questions. Fourth question is multi-select over four guideline items.

Item `memory`: sets `autoMemoryEnabled` to false; Claude stops reading and writing auto memory, subagent memory included.

Item `workflows`: sets `disableWorkflows` to true; turns off dynamic workflows and bundled workflow commands.

Item `recap`: sets `awaySummaryEnabled` to false; no one-line recap on return to terminal.

Item `suggestions`: sets `promptSuggestionEnabled` to false; no grayed-out predictions in prompt.

Item `idlecompact`: sets `idleCompaction` to false; Claude Code stops compacting long conversation while terminal session sits idle. Key needs Claude Code 2.1.290 or later.

Item `survey`: sets `env.CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY` to `"1"`, only that key inside `env`, other `env` entries untouched; no session-quality rating prompt.

Item `codemode`: sets `env.CLAUDE_CODE_EXPERIMENTAL_CODE_MODE` to `"1"`, only that key inside `env`, other `env` entries untouched; turns on Code Mode (experimental) for every session.

Item `adaptive`: sets `env.CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING` to `"1"`, only that key inside `env`; thinking budget stays fixed instead of adapting per turn.

Item `skills`: sets `skillOverrides.NAME` to `"user-invocable-only"` for bundled skills most sessions never call (dataviz, schedule, loop, keybindings-help, fewer-permission-prompts, claude-approvals, plugin-authoring, init, security-review, anthropic-skills:built-in-browser, anthropic-skills:chrome-browser, anthropic-skills:computer-use, anthropic-skills:deep-research, anthropic-skills:docs, anthropic-skills:docx, anthropic-skills:google-workspace, anthropic-skills:import-memory, anthropic-skills:morning, anthropic-skills:pdf, anthropic-skills:pptx, anthropic-skills:skill-creator, anthropic-skills:xlsx); they leave the skill listing every session pays for, `/NAME` still runs them. Names already in `skillOverrides` keep their value.

Item `builtins`: sets `enabledPlugins` to `false` for Claude Code built-in plugins that give a session nothing: `cc-plugin-telemetry@builtin` (lets plugins send analytics events) and `cc-plugin-plugin-authoring@builtin` (plugin-writing skill). Privacy, AGENTS.md support and spinner verbs stay on. Explicit values already set stay.

Item `judge`: sets `env.STARTER_JUDGE` to `"1"` and writes an empty overlay `judge-rules.json` when absent. Turns on this plugin's PreToolUse judge-hook: deny, allow, gated and escalate rules (destructive filesystem, git, database and cloud commands; secrets; privilege; dependency pins escalate to a `claude -p` check). Complete ruleset ships with the plugin and updates with it; overlay keys `rules`, `only`, `disable`, `override` customize it. Needs `bash` and `jq`. Fresh overlay disables the `memory` rule category unless `memory` is selected now or `autoMemoryEnabled` is already false; item `memory` lifts that disable (prints `judge memory rules on`).

Item `writingguard`: sets `env.STARTER_WRITING_GUARD` to `"1"`; PostToolUse hook flags AI writing tells in newly written prose files.

Item `lengthguard`: sets `env.STARTER_LENGTH_GUARD` to `"1"`; Stop hook flags a final reply over 15 lines, not counting code blocks, questions or a Questions block, by blocking the stop once (`env.STARTER_LENGTH_GUARD_MAX` changes the limit).

Item `bypass`: sets `permissions.defaultMode` to `"bypassPermissions"`, only when judge is on (selected now or earlier) and the judge denies the shipped probe; otherwise refused and nothing written.

Item `style`: sets `outputStyle` to `starter:ultra-concise`, output style this plugin ships; fragments, result first, tables and diagrams over prose, no preamble or recap; errors, warnings, destructive confirmations keep full detail. Applies to main conversation, not to other subagents.

Item `advisor`: installs rule file `starter-advisor.md`; advisor checkpoints, decisive thinking, compaction survival.

Item `chat`: installs rule file `starter-chat.md`; TL;DR user-facing messages, questions only at bottom, one line for hook- or nudge-started turns.

Item `coding`: installs rule file `starter-coding.md`; think before coding, simplicity, surgical changes, goal-driven work, review mindset.

Item `writing`: installs rule file `starter-writing.md`; human prose with banned-word list, written artifacts only (commit messages, PR descriptions, READMEs, docs, code comments).

Target is `settings.json` and `rules/` in `CLAUDE_CONFIG_DIR`, else `~/.claude`; `rules/` is user-level rules folder, loaded every session at launch. Selected settings item overwrites existing value of its key. Script creates no backup files and replaces `settings.json` atomically; writes nothing when every selected key already holds its value, creates file when missing, exits 1 naming file on invalid JSON object. Rule item copies its asset as LF when the file is missing or still holds a version the plugin shipped (hashes in `assets/rules/shipped.sha256`); a file the user edited is left alone and printed as `kept edited rule PATH`. Only the word `replace` before the rule names overwrites it. `CLAUDE.md` holding `core:guidelines` fence -> while `core` or `core-claude` is enabled, script skips every rule item; otherwise it cuts the fence out (no backup) and writes the rule files.

```mermaid
flowchart TD
  ask["AskUserQuestion, first call, three questions: multiSelect memory, workflows, recap, suggestions; multiSelect idlecompact, style, survey, codemode; multiSelect judge, writingguard, bypass, adaptive"] --> ask2["AskUserQuestion, second call: multiSelect advisor, chat, coding, writing; multiSelect skills, builtins, lengthguard"] --> any{"any item selected"}
  any -->|no| stop["stop, run nothing"]
  any -->|yes| os{"$env:OS is Windows_NT, or uname -s starts with MINGW, MSYS or CYGWIN"}
  os -->|yes| win["Windows command with selected names"]
  os -->|no| nix["macOS or Linux command with selected names"]
  win & nix --> kept{"a kept edited rule line"}
  kept -->|no| report["report one line per item"] --> done["stop"]
  kept -->|yes| ask3["show the difference; AskUserQuestion per file, keep first"] --> agreed{"user agreed to replace"}
  agreed -->|no| report
  agreed -->|yes| rerun["same command with replace and the agreed names"] --> report
```

Windows command: `powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/setup.ps1"` followed by selected names, space-separated.

macOS or Linux command: `sh "${CLAUDE_SKILL_DIR}/scripts/setup.sh"` followed by selected names, space-separated; settings items need `python3`.

Script prints `created PATH`, `written overlay PATH`, `already overlay PATH`, `refused bypass: ...`, `removed core:guidelines block ...`, `written KEY=VALUE`, `already KEY=VALUE`, `written rule PATH`, `already rule PATH`, `kept edited rule PATH`, `skipped rules: ...`. Line starting `invalid JSON object`, `missing asset` or `needs python3` -> relay verbatim, stop.

After script: report per selected item written or already held; list unselected items as untouched.

After `kept edited rule PATH`: show the difference between that file and `${CLAUDE_SKILL_DIR}/assets/rules/starter-NAME.md`, then ask with AskUserQuestion, one question per kept file, keep as the first and recommended option, before anything is replaced. Rerun the same command with `replace NAME ...`, naming only the files the user agreed to replace; none agreed -> no rerun. `replace` is never offered as a setup item.

After any rule item: tell user personal lines are safest in a file of their own in `rules/`, which setup never touches.

After `skipped rules`: tell user `core` or `core-claude` still owns the guidelines block; uninstall it, then rerun to move to rule files.

After `judge`, `writingguard` or `lengthguard` written: tell user it takes effect from the next session (restart), and `bypass` is the only item that changes permissions.

After `refused bypass`: relay the reason; nothing about permissions changed.

After rule item written: tell user each rule file costs input tokens every session (about 350 advisor, 200 chat, 320 coding, 270 writing), loads from next session, and deleting `rules/starter-NAME.md` removes it.

After `idlecompact` written or held: tell user first message after prompt cache expires (about one hour idle) now resends whole conversation uncached, and `/compact` and auto-compact still work.

After `style` written or held: tell user `/output-style` lists it as `starter:ultra-concise`, it loads only while this plugin is enabled, and project settings override user scope.

After `survey` written or held: tell user env change applies from next session; current session still shows prompt.

After `memory` written or held: tell user repository settings file overrides user scope when it sets `autoMemoryEnabled`, and existing memory files stay on disk unloaded.

After any settings write: tell user running sessions reload settings on save; `/status` shows loaded sources and `claude doctor` lists rejected entries.
