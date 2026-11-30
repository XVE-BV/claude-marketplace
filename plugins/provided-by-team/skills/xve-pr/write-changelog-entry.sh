#!/bin/sh
# Writes the single staged changelog line to CHANGELOG_ENTRY.md in the repo root.
# The only file the xve-pr skill may change.
# Keep the Jira project list in sync with shared/constants.md and the CI changelog check.
set -eu

if [ $# -ne 1 ]; then
    echo "usage: $0 '<line or none>'" >&2
    exit 1
fi

line=$1

case "$line" in
    *"
"*)
        echo "Entry must be one line." >&2
        exit 1
        ;;
esac

if [ -z "$line" ]; then
    echo "Entry is empty; use 'none' when nothing is user-visible." >&2
    exit 1
fi

# Count characters, not bytes, without depending on an installed locale.
bytes=$(printf '%s' "$line" | iconv -f UTF-8 -t UTF-32LE | wc -c | tr -d ' ')
length=$((bytes / 4))
if [ "$length" -gt 300 ]; then
    echo "Entry is $length characters; max 300." >&2
    exit 1
fi

if [ "$line" != "none" ] && ! printf '%s' "$line" | grep -Eq '(^|[^A-Z])(GDW|XVE|OPS)-[0-9]+'; then
    echo "Entry needs a Jira reference (GDW-/XVE-/OPS-), or exactly 'none'." >&2
    exit 1
fi

root=$(git rev-parse --show-toplevel)
printf '%s\n' "$line" > "$root/CHANGELOG_ENTRY.md"
echo "Wrote $root/CHANGELOG_ENTRY.md: $line"
