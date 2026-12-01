#!/usr/bin/env bash
#: ci-target.sh: choose where the CI runs, by the repository variable CI_RUNS_ON.
#:
#: Usage: ci-target.sh github|local
#:
#: github sets CI_RUNS_ON to ubuntu-latest, the runner hosted by GitHub; local sets
#: it to self-hosted, the runner on a VM of the infra bot.
#: Refuses local in a public repository: a pull request from outside would run code
#: on the runner of the owner. Prints the target that was set.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

case "${1:-}" in
  -h|--help) print_help "$0"; exit 0 ;;
  github) target=ubuntu-latest ;;
  local)
    target=self-hosted
    private="$(gh repo view --json isPrivate --jq '.isPrivate')" ||
      die "could not read whether the repository is private (gh repo view failed)"
    [ "$private" = true ] ||
      die "the repository is public, so the CI does not run on self-hosted: a pull request from outside would run code on your machine"
    ;;
  '') die "usage: ci-target.sh github|local" 2 ;;
  *) die "unknown target: $1 (github or local)" 2 ;;
esac
gh variable set CI_RUNS_ON --body "$target" >/dev/null || die "could not set the variable CI_RUNS_ON (gh variable set failed)"
echo "CI_RUNS_ON=$target"
