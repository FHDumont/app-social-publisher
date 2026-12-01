#!/usr/bin/env bash
#: ci-policy.sh: check what no test checks in a pull request: the commits, the AI
#: signatures and the sensitive paths.
#:
#: Usage: ci-policy.sh <base> <head> [--body-file <file>]
#:
#: Each commit of <base>..<head> (merge commits aside) needs a subject in Conventional
#: Commits: type(scope)!: description, with type one of feat, fix, docs, style,
#: refactor, perf, test, build, ci, chore or revert, and scope and ! optional.
#: No commit message, and not the body of the pull request (--body-file), may carry
#: an AI signature: a Co-Authored-By line that names Claude or Anthropic, or
#: "Generated with [Claude Code]". Each refusal is one line on stderr, and the exit
#: status is 1.
#: With .method/sensitive-paths or .github/sensitive-paths in <base> or in <head>, it
#: prints the sensitive paths the diff touches, one "sensitive: <path>" line each, and
#: adds them to $GITHUB_STEP_SUMMARY when it is set; they never fail the check. A line
#: of those files is a path, a folder ending in / or a glob; # starts a comment.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/sensitive.sh
source "$HERE/lib/sensitive.sh"

case "${1:-}" in -h|--help) print_help "$0"; exit 0 ;; esac
[ $# -ge 2 ] || die "usage: ci-policy.sh <base> <head> [--body-file <file>]" 2
base="$1" head="$2" body_file=""
shift 2
while [ $# -gt 0 ]; do
  case "$1" in
    --body-file) [ $# -ge 2 ] || die "--body-file needs a value" 2; body_file="$2"; shift 2 ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done
git rev-parse -q --verify "$base^{commit}" >/dev/null || die "not a commit: $base" 2
git rev-parse -q --verify "$head^{commit}" >/dev/null || die "not a commit: $head" 2
[ -z "$body_file" ] || [ -f "$body_file" ] || die "no such file: $body_file" 2

failed=0
refuse() { echo "refused: $1" >&2; failed=1; }

# signed <text>: does it carry an AI signature?
signed() {
  grep -Eiq '^[[:space:]]*co-authored-by:.*(claude|anthropic)' <<<"$1" ||
    grep -Fiq 'generated with [claude code]' <<<"$1"
}

types='feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert'
for commit in $(git rev-list --no-merges "$base..$head"); do
  short="$(git rev-parse --short "$commit")"
  subject="$(git log -1 --format=%s "$commit")"
  grep -Eq "^($types)(\([a-z0-9._/-]+\))?!?: [^[:space:]]" <<<"$subject" ||
    refuse "$short is not in Conventional Commits: $subject"
  if signed "$(git log -1 --format=%B "$commit")"; then refuse "$short has an AI signature"; fi
done
if [ -n "$body_file" ] && signed "$(cat "$body_file")"; then refuse "the body of the pull request has an AI signature"; fi

# The sensitive paths, from the file of the base and the one of the head.
touched="$(sensitive_touched "$base" "$head")"
if [ -n "$touched" ]; then
  printf '%s\n' "$touched" | sed 's/^/sensitive: /'
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    tick='`'
    { echo "### Sensitive paths touched"; echo; printf '%s\n' "$touched" | sed "s/.*/- $tick&$tick/"; } >>"$GITHUB_STEP_SUMMARY"
  fi
fi
exit "$failed"
