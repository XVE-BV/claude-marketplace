# starter

Starter settings for Claude Code: `/starter:setup` and `/starter:doctor`, which never trigger on their own; `session-handoff`, a structured end-of-session summary before `/clear` (triggers on "session handoff", "wrap up session"); three guard hooks that stay off until setup turns them on; and one output style, `ultra-concise`.

`setup` asks which user-scope preferences to apply, and writes only those to `settings.json` and `rules/` (in `CLAUDE_CONFIG_DIR`, else `~/.claude`):

| Item | Key it sets | Effect |
|------|-------------|--------|
| `memory` | `autoMemoryEnabled: false` | Claude stops reading and writing auto memory, subagent memory included. |
| `workflows` | `disableWorkflows: true` | Dynamic workflows and the bundled workflow commands are off. |
| `recap` | `awaySummaryEnabled: false` | No one-line recap when you come back to the terminal. |
| `suggestions` | `promptSuggestionEnabled: false` | No grayed-out predictions in the prompt. |
| `idlecompact` | `idleCompaction: false` | No compaction of a long conversation while the terminal sits idle. Needs Claude Code 2.1.290 or later. The first message after the one-hour prompt cache expires then resends the whole conversation uncached; `/compact` and auto-compact still work. |
| `survey` | `env.CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY: "1"` | No session-quality rating prompt. Only that entry inside `env` is set; other `env` entries stay. Applies from the next session. |
| `codemode` | `env.CLAUDE_CODE_EXPERIMENTAL_CODE_MODE: "1"` | Code Mode (experimental) on in user scope. Only that entry inside `env` is set. Applies from the next session. |
| `adaptive` | `env.CLAUDE_CODE_DISABLE_ADAPTIVE_THINKING: "1"` | Fixed thinking budget instead of adaptive. Only that entry inside `env` is set. |
| `skills` | `skillOverrides.NAME: "user-invocable-only"` for 22 bundled skills | Drops bundled skills most sessions never call (dataviz, schedule, loop, keybindings-help, init, security-review, plugin-authoring, the Office/browser/Google `anthropic-skills:*` set and others; full list in `setup.sh`) from the skill listing each session loads. Their `/commands` still work. Kept listed: `update-config`, `code-review`, `simplify`, `claude-api`, `run`. Names you already overrode are left alone. |
| `builtins` | `enabledPlugins` `cc-plugin-telemetry@builtin` and `cc-plugin-plugin-authoring@builtin` set to `false` | Turns off two built-in plugins with no benefit to a session: plugin analytics telemetry and the plugin-authoring skill. Privacy (blocks your email as a client ID), AGENTS.md support and spinner verbs stay on. `claude plugin list` shows them under Built-in plugins. |
| `judge` | `env.STARTER_JUDGE: "1"`, plus `judge-rules.json` (empty overlay, only when absent) | Turns on the judge-hook (below). Needs `bash` and `jq`. |
| `writingguard` | `env.STARTER_WRITING_GUARD: "1"` | Turns on the writing-guard (below). |
| `lengthguard` | `env.STARTER_LENGTH_GUARD: "1"` | Turns on the length-guard (below). |
| `bypass` | `permissions.defaultMode: "bypassPermissions"` | No permission prompts; the judge is the gate. Refused, with nothing written, unless the judge is on and denies the shipped probe. |
| `style` | `outputStyle: "starter:ultra-concise"` | Selects the output style below. |
| `advisor` | `rules/starter-advisor.md` | Advisor checkpoints, decisive thinking, compaction survival. About 350 tokens. |
| `chat` | `rules/starter-chat.md` | TL;DR user-facing messages, questions only at the bottom, one line for a turn a hook or nudge started. About 200 tokens. |
| `coding` | `rules/starter-coding.md` | Think before coding, simplicity, surgical changes, goal-driven work, review mindset. About 320 tokens. |
| `writing` | `rules/starter-writing.md` | Human prose with a banned-word list, for written artifacts only (commit messages, PR descriptions, READMEs, docs, code comments). About 270 tokens. |

The four rule files go in `~/.claude/rules/`, the documented user-level rules folder, which loads at launch in every project. Each costs input tokens in every session, so pick only what you want; deleting a file removes it. The text is the guideline set from `core-claude`'s `CLAUDE.md` block, without its org-specific lines, and with the Writing rule limited to written artifacts so it does not fight an output style. If your `CLAUDE.md` holds a `core:guidelines` block from the retired `core` / `core-claude` setups, the rule items skip while one of those plugins is enabled; once it is not, they cut the block out and write the rule files instead (no backup file). Nothing else in `CLAUDE.md` is touched. A changed rule file is overwritten with no backup, so keep hand edits elsewhere.

