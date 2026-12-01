#!/usr/bin/env bash
#: lab.sh: bring the lab of the right phase up or down.
#:
#: Usage: lab.sh up [n] | lab.sh down [n]
#:
#: Runs from any folder of the repository and calls the scripts/lab.sh of the
#: repository inside the chosen folder:
#:   - up n: the worktree .worktrees/issue-<n> of the main checkout;
#:   - up, one phase open: that worktree; several: asks which (with no interactive
#:     terminal it fails and lists them); none: the main checkout.
#: In a worktree, links each path of .github/lab-links that is missing there to the
#: file of the main checkout (a missing source is a warning). One lab at a time: the
#: folder of the lab is kept in <git common dir>/method-lab, and bringing up another
#: folder first runs `scripts/lab.sh down` in the previous one, if it still exists.
#: The record is written before `scripts/lab.sh up` runs, so a lab that stays in the
#: foreground, is interrupted or fails half way up can still be brought down; an up
#: that fails exits with its status. Only down clears the record: it brings down the
#: folder of n, or the recorded one. A recorded folder that is gone (down or up) just
#: has its record cleared, with a warning that a process of the lab may still be
#: holding the ports.
#: Leftovers: an up that fails, a down with no record and a down whose folder is gone
#: (which exits 0) list, with lsof, the processes listening on a TCP port with the cwd
#: in the main checkout or in .worktrees/ (outside the recorded folder and the chosen
#: one while they exist), with pid, port and folder. The ones in a folder that is gone,
#: with their parents in that folder, go in a `kill <pids>` line that is printed, never
#: run; the others are information. Processes outside the repository never appear.
#: With no lsof it says so and goes on.
#: A repository with no scripts/lab.sh exits 1 with a message.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

case "${1:-}" in -h|--help) print_help "$0"; exit 0 ;; esac
verb="${1:-}"
case "$verb" in up|down) ;; *) die "usage: lab.sh up|down [n]" 2 ;; esac
[ $# -le 2 ] || die "usage: lab.sh up|down [n]" 2
n="${2:-}"
n="${n#\#}"
if [ -n "${2:-}" ]; then
  case "$n" in ''|*[!0-9]*) die "the phase must be a number, not: $2" 2 ;; esac
fi

common="$(cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd -P)" || die "not inside a git checkout"
main="$(dirname "$common")"
record="$common/method-lab"

phase_dir() { echo "$main/.worktrees/issue-$1"; }
recorded() { [ -f "$record" ] && cat "$record" || true; }
has_lab() { [ -x "$1/scripts/lab.sh" ]; }
need_lab() { has_lab "$1" || die "this repository has no scripts/lab.sh"; }

# link_files <worktree>: the paths of .github/lab-links, linked from the main checkout.
link_files() {
  local dir="$1" list="$main/.github/lab-links" path
  [ -f "$list" ] || return 0
  while IFS= read -r path || [ -n "$path" ]; do
    case "$path" in ''|'#'*) continue ;; esac
    [ -e "$dir/$path" ] || [ -L "$dir/$path" ] && continue
    if [ ! -e "$main/$path" ]; then
      echo "warning: $path is in .github/lab-links but not in the main checkout" >&2
      continue
    fi
    mkdir -p "$(dirname "$dir/$path")"
    ln -s "$main/$path" "$dir/$path"
  done <"$list"
}

# forget_gone <folder>: clears the record of a folder that no longer exists, and warns.
forget_gone() {
  rm -f "$record"
  echo "warning: the folder $1 of the lab is gone, so its record was cleared; a process of the lab may be holding the ports" >&2
}

# lab_folder <cwd>: the folder of the lab a cwd is in (a worktree of .worktrees/ or the
# main checkout); nothing for a cwd outside this repository.
lab_folder() {
  local cwd="${1% (deleted)}" rest
  case "$cwd" in
    "$main/.worktrees/"?*) rest="${cwd#"$main/.worktrees/"}"; echo "$main/.worktrees/${rest%%/*}" ;;
    "$main" | "$main/"*) echo "$main" ;;
  esac
}

# cwd_of <pid>: the cwd lsof reads for the process; nothing when it cannot read it.
cwd_of() { lsof -a -p "$1" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -n 1 || true; }

