# xve-claude-marketplace

Claude Code plugins for XVE.

| Plugin | What it does |
|--------|--------------|
| `starter` | `setup` turns off auto memory, dynamic workflows, the session recap, prompt suggestions, idle compaction or the feedback survey in `~/.claude/settings.json`, can switch you to the plugin's `ultra-concise` output style, and can install four guideline rule files (advisor, chat, coding, writing) into `~/.claude/rules/`, each one only if you pick it. It leaves no backup files, leaves every other key alone, and runs on Windows (PowerShell) and macOS or Linux (needs `python3`). Run `/starter:setup`; it never triggers on its own. |
| `destructive` | Skills that delete Claude Code state, on Windows and macOS. `purge-user-scope` removes `~/.claude` (settings, memory, plugins, hooks, sessions, history) and `~/.claude.json` (MCP servers, account state) and keeps the `claude` binary. `uninstall-cli` also removes the binary (Homebrew cask, npm or direct install) with `~/.local/share/claude`, and strips Claude lines from shell rc files and PowerShell profiles. |
| `claudecodemonitor-hud-mod` | Mod: one line above the prompt with the session's model and effort beside the ones your settings set, the advisor model, and the git branch. Needs Claude Code 2.1.287 or later. |
| `meta` | Skills that author this marketplace. `create-skill` adds or edits a skill here, with its plugin files, marketplace entry and README row, and writes the skill in a terse rule form meant for an LLM reader, not a human one. |
| `provided-by-team` | Skills written by XVE team members. `robbe-review-skill` reviews a PR or branch against its Jira ticket: does the app now do what the ticket asks, in every real case? It checks the business logic first, and `strict` also checks how the code is written. It changes nothing in the repo or on GitHub; it writes the review comments to `/tmp/robbe-review-skill/` and opens them as a page with a Copy button per comment. Once it runs, a hook stays on for the rest of the session: it lets two read-only `gh api` calls, the comments file and the comments page through without a prompt, and it blocks any `gh api` call that writes. macOS or Linux, needs `python3` and `gh`. `daily-standup-skill` reads yesterday's Kimai entries (Friday's on a Monday) in Chrome and writes the daily standup message for the Teams channel; it posts nothing and needs Claude in Chrome signed in to Kimai. The `xve-*` skills cover the ticket workflow: `xve-analyse` (customer problem to decision), `xve-ticket` (draft Jira ticket), `xve-build` (tests first, then the change), `xve-pr` (branch, commit, PR text and changelog entry), `xve-review` (review in a fresh context), `xve-sentry` (Sentry issue analysis) and `xve-time` (time registration line). They run as `/provided-by-team:xve-<name>`. |
| `core` | Installs the plugins every XVE developer needs: `atlassian` (Jira and Confluence) and `sentry`. `core` adds nothing of its own; it only lists the two as dependencies, so installing it installs both. |
| `atlassian` | Atlassian's own plugin from `atlassian/atlassian-mcp-server`: the Atlassian MCP server for Jira and Confluence plus Atlassian's skills, pinned to the commit the Anthropic plugin directory reviewed. Installed by `core`. |
| `sentry` | Sentry's own plugin from `getsentry/plugin-claude`: the Sentry MCP server plus Sentry's debugging skills, pinned to the commit the Anthropic plugin directory reviewed. Installed by `core`. |
| `annotate` | Visual feedback on any web page, from `XVE-BV/rust-binary-annotate-visual-feedback-mcp` (its `dist` branch, which every release updates). Ask Claude to open a URL in annotate: a separate Chrome or Edge window opens, where you draw a box or click an element and type what to change. Claude gets the prompt with the element's HTML, styles and a screenshot (plus the source file, when the site provides hints), makes the change and marks the pin done; code changes reload the page live. Each pin keeps a conversation, with Looks good or Undo once Claude is done, and several agents can share the pins. Nothing is installed on the site. Needs Chrome or Edge; Windows, macOS and Linux. |

## Install

```
claude plugin marketplace add https://github.com/XVE-BV/claude-marketplace.git
claude plugin install starter@xve-claude-marketplace
claude plugin install destructive@xve-claude-marketplace
claude plugin install claudecodemonitor-hud-mod@xve-claude-marketplace
claude plugin install meta@xve-claude-marketplace
claude plugin install provided-by-team@xve-claude-marketplace
claude plugin install core@xve-claude-marketplace
claude plugin install annotate@xve-claude-marketplace
```

Turn on auto-update so Claude Code pulls new versions of this marketplace and its plugins when it starts. It is off by default for marketplaces outside Anthropic's own. Run `/plugin`, open Marketplaces, pick `xve-claude-marketplace` and enable auto-update, or merge this into `~/.claude/settings.json`:

```json
"extraKnownMarketplaces": {
    "xve-claude-marketplace": {
        "source": {
            "source": "git",
            "url": "https://github.com/XVE-BV/claude-marketplace.git"
        },
        "autoUpdate": true
    }
}
```

Already installed Atlassian or Sentry from the Anthropic plugin directory? Remove those first, so each MCP server is installed once: `claude plugin uninstall atlassian-mcp@anthropic-plugin-directory` and `claude plugin uninstall sentry@anthropic-plugin-directory`, or use `/plugin`. Both servers ask you to sign in the first time; run `/mcp` in Claude Code. To move to a newer vendor version, change the `sha` in that plugin's entry in `.claude-plugin/marketplace.json`.

Skills in `destructive` never trigger on their own (`disable-model-invocation: true`). Run `/destructive:purge-user-scope` or `/destructive:uninstall-cli`. Claude asks you to confirm, then gives you one command to paste into a terminal after you quit Claude Code. The delete can't run from inside Claude Code: Windows won't delete a running `claude.exe`, and a running session keeps writing to `~/.claude`.
