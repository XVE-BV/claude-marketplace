"""PreToolUse guard for the xve-build skill.

Acts only in the turn started with /xve-build (skill hooks stay registered for the session).
In that turn it denies git commands that change history, branches or the working tree, so the
build never commits, pushes, switches branch or throws away the user's uncommitted work.
"""

import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "shared"))
from hooklib import decide, in_skill_turn, read_event  # noqa: E402

GIT_WRITE = re.compile(
    r"(?:^|[\s;&|(`])git(?:\s+-[Cc]\s+\S+|\s+--?[\w-]+(?:=\S+)?)*\s+"
    r"(?:commit|push|pull|fetch|checkout|switch|reset|restore|stash|merge|rebase|cherry-pick"
    r"|revert|clean|am|apply|tag|worktree|rm|mv|branch\s+-[dDmMfc])\b"
)


def main():
    event = read_event()
    if event.get("tool_name") != "Bash" or not in_skill_turn(event, "xve-build"):
        sys.exit(0)
    command = (event.get("tool_input") or {}).get("command", "")
    if GIT_WRITE.search(command):
        decide(
            "xve-build",
            "deny",
            "xve-build never commits, pushes, switches branch or discards changes. "
            "Leave git to the user; the next step is /xve-pr.",
        )
    sys.exit(0)


main()
