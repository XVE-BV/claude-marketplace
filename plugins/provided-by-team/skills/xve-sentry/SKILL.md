---
name: xve-sentry
description: Analyse a Sentry issue from its URL - what the user notices, the root cause in the code, and a Jira priority. Always use this skill when the user pastes a Sentry URL (sentry.io/issues/...), asks whether a Sentry error or production exception is serious or what causes it, or invokes /xve-sentry.
argument-hint: <sentry-url>
model: inherit
effort: medium
allowed-tools: Read Grep Glob Bash(git rev-parse *) Bash(git log *) mcp__sentry mcp__atlassian__searchJiraIssuesUsingJql
disallowed-tools: Edit Write NotebookEdit
---

Sentry issue: $ARGUMENTS

Look at a Sentry issue like a colleague on call: what does the user notice, why, how bad, what next.
Read-only: never change code or Jira.

## Step 0: Rules
Read `${CLAUDE_PLUGIN_ROOT}/shared/rubrics.md`
and `.claude/client.md` once per conversation. constants.md is
already in context.

## Steps
1. **Fetch** the issue and its latest event with the Sentry MCP tools (no URL? reply only
   `/xve-sentry <sentry-url>` and stop):
   exception, stack trace, first/last seen, events, users, environment, release, request data,
   breadcrumbs. Sentry unavailable? Reply "Log in op Sentry met /mcp." and stop. Never guess.
2. **Impact.** Translate the error into business terms: which screen or job, which records
   (orders, invoices) and how many. 94 events can be one customer. Need a production count?
   Rubric "Always" (local only).
3. **Cause.** Topmost frame in our code (`app/`, `routes/`, `resources/`, `database/`), not
   `vendor/`. Read around the failing line, one or two frames up if needed. Check the checkout
   age; if the event's release clearly differs from the local code, say so. Note the trigger and
   whether it is a regression.
4. **Noise** (bots, cancelled requests, client network errors, fixed in an old release):
   priority Lowest, outcome "Geen ticket nodig" or a Task to silence it.
5. **Jira:** search once (rubric "Existing tickets").

## Report (max 18 lines)

```
## Sentry: <issue title>
Wat is er: <wat de gebruiker merkt, één simpele zin>
Waarom: <de oorzaak in gewone woorden, geen bestandsnamen>
Wat nu: <ticket | geen ticket> — <prioriteit>

<Kern from the rubric, without Schatting and Done when: xve-analyse adds those>
Feiten: <env>, release <x>, <n> events / <n> users, sinds <first seen>, regressie: <ja/nee — waarom>
Trigger: <wanneer het gebeurt>
Fix: <what to change where; a code snippet only when it is short and clearer than words>
Jira: <KEY — titel (status). Comment: ...> | Geen ticket. Volgende stap: /xve-analyse
Query (zelf uitvoeren):
<SELECT ...>
Vragen:
- <rubric format, max 2>
```

## Budget
Max ~15 tool calls, max 5 files read. No tests, migrations or tinker. Unsure about the cause?
Say what you suspect and what confirms it.
