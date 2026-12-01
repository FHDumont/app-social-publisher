#!/usr/bin/env bash
#: ci-changes.sh: decide from the diff of a pull request which boxes of the CI run.
#:
#: Usage: ci-changes.sh <base> <head>
#:
#: Reads the files changed from the merge base of <base> and <head> to <head> and
#: prints two lines, tests=true|false and review=true|false. A file under docs/ or a
#: .md file at the root is docs. A file that matches an entry of .github/ci-no-tests,
#: read from <head>, is configuration that no test reads. Any other file,
#: .claude/skills/ included, is code. tests=true when the diff has code; review=true
#: when it has code or a file of the list. An empty diff gives tests=false and
#: review=false. In the CI the lines go to $GITHUB_OUTPUT.
#:
#: A line of .github/ci-no-tests is a path, a folder ending in / or a glob; # starts a
#: comment; the match is the one of the sensitive paths (lib/sensitive.sh). An entry is
#: refused, and the script exits 1 naming its line, when, read as a path, it matches
#: .github/workflows/, .method/, .claude/, .github/ci-no-tests or a line of the two
#: sensitive-paths of <head>, or when, read as a pattern, it matches
#: .github/workflows/ci.yml, .method/x, .claude/x, .github/ci-no-tests, a line of those
#: sensitive-paths (a folder plus x) or zz/zz.zz. A file of the diff that matches an
#: entry and one of those roots or sensitive lines is refused the same way.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/sensitive.sh
source "$HERE/lib/sensitive.sh"

case "${1:-}" in -h|--help) print_help "$0"; exit 0 ;; esac
[ $# -eq 2 ] || die "usage: ci-changes.sh <base> <head>" 2
git rev-parse -q --verify "$1^{commit}" >/dev/null || die "not a commit: $1" 2
git rev-parse -q --verify "$2^{commit}" >/dev/null || die "not a commit: $2" 2

LIST=.github/ci-no-tests
files="$(git diff --no-renames --name-only "$1...$2")" || die "git diff $1...$2 failed"

# The entries of the list, "<line number> <entry>" per line.
entries="$(git show "$2:$LIST" 2>/dev/null |
  awk '{ sub(/#.*/, ""); gsub(/^[[:space:]]+|[[:space:]]+$/, ""); if ($0 != "") print NR " " $0 }' || true)"

# The roots no entry may reach: the method, the workflows, the list itself and the
# sensitive paths of <head>.
forbidden="$(printf '%s\n' .github/workflows/ .method/ .claude/ "$LIST"; sensitive_patterns "$2" "$2")"
samples="$(printf '%s\n' .github/workflows/ci.yml .method/x .claude/x "$LIST" zz/zz.zz
  while IFS= read -r line; do echo "${line/%\//\/x}"; done <<<"$forbidden")"

# matches_any <path> <patterns>: does the path match one of the patterns?
matches_any() {
  local pattern
  while IFS= read -r pattern; do
    [ -n "$pattern" ] || continue
    path_matches "$1" "$pattern" && return 0
  done <<<"$2"
  return 1
}

if [ -n "$entries" ]; then
  while read -r number entry; do
    if matches_any "$entry" "$forbidden"; then
      die "$LIST line $number: '$entry' reaches the method, the workflows, the list or a sensitive path"
    fi
    while IFS= read -r sample; do
      [ -n "$sample" ] || continue
      if path_matches "$sample" "$entry"; then
        die "$LIST line $number: '$entry' matches $sample, of the method, the workflows, the list or a sensitive path"
      fi
    done <<<"$samples"
  done <<<"$entries"
fi

tests=false
review=false
while IFS= read -r file; do
  [ -n "$file" ] || continue
  case "$file" in
    docs/*) continue ;;
    */*) ;;
    *.md) continue ;;
  esac
  review=true
  listed=false
  if [ -n "$entries" ]; then
    while read -r number entry; do
      path_matches "$file" "$entry" || continue
      if matches_any "$file" "$forbidden"; then
        die "$LIST line $number: '$entry' matches $file, of the method, the workflows, the list or a sensitive path"
      fi
      listed=true
      break
    done <<<"$entries"
  fi
  [ "$listed" = true ] || tests=true
done <<<"$files"
echo "tests=$tests"
echo "review=$review"
