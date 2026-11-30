"""PreToolUse guard for the xve-reviewer agent (used by /xve-review).

Registered in agents/xve-reviewer.md, so it only runs inside that agent.
- Auto-approves the read-only commands and Jira lookups a review needs (gh pr view, gh pr diff,
  the two `gh api` reads, git grep/diff/log/rev-parse), so a review runs without prompts.
- Denies everything that writes: `gh api` with -X/-f/-F/--field/--input, gh pr review/comment/
  merge/edit, gh issue, git commands that change anything, Jira writes, and Write outside
  /tmp/xve-review. The reviewer reports; you post the review yourself.
- Auto-approves writing the comments file /tmp/xve-review/<n>.md and running this skill's
  comments.py on it.
- Everything else goes through the normal permission rules.
"""

import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "shared"))
from hooklib import decide, read_event, same_file  # noqa: E402

GH_API = re.compile(r"(?:^|[\s;&|(])gh\s+api\b")

WRITE_FLAG = re.compile(
    r"(?:^|\s)(?:-[XfF]\S*|--(?:method|field|raw-field|input)(?:=\S*)?)(?=\s|$)"
)

READS = [
    re.compile(
        r'gh api "repos/\{owner\}/\{repo\}/contents/[A-Za-z0-9._/@+-]+\?ref=[A-Za-z0-9._/-]+"'
        r' -H "Accept: application/vnd\.github\.raw"'
        r"(?: \| nl -ba)?(?: \| sed -n '\d+,\d+p')?"
    ),
    re.compile(
        r'gh api --paginate "?repos/\{owner\}/\{repo\}/pulls/\d+/comments"?'
        r"(?: --jq '[^']*')?"
    ),
]

SAFE_ARGS = r"(?: [^;&|<>`$()\\\n]*)?"
READ_COMMANDS = [
    re.compile(r"gh pr (?:view|diff|list)" + SAFE_ARGS),
    re.compile(r"git (?:grep|diff|log|rev-parse)" + SAFE_ARGS),
]
FORBIDDEN_FLAGS = ("--output", "--ext-diff", "--textconv")

JIRA_READ = re.compile(
    r"mcp__[A-Za-z0-9_-]*atlassian[A-Za-z0-9_-]*__"
    r"(?:getJiraIssue|searchJiraIssuesUsingJql|getAccessibleAtlassianResources|discover|executeRead)",
    re.IGNORECASE,
)

GH_WRITE = re.compile(
    r"(?:^|[\s;&|(])gh\s+(?:pr\s+(?:review|comment|merge|close|reopen|edit|ready|create)|issue|release|repo)\b"
)
GIT_WRITE = re.compile(
    r"(?:^|[\s;&|(])git(?:\s+-\S+)*\s+(?:commit|push|pull|fetch|checkout|switch|reset|restore|stash"
    r"|merge|rebase|cherry-pick|revert|clean|tag|rm|mv|apply|am)\b"
)

COMMENTS_FILE = re.compile(r"(?:/private)?/tmp/xve-review/[A-Za-z0-9._-]+\.md")

COMMENTS_PAGE = re.compile(
    r"python3 (\S+)"
    r" (?:/private)?/tmp/xve-review/[A-Za-z0-9._-]+\.md"
    r'(?: "https://github\.com/[A-Za-z0-9._-]+/[A-Za-z0-9._-]+/pull/\d+")?'
)


def main():
    event = read_event()
    tool = event.get("tool_name") or ""
    if JIRA_READ.fullmatch(tool):
        decide("xve-review", "allow", "read-only Jira lookup.")
    if "atlassian" in tool.lower():
        decide("xve-review", "deny", "the reviewer only reads Jira.")
    if tool == "Write":
        path = (event.get("tool_input") or {}).get("file_path", "")
        if COMMENTS_FILE.fullmatch(path) and ".." not in path:
            decide("xve-review", "allow", "review comments file.")
        decide("xve-review", "deny", "the reviewer only writes /tmp/xve-review/<pr>.md.")
    if tool != "Bash":
        sys.exit(0)

    command = (event.get("tool_input") or {}).get("command", "").strip()
    page = COMMENTS_PAGE.fullmatch(command)
    if page and same_file(page.group(1), HERE / "comments.py"):
        decide("xve-review", "allow", "opens the review comments page.")
    if not any(flag in command for flag in FORBIDDEN_FLAGS) and any(
        p.fullmatch(command) for p in READ_COMMANDS
    ):
        decide("xve-review", "allow", "read-only command.")
    if GH_WRITE.search(command) or GIT_WRITE.search(command):
        decide("xve-review", "deny", "the reviewer never posts or changes anything; the user does that.")
    if not GH_API.search(command):
        sys.exit(0)

    if WRITE_FLAG.search(command):
        decide("xve-review", "deny", "gh api may only read (no -X, -f, -F, --field or --input).")

    if any(p.fullmatch(command) for p in READS):
        decide("xve-review", "allow", "read-only gh api call.")

    sys.exit(0)


main()
