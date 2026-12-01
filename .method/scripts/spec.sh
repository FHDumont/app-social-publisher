#!/usr/bin/env bash
#: spec.sh: the spec of a phase, kept in a marked comment of its issue.
#:
#: Usage:
#:   spec.sh check <file>         validate a spec file
#:   spec.sh post <issue> <file>  validate and post it on the issue
#:   spec.sh show <issue>         print the state and the spec of the issue
#:   spec.sh review <issue> --verdict approved|rejected --body-file <file>
#:                                post the review of the spec on the issue
#:   spec.sh verdict <issue>      print the last review of the spec and if it is current
#:   spec.sh reviewed <issue>     print the spec as it was when the last review read it
#:   spec.sh approve <issue> [--trivial]
#:                                mark the spec of the issue as approved
#:
#: A spec has every `##` section of .method/templates/spec.md, none empty and no
#: other; the HTML comments (the guides of the template) are dropped. Two sections
#: have a fixed form:
#:   Modelo e esforço  first line "<model> · <effort> — <reason>", effort one of
#:                     low, medium, high, xhigh, max
#:   Modo de fim       says "fecha sozinha" or "testar no lab", not both
#: post edits the marked comment when the issue already has one, so an issue has a
#: single spec; it prints the URL of the comment. show exits 1 when there is none.
#: A spec is a draft or approved; the state is the first line of the comment (the
#: marker), and the second line says it in words for the page of the issue:
#: "**Spec da fase #<n>: rascunho**" or "**Spec da fase #<n>: aprovada**", then a
#: blank line, then the spec. post always writes a draft, also over an approved spec.
#: show prints "status: draft" or "status: approved" and then the spec, without the
#: marker and without that line. approve changes the marker and that line to the
#: approved ones (a draft posted before the line existed gets it) and prints the URL
#: of the comment; it exits 1 when the issue has no spec, and changes nothing in a
#: spec already approved.
#: approve of a draft also exits 1 when the issue has no review of the spec (run the
#: plan-reviewer first), unless --trivial says it is a trivial change
#: (docs/process-design.md §8), which has no review.
#: review posts on the issue the review of the spec by the plan-reviewer, a new
#: comment per round whose first line is the marker
#: <!-- method:spec-review <approved|rejected> <blob> -->, the blob being the
#: `git hash-object` of the spec of the issue now (its text without the marker, the
#: line of the state and the blank after it, and without the blanks at the end, so
#: approve does not change it), followed by the
#: findings of the file. It exits 1 when the issue has no spec. Prints the URL of the
#: comment and "round: <k>", k being how many reviews of the spec the issue has.
#: verdict prints "none" when the issue has no review, or
#: "<approved|rejected> current|stale" by the last review: current when its blob is the
#: one of the spec now, stale when the spec was posted again after it. A review counts
#: only when the gh account of the script posted it; show and approve never take a
#: review for the spec.
#: reviewed prints the text of the spec (as the blob reads it) in the version whose blob
#: is the one of the last review: it looks for it in the body now and in the history of
#: edits of the spec comment on GitHub (userContentEdits, by gh api graphql). It exits 1
#: when the issue has no review of the spec, or when no version has that blob.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

SPEC_TEMPLATE="$ROOT/.method/templates/spec.md"
# The first line of the comment is the marker and says the state of the spec. The
# marker of before the states has no state in it and counts as a draft.
MARKER_DRAFT="<!-- method:spec draft -->"
MARKER_APPROVED="<!-- method:spec approved -->"
MARKER_OLD="<!-- method:spec -->"
# The line of the state, second line of the comment, as the issue page shows it, and the
# blank line after it. It is not part of the spec: show and the blob leave it out.
STATE_LINE='^\*\*Spec da fase #[0-9]+: (rascunho|aprovada)\*\*[[:space:]]*$'
# The first line of a review of the spec; the blob is a git object id (SHA-1 or SHA-256).
REVIEW_MARKER='^<!-- method:spec-review (approved|rejected) ([0-9a-f]{40}|[0-9a-f]{64}) -->[[:space:]]*$'
# GitHub refuses a comment over 65536 characters; bytes are never fewer.
MAX_BYTES=65000

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# spec_sections: the `##` headings of the template, in order.
spec_sections() { sed -n 's/^##[[:space:]]\{1,\}\(.*[^[:space:]]\)[[:space:]]*$/\1/p' "$SPEC_TEMPLATE"; }

