#!/usr/bin/env bash
set -euo pipefail
sync="$(cd "$(dirname "$0")/.." && pwd)/bin/sync-agents.sh"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
fail() { echo "FAIL: $1" >&2; exit 1; }

# A project with neither file gets both.
mkdir "$work/new"
if "$sync" --check "$work/new" > /dev/null; then fail "check passes on an unsynced project"; fi
[ -z "$(ls -A "$work/new")" ] || fail "check wrote files"
"$sync" "$work/new" > /dev/null
[ "$(cat "$work/new/CLAUDE.md")" = "@AGENTS.md" ] || fail "CLAUDE.md does not import AGENTS.md"
"$sync" --check "$work/new" || fail "check fails right after a sync"

# Projects that check formatting with Prettier need blank lines next to the markers.
grep -A1 'sdlc:begin' "$work/new/AGENTS.md" | tail -1 | grep -qx '' || fail "no blank line after the begin marker"
grep -B1 'sdlc:end' "$work/new/AGENTS.md" | head -1 | grep -qx '' || fail "no blank line before the end marker"

# Existing instructions survive, and a second sync changes nothing.
mkdir "$work/old"
printf '# Mine\n\nKeep me.\n' > "$work/old/AGENTS.md"
printf '# Claude only\n' > "$work/old/CLAUDE.md"
"$sync" "$work/old" > /dev/null
grep -qx 'Keep me.' "$work/old/AGENTS.md" || fail "project text was lost"
grep -qx '# Claude only' "$work/old/CLAUDE.md" || fail "CLAUDE.md text was lost"
[ -z "$("$sync" "$work/old")" ] || fail "second sync is not a no-op"

# An edited block is restored, in place.
printf 'Before.\n' | cat - "$work/old/AGENTS.md" > "$work/x"
sed 's/^## Spec$/## Edited/' "$work/x" > "$work/old/AGENTS.md"
if "$sync" --check "$work/old" > /dev/null; then fail "check misses an edited block"; fi
"$sync" "$work/old" > /dev/null
cmp -s "$work/x" "$work/old/AGENTS.md" || fail "block was not restored in place"

# Damaged markers stop the sync and leave the file alone.
grep -v 'sdlc:end' "$work/x" > "$work/old/AGENTS.md"; cp "$work/old/AGENTS.md" "$work/y"
if "$sync" "$work/old" 2> /dev/null; then fail "damaged markers were accepted"; fi
cmp -s "$work/y" "$work/old/AGENTS.md" || fail "damaged file was changed"

# A CLAUDE.md that links to AGENTS.md stays a link.
mkdir "$work/link"; echo '# Mine' > "$work/link/AGENTS.md"; ln -s AGENTS.md "$work/link/CLAUDE.md"
"$sync" "$work/link" > /dev/null
[ -L "$work/link/CLAUDE.md" ] || fail "link was replaced"
"$sync" --check "$work/link" || fail "linked project is not up to date"
echo "all tests passed"
