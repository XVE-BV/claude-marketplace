---
name: xve-build
description: Build the change for a ticket - a test for every done-when line first, then the smallest maintainable change that makes them pass, following shared/code.md. Uses the xve-analyse or xve-ticket output in this conversation, or a Jira key. Never commits, pushes or touches Jira.
argument-hint: "[JIRA-KEY]"
disable-model-invocation: true
model: opus
effort: high
allowed-tools: Read Grep Glob Edit Write AskUserQuestion Bash(git status *) Bash(git diff *) Bash(git log *) Bash(git grep *) Bash(git rev-parse *) Bash(git branch --show-current) Bash(php artisan test *) Bash(vendor/bin/phpstan analyse *) mcp__atlassian__getJiraIssue
hooks:
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: "/usr/bin/python3 -I \"${CLAUDE_PLUGIN_ROOT}/skills/xve-build/guard.py\""
---

Build: $ARGUMENTS

Checkout: !`git rev-parse --short HEAD` from !`git log -1 --format=%cr` on branch !`git branch --show-current`

Goal: the user notices exactly what the done-when lines say, nothing more, in code that is easy to
maintain.

## Step 0: Rules
code.md and constants.md are already in context (CLAUDE.md); do not read them. Read
`${CLAUDE_PLUGIN_ROOT}/shared/rubrics.md` and `.claude/client.md` once per
conversation.

## Step 1: What to build
- A Kern or ticket draft in this conversation? That is the spec. Do not fetch Jira or Sentry again.
- Otherwise the Jira key (argument, then branch name): `getJiraIssue` once with summary,
  description and comment. Done-when from DONE WHEN in the description. No key? Reply only
  `/xve-build <JIRA-KEY>` and stop.
- No done-when lines? Derive 2–4 from the ticket, show them in one block marked `(derived)`, and continue.
- Split ticket? Build only the done-when lines of this ticket.
- The spec conflicts with how the app works (rubric "The request")? Ask with AskUserQuestion
  before building.

## Step 2: Build
1. Read the code path once. Find how similar things are already built, tested and named here.
   Before writing anything, `git grep -n` once per rule you will add or change (the status,
   field, method and user-facing text):
   - Does the rule already exist (scope, accessor, service, policy)? Call it; never write a second copy.
   - Which other paths do the same thing (other controller, command, job, export, portal)?
     They get the same change, or one line under "Gezien, niet gedaan" why not.
2. Per done-when line one test with the ticket's values, in the existing test style. Run it: it
   must fail for the right reason.
3. The smallest change that makes them pass, per code.md. Data repair: a migration or command
   that is safe to run twice.
4. Run the tests of the changed area (`php artisan test --filter=...`, or the project's own
   command from CLAUDE.md or composer.json). Not the full suite unless asked.
5. Larastan on the changed PHP files: `vendor/bin/phpstan analyse --no-progress <files>`. Fix
   every error in lines you changed; ignore errors that were already there. Pint runs
   automatically after each edit (hook); never run Pint on whole folders.
6. Read your own `git diff` once against code.md. Remove comments that restate code, debug
   output, dead code and unrelated changes.

Everything local. Guards block tests against a database that is not a test database, git
commands that commit, push, switch branch or discard changes, and anything aimed at production.
Blocked? Stop and give the block's reason in one line; never work around it. Noticed something
else that is wrong? One line under "Gezien, niet gedaan"; do not fix it.

## Report (max 10 lines)

```
Klaar: <KEY> — <wat de gebruiker nu merkt, één zin>
1 ✅ <done-when kort> — <TestClass::test_name>
2 ⚠️ <done-when kort> — <wat ontbreekt>
Larastan: <geen nieuwe fouten | n nieuwe fouten — welke>
Hergebruikt: <Class::method> · Ook aangepast: <pad>
Gezien, niet gedaan: <één regel>
Volgende stap: /xve-pr
```

## Budget
Max ~40 tool calls. Stuck twice on the same failing test? Stop and say what blocks it.