# check_spec <file>: writes the body to $tmp/body.md or dies with every problem found.
check_spec() {
  [ -f "$1" ] || die "no such file: $1" 2
  strip_comments <"$1" >"$tmp/body.md"
  spec_sections >"$tmp/sections"
  sed -n 's/^##[[:space:]]\{1,\}\(.*[^[:space:]]\)[[:space:]]*$/\1/p' "$tmp/body.md" >"$tmp/found"
  problems=""
  add() { problems="$problems"$'\n'"  - $1"; }

  while IFS= read -r heading; do
    grep -qxF -- "$heading" "$tmp/sections" || add "unknown section: $heading"
  done <"$tmp/found"
  while IFS= read -r heading; do
    [ "$(grep -cxF -- "$heading" "$tmp/found" || true)" -le 1 ] || add "section twice: $heading"
  done < <(sort "$tmp/found" | uniq)
  while IFS= read -r heading; do
    if ! grep -qxF -- "$heading" "$tmp/found"; then
      add "missing section: $heading"
    elif ! section_text "$tmp/body.md" "$heading" | grep '[^[:space:]]' >/dev/null; then
      add "empty section: $heading"
    fi
  done <"$tmp/sections"

  if grep -qxF "Modelo e esforço" "$tmp/found"; then
    line="$(section_text "$tmp/body.md" "Modelo e esforço" | grep '[^[:space:]]' | head -1 || true)"
    if [ -n "$line" ] && ! printf '%s\n' "$line" |
      grep -Eq '^[[:space:]]*[^[:space:]·]+ · (low|medium|high|xhigh|max) — [^[:space:]]'; then
      add "\"Modelo e esforço\" must start with \"<model> · <effort> — <reason>\" (effort: low, medium, high, xhigh, max), not: $line"
    fi
  fi
  if grep -qxF "Modo de fim" "$tmp/found"; then
    mode="$(section_text "$tmp/body.md" "Modo de fim" | tr '[:upper:]' '[:lower:]')"
    alone=0 lab=0
    case "$mode" in *"fecha sozinha"*) alone=1 ;; esac
    case "$mode" in *"testar no lab"*) lab=1 ;; esac
    [ $((alone + lab)) -eq 1 ] || ! printf '%s' "$mode" | grep '[^[:space:]]' >/dev/null || add "\"Modo de fim\" must say \"fecha sozinha\" or \"testar no lab\", one of them"
  fi

  [ -z "$problems" ] || die "the spec is not valid:$problems"
  [ "$(wc -c <"$tmp/body.md")" -le "$MAX_BYTES" ] ||
    die "the spec has $(wc -c <"$tmp/body.md" | tr -d ' ') bytes, over the $MAX_BYTES a GitHub comment takes"
}

# issue_number <value>: dies unless it is a number.
issue_number() {
  case "${1#\#}" in ''|*[!0-9]*) die "the issue must be a number, not: ${1:-nothing}" 2 ;; esac
  printf '%s' "${1#\#}"
}

# spec_comment_id <issue>: the id of the last marked comment, in any state, or nothing.
# A review of the spec (<!-- method:spec-review ...) never matches: no marker is a prefix of it.
spec_comment_id() {
  gh api "repos/{owner}/{repo}/issues/$1/comments" --paginate \
    --jq ".[] | select(.body | startswith(\"$MARKER_DRAFT\") or startswith(\"$MARKER_APPROVED\") or startswith(\"$MARKER_OLD\")) | .id" >"$tmp/ids" ||
    die "could not read the comments of the issue #$1 (gh api failed; does the issue exist?)"
  tail -n 1 "$tmp/ids"
}

# spec_start <file>: the line of the comment in <file> where the spec begins: after the
# marker, and after the line of the state and the blank line that follows it when the
# comment has them (a spec posted before the line existed has neither).
spec_start() {
  local start=2
  if sed -n 2p "$1" | grep -Eq "$STATE_LINE"; then
    start=3
    ! sed -n 3p "$1" | grep -Eq '^[[:space:]]*$' || start=4
  fi
  echo "$start"
}

# spec_blob <issue>: the git object id of the spec of the issue now: its text without
# the marker, the line of the state, the carriage returns and the blanks at the end, so
# that approve (which rewrites the comment) leaves it the same. Dies when the issue has
# no spec.
spec_blob() {
  local id
  id="$(spec_comment_id "$1")"
  [ -n "$id" ] || die "the issue #$1 has no spec"
  gh api "repos/{owner}/{repo}/issues/comments/$id" --jq '.body | gsub("\r"; "")' >"$tmp/blob.raw" ||
    die "could not read the spec of the issue #$1 (gh api failed)"
  spec_text "$tmp/blob.raw" >"$tmp/blob.md"
  git hash-object --stdin <"$tmp/blob.md"
}

