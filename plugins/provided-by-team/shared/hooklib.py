"""Shared helpers for the xve-* PreToolUse guards.

Skill hooks stay registered for the rest of the session once a skill ran, so a guard that
should only act while its skill runs checks whether the current turn was started by that
skill's slash command. Answers to AskUserQuestion arrive as tool results and stay in the turn.
"""

import json
import os
import sys
from pathlib import Path

TAIL_BYTES = 512 * 1024


def read_event():
    return json.load(sys.stdin)


def decide(guard, decision, reason):
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": decision,
            "permissionDecisionReason": guard + " guard: " + reason,
        }
    }))
    sys.exit(0)


def _prompt_text(entry):
    """The user's prompt text for a real user entry, else None."""
    if entry.get("type") != "user" or entry.get("isMeta"):
        return None
    content = (entry.get("message") or {}).get("content")
    if isinstance(content, str):
        return content
    if isinstance(content, list):
        if any(isinstance(b, dict) and b.get("type") == "tool_result" for b in content):
            return None
        return "\n".join(
            b.get("text", "") for b in content if isinstance(b, dict) and b.get("type") == "text"
        )
    return None


def _last_prompt(lines):
    for raw in reversed(lines):
        try:
            entry = json.loads(raw)
        except ValueError:
            continue
        if isinstance(entry, dict):
            text = _prompt_text(entry)
            if text is not None:
                return text
    return None


def last_user_prompt(transcript_path):
    """Read only the end of the transcript; fall back to the whole file if needed."""
    size = os.path.getsize(transcript_path)
    with open(transcript_path, "rb") as transcript:
        if size > TAIL_BYTES:
            transcript.seek(size - TAIL_BYTES)
            prompt = _last_prompt(transcript.read().splitlines()[1:])
            if prompt is not None:
                return prompt
            transcript.seek(0)
        return _last_prompt(transcript.read().splitlines())


def in_skill_turn(event, skill):
    """True when the current turn was started with /<skill>. None when unreadable."""
    try:
        prompt = last_user_prompt(event["transcript_path"])
    except (KeyError, OSError):
        return None
    return bool(prompt) and f"<command-name>/{skill}</command-name>" in prompt


def same_file(path_text, expected):
    """True when path_text (may start with ~ or $HOME) is the file `expected`."""
    path_text = path_text.strip("'\"")
    if path_text.startswith("$HOME/"):
        path_text = str(Path.home()) + path_text[5:]
    try:
        return Path(path_text).expanduser().resolve() == Path(expected).resolve()
    except OSError:
        return False
