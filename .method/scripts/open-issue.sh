#!/usr/bin/env bash
#: open-issue.sh: open an issue from the template of its type, with its labels.
#:
#: Usage:
#:   open-issue.sh --type feature|bug|debt --title "Title" \
#:     --section "<heading>" "text" [--section "<heading>" "text"]... \
#:     [--area name]... [--phase <n>] [--dry-run]
#:
#: The headings are the `##` sections of .github/ISSUE_TEMPLATE/<type>.md; all of
#: them are required, and a missing or empty one stops before anything is created.
#: Labels, applied on creation:
#:   type:<type>   from --type
#:   priority:*    from the "Prioridade" section (alta, média or baixa; only one)
#:   area:*        from the paths and area labels the body cites, plus --area
#: An issue with no priority or no area is refused. --dry-run prints the title,
#: the labels and the body without calling GitHub. --phase says the issue was opened by
#: the phase #<n>: the body starts with the line "Aberta pela fase #<n>", that report.sh
#: counts. Prints the URL of the new issue.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

type="" title="" dry=0 phase=""
headings=() texts=() areas=()
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help "$0"; exit 0 ;;
    --type) [ $# -ge 2 ] || die "--type needs a value" 2; type="$2"; shift 2 ;;
    --title) [ $# -ge 2 ] || die "--title needs a value" 2; title="$2"; shift 2 ;;
    --section)
      [ $# -ge 3 ] || die "--section needs a heading and a text" 2
      headings+=("$2"); texts+=("$3"); shift 3 ;;
    --area) [ $# -ge 2 ] || die "--area needs a value" 2; areas+=("area:${2#area:}"); shift 2 ;;
    --phase)
      [ $# -ge 2 ] || die "--phase needs a value" 2
      phase="${2#\#}"
      case "$phase" in ''|*[!0-9]*) die "--phase must be the number of the phase, not: $2" 2 ;; esac
      shift 2 ;;
    --dry-run) dry=1; shift ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done
[ -n "$type" ] || die "--type is required" 2
[ -n "$title" ] || die "--title is required" 2
case "$type" in */*|.*) die "unknown issue type: $type" 2 ;; esac
[ -f "$TEMPLATE_DIR/$type.md" ] || die "unknown issue type: $type (no .github/ISSUE_TEMPLATE/$type.md)" 2
known_label "type:$type" || die "the label type:$type is not in .method/labels.tsv or .github/labels.tsv"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
template_sections "$type" >"$tmp/sections"

# Every --section is a heading of the template.
i=0
while [ "$i" -lt "${#headings[@]}" ]; do
  grep -qxF -- "${headings[$i]}" "$tmp/sections" ||
    die "unknown section for $type: ${headings[$i]} (the template has: $(paste -sd ';' "$tmp/sections" | sed 's/;/; /g'))"
  i=$((i + 1))
done

# The body keeps the order of the template; every section needs a text.
missing=""
while IFS= read -r heading; do
  text="" i=0
  while [ "$i" -lt "${#headings[@]}" ]; do
    [ "${headings[$i]}" != "$heading" ] || text="${texts[$i]}"
    i=$((i + 1))
  done
  if ! printf '%s' "$text" | grep -q '[^[:space:]]'; then
    missing="$missing${missing:+; }$heading"
    continue
  fi
  printf '## %s\n\n%s\n\n' "$heading" "$text" >>"$tmp/body.md"
done <"$tmp/sections"
[ -z "$missing" ] || die "missing required sections: $missing"
if [ -n "$phase" ]; then
  { printf 'Aberta pela fase #%s\n\n' "$phase"; cat "$tmp/body.md"; } >"$tmp/with-phase.md"
  mv "$tmp/with-phase.md" "$tmp/body.md"
fi

priority="$(priority_label "$tmp/body.md")"
[ -n "$priority" ] || die "no priority: the \"Prioridade\" section must say alta, média or baixa (only one)"
if [ "${#areas[@]}" -gt 0 ]; then
  for area in "${areas[@]}"; do
    known_label "$area" || die "unknown label: $area (the areas are in .github/labels.tsv)"
  done
fi
labels="$({
  echo "type:$type"
  area_labels "$tmp/body.md"
  [ "${#areas[@]}" -eq 0 ] || printf '%s\n' "${areas[@]}"
  echo "$priority"
} | awk '!seen[$0]++')"
printf '%s\n' "$labels" | grep -q '^area:' ||
  die "no area: cite a path of the area in the body or pass --area (the areas are in .github/labels.tsv)"

if [ "$dry" = 1 ]; then
  echo "title: $title"
  echo "labels: $(printf '%s\n' "$labels" | paste -sd, -)"
  echo "---"
  cat "$tmp/body.md"
  exit 0
fi

args=(issue create --title "$title" --body-file "$tmp/body.md")
while IFS= read -r label; do args+=(--label "$label"); done <<<"$labels"
cd "$ROOT"
gh "${args[@]}" ||
  die "issue not created: gh issue create failed (labels missing in the repository? run .method/scripts/sync-labels.sh)"
