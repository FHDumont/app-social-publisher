#!/usr/bin/env bash
#: integrate.sh: the end of a group of phases (docs/process-design.md §7).
#:
#: Usage:
#:   integrate.sh status
#:   integrate.sh run
#:   integrate.sh summary <issue>...
#:
#: An open phase is a phase n with any of:
#:   - the issue #n open with an approved spec (spec.sh show);
#:   - an open pull request of the branch issue-n;
#:   - the worktree .worktrees/issue-n in the main checkout, unless a pull request of
#:     the branch issue-n is MERGED: that worktree is a leftover, not an open phase.
#:
#: status prints a line "#<n> <reasons>" for each open phase, by number, the reasons
#: separated by commas, or "none". Exits 0 with no open phase, 1 with some and 2 when
#: it cannot read GitHub.
#:
#: run integrates what is in main, once. It refuses with an open phase, listing them as
#: status does (exit 1). Then, in the main checkout and after git fetch, it refuses
#: (exit 1) off the branch main, with a change not committed or with main diverged
#: from origin/main (ahead, or ahead and behind); only behind, it runs git pull
#: --ff-only and goes on. Then, from the main checkout: removes each leftover worktree
#: after bringing down the lab recorded in it (a warning, and the worktree stays, when it
#: cannot), runs scripts/deploy.sh when it exists (without it, says "no scripts/deploy.sh:
#: build and deploy skipped") and prints what it did. Exits 1
#: when scripts/deploy.sh fails or a worktree was not removed.
#:
#: summary prints, for each phase given, a line "#<n> <url of the pull request> <state>"
#: (open, merged or closed; "#<n> no pull request" when the branch issue-n has none),
#: followed by the lines of the section "Ficou de fora" of the body of the pull
#: request that are pending, each indented by two spaces. A line is not pending when it
#: cites an issue or a pull request (#<m>, /issues/<m> or /pull/<m>) or is only "nada",
#: "nenhum", "nenhuma" or "-", with or without a period.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# main_checkout: the folder of the main checkout, also from a worktree.
main_checkout() {
  local common
  common="$(git rev-parse --git-common-dir 2>/dev/null)" || die "not inside a git checkout" 2
  dirname "$(cd "$common" && pwd -P)"
}

# phase_worktrees <main>: the number of each worktree .worktrees/issue-<n>, one per line.
phase_worktrees() {
  local dir name
  for dir in "$1"/.worktrees/issue-*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    case "${name#issue-}" in ''|*[!0-9]*) continue ;; esac
    echo "${name#issue-}"
  done
}

# scan <main>: writes $tmp/reasons ("<n>\t<reason>" lines) and $tmp/leftovers (the
# numbers of the worktrees whose pull request is MERGED).
scan() {
  local numbers number states
  : >"$tmp/reasons"
  : >"$tmp/leftovers"
  numbers="$(gh issue list --state open --limit 500 --json number --jq '.[].number')" ||
    die "could not list the open issues (gh issue list failed)" 2
  for number in $numbers; do
    if [ "$("$HERE/spec.sh" show "$number" 2>/dev/null | head -n 1)" = "status: approved" ]; then
      printf '%s\tapproved spec\n' "$number" >>"$tmp/reasons"
    fi
  done
  gh pr list --state open --limit 500 --json number,headRefName \
    --jq '.[] | select(.headRefName | test("^issue-[0-9]+$")) | "\(.headRefName | ltrimstr("issue-"))\tpull request #\(.number) open"' \
    >>"$tmp/reasons" || die "could not list the open pull requests (gh pr list failed)" 2
  for number in $(phase_worktrees "$1"); do
    states="$(gh pr list --head "issue-$number" --state all --json state --jq '.[].state')" ||
      die "could not list the pull requests of the branch issue-$number (gh pr list failed)" 2
    if grep -qx MERGED <<<"$states" && ! grep -qx OPEN <<<"$states"; then
      echo "$number" >>"$tmp/leftovers"
    else
      printf '%s\tworktree .worktrees/issue-%s\n' "$number" "$number" >>"$tmp/reasons"
    fi
  done
}

# open_phases: the lines "#<n> <reasons>" of $tmp/reasons, by number.
open_phases() {
  sort -t "$(printf '\t')" -k1,1n -s "$tmp/reasons" | awk -F '\t' '
    $1 != last { if (line != "") print line; line = "#" $1 " " $2; last = $1; next }
    { line = line ", " $2 }
    END { if (line != "") print line }'
}

status_cmd() {
  local main lines
  main="$(main_checkout)"
  scan "$main"
  lines="$(open_phases)"
  if [ -z "$lines" ]; then echo none; return 0; fi
  printf '%s\n' "$lines"
  return 1
}

