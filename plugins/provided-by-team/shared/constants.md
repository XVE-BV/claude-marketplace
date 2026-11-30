# XVE constants

Loaded in every session via CLAUDE.md. The xve-* skills use these without reading anything.

- Jira: xve.atlassian.net, cloudId `c8472734-6895-49f9-bc11-9a68a6757ec4`. Call
  `getAccessibleAtlassianResources` only if it is rejected.
- Atlassian MCP: `https://mcp.atlassian.com/v2/mcp`, server name `atlassian` (the skills' tool
  names depend on it). Comments missing from `getJiraIssue`? Use `discover` and `executeRead`
  with `listJiraIssueComments`.
- Jira key regex: `[A-Z][A-Z0-9]+-\d+`.
- Changelog projects: `GDW`, `XVE`, `OPS`. Also in `xve-pr/write-changelog-entry.sh` and the CI
  changelog check: change all three together. A repo without `CHANGELOG_ENTRY.md` in its history
  has no changelog rule.
- Done-when lines live in the ticket description, in the DONE WHEN section.
- Local config never goes in a PR: `.vscode/`, `.junie/`, `.idea/`, `mcp.json`, `.env*`, editor settings.
