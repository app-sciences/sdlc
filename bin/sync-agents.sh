#!/usr/bin/env bash
# Copies the shared AGENTS.md into project checkouts, between two marker lines.
# Text outside the markers belongs to the project and is never changed.
#
#   bin/sync-agents.sh <project-dir>...          update the projects
#   bin/sync-agents.sh --check <project-dir>...  change nothing, fail if one is out of date
set -euo pipefail

source_file="$(cd "$(dirname "$0")/.." && pwd)/AGENTS.md"
begin='<!-- sdlc:begin (synced from app-sciences/sdlc, do not edit here) -->'
end='<!-- sdlc:end -->'

check=false
if [ "${1:-}" = "--check" ]; then check=true; shift; fi
[ $# -gt 0 ] || { echo "usage: $0 [--check] <project-dir>..." >&2; exit 2; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

{ echo "$begin"; echo; cat "$source_file"; echo; echo "$end"; } > "$tmp/block"

# Prints the AGENTS.md that the project should have.
render_agents() {
  local file="$1" begins ends
  if [ ! -f "$file" ]; then
    cat "$tmp/block"
    printf '\n# This project\n\nAdd what is specific to this project here: setup, commands, conventions.\n'
    return
  fi
  begins="$(grep -cxF -- "$begin" "$file" || true)"
  ends="$(grep -cxF -- "$end" "$file" || true)"
  if [ "$begins" = 0 ] && [ "$ends" = 0 ]; then
    cat "$tmp/block"; echo; cat "$file"
  elif [ "$begins" = 1 ] && [ "$ends" = 1 ] &&
    [ "$(grep -nxF -- "$begin" "$file" | cut -d: -f1)" -lt "$(grep -nxF -- "$end" "$file" | cut -d: -f1)" ]; then
    awk -v begin="$begin" -v end="$end" -v block="$tmp/block" '
      $0 == begin { while ((getline line < block) > 0) print line; skipping = 1; next }
      $0 == end   { skipping = 0; next }
      !skipping   { print }
    ' "$file"
  else
    echo "$file: the sdlc markers are damaged, fix them by hand" >&2
    return 1
  fi
}

# Prints the CLAUDE.md that the project should have. Claude Code ignores AGENTS.md when a
# CLAUDE.md exists, unless the CLAUDE.md imports it.
render_claude() {
  local file="$1"
  if [ ! -f "$file" ]; then echo '@AGENTS.md'
  elif grep -qxF '@AGENTS.md' "$file"; then cat "$file"
  else printf '@AGENTS.md\n\n'; cat "$file"
  fi
}

status=0
apply() {
  local rendered="$1" file="$2"
  if [ -f "$file" ] && cmp -s "$rendered" "$file"; then return; fi
  if $check; then echo "out of date: $file"; status=1
  else cat "$rendered" > "$file"; echo "updated: $file"
  fi
}

for dir in "$@"; do
  [ -d "$dir" ] || { echo "$dir: no such directory" >&2; exit 2; }
  render_agents "$dir/AGENTS.md" > "$tmp/agents"
  apply "$tmp/agents" "$dir/AGENTS.md"
  # A CLAUDE.md that is a link to AGENTS.md already works.
  if [ ! -L "$dir/CLAUDE.md" ]; then
    render_claude "$dir/CLAUDE.md" > "$tmp/claude"
    apply "$tmp/claude" "$dir/CLAUDE.md"
  fi
done
exit $status