## Guards

Three hooks ship with the plugin and update with it. All are OFF until their setup item sets the env switch, so enabling `starter` alone changes nothing.

- **judge-hook** (PreToolUse, every tool): a rules engine that denies, allows, gates or escalates tool calls. It reads invoked commands, not text, so reading a file that names `rm -rf` is fine and running it is not. Covers destructive filesystem, git (force push, protected branches, `reset --hard`), database and cloud commands, secrets, privilege, and dependency version pins (escalated to a one-shot `claude -p` check). Skyline MCP tools are judged like the built-in ones, and so are PowerShell and any other tool whose input has a `command` string. The scanner models POSIX shells only, so for those tools the privilege and power rules read the raw command text (the command, never its description). PowerShell's own `Remove-Item -Recurse` on an absolute or home path, `Stop-Computer`, `Restart-Computer` and `Format-Volume` have rules too. The complete ruleset is `hooks/judge-rules.json`; `~/.claude/judge-rules.json` is an overlay (`rules` added first, `only`, `disable`, `override` by rule id). Its `memory` rules (deny writes into Claude's memory folders) enforce the `memory` item: a fresh overlay disables them unless auto memory is off, and the `memory` item turns them back on. A call no rule matches starts three processes (`jq`, `perl` for shell calls, `grep`); the compiled rules are cached per user in `$TMPDIR` and rebuilt whenever the shipped rules or the overlay change. `/starter:doctor` proves the gate by running it and flags `bypassPermissions` without a live judge. Tests: `bash plugins/starter/tests/judge-hook.test.sh`.
- **writing-guard** (PostToolUse, Write/Edit): flags AI writing tells (the `writing` rule's banned words, em-dash density) in newly written prose only, never the rest of a file.
- **length-guard** (Stop): when the final reply runs more than 15 lines, not counting blank lines, fenced code blocks, lines ending in a question mark, or anything under a Questions heading, it blocks the stop once with a short note: leave the reply as it is, add nothing, and keep the next replies to the output style. The reply stays on screen; the note is for the model, and answering it costs one more short turn. A stop forced by another Stop hook is still measured, since the recap written after a hook's block is the common case; only the stop right after length-guard's own block passes (a per-session marker in `$TMPDIR`). The note says to stop again unchanged when the length was asked for or carried errors or warnings. `STARTER_LENGTH_GUARD_MAX` sets another limit. Reads `last_assistant_message`, falling back to the transcript.

## ultra-concise

An output style (`output-styles/ultra-concise.md`), listed by `/output-style` as `starter:ultra-concise`. Responses are fragments with the result first, and no greeting, narration, recap or offer of more help. A table replaces prose for comparisons and option sets, and a diagram replaces prose for flows, sequences, dependencies and architecture, whenever either explains faster. Diagrams are drawn with box-drawing characters and arrows in a fenced block under 80 columns, not Mermaid, so they read as visuals in the terminal. A status table appears only when you ask for status or a milestone lands (merge, release, incident); a skill or hook that asks for one otherwise gets a single status line. A turn started by a hook, a nudge or a peer message gets one line or nothing, and evidence already in a file, PR, issue or log is linked, not pasted. An answer ends at its last table, diagram or code block; only a warning or a required next step may follow, never notes or a summary. Error messages, failing test output, security and data-loss warnings, destructive-action confirmations and anything you asked to have explained keep their full length. It keeps Claude Code's coding instructions (`keep-coding-instructions: true`) and applies to the main conversation, not to other subagents. It exists only while `starter` is enabled; without it, `outputStyle` falls back to Default. The built-in `Concise` style is the milder alternative.

Nothing is preselected. A key you don't pick is never touched, and a key you pick overwrites its current value. The script leaves no backup files; it replaces `settings.json` atomically (temp file, then rename). It writes nothing when every picked key already holds its value, creates the file if it is missing, and refuses an invalid file without changing it.

Windows uses `scripts/setup.ps1` (PowerShell 5.1 or 7). macOS and Linux use `scripts/setup.sh`, which needs `python3` (on a Mac, `xcode-select --install` provides it).

A repository's own settings file overrides user scope when it sets the same key, so a project can turn auto memory back on. Existing memory files stay on disk; they just aren't loaded.

Permissions change only through `bypass`, and only on top of a live judge.
