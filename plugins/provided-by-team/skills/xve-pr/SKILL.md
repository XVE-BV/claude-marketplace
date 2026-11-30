---
name: xve-pr
description: When work is done, give the branch name, commit message, PR title and PR description for the current changes, and write the CHANGELOG_ENTRY.md line, following the XVE conventions. CHANGELOG_ENTRY.md is the only file it changes; never creates branches, commits or PRs.
argument-hint: "[JIRA-KEY]"
disable-model-invocation: true
model: inherit
effort: low
allowed-tools: Read AskUserQuestion Bash(git status *) Bash(git diff *) Bash(git log *) Bash(git branch --show-current) Bash(git rev-parse *) Bash(${CLAUDE_SKILL_DIR}/write-changelog-entry.sh *) mcp__atlassian__getJiraIssue
disallowed-tools: Edit Write NotebookEdit
hooks:
  PreToolUse:
    - matcher: "*"
      hooks:
        - type: command
          command: "/usr/bin/python3 -I \"${CLAUDE_PLUGIN_ROOT}/skills/xve-pr/guard.py\""
---

Give the branch name, commit message, PR title and PR description for the current changes, and
write the changelog entry. $ARGUMENTS

Current branch: !`git branch --show-current`
Working tree:
```!
git status --short
```

Constants (Jira key regex, cloudId, changelog projects, local config) are in constants.md,
already in context. Do not read the rubric.

## Step 1: Gather (max 5 tool calls)
1. **What changed:** first what this conversation already knows (a Kern, ticket draft or
   xve-build report gives key, type, impact and done-when). Only if that is not enough:
   `git diff HEAD --stat`, then `git diff HEAD` on the files that matter.
2. **Jira key:** the argument, then the current branch above, then this conversation. None? Ask
   with AskUserQuestion. Never invent one.
3. **Ticket title and type** not in this conversation? One `getJiraIssue` call, fields summary
   and issuetype only.
4. **Scope:** always `git diff main...HEAD --stat` (base other than main? use that), plus the
   working tree above. Local config (constants.md) and big unrelated changes (whole files
   reformatted, files the ticket does not need) go in the "Eerst opkuisen" block. Small cleanups
   in files the PR touches anyway are fine.

Never run tests, linters or builds. Never create a branch, commit, push or PR. A guard hook
blocks every tool except read-only git, the Jira lookup, AskUserQuestion and the script below.

## Step 2: Write
**Branch**
- Already on a branch with the key? Use it as it is.
- Otherwise `<fix|feature|chore>/<KEY>-<2-5-word-english-slug>` (Bug → fix, Story → feature, Task → chore).
- e.g. `fix/GDW-1675-invalid-dagprijzen-date-404`

**Commit:** `<KEY>: <what it does>`, imperative, English, max ~72 chars.
e.g. `GDW-1675: Return 404 for invalid date on dagprijzen route`

**PR title:** `<KEY> <what it does>`, imperative, English, max ~70 chars. The key must be in it
(xve-review uses it).

**PR description:** one line, max 2 sentences, English, plain "do X, fix Y" style, no lists or headings.
- Sentence 1: what the user notices now. Sentence 2: what was wrong.
- Covers only some done-when lines (a split)? One extra sentence: "Covers done-when 1 and 2; 3 follows in <KEY>."
- e.g. `Opening /dagprijzen with an invalid date now shows a 404 instead of an error page. The date was not validated, which caused 94 errors in production.`

**Changelog entry** (always, unless the repo has none)
- `git log -1 --oneline -- CHANGELOG_ENTRY.md` empty and no such file? The repo has no changelog
  rule: skip this block and its label.
- Read `CHANGELOG_ENTRY.md` in the repo root first. A line that passes these rules stays.
- Nothing user-visible (refactor, tests, CI, tooling)? Exactly `none`.
- Otherwise Dutch, max 300 chars, 1–2 sentences, what the user notices:
  `<Onderdeel>: <wat de gebruiker merkt>. (<KEY>)`
  e.g. `Contacten: de BTW-controle toont nu binnen enkele seconden een melding als VIES onbereikbaar is, in plaats van te blijven hangen. (GDW-1718)`
- Write it with exactly: `${CLAUDE_SKILL_DIR}/write-changelog-entry.sh '<line>'`
- Apostrophe in the line ("foto's")? Use double quotes; then no `"`, `$`, backtick or `\` in the
  line. Never rewrite the Dutch to avoid an apostrophe.
- Script refuses? Fix once and retry. Still fails? Do not try other ways; use the label
  `CHANGELOG_ENTRY.md (NOT written — <reason>)` so the user can paste it.

**Klant** (only when this conversation has a customer reply from xve-analyse or xve-ticket):
1–2 Dutch sentences for after the deploy, type "Al opgelost", no date, no internals.

## Output
Plain text for a terminal: the user copies a value by triple-clicking its line. No markdown,
bold, backticks, code blocks or bullets. Label on its own line, value on the next, an empty line
between blocks. Exactly this, nothing before or after. "Eerst opkuisen" only when there are
unrelated files, "Klant" only when it applies:

Eerst opkuisen
<file, file — reason in a few words; xve-review will request changes for these>

Branch
<branch name>

Commit
<commit message>

PR title
<PR title>

PR description
<description on one line>

CHANGELOG_ENTRY.md (written)
<the line now in the file>

Klant (na deploy)
<message on one line>
