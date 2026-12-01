#!/usr/bin/env bash
#: list-issues.sh: the open issues by priority, labeling the ones that lack labels.
#:
#: Usage: list-issues.sh [--dry-run] [--limit N]
#:
#: One line per open issue, priority high first and issues with no priority last:
#:   #12  Title  [type:bug, area:docs, priority:high]
#: An issue with no area or no priority label gets the one its body says, by the
#: same rules of open-issue.sh: the paths and area labels it cites, and the
#: "Prioridade" section. What cannot be read from the body is never guessed; the
#: line ends with what the owner has to decide:
#:   #15  Title  [area:docs]  <- owner decides: type, priority
#: --dry-run lists what the labeling would give without changing any issue.
#: --limit is the most issues read (default 500).
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

dry=0 limit=500
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help "$0"; exit 0 ;;
    --dry-run) dry=1; shift ;;
    --limit)
      case "${2:-}" in ''|*[!0-9]*) die "--limit needs a number" 2 ;; esac
      limit="$2"; shift 2 ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cd "$ROOT"
gh issue list --state open --limit "$limit" --json number,title,labels \
  --jq '.[] | "\(.number)\t\(.title)\t\([.labels[].name] | join(","))"' >"$tmp/issues" ||
  die "could not list the issues (gh issue list failed)"
[ -s "$tmp/issues" ] || { echo "no open issues"; exit 0; }

# has <comma-separated labels> <prefix>: is there a label with the prefix?
has() { case ",$1" in *",$2"*) return 0 ;; *) return 1 ;; esac; }

: >"$tmp/rows"
# fd 3: gh must not read the list.
while IFS='	' read -r number title labels <&3; do
  if ! has "$labels" area: || ! has "$labels" priority:; then
    gh issue view "$number" --json body --jq '.body' >"$tmp/body" ||
      die "could not read the issue #$number (gh issue view failed)"
    add=()
    if ! has "$labels" area:; then
      while IFS= read -r label; do [ -z "$label" ] || add+=("$label"); done < <(area_labels "$tmp/body")
    fi
    if ! has "$labels" priority:; then
      label="$(priority_label "$tmp/body")"
      [ -z "$label" ] || add+=("$label")
    fi
    if [ "${#add[@]}" -gt 0 ]; then
      if [ "$dry" = 0 ]; then
        args=(issue edit "$number")
        for label in "${add[@]}"; do args+=(--add-label "$label"); done
        gh "${args[@]}" >/dev/null ||
          die "could not label the issue #$number (labels missing in the repository? run .method/scripts/sync-labels.sh)"
      fi
      for label in "${add[@]}"; do labels="$labels${labels:+,}$label"; done
    fi
  fi
  decide=""
  for kind in type area priority; do
    has "$labels" "$kind:" || decide="$decide${decide:+, }$kind"
  done
  rank=4
  ! has "$labels" priority:low || rank=3
  ! has "$labels" priority:medium || rank=2
  ! has "$labels" priority:high || rank=1
  printf '%s\t%s\t#%s  %s  [%s]%s\n' "$rank" "$number" "$number" "$title" \
    "$(printf '%s' "$labels" | sed 's/,/, /g')" "${decide:+  <- owner decides: $decide}" >>"$tmp/rows"
done 3<"$tmp/issues"
sort -t '	' -k1,1n -k2,2n "$tmp/rows" | cut -f3-
