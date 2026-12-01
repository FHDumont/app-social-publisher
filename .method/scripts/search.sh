#!/usr/bin/env bash
#: search.sh: where a subject was written down or discussed.
#:
#: Usage: search.sh <text> [--limit N]
#:
#: Looks for the text, ignoring case, in this order, and prints one block for each:
#:   memory  CONTEXT.md, docs/reference/, docs/adr/, docs/repo-notes.md (file:line: text)
#:   git     the commit messages of the history (hash date subject)
#:   github  issues and pull requests, open or closed, by title, body and comments
#: A block with nothing found says "(nothing)". When GitHub cannot be reached the
#: block says so and the other two still count. --limit is the most lines of each
#: block (default 20). Runs on the checkout of the current folder; GH_REPO picks
#: another repository for the GitHub block.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/memory.sh
source "$HERE/lib/memory.sh"

text="" limit=20
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help "$0"; exit 0 ;;
    --limit)
      case "${2:-}" in ''|*[!0-9]*|0) die "--limit needs a number above 0" 2 ;; esac
      limit="$2"; shift 2 ;;
    -*) die "unknown option: $1 (see --help)" 2 ;;
    *) [ -z "$text" ] || die "one text at a time (quote it when it has spaces)" 2; text="$1"; shift ;;
  esac
done
printf '%s' "$text" | grep '[^[:space:]]' >/dev/null || die "missing the text to look for (see --help)" 2

root="$(checkout_root)"
cd "$root"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# block <name> <file>: the block, with at most $limit lines.
block() {
  echo "== $1"
  if [ -s "$2" ]; then
    head -n "$limit" "$2"
    total="$(wc -l <"$2" | tr -d ' ')"
    [ "$total" -le "$limit" ] || echo "... $((total - limit)) more (raise --limit)"
  else
    echo "(nothing)"
  fi
}

existing=()
for path in "${MEMORY_PATHS[@]}"; do [ ! -e "$path" ] || existing+=("$path"); done
: >"$tmp/memory"
[ "${#existing[@]}" -eq 0 ] || grep -rniF -- "$text" "${existing[@]}" >"$tmp/memory" || true
block memory "$tmp/memory"

git log -i -F --grep="$text" --format='%h %ad %s' --date=short >"$tmp/git" 2>/dev/null || : >"$tmp/git"
block git "$tmp/git"

query="$text in:title,body,comments"
if gh issue list --state all --search "$query" --limit "$((limit + 1))" --json number,title,state \
     --jq '.[] | "issue #\(.number)  \(.title)  [\(.state | ascii_downcase)]"' >"$tmp/github" 2>/dev/null &&
   gh pr list --state all --search "$query" --limit "$((limit + 1))" --json number,title,state \
     --jq '.[] | "pr #\(.number)  \(.title)  [\(.state | ascii_downcase)]"' >>"$tmp/github" 2>/dev/null; then
  block github "$tmp/github"
else
  echo "== github"
  echo "(GitHub could not be reached: gh failed)"
fi