# up_to_date: in the main checkout, after git fetch, refuses (exit 1) off the branch main,
# with a change not committed or with main diverged from origin/main; only behind, runs
# git pull --ff-only.
up_to_date() {
  local branch counts ahead behind
  git fetch -q origin || die "could not fetch origin (git fetch failed)"
  branch="$(git symbolic-ref --short -q HEAD || echo "a detached HEAD")"
  [ "$branch" = main ] || die "the main checkout is on the branch $branch, not main, so nothing was integrated"
  [ -z "$(git status --porcelain --untracked-files=no)" ] ||
    die "the main checkout has changes not committed, so nothing was integrated"
  counts="$(git rev-list --left-right --count main...origin/main)" ||
    die "could not compare main with origin/main"
  read -r ahead behind <<<"$counts"
  [ "$ahead" = 0 ] ||
    die "main and origin/main diverged ($ahead ahead, $behind behind), so nothing was integrated"
  if [ "$behind" != 0 ]; then
    git pull -q --ff-only origin main || die "git pull --ff-only failed"
    echo "main was behind origin/main: pulled $behind commits"
  fi
}

run_cmd() {
  local main lines number path lab_out removed=0 warnings=0
  main="$(main_checkout)"
  scan "$main"
  lines="$(open_phases)"
  if [ -n "$lines" ]; then
    echo "error: there are open phases, so nothing was integrated:" >&2
    printf '%s\n' "$lines" >&2
    return 1
  fi
  cd "$main"
  up_to_date
  while IFS= read -r number; do
    [ -n "$number" ] || continue
    path=".worktrees/issue-$number"
    if ! lab_out="$(lab_down_before_remove "$path" "$number")"; then
      echo "warning: the lab in the worktree $path did not come down, so the worktree was not removed; fix it (scripts/lab.sh down said: $(tr '\n' ' ' <<<"$lab_out")) and run .method/scripts/lab.sh down $number" >&2
      warnings=$((warnings + 1))
    elif git worktree remove "$path"; then
      echo "removed the worktree $path (its pull request is merged)"
      removed=$((removed + 1))
    else
      echo "warning: the worktree $path was not removed (it has files that are not committed?)" >&2
      warnings=$((warnings + 1))
    fi
  done <"$tmp/leftovers"
  [ "$removed" != 0 ] || [ "$warnings" != 0 ] || echo "no worktree left to remove"
  if [ -e scripts/deploy.sh ]; then
    echo "running scripts/deploy.sh"
    scripts/deploy.sh || die "scripts/deploy.sh failed"
    echo "build and deploy done (scripts/deploy.sh)"
  else
    echo "no scripts/deploy.sh: build and deploy skipped"
  fi
  [ "$warnings" = 0 ]
}

summary_cmd() {
  local issue found
  for issue in "$@"; do
    issue="${issue#\#}"
    case "$issue" in ''|*[!0-9]*) die "the issue must be a number, not: ${issue:-nothing}" 2 ;; esac
    found="$(gh pr list --head "issue-$issue" --state all --json number,url,state,body --jq '.[0] | select(.)')" ||
      die "could not list the pull requests of the branch issue-$issue (gh pr list failed)" 2
    if [ -z "$found" ]; then echo "#$issue no pull request"; continue; fi
    jq -r '"#'"$issue"' \(.url) \(.state | ascii_downcase)"' <<<"$found"
    jq -r '.body' <<<"$found" | tr -d '\r' >"$tmp/body.md"
    section_text "$tmp/body.md" "Ficou de fora" | strip_comments |
      grep -v -E '^[[:space:]]*$|#[0-9]|/(issues|pull)/[0-9]' |
      grep -v -i -E '^[[:space:]]*([-*][[:space:]]*)?((nada|nenhum|nenhuma)[[:space:]]*\.?[[:space:]]*)?$' |
      sed -e 's/^[[:space:]]*//' -e 's/^/  /' || true
  done
}

command="${1:-}"
case "$command" in
  -h|--help) print_help "$0"; exit 0 ;;
  status)
    [ $# -eq 1 ] || die "usage: integrate.sh status" 2
    status_cmd
    ;;
  run)
    [ $# -eq 1 ] || die "usage: integrate.sh run" 2
    run_cmd
    ;;
  summary)
    [ $# -ge 2 ] || die "usage: integrate.sh summary <issue>..." 2
    shift
    summary_cmd "$@"
    ;;
  '') die "missing command: status, run or summary (see --help)" 2 ;;
  *) die "unknown command: $command (see --help)" 2 ;;
esac