# list_leftovers <chosen folder>: the processes listening on a TCP port with the cwd in
# this repository, outside the recorded folder and the chosen one while they exist,
# with pid, port and folder. Only the ones in a folder that is gone, with their parents
# in that same folder, go in the `kill` line, which is printed and never run. Fails
# when it lists nothing.
list_leftovers() {
  local chosen="$1" live_record pid ports cwd folder parent lines="" kill_pids=""
  if ! command -v lsof >/dev/null 2>&1; then
    echo "lsof is not installed, so the leftover processes of the lab were not looked for"
    return 1
  fi
  live_record="$(recorded)"
  while read -r pid ports; do
    [ -n "$pid" ] || continue
    cwd="$(cwd_of "$pid")"
    if [ -z "$cwd" ]; then
      lines="$lines  pid $pid, port $ports, folder unknown (not in the kill line)"$'\n'
      continue
    fi
    folder="$(lab_folder "$cwd")"
    [ -n "$folder" ] || continue
    if [ -d "$folder" ]; then
      [ "$folder" != "$live_record" ] && [ "$folder" != "$chosen" ] || continue
      lines="$lines  pid $pid, port $ports, folder ${cwd% (deleted)} (it exists: not in the kill line)"$'\n'
      continue
    fi
    lines="$lines  pid $pid, port $ports, folder ${cwd% (deleted)} (gone)"$'\n'
    case " $kill_pids " in *" $pid "*) ;; *) kill_pids="$kill_pids $pid" ;; esac
    parent="$(ps -o ppid= -p "$pid" 2>/dev/null | tr -d ' ' || true)"
    while [ -n "$parent" ] && [ "$parent" -gt 1 ]; do
      cwd="$(cwd_of "$parent")"
      [ -n "$cwd" ] && [ "$(lab_folder "$cwd")" = "$folder" ] || break
      case " $kill_pids " in *" $parent "*) ;; *) kill_pids="$kill_pids $parent" ;; esac
      parent="$(ps -o ppid= -p "$parent" 2>/dev/null | tr -d ' ' || true)"
    done
  done < <(lsof -nP -iTCP -sTCP:LISTEN -Fpn 2>/dev/null | awk '
    /^p/ { pid = substr($0, 2) }
    /^n/ {
      port = $0; sub(/.*:/, "", port); key = pid " " port
      if (key in seen) next
      seen[key] = 1
      if (pid in ports) ports[pid] = ports[pid] "," port
      else { ports[pid] = port; order[++count] = pid }
    }
    END { for (i = 1; i <= count; i++) print order[i], ports[order[i]] }' || true)
  [ -n "$lines" ] || return 1
  echo "leftover processes of the lab of this repository:"
  printf '%s' "$lines"
  if [ -n "$kill_pids" ]; then
    echo "to stop the ones in a folder that is gone (with their parents in it), run:"
    echo "kill${kill_pids}"
  else
    echo "none is in a folder that is gone, so there is no kill line"
  fi
}

if [ "$verb" = down ]; then
  if [ -n "$n" ]; then target="$(phase_dir "$n")"; else target="$(recorded)"; fi
  if [ -z "$target" ]; then
    list_leftovers "" || true
    die "no lab is up; give the phase number"
  fi
  if [ ! -d "$target" ]; then
    [ "$(recorded)" != "$target" ] || forget_gone "$target"
    list_leftovers "$target" || echo "no lab is up in $target"
    exit 0
  fi
  need_lab "$target"
  (cd "$target" && ./scripts/lab.sh down)
  [ "$(recorded)" != "$target" ] || rm -f "$record"
  exit 0
fi

# up: choose the folder.
if [ -n "$n" ]; then
  target="$(phase_dir "$n")"
  [ -d "$target" ] || die "the phase #$n is not open here (no $target)"
else
  phases=()
  for dir in "$main"/.worktrees/issue-*; do [ -d "$dir" ] && phases+=("$dir"); done
  # With no scripts/lab.sh anywhere there is nothing to choose between.
  found=""
  for dir in "$main" ${phases[@]+"${phases[@]}"}; do has_lab "$dir" && found=1; done
  [ -n "$found" ] || die "this repository has no scripts/lab.sh"
  case "${#phases[@]}" in
    0) target="$main" ;;
    1) target="${phases[0]}" ;;
    *)
      echo "open phases:" >&2
      for i in "${!phases[@]}"; do echo "  $((i + 1)). ${phases[$i]##*/issue-}" >&2; done
      [ -t 0 ] && [ -t 2 ] || die "several phases are open; give the number: lab.sh up <n>"
      read -r -p "which phase? " pick
      pick="${pick#\#}"
      target=""
      for dir in "${phases[@]}"; do [ "${dir##*/issue-}" = "$pick" ] && target="$dir"; done
      [ -n "$target" ] || die "no open phase #$pick"
      ;;
  esac
fi
need_lab "$target"

[ "$target" = "$main" ] || link_files "$target"

previous="$(recorded)"
if [ -n "$previous" ] && [ ! -d "$previous" ]; then
  forget_gone "$previous"
  previous=""
fi
if [ -n "$previous" ] && [ "$previous" != "$target" ] && has_lab "$previous"; then
  echo "bringing down the lab of $previous"
  (cd "$previous" && ./scripts/lab.sh down)
fi
# Recorded before the up of the repository, so a lab that stays in the foreground, is
# interrupted or fails half way up can still be brought down; only down clears it.
echo "$target" >"$record"
status=0
(cd "$target" && ./scripts/lab.sh up) || status=$?
if [ "$status" -ne 0 ]; then
  list_leftovers "$target" || true
  exit "$status"
fi