# spec_text <file>: the spec in a whole comment without carriage returns, as the blob
# reads it: no marker, no line of the state, no blanks at the end.
spec_text() { tail -n +"$(spec_start "$1")" "$1" | jq -Rrs 'sub("\\s+$"; "")'; }

# review_lines <issue>: the reviews of the spec the gh account posted on the issue,
# oldest first, one "<approved|rejected> <blob>" line each.
review_lines() {
  local login
  login="$(gh api user --jq '.login')" || die "could not read the gh account (gh api user failed)"
  gh api "repos/{owner}/{repo}/issues/$1/comments" --paginate \
    --jq ".[] | select(.user.login == \"$login\") | .body | split(\"\\n\")[0]" >"$tmp/markers" ||
    die "could not read the comments of the issue #$1 (gh api failed)"
  sed -n -E "s/$REVIEW_MARKER/\\1 \\2/p" "$tmp/markers"
}

command="${1:-}"
case "$command" in
  -h|--help) print_help "$0"; exit 0 ;;
  check)
    [ $# -eq 2 ] || die "usage: spec.sh check <file>" 2
    check_spec "$2"
    echo "spec ok: $2"
    ;;
  post)
    [ $# -eq 3 ] || die "usage: spec.sh post <issue> <file>" 2
    issue="$(issue_number "$2")"
    check_spec "$3"
    cd "$ROOT"
    { echo "$MARKER_DRAFT"; echo "**Spec da fase #$issue: rascunho**"; echo; cat "$tmp/body.md"; } >"$tmp/comment.md"
    jq -n --rawfile body "$tmp/comment.md" '{body: $body}' >"$tmp/request.json"
    id="$(spec_comment_id "$issue")"
    if [ -n "$id" ]; then
      gh api -X PATCH "repos/{owner}/{repo}/issues/comments/$id" --input "$tmp/request.json" --jq '.html_url' ||
        die "could not edit the spec comment of the issue #$issue (gh api failed)"
    else
      gh api -X POST "repos/{owner}/{repo}/issues/$issue/comments" --input "$tmp/request.json" --jq '.html_url' ||
        die "could not comment on the issue #$issue (gh api failed)"
    fi
    ;;
  show)
    [ $# -eq 2 ] || die "usage: spec.sh show <issue>" 2
    issue="$(issue_number "$2")"
    cd "$ROOT"
    id="$(spec_comment_id "$issue")"
    [ -n "$id" ] || die "the issue #$issue has no spec"
    gh api "repos/{owner}/{repo}/issues/comments/$id" --jq '.body' >"$tmp/current.md" ||
      die "could not read the spec of the issue #$issue (gh api failed)"
    if [ "$(head -n 1 "$tmp/current.md")" = "$MARKER_APPROVED" ]; then echo "status: approved"; else echo "status: draft"; fi
    tail -n +"$(spec_start "$tmp/current.md")" "$tmp/current.md"
    ;;
  review)
    [ $# -ge 2 ] || die "usage: spec.sh review <issue> --verdict approved|rejected --body-file <file>" 2
    issue="$(issue_number "$2")"
    shift 2
    verdict="" body_file=""
    while [ $# -gt 0 ]; do
      case "$1" in
        --verdict) [ $# -ge 2 ] || die "--verdict needs a value" 2; verdict="$2"; shift 2 ;;
        --body-file) [ $# -ge 2 ] || die "--body-file needs a value" 2; body_file="$2"; shift 2 ;;
        *) die "unknown option: $1 (see --help)" 2 ;;
      esac
    done
    case "$verdict" in
      approved) word=aprovado ;;
      rejected) word=reprovado ;;
      '') die "--verdict is required" 2 ;;
      *) die "--verdict must be approved or rejected, not: $verdict" 2 ;;
    esac
    [ -n "$body_file" ] || die "--body-file is required" 2
    [ -f "$body_file" ] || die "no such file: $body_file" 2
    grep -q '[^[:space:]]' "$body_file" || die "the body file is empty; the review needs its findings" 2
    cd "$ROOT"
    blob="$(spec_blob "$issue")"
    { echo "<!-- method:spec-review $verdict $blob -->"; echo "**Parecer da spec: $word** para a versão \`${blob:0:7}\` da spec."; echo; cat "$body_file"; } >"$tmp/review.md"
    jq -n --rawfile body "$tmp/review.md" '{body: $body}' >"$tmp/request.json"
    url="$(gh api -X POST "repos/{owner}/{repo}/issues/$issue/comments" --input "$tmp/request.json" --jq '.html_url')" ||
      die "the review was not posted on the issue #$issue (gh api failed)"
    lines="$(review_lines "$issue")"
    echo "$url"
    echo "round: $(grep -c . <<<"$lines" || true)"
    ;;
  verdict)
    [ $# -eq 2 ] || die "usage: spec.sh verdict <issue>" 2
    issue="$(issue_number "$2")"
    cd "$ROOT"
    lines="$(review_lines "$issue")"
    last="$(tail -n 1 <<<"$lines")"
    if [ -z "$last" ]; then
      echo none
    else
      blob="$(spec_blob "$issue")"
      if [ "${last#* }" = "$blob" ]; then echo "${last%% *} current"; else echo "${last%% *} stale"; fi
    fi
    ;;
  reviewed)
    [ $# -eq 2 ] || die "usage: spec.sh reviewed <issue>" 2
    issue="$(issue_number "$2")"
    cd "$ROOT"
    last="$(review_lines "$issue" | tail -n 1)"
    [ -n "$last" ] || die "the issue #$issue has no review of the spec"
    want="${last#* }"
    id="$(spec_comment_id "$issue")"
    [ -n "$id" ] || die "the issue #$issue has no spec"
    gh api "repos/{owner}/{repo}/issues/comments/$id" --jq '[.node_id, (.body | gsub("\r"; "") | @base64)] | join(" ")' >"$tmp/comment" ||
      die "could not read the spec of the issue #$issue (gh api failed)"
    read -r node body <"$tmp/comment"
    # The body now, then each version of the history, newest first; one base64 line each.
    echo "$body" >"$tmp/versions"
    # shellcheck disable=SC2016 # $id and $endCursor are GraphQL variables
    gh api graphql --paginate -f id="$node" -f query='query($id: ID!, $endCursor: String) {
  node(id: $id) { ... on IssueComment { userContentEdits(first: 100, after: $endCursor) {
    pageInfo { hasNextPage endCursor } nodes { diff } } } } }' \
      --jq '.data.node.userContentEdits.nodes[] | select(.diff != null) | .diff | gsub("\r"; "") | @base64' >>"$tmp/versions" ||
      die "could not read the history of edits of the spec of the issue #$issue (gh api graphql failed)"
    while IFS= read -r version; do
      [ -n "$version" ] || continue
      printf '%s' "$version" | jq -Rrj '@base64d' >"$tmp/version.raw"
      spec_text "$tmp/version.raw" >"$tmp/version.md"
      if [ "$(git hash-object --stdin <"$tmp/version.md")" = "$want" ]; then
        cat "$tmp/version.md"
        exit 0
      fi
    done <"$tmp/versions"
    die "no version of the spec of the issue #$issue has the blob of the last review (${want:0:7}); the history of edits does not have it"
    ;;
  approve)
    [ $# -ge 2 ] && [ $# -le 3 ] || die "usage: spec.sh approve <issue> [--trivial]" 2
    issue="$(issue_number "$2")"
    trivial=no
    if [ $# -eq 3 ]; then
      [ "$3" = --trivial ] || die "unknown option: $3 (see --help)" 2
      trivial=yes
    fi
    cd "$ROOT"
    id="$(spec_comment_id "$issue")"
    [ -n "$id" ] || die "the issue #$issue has no spec"
    gh api "repos/{owner}/{repo}/issues/comments/$id" --jq '{body, url: .html_url}' >"$tmp/current.json" ||
      die "could not read the spec of the issue #$issue (gh api failed)"
    jq -j '.body' "$tmp/current.json" >"$tmp/current.md"
    if [ "$(head -n 1 "$tmp/current.md")" = "$MARKER_APPROVED" ]; then
      jq -r '.url' "$tmp/current.json"
    else
      if [ "$trivial" = no ]; then
        lines="$(review_lines "$issue")"
        [ -n "$lines" ] ||
          die "the spec of the issue #$issue has no review; run the plan-reviewer first (or approve --trivial for a trivial change)"
      fi
      { echo "$MARKER_APPROVED"; echo "**Spec da fase #$issue: aprovada**"; echo; tail -n +"$(spec_start "$tmp/current.md")" "$tmp/current.md"; } >"$tmp/comment.md"
      jq -n --rawfile body "$tmp/comment.md" '{body: $body}' >"$tmp/request.json"
      gh api -X PATCH "repos/{owner}/{repo}/issues/comments/$id" --input "$tmp/request.json" --jq '.html_url' ||
        die "could not approve the spec of the issue #$issue (gh api failed)"
    fi
    ;;
  '') die "missing command: check, post, show, review, verdict, reviewed or approve (see --help)" 2 ;;
  *) die "unknown command: $command (see --help)" 2 ;;
esac
