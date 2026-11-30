---
name: xve-ticket
description: Draft a short, scannable Jira ticket (with testable done-when lines) from an xve-analyse report, a problem description, Sentry issue or helpdesk link. Drafts only, never creates the ticket.
argument-hint: <problem | sentry-link | helpdesk-link>
disable-model-invocation: true
model: inherit
effort: medium
allowed-tools: Read Grep Glob Bash(git rev-parse *) Bash(git log *) mcp__sentry mcp__atlassian__getJiraIssue mcp__atlassian__searchJiraIssuesUsingJql
disallowed-tools: Edit Write NotebookEdit
---

Draft a Jira ticket for: $ARGUMENTS

Empty and no Kern in this conversation? Reply only `/xve-ticket <probleem | sentry-link | helpdesk-link>` and stop.

A dev reads this ticket for 10 seconds. After PROBLEM they know what the user notices, how bad
it is, and that it is fixable. Cut every line that does not help fix it or check it.

## Step 0: Rules
Read `${CLAUDE_PLUGIN_ROOT}/shared/rubrics.md`
and `.claude/client.md` once per conversation. constants.md is
already in context.

## Two modes
1. **A Kern in this conversation** (from xve-analyse, or xve-sentry): only format it. Take
   impact, outcome, cause, priority, estimate, done-when and split unchanged. No fetching,
   searching or reading code. Split? Draft the first sub-ticket in full; the others go under "Split".
2. **No Kern:** a short analysis yourself within the budget below.
   - Link? Fetch it (Jira: `getJiraIssue`; Sentry: issue and latest event). Helpdesk
     (`helpdesk.xve.be`) without a helpdesk tool: reply only `/xve-ticket <bericht van de klant>` and stop.
   - Find the code path, check the checkout age.
   - Search Jira once. Same open problem? Key, title, status, link and the proposed comment; stop.
   - Outcome "Geen ticket nodig"? No ticket: one line why, plus the customer reply.
   - Check the request (rubric "The request"), then impact, done-when, priority and estimate.
   The draft is then the handoff for xve-build, xve-pr and xve-review.

Never create or update anything in Jira.

## Template (max 25 lines, ORIGINAL REQUEST not counted)

```
TITLE: [Component] <what the user notices, not the mechanism>
TYPE: Bug | Story | Task    PRIORITY: <name>    ESTIMATE: <total>

PROBLEM
<Impact in max 2 sentences: who, what goes wrong, how many, still happening.>
Sentry: <link>

REPRODUCE (Bug only)
<role> · <url> · <steps> → now <X>, expected <Y> (e.g. id <n>)

CAUSE
<Confirmed: 1–2 sentences with File.php:123.>
<Or: Not confirmed. Likely: <one sentence>. First step: <action>.>
<Assumed, not checked: max 2.>

DONE WHEN
1. When ..., then ...

DECISIONS
- <who> <date>: <decision>

SCOPE
Out: <part of the request not in this ticket, and where it goes>

WATCH OUT
- <real regression risk>

CODE (@ <short sha>)
- Terms: <customer word> = `<Class>`
- <Label>: <File.php>:<line>
- Related: <KEY> (<why, max 8 words>)

ORIGINAL REQUEST
<the customer's words, no personal data, max 3 lines, cut with "...">
```

## Writing rules
- Title: the consequence ("No sales order in Exact for ~30 bunkerings"), not the internals.
- The code's own terms, never a client example as the subject.
- Error text in the title or in one quote, never both. One number beats five.
- No ID lists in the body: "see Sentry tags".
- Leave out every section that would be empty. Max 4 bullets per section, one line each.
- DONE WHEN literally as in the Kern.
- Sluitend: every part of ORIGINAL REQUEST is in DONE WHEN or in SCOPE Out.

## Below the ticket
```
Opbouw: <estimate breakdown>
Split:
- <title> — <type> — <estimate> — done-when <#>
Klant (<type>): <2–3 zinnen>
```
"Split" only when split. "Klant" only in mode 2 when the input was a customer message.

Tone and length: [example.md](example.md).

## Budget (mode 2)
Max 3 external lookups, max 10 files read. No tests, migrations or app.
