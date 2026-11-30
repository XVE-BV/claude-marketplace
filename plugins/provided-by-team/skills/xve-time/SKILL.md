---
name: xve-time
description: Write a time registration line in the fixed XVE format "Tracked time <duration> - <client> - [Review ]<JIRA-KEY> <4-5 words>". Use this skill whenever the user asks for tracked time, a time entry, tijdregistratie, uren or tijd om te registreren or te schrijven, or invokes /xve-time.
argument-hint: <duration> [client] [JIRA-KEY]
model: inherit
effort: low
allowed-tools: Read AskUserQuestion Bash(git branch --show-current) mcp__atlassian__getJiraIssue
disallowed-tools: Edit Write NotebookEdit
---

Time registration for: $ARGUMENTS

Answer with exactly this line, nothing before or after:

Tracked time <duration> - <client> - [Review ]<JIRA-KEY> <4-5 words>

Examples:
Tracked time 30 minutes - nassau - GDW-1849 Only mark completed invoices paid
Tracked time 1 hour 15 minutes - btb - Review GDW-1849 Only mark completed invoices paid

## Each part
- **Duration:** what the user says, rounded UP to the next quarter, minimum 15 minutes:
  `15 minutes`, `30 minutes`, `45 minutes`, `1 hour`, `1 hour 15 minutes`, `2 hours 30 minutes`.
- **Client:** as the user names it (`nassau`, `btb`, `dwb`, ...), else the `Time code` line in
  `.claude/client.md`.
- **Review:** the word `Review` and a space before the key, only when the work was reviewing a PR
  (xve-review ran in this conversation, or the user says so). Otherwise nothing.
- **Jira key:** from the user, else the current branch, else this conversation. None? Leave it
  out; never invent one.
- **4-5 words:** what was done, in English, usually the Jira title shortened. Title not in this
  conversation? One `getJiraIssue` call for `summary` only (cloudId in constants.md, already in
  context). No articles or filler.

Duration or client missing? One AskUserQuestion with both missing parts, then the line.
Several tickets or clients? One line each, in the order given.
