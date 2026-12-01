#!/usr/bin/env bash
#: template-issue.sh: list, comment or open an issue of the template, from an adopter.
#:
#: Usage:
#:   template-issue.sh list
#:   template-issue.sh comment <issue> --body-file <file>
#:   template-issue.sh open --phase <n> <options of open-issue.sh>...
#:
#: The template is the first field of .github/method-origin of the checkout (the
#: origin of the method), a line "<owner/name> <tag>". With no such file this
#: repository is the template itself: the script says so and exits 0 doing nothing.
#: A malformed file is refused.
#:   list     prints the open issues of the template, "#<number> <title>", one per line
#:   comment  comments on an issue of the template with the text of the file
#:   open     opens an issue in the template through open-issue.sh (same options, same
#:            checks); the body starts with "Do adotante <owner/name>, fase #<n>".
#:            Prints the URL of the new issue.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

case "${1:-}" in -h|--help) print_help "$0"; exit 0 ;; esac
verb="${1:-}"
case "$verb" in list|comment|open) shift ;; *) die "usage: template-issue.sh list|comment|open (see --help)" 2 ;; esac

checkout="$(git rev-parse --show-toplevel 2>/dev/null || echo "$ROOT")"
origin_file="$checkout/.github/method-origin"
if [ ! -f "$origin_file" ]; then
  echo "this repository is the template (no .github/method-origin): nothing to do"
  exit 0
fi
lines="$(grep -v '^[[:space:]]*$' "$origin_file" || true)"
fields="$(printf '%s\n' "$lines" | awk 'NF { print NF }')"
[ "$(printf '%s\n' "$lines" | grep -c .)" = 1 ] && [ "$fields" = 2 ] ||
  die "malformed .github/method-origin: expected one line \"<owner/name> <tag>\""
template="$(printf '%s\n' "$lines" | awk '{ print $1 }')"
printf '%s' "$template" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' ||
  die "malformed .github/method-origin: \"$template\" is not <owner/name>"

case "$verb" in
  list)
    [ $# -eq 0 ] || die "usage: template-issue.sh list" 2
    gh issue list --repo "$template" --state open --limit 500 --json number,title \
      --jq '.[] | "#\(.number) \(.title)"' ||
      die "could not list the issues of $template (gh issue list failed)"
    ;;
  comment)
    issue="${1:-}" issue="${issue#\#}"
    case "$issue" in ''|*[!0-9]*) die "usage: template-issue.sh comment <issue> --body-file <file>" 2 ;; esac
    [ $# -eq 3 ] && [ "$2" = --body-file ] || die "usage: template-issue.sh comment <issue> --body-file <file>" 2
    [ -s "$3" ] || die "no text in the body file: $3"
    gh issue comment "$issue" --repo "$template" --body-file "$3" ||
      die "could not comment on $template#$issue (gh issue comment failed)"
    ;;
  open)
    [ "${1:-}" = --phase ] && [ $# -ge 2 ] || die "usage: template-issue.sh open --phase <n> <options of open-issue.sh>" 2
    phase="${2#\#}"
    case "$phase" in ''|*[!0-9]*) die "--phase must be the number of the phase, not: $2" 2 ;; esac
    shift 2
    for arg in "$@"; do
      case "$arg" in --phase|--dry-run) die "$arg is not an option of open here" 2 ;; esac
    done
    adopter="$(cd "$checkout" && env -u GH_REPO gh repo view --json nameWithOwner --jq '.nameWithOwner')" ||
      die "could not read the name of this repository (gh repo view failed)"
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    # open-issue.sh checks the sections and the labels and builds the body; the dry run
    # prints "title:", "labels:", "---" and the body.
    "$HERE/open-issue.sh" "$@" --dry-run >"$tmp/dry"
    title="$(sed -n '1s/^title: //p' "$tmp/dry")"
    labels="$(sed -n '2s/^labels: //p' "$tmp/dry")"
    { printf 'Do adotante %s, fase #%s\n\n' "$adopter" "$phase"; sed '1,3d' "$tmp/dry"; } >"$tmp/body.md"
    args=(issue create --repo "$template" --title "$title" --body-file "$tmp/body.md")
    IFS=, read -r -a label_list <<<"$labels"
    for label in "${label_list[@]}"; do args+=(--label "$label"); done
    gh "${args[@]}" ||
      die "issue not created in $template: gh issue create failed (labels missing there?)"
    ;;
esac
