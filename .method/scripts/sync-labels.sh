#!/usr/bin/env bash
#: sync-labels.sh: make the labels of the repository match .method/labels.tsv and
#: .github/labels.tsv.
#:
#: Usage: sync-labels.sh [--dry-run]
#:
#: Creates the labels the repository lacks and fixes the color and the description
#: of the ones that differ. Never deletes a label: the ones outside those files stay.
#: --dry-run prints what would change without changing it.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

dry=0
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help "$0"; exit 0 ;;
    --dry-run) dry=1; shift ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done

cd "$ROOT"
current="$(gh label list --limit 500 --json name,color,description \
  --jq '.[] | "\(.name)\t\(.color)\t\(.description // "")"')" || die "could not list the labels (gh label list failed)"

changed=0
while IFS= read -r row; do
  name="$(printf '%s' "$row" | cut -f1)"
  color="$(printf '%s' "$row" | cut -f2)"
  description="$(printf '%s' "$row" | cut -f3)"
  have="$(printf '%s\n' "$current" | awk -F '\t' -v n="$name" '$1 == n { print tolower($2) "\t" $3; exit }')"
  if [ -z "$have" ]; then
    action=create
  elif [ "$have" != "$(printf '%s' "$color" | tr '[:upper:]' '[:lower:]')	$description" ]; then
    action=edit
  else
    continue
  fi
  changed=$((changed + 1))
  if [ "$dry" = 1 ]; then
    echo "would $action: $name"
    continue
  fi
  gh label "$action" "$name" --color "$color" --description "$description" >/dev/null ||
    die "could not $action the label $name"
  echo "$action: $name"
done < <(label_rows)
[ "$changed" -gt 0 ] || echo "labels already match .method/labels.tsv and .github/labels.tsv"
