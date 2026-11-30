"""PreToolUse guard for the xve-pr skill.

Acts only in the turn started with /xve-pr (skill hooks stay registered for the session).
In that turn it denies every tool except read-only lookups, AskUserQuestion, plain read-only
git commands and this skill's write-changelog-entry.sh.
"""

import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "shared"))
from hooklib import decide, in_skill_turn, read_event, same_file  # noqa: E402

ALLOWED_TOOLS = {"Read", "Grep", "Glob", "ToolSearch", "AskUserQuestion"}

# Atlassian read-only tools, whatever the MCP server is called.
ALLOWED_MCP = re.compile(
    r"mcp__[A-Za-z0-9_-]*atlassian[A-Za-z0-9_-]*__"
    r"(?:getJiraIssue|searchJiraIssuesUsingJql|getAccessibleAtlassianResources)",
    re.IGNORECASE,
)

SAFE_ARGS = r"(?: [^;&|<>`$()\\\n]*)?"
READ_ONLY_GIT = [
    re.compile(r"git (?:status|diff|log|rev-parse)" + SAFE_ARGS),
    re.compile(r"git branch --show-current"),
]
# Flags that make read-only git commands write files or run external programs.
FORBIDDEN_FLAGS = ("--output", "--ext-diff", "--textconv")

CHANGELOG = re.compile(r"(\S+) ('[^']*'|\"[^\"$`\\]*\")")
SCRIPT = HERE / "write-changelog-entry.sh"


def allowed_bash(command):
    if any(flag in command for flag in FORBIDDEN_FLAGS):
        return False
    if any(p.fullmatch(command) for p in READ_ONLY_GIT):
        return True
    match = CHANGELOG.fullmatch(command)
    return bool(match) and same_file(match.group(1), SCRIPT)


def main():
    event = read_event()
    active = in_skill_turn(event, "xve-pr")
    if active is None:
        decide("xve-pr", "deny", "cannot read the transcript, so every tool is blocked to be safe.")
    if not active:
        sys.exit(0)

    tool = event.get("tool_name", "")
    if tool in ALLOWED_TOOLS or ALLOWED_MCP.fullmatch(tool):
        sys.exit(0)

    if tool == "Bash":
        command = (event.get("tool_input") or {}).get("command", "").strip()
        if allowed_bash(command):
            sys.exit(0)
        decide(
            "xve-pr",
            "deny",
            "only plain read-only git commands (status, diff, log, rev-parse, branch --show-current) "
            "and write-changelog-entry.sh are allowed, without cd, pipes, redirects or chaining.",
        )

    decide("xve-pr", "deny", tool + " is not allowed; this skill only changes CHANGELOG_ENTRY.md.")


main()
