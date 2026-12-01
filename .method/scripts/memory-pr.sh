#!/usr/bin/env bash
#: memory-pr.sh: open the docs-only pull request with what the planning wrote in the
#: project memory.
#:
#: Usage:
#:   memory-pr.sh --commit "docs(memory): ..." --title "Título" --body "Texto"
#:   memory-pr.sh merge <pull request>
#:
#: Takes every change, new file and removal under CONTEXT.md, docs/reference/,
#: docs/adr/ and docs/repo-notes.md, and nothing else: on a new branch
#: docs/memory-<date and time>, one commit with those files added by name, a push and a pull
#: request to main. Then it switches back to main, which no longer has the changes
#: until the pull request goes in. Runs only on main, refuses when there is nothing
#: to take or when something outside the memory is already staged, and wants a
#: commit message of type docs. Prints the URL of the pull request.
#:
#: merge runs on main and merges the memory pull request: refuses when its branch is
#: not docs/memory-*, waits for the check CI when the pull request has one
#: (gh pr checks --watch; red is an error), merges by rebase deleting the branch,
#: updates main with git pull --ff-only, checks that the pull request is MERGED and runs
#: git fetch --prune, so the remote reference of the deleted branch does not stay on the
#: machine.
#: When main has .github/workflows/ci.yml, the check CI is expected: it waits for it
#: to appear, reading every MEMORY_PR_POLL seconds (5), and dies with "no check CI
#: appeared" after MEMORY_PR_CHECK_WAIT seconds (120). Without the workflow, it merges
#: without waiting.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/memory.sh
source "$HERE/lib/memory.sh"

# merge_pr <number>: the merge of the memory pull request.
merge_pr() {
  local number="$1" head current state url
  case "$number" in ''|*[!0-9]*) die "merge needs the number of the pull request" 2 ;; esac
  cd "$(checkout_root)"
  current="$(git symbolic-ref --short -q HEAD || true)"
  [ "$current" = main ] || die "run it on main, where the planning works (now on: ${current:-a detached HEAD})"
  head="$(gh pr view "$number" --json headRefName --jq .headRefName)" ||
    die "could not read the pull request #$number (gh pr view failed)"
  case "$head" in
    docs/memory-*) ;;
    *) die "the pull request #$number is on the branch $head, not docs/memory-*" ;;
  esac
  # With the workflow CI on main, the check is on its way: it takes a moment to appear.
  local poll="${MEMORY_PR_POLL:-5}" check_wait="${MEMORY_PR_CHECK_WAIT:-120}" start="$SECONDS" expect_ci=no has_ci=no
  if git cat-file -e origin/main:.github/workflows/ci.yml 2>/dev/null; then expect_ci=yes; fi
  while :; do
    if gh pr checks "$number" --json name --jq '.[].name' 2>/dev/null | grep -qxF CI; then has_ci=yes; break; fi
    [ "$expect_ci" = yes ] || break
    [ $((SECONDS - start)) -lt "$check_wait" ] ||
      die "no check CI appeared on the pull request #$number in ${check_wait}s; nothing was merged"
    sleep "$poll"
  done
  if [ "$has_ci" = yes ]; then
    gh pr checks "$number" --watch >/dev/null || die "the check CI of the pull request #$number failed; nothing was merged"
  fi
  gh pr merge "$number" --rebase --delete-branch >/dev/null ||
    die "the merge of the pull request #$number failed (gh pr merge)"
  git pull -q --ff-only || die "main was not updated (git pull --ff-only failed)"
  state="$(gh pr view "$number" --json state --jq .state)" || die "could not read the state of the pull request #$number"
  [ "$state" = MERGED ] || die "the pull request #$number is $state after the merge, not MERGED"
  git fetch -q --prune || die "the pull request #$number is MERGED, but the remote references were not pruned (git fetch --prune failed)"
  url="$(gh pr view "$number" --json url --jq .url)" || die "could not read the URL of the pull request #$number"
  echo "merged: $url"
}

if [ "${1:-}" = merge ]; then
  [ $# -eq 2 ] || die "usage: memory-pr.sh merge <pull request>" 2
  merge_pr "$2"
  exit 0
fi

message="" title="" body=""
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help "$0"; exit 0 ;;
    --commit) [ $# -ge 2 ] || die "--commit needs a value" 2; message="$2"; shift 2 ;;
    --title) [ $# -ge 2 ] || die "--title needs a value" 2; title="$2"; shift 2 ;;
    --body) [ $# -ge 2 ] || die "--body needs a value" 2; body="$2"; shift 2 ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done
[ -n "$message" ] || die "--commit is required" 2
[ -n "$title" ] || die "--title is required" 2
[ -n "$body" ] || die "--body is required" 2
printf '%s\n' "$message" | head -1 | grep -Eq '^docs(\([a-z0-9-]+\))?: [^[:space:]]' ||
  die "the commit message must be of type docs, as in \"docs(memory): add the term cofre\"" 2

root="$(checkout_root)"
cd "$root"
current="$(git symbolic-ref --short -q HEAD || true)"
[ "$current" = main ] || die "run it on main, where the planning works (now on: ${current:-a detached HEAD})"

outside="$(git diff --cached --name-only -- . "${MEMORY_PATHS[@]/#/:(exclude)}")"
[ -z "$outside" ] || die "staged files outside the memory: $(printf '%s' "$outside" | paste -sd ' ' -) (unstage them first)"

files="$({
  git ls-files --modified --deleted --others --exclude-standard -- "${MEMORY_PATHS[@]}"
  git diff --cached --name-only -- "${MEMORY_PATHS[@]}"
} | awk 'NF && !seen[$0]++')"
[ -n "$files" ] || die "no change in the memory files ($(printf '%s ' "${MEMORY_PATHS[@]}" | sed 's/ $//'))"

branch="docs/memory-$(date +%Y%m%d-%H%M%S)" n=1
while git show-ref -q --verify "refs/heads/$branch"; do n=$((n + 1)); branch="${branch%-[0-9]}-$n"; done
back() { git switch -q main; }
git switch -q -c "$branch"
stage() { # stage <file>: a removed file leaves the index, the others go in.
  if [ -e "$1" ]; then git add -- "$1"; else git rm -q --cached --ignore-unmatch -- "$1"; fi
}
while IFS= read -r file; do
  stage "$file" || { back; die "could not stage $file; the changes are back on main"; }
done <<<"$files"
git commit -q -m "$message" || { back; die "the commit failed; the changes are back on main"; }
git push -q -u origin "$branch" ||
  { back; die "the push failed; the commit is on the branch $branch, push it and open the pull request by hand"; }
url="$(gh pr create --base main --head "$branch" --title "$title" --body "$body")" ||
  { back; die "the pull request was not opened (gh pr create failed); the branch $branch is pushed"; }
back
echo "$url"
