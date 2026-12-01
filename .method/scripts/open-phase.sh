#!/usr/bin/env bash
#: open-phase.sh: open the worktree of a phase, on its branch, from the approved spec.
#:
#: Usage: open-phase.sh <issue>
#:
#: Runs from any folder of the repository. The worktree is always
#: .worktrees/issue-<n> at the root of the main checkout, also when called from
#: inside another worktree, on the branch issue-<n>. Refuses an issue with no spec
#: or with a draft spec before touching git. Then runs `git fetch origin` and:
#:   - reuses the worktree when it already exists;
#:   - else checks out the local branch issue-<n> when it exists;
#:   - else follows origin/issue-<n>, when the phase began on another machine;
#:   - else makes the branch issue-<n> from origin/main.
#: Prints four lines, the last two from the first line of "Modelo e esforço":
#:   worktree: <absolute path>
#:   branch: issue-<n>
#:   model: <model>
#:   effort: <effort>
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/memory.sh
source "$HERE/lib/memory.sh"

case "${1:-}" in -h|--help) print_help "$0"; exit 0 ;; esac
[ $# -eq 1 ] || die "usage: open-phase.sh <issue>" 2
case "${1#\#}" in ''|*[!0-9]*) die "the issue must be a number, not: $1" 2 ;; esac
issue="${1#\#}"
checkout_root >/dev/null

# The spec: approved, with the model and the effort of the phase.
spec="$("$HERE/spec.sh" show "$issue")" || die "the phase #$issue does not open without a spec"
[ "$(printf '%s\n' "$spec" | head -n 1)" = "status: approved" ] ||
  die "the spec of the issue #$issue is a draft; the phase opens only after the owner's ok (spec.sh approve $issue)"
line="$(printf '%s\n' "$spec" | awk '
  /^##[ \t]+/ { title = $0; sub(/^##[ \t]+/, "", title); sub(/[ \t]+$/, "", title); inside = (title == "Modelo e esforço"); next }
  inside && /[^ \t]/ { print; exit }')"
line="${line#"${line%%[![:space:]]*}"}"
model="${line%% · *}"
rest="${line#* · }"
effort="${rest%% — *}"
case "$effort" in low|medium|high|xhigh|max) ;; *) model="" ;; esac
case "$model" in ''|*[[:space:]]*) die "the spec of the issue #$issue has no \"<model> · <effort> — <reason>\" line in \"Modelo e esforço\"" ;; esac

# The main checkout is the parent of the common git folder, from any worktree.
common="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)"
main="$(dirname "$common")"
branch="issue-$issue"
path="$main/.worktrees/$branch"
cd "$main"
git fetch -q origin || die "git fetch origin failed"

if [ -e "$path" ]; then
  top="$(git -C "$path" rev-parse --show-toplevel 2>/dev/null || true)"
  [ -n "$top" ] && [ "$(cd "$top" && pwd -P)" = "$(cd "$path" && pwd -P)" ] ||
    die "$path exists and is not a worktree"
  current="$(git -C "$path" symbolic-ref --short -q HEAD || true)"
  [ "$current" = "$branch" ] || die "the worktree $path is on ${current:-a detached HEAD}, not on $branch"
elif git show-ref -q --verify "refs/heads/$branch"; then
  git worktree add -q "$path" "$branch" || die "could not add the worktree $path on the branch $branch"
elif git show-ref -q --verify "refs/remotes/origin/$branch"; then
  git worktree add -q --track -b "$branch" "$path" "origin/$branch" ||
    die "could not add the worktree $path following origin/$branch"
else
  git show-ref -q --verify refs/remotes/origin/main || die "there is no origin/main to start the branch $branch from"
  git worktree add -q --no-track -b "$branch" "$path" origin/main ||
    die "could not add the worktree $path on a new branch $branch"
fi

echo "worktree: $path"
echo "branch: $branch"
echo "model: $model"
echo "effort: $effort"
