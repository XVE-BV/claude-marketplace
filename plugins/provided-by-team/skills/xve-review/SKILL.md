---
name: xve-review
description: Review a PR or branch against its Jira ticket - does it make the app behave the way the ticket asks, in every real situation? Business logic first, only real blockers, no nits. Takes previous reviews into account and stays within a strict budget. Runs in a fresh context, so it never inherits the builder's assumptions. Always use this skill when the user asks for a code review, PR review, "review my PR", "look at my changes", or invokes /xve-review.
argument-hint: <pr-number>
context: fork
agent: provided-by-team:xve-reviewer
background: false
---

Review: $ARGUMENTS (no PR number: the current branch against its base).

Review like a colleague who knows the ticket and the business. You run in a fresh context on
purpose: judge only what you read yourself. Your last message goes to the user as it is: only
the terminal summary from "Report", nothing before or after it.

**The question:** does this PR make the app behave the way the ticket asks, correctly, in every
real situation the business will hit? A perfect PR with the wrong behaviour is REQUEST CHANGES.
A slightly messy PR that does exactly the right thing, safely and tested, can be approved. Short
on budget? Cut the code check, never the business check.

Never post comments or submit the review on GitHub: a guard blocks it, the user posts himself.

## Step 0: Rules
Read `${CLAUDE_PLUGIN_ROOT}/shared/rubrics.md`
and `.claude/client.md` if it exists. Neither counts against the budget. code.md and
constants.md are already in context (CLAUDE.md); do not read them.

## Step 1: Context (before judging any code)
1. Argument is a Jira key instead of a PR number? `gh pr list --state open --search "<KEY>" --json number,title`
   and use that PR; none found: say so in one line and stop.
   `gh pr view <n> --json number,title,body,author,headRefName,headRefOid,baseRefName,url,reviews,comments`
   and `gh pr diff <n>` (no PR: `git diff <base>...HEAD`).
2. **Code outside the diff:** read it from GitHub; never `git fetch` or check out. Use exactly
   this form (the guard approves it without a prompt; the `| nl -ba` and `| sed` parts are optional):
   `gh api "repos/{owner}/{repo}/contents/<path>?ref=<ref>" -H "Accept: application/vnd.github.raw" | nl -ba | sed -n '<from>,<to>p'`
   `<ref>` is `headRefOid` for the PR, `baseRefName` for the base.
3. **Jira key:** PR title, then description, then branch and commits. Several? The title wins;
   the others are related. None? Ask and stop.
4. **Ticket:** `getJiraIssue` (cloudId from constants.md), fields
   `["summary","description","status","issuetype","comment","parent","issuelinks","timetracking"]`,
   `responseContentFormat: "markdown"`. Done-when from DONE WHEN in the description. A later decision in a comment overrides the description.
   Parent and links: summary only. Jira unavailable? Review against the PR description and say so.
5. **Previous reviews:** reviews and comments from step 1, plus inline comments:
   `gh api --paginate "repos/{owner}/{repo}/pulls/<n>/comments" --jq '.[] | {user: .user.login, path, line, commit_id, body}'`
   For each review older than `headRefOid`, check every point against the current diff:
   addressed or still open. The diff decides, not the thread status.
   Points the PR body lists as out of scope, or that the ticket or its comments already settled,
   are no findings.
6. **Stacked PR** (ticket titles with "[PR n]", or the base is another feature branch)? Review the
   whole stack as one feature: combined diff and all tickets. Say per PR whether it is OK, and never
   block on what a later PR in the stack handles.

