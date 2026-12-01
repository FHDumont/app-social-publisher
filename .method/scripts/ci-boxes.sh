#!/usr/bin/env bash
#: ci-boxes.sh: the boxes of the CI of the repository, by stage, with the runner of each.
#:
#: Usage: ci-boxes.sh <private> <vars>
#:
#: Reads .github/ci-boxes of the current folder (in the CI, the checkout of the pull
#: request). A line is "<box> <stage> [<runner variable>]": the name ([a-z0-9-]), 1 or
#: 2, and the optional name of a repository variable; # starts a comment. Without the
#: file, or with no line in it, the CI runs the single box tests in stage 1, which runs
#: .github/validate-repo.sh with no argument; a declared box runs it with its name.
#:
#: <private> is true or false; <vars> is the JSON of the repository variables
#: (toJSON(vars) in the CI). The runner of a box is the value of its variable; without
#: it, or empty, it is CI_RUNS_ON, or self-hosted in a private repository and
#: ubuntu-latest in a public one. In a public repository, and with
#: CI_RUNS_ON=ubuntu-latest, the variable of the box is ignored.
#:
#: Prints two lines, stage1=<JSON> and stage2=<JSON>, each a list of
#: {"box","arg","runner"}; in the CI they go to $GITHUB_OUTPUT. Exits 1, naming the
#: line, when a line is invalid: a stage out of 1 and 2, a name or a variable out of
#: the pattern, a box repeated, a reserved name (changes, policy, ci) or a box in
#: stage 2 with none in stage 1.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

case "${1:-}" in -h|--help) print_help "$0"; exit 0 ;; esac
[ $# -eq 2 ] || die "usage: ci-boxes.sh <private> <vars>" 2
private="$1" vars="$2"
case "$private" in true|false) ;; *) die "<private> must be true or false, not: $private" 2 ;; esac
jq -e 'type == "object"' <<<"$vars" >/dev/null 2>&1 || die "<vars> must be a JSON object" 2

FILE=.github/ci-boxes
default="$(jq -r '.CI_RUNS_ON // ""' <<<"$vars")"
[ -n "$default" ] || { if [ "$private" = true ]; then default=self-hosted; else default=ubuntu-latest; fi; }

# runner <variable or "">: where the box runs.
runner() {
  local value=""
  if [ -n "$1" ] && [ "$private" = true ] && [ "$default" != ubuntu-latest ]; then
    value="$(jq -r --arg name "$1" '.[$name] // ""' <<<"$vars")"
  fi
  echo "${value:-$default}"
}

stage1=() stage2=() seen=" "
if [ -f "$FILE" ]; then
  n=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    line="${line%%#*}"
    read -r -a fields <<<"$line" || true
    [ "${#fields[@]}" -gt 0 ] || continue
    where="$FILE:$n:"
    [ "${#fields[@]}" -le 3 ] || die "$where too many fields: $line (expected <box> <stage> [<runner variable>])"
    box="${fields[0]}" stage="${fields[1]:-}" variable="${fields[2]:-}"
    case "$box" in *[!a-z0-9-]*) die "$where the box name must be of [a-z0-9-]: $box" ;; esac
    case "$box" in changes|policy|ci) die "$where the box name is reserved: $box" ;; esac
    case "$stage" in 1|2) ;; *) die "$where the stage must be 1 or 2: ${stage:-(none)}" ;; esac
    case "$variable" in [0-9]*|*[!A-Za-z0-9_]*) die "$where the variable must be of [A-Za-z0-9_], not starting with a digit: $variable" ;; esac
    case "$seen" in *" $box "*) die "$where the box is repeated: $box" ;; esac
    seen="$seen$box "
    item="$(jq -cn --arg box "$box" --arg runner "$(runner "$variable")" '{box: $box, arg: $box, runner: $runner}')"
    if [ "$stage" = 1 ]; then stage1+=("$item"); else stage2+=("$item"); fi
  done <"$FILE"
fi
if [ "${#stage1[@]}" -eq 0 ]; then
  [ "${#stage2[@]}" -eq 0 ] || die "$FILE: stage 2 without a box in stage 1 (the gate CI would pass with no test)"
  stage1=("$(jq -cn --arg runner "$(runner "")" '{box: "tests", arg: "", runner: $runner}')")
fi

# list <items...>: the items as one JSON list.
list() { if [ $# -eq 0 ]; then echo '[]'; else printf '%s\n' "$@" | jq -cs .; fi; }
echo "stage1=$(list "${stage1[@]}")"
echo "stage2=$(list ${stage2[@]+"${stage2[@]}"})"
