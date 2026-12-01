#!/usr/bin/env bash
#: ci-rerun.sh: rerun only the boxes of the CI that failed in a pull request.
#:
#: Usage: ci-rerun.sh <pull request>
#:
#: Finds the last run of the workflow CI on the head commit of the pull request and
#: runs `gh run rerun <id> --failed`, which reruns the failed jobs and the ones that
#: depend on them, the gate included: a box of .github/ci-boxes that failed reruns
#: alone, and a stage 2 skipped by a failed stage 1 runs after it.
#: Refuses when the run is not over yet and when its run_attempt is already 3: the
#: first run and two more is the ceiling of two rounds (docs/process-design.md §6.2);
#: past it, the chat stops and tells the owner. A run with nothing failed is left
#: as it is. Prints the id and the attempt that starts.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

case "${1:-}" in -h|--help) print_help "$0"; exit 0 ;; esac
[ $# -eq 1 ] || die "usage: ci-rerun.sh <pull request>" 2
pr="${1#\#}"
case "$pr" in ''|*[!0-9]*) die "the pull request must be a number, not: $1" 2 ;; esac

head="$(gh pr view "$pr" --json headRefName,headRefOid --jq '"\(.headRefName) \(.headRefOid)"')" ||
  die "could not read the pull request #$pr (gh pr view failed)"
read -r branch sha <<<"$head"
run="$(gh run list --workflow ci.yml --branch "$branch" --commit "$sha" --limit 1 \
  --json databaseId,attempt,status,conclusion --jq '.[0] | select(.) | "\(.databaseId) \(.attempt) \(.status) \(.conclusion)"')" ||
  die "could not list the runs of the pull request #$pr (gh run list failed)"
[ -n "$run" ] || die "the pull request #$pr has no run of the CI on $sha"
read -r id attempt status conclusion <<<"$run"
[ "$status" = completed ] || die "the run $id is still $status; wait for it to end"
case "$conclusion" in
  success|skipped) echo "the run $id has nothing failed ($conclusion), so nothing reruns"; exit 0 ;;
esac
[ "$attempt" -lt 3 ] ||
  die "the run $id is already at attempt $attempt, the ceiling of two rounds; stop and tell the owner what fails"
gh run rerun "$id" --failed >/dev/null || die "the rerun of the run $id failed (gh run rerun)"
echo "rerun $id: attempt $((attempt + 1)) of 3"
