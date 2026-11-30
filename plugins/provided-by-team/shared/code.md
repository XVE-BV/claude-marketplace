# XVE code standard

For every line of code, written by us or by Claude. xve-build follows it.

## Behaviour first
- Start from what the user notices after the change (the done-when lines). That is the scope.
- Every done-when line gets a test with the ticket's values that fails without the change.
- Never hardcode password hashes in factories or seeders; use `Hash::make()`.
  Test the result (amount, status, who sees what), not the implementation.
- Complete everywhere the business sees it: screen, export, PDF, mail, API, Exact sync.
- Existing records count: a new column or rule comes with a default or a backfill.

## Simple and maintainable
- The smallest change that fully solves it. Boring code beats clever code.
- Follow the patterns already in this codebase. No new abstraction, package or layer for one use.
- One place per business rule: reuse the existing scope, policy, service or accessor. Need the
  rule in a second path? Call the same method; never copy it.
- No business rules in controllers, Blade views or migrations.
- Names say what something means for the business (`isInvoiceable`, not `checkFlag`).
- Early returns over nesting. Short methods that do one thing.
- Only the files this ticket needs. A small cleanup in a file you touch anyway is fine; never
  reformat or rewrite whole files.
- Never commit local config (the list in constants.md).
- No dead code or debug output.

## Data repair
- An artisan command (a migration only when the schema changes too).
- `--dry-run` shows what would change. Every run prints counts: found, changed, skipped.
- Idempotent: a second run changes nothing. Large sets with `chunkById`.
- Selects records by a clear rule from the ticket, not a hardcoded id list (unless the ticket gives it).
- External systems (Exact, payment) only through the existing service, with its retry rules.

## Comments
- Default: none. Code and names say what happens.
- Only for a why the code cannot say: a client rule, an external system's quirk, or a
  deliberate non-obvious choice (then with the Jira key).
- Never: comments that restate the code, commented-out code, docblocks that repeat type hints,
  section dividers, TODOs without a ticket.