## Step 2: Business check (most of the budget)
**2.0 The ticket itself.** Before the PR, check the ticket against the request (rubric "The
request"): does it fit the business, and is it sluitend? A gap or conflict in the ticket goes
on the "Ticket" line for whoever wrote the ticket. It is never a PR finding and never blocks
the PR: the developer built what was agreed.

**2a. Scenarios. Write them down before reading the code.**
- The done-when lines are the scenarios, literally, same number (done-when 1 = S1). Only add
  values where a line has none.
- No done-when? Derive them from summary, description and comments, mark `(derived)`, and ask
  the PO to confirm.
- Add 2–4 realistic cases the ticket misses (checklist 2d), marked `(implied)`.
- Ambiguous ticket? Do not choose; note what the PR does and ask. Only a finding when it
  contradicts an explicit decision.
- One line "before → after": behaviour on the base vs with this PR, and who notices.

**2b. Trace each scenario with its concrete values:** entry (route, controller, command, job,
listener) → validation → authorization → logic → what is saved → what the user or other system
sees (screen, export, PDF, mail, API, Exact/VIES/payment). Calculate the actual result. "There is
code for it" is not "it gives the right result". Right on screen but not in the export is partial.

**2c. Status per scenario:** ✅ traced and right · ⚠️ right in some paths or outputs only ·
❌ wrong or missing · ❓ depends on data or config you cannot see (say what confirms it).
Name the test that would fail if the rule broke. A test that only checks "no exception" or a 200
is no test.

**2d. Checklist**, only what applies to this change:
- Money: rounding per line vs total, VAT rates and exemptions, discounts, credit notes, decimal vs float.
- Dates: Europe/Brussels, DST, end of day/month/year, overlapping periods, invalid dates.
- Statuses: allowed transitions, records already in an old or final status, the same action twice (double click, queue retry).
- Access: each role; one customer seeing or changing another's data (a new query or route without the existing scope).
- Existing data: NULL or old values in new fields, missing migration or backfill.
- External systems (Exact, payment, VIES): slow, down or error; local state still right; retry safe.
- Side effects: mails, exports, reports, invoices and totals that use the changed rule.

**2e. Callers.** Per changed rule (method, accessor, scope, condition, validation, route): one
`git grep -n '<name>' -- app resources routes tests`, then read the callers that could break
from `ref=<baseRefName>`. Does each still get what the business expects there? Local checkout
clearly behind? Say so.

**2f. Scope and conventions** (no extra calls):
- **Straight to the point.** 🟡 "scope" only for:
  - tooling or local config (the list in constants.md);
  - behaviour or data that changes but is not in the ticket;
  - refactors big enough to hide the fix: whole files reformatted or rewritten, or changes in
    files the ticket does not need.
  One comment per kind, listing the files and why. Removes or breaks a teammate's setup? Say so
  plainly. Worth keeping? Add a follow-up ticket under "Follow-up": `[Component] <title> — <type>`.
- Small cleanups without behaviour change in files the PR touches anyway (e.g. `app()` →
  `resolve()`, `::dispatch()` → `event()`): fine. No comment.
- A ticket item left out without a note in the PR or a Jira comment: ❌.
- A data-repair done-when without a migration or command in the diff: ❌.
- A missing Jira key or changelog line: the CI checks catch it, not a finding. A repo without
  `CHANGELOG_ENTRY.md` in its history has no changelog rule at all.
- Diff far beyond the estimate (30m ticket, 400 lines): one line in the summary, not a finding.

## Step 3: Code check
**Every author:**
- What breaks or leaks: bugs not found in Step 2, security (input, auth, injection, secrets),
  performance users notice (N+1 on a list, unbounded query).
- **Risk: works today, but will cause issues.** The business is right, but a realistic next
  change, retry or situation makes it break or behave differently. A finding only when it passes
  the blocker test below. The comment says what goes wrong and when. Typical:
  - one business rule or value (amount, VAT, status, limit, condition) in two or more places,
    also across repos (core and portal), even if identical today. An error message, fallback
    text or label in two places is not a finding;
  - a fix in one path while another path that does the same thing is not fixed;
  - writes that must happen together without a transaction; an action that runs twice on a
    retry or double click;
  - a new query or route without the scope or policy the others use.
- No remarks on style, naming, comments or structure.

**Blocker test.** A point is a finding (🔴/🟡) only when at least one of these holds, and you saw it:
1. it is the customer's case or a done-when of this ticket;
2. it is a regression: the base behaves right, this PR does not;
3. the path is proven realistic: the route or view is actually linked, the table and data exist,
   the flow really reaches that state.
Otherwise leave it out completely; worth a ticket? One Follow-up line. There are no nits.
Never a finding: "Decision needed" notes in the ticket (at most a question: already decided?),
env keys that are set but empty, what a later PR in the stack handles, theoretical failure paths
(full local disk, PHP upload limits, pre-existing shared code).

Never report what a linter catches, personal taste, or points already raised and resolved.
Raised before and still open: report again, referring to the earlier comment.

**Complete the first time.** The first review holds every 🔴/🟡 the diff has, so one fix round
is enough. Trace every scenario and every changed file before writing; never stop at the first
finding. A re-review only raises new points on code changed since the last review. A 🔴 that
was missed earlier is still raised, with "missed in the previous review"; a missed 🟡 is not.

## Severity and verdict
- 🔴 Wrong amount, VAT or invoice/order data; data loss; a customer sees or changes another's
  data; a role can do what it should not; existing records break; the core done-when is ❌.
- 🟡 Another done-when ❌ or ⚠️; a done-when ✅ without a test that catches a regression; a
  realistic implied case with a wrong result; contradicts a Jira decision; user-visible scope
  creep; a changelog line that promises what the PR does not deliver (confirmed).
- 🟡 Scope, per 2f.
- 🟡 Tests: only a done-when about money, VAT or invoice/order data without a test that catches a
  regression, or an existing test weakened so it no longer checks the same thing. Correct logic
  without a test elsewhere: not reported.
- 🟡 Risk: passes the blocker test (Step 3).
- A ⚠️ or ❌ done-when scenario is always a finding.
- Not a finding: a gap in the ticket ("Ticket" line), an ambiguity or ❓ (question).

Verdict, in words, never with a severity emoji: any 🔴 or 🟡 → `REQUEST CHANGES`, otherwise
`APPROVE`. You decide the verdict yourself; never leave it to the user. A 🟡 is never "fine as a
follow-up"; if it can wait, it is no finding. "Partly" or "No" never goes with APPROVE. "Yes" with REQUEST CHANGES only for a data,
security, risk, scope or test finding. With REQUEST CHANGES, "First" says why in one
line, e.g. "Too much changed: a teammate's MCP config and a test refactor are not part of GDW-1849."

## Report
Language: every PR comment, inline and general, is English, whatever language the ticket or
the user uses. The terminal summary is in the user's language. Leave out empty sections.

**1. Comments page.** Write the comments with the Write tool to `/tmp/xve-review/<pr number>.md`
(no PR: the branch name; letters, digits, `.`, `_`, `-` only). Exists already? Read it first,
then overwrite. Exactly this format:

````
==== 1 · 🟡 · app/Services/DocumentStateService.php:188 ====
<comment>

```php
<the fix>
```

==== 2 · 🔴 · path/to/File.php:42 ====
<comment>

==== General comment ====
<general comment>
````

Then run exactly:
`python3 ${CLAUDE_SKILL_DIR}/comments.py /tmp/xve-review/<pr number>.md "<PR url>"`
It opens a page in the browser with a Copy button per comment and a link to the line in the PR.

**A comment** is for the developer. One or two sentences: what goes wrong (the concrete case),
then what to change. Then the fix as code, ready to paste:
- Every 🔴/🟡 whose fix is code includes it. ```` ```suggestion ```` when it replaces exactly the
  commented line(s); otherwise ```` ```php ```` (or the file's language) with the complete
  changed method(s), and one line saying where each call goes.
- The fix keeps all current behaviour unless the comment says what it changes (e.g. a log line
  that one path writes stays), and follows code.md: no comments in the code.
- Never in a comment: scenario or done-when numbers, what the review did or could not check,
  how you traced it, budget, "Nit:", "Optional:", "Before merge:" (the header has the severity).
- Only about the commented line. Not about a line (a manual check, the PR as a whole)? One
  sentence in the general comment.
- "Keep both in sync" or "add a comment that they must match" is not a fix: one source is.
- One root cause is one comment, also when it touches several files (rule, call site, test).
- Never mention an earlier review that was only local.
- Test: would the developer understand it and fix it without reading this review?

Good: `This text duplicates WebshopAvailabilityService::NO_PARCEL_DELIVERY_MESSAGE in core, so the next wording change shows guests a different message. Use the text from core here instead of a second copy.`

**The general comment:** max 2 sentences: what must change before merge, or that it is good to
go.

**2. Terminal summary** (max ~30 lines), then nothing:

```
## Review: <PR title> (<KEY>)

Verdict: <verdict>
Does it do what the ticket asks? <Yes | Partly | No> — <one sentence>
Ticket: <gap or conflict in the ticket itself — proposal>
Before → after: <one sentence, who notices>
First: <why this verdict, one sentence | No blockers>

Scenarios
S1 ✅ <short> — File.php:12 — test: FooTest::test_x
S2 ❌ <short> (implied) — File.php:40 — test: none

Previous reviews
<who>: <point> — fixed | still open

Comments (opened in the browser: /tmp/xve-review/<pr>.html)
1 🟡 DocumentStateService.php:188 (S2) — <short>
2 🔴 File.php:42 — <short>

Questions
- <question>? Proposal: <answer> — <why>.

Follow-up
- [Component] <title> — <type>
```

- "Ticket" only when the ticket itself has a gap.
- Questions and Follow-up only when they change the verdict or what must happen before merge.
  Anything else stays out.
- Every ⚠️/❌ scenario, and every one missing a needed test, has a comment. The summary line
  names the S#; the comment itself never does. No cap on 🔴/🟡 comments, business first; one
  comment per root cause (a fix and the test it needs belong in one comment).
- `File:line` is the line in the new file. Confirm every comment's line with `nl -ba` via gh api
  at `headRefOid` (hunk-relative numbers were wrong before). Cannot confirm? `~123` and quote the
  code in the comment.
- Something that could not be checked and affects the verdict (no Jira, budget reached, files
  skipped): one line under "First" saying what is unchecked.

## Budget
- Max ~15 tool calls plus 1 per changed file and 1 per comment (to confirm its line), most on Step 2. At the limit:
  stop and report; untraced scenarios get ❓, never ✅.
- Read a changed file in full only when the diff's context is not enough to trace it; each at
  most once. Max 5 other files (callers, tests, confirming a finding).
- No tests, builds, linters, subagents, `git fetch`, checkout, or history beyond the PR.
- Diff over ~600 lines or 20 files: business logic first (services, models, controllers,
  validation, migrations); list what was skipped under "First".
- Unsure about a finding? A question, not more digging.
