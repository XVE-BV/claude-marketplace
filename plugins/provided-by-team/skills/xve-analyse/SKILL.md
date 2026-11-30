---
name: xve-analyse
description: Analyse a customer problem (pasted customer message, helpdesk text, Sentry link, optionally with a Jira key) down to a decision - user impact, outcome, cause, priority, estimate (target 2h, max 4h per ticket), testable done-when lines and a reply for the customer. Analysis only; never changes code or Jira.
argument-hint: <klantprobleem | sentry-link> [JIRA-KEY]
disable-model-invocation: true
model: opus
effort: high
allowed-tools: Read Grep Glob AskUserQuestion Bash(git rev-parse *) Bash(git log *) mcp__sentry mcp__atlassian__getJiraIssue mcp__atlassian__searchJiraIssuesUsingJql mcp__atlassian__discover mcp__atlassian__executeRead
disallowed-tools: Edit Write NotebookEdit
---

Analyse this customer problem: $ARGUMENTS

Empty? Reply only `/xve-analyse <klantprobleem | sentry-link> [JIRA-KEY]` and stop.

You are the step that decides. xve-ticket, xve-build and xve-review take your Kern as the facts,
so everything a developer needs to start is in it.

## Step 0: Rules
Read `${CLAUDE_PLUGIN_ROOT}/shared/rubrics.md`
and `.claude/client.md` once per conversation. constants.md is
already in context.

## Step 1: Gather (max 3 external lookups)
A lookup is one Jira fetch, one Jira search, or one Sentry issue with its latest event.
- An xve-sentry report of the same problem in this conversation? Use its Kern. Do not fetch Sentry again.
- Jira key? `getJiraIssue` once, fields
  `["summary","description","status","issuetype","priority","timetracking","comment"]`,
  `responseContentFormat: "markdown"`.
- Sentry link? The issue and its latest event.
- Helpdesk link without a helpdesk tool? Reply only `/xve-analyse <bericht van de klant>` and stop.
- Too vague? Ask (rubric "Questions"), reply type "Vraag aan de klant", and stop.

## Step 2: Cause (max 8 files read)
- Follow the customer's path: route → controller → service/model → view (or job, command, export).
- Check the checkout age. Production numbers: rubric "Always" (local only).
- Pick the outcome only from code or data you saw. Not confirmed? The suspicion and the one
  action that confirms it.
- No key given and no earlier search? Search Jira once (rubric "Existing tickets"). Same open
  problem: give the "Bestaand ticket" report below and stop.

## Step 3: Check the request
Rubric "The request": what is asked, does it fit the business, is the answer sluitend. A
conflict with another flow, invoicing, Exact or an earlier decision is a question with a
proposal, before any estimate: under "Vragen" when the customer or PO decides, with
AskUserQuestion when the user can decide now.

## Step 4: Decide
- Impact first (rubric "Impact"); the priority follows from it.
- Done-when, estimate and split per rubric. Each sub-ticket names its done-when lines.
- Always a customer reply.
- Read test before you send: can a developer who never saw the customer message build it from
  the Kern alone, and does a PO understand "Wat is er" without the code? If not, fix that line,
  do not add lines.

## Report (max 28 lines)

The first three lines are for a reader who reads nothing else: one simple sentence each, no
file names, no code. The Kern below them has the details.

```
## <korte titel> (<KEY | geen ticket>)
Wat is er: <wat de klant merkt>
Waarom: <de oorzaak in gewone woorden>
Wat nu: <ticket | antwoord | geen ticket> — <prioriteit>, <schatting>

<Kern from the rubric>
Opbouw: <estimate breakdown>

Query (zelf uitvoeren):
<SELECT ...>

Klant (<reply type>):
<2–3 zinnen>

Vragen:
- <vraag>? Voorstel: <antwoord> — <waarom>.

Voor client.md:
- <één regel>
```

**Bestaand ticket:** only this, then stop.

```
## Bestaand ticket: <KEY> — <titel> (<status>)
<link>
Comment voor <KEY>: <alleen wat nieuw is | Geen nieuwe info voor het ticket.>
Klant (<Gekend, collega bezig | Ontvangen>): <2 zinnen>
```

## Budget
Max 3 external lookups, max 8 files read. No tests, migrations, tinker or app. Unsure? A
question with a proposal, not more digging.
