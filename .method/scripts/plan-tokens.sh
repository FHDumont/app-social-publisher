#!/usr/bin/env bash
#: plan-tokens.sh: post on an issue the tokens of the planning that planned it.
#:
#: Usage:
#:   plan-tokens.sh <issue> [--with <n,m>] [--effort <effort>]
#:
#: The planning is the session CLAUDE_CODE_SESSION_ID; its transcripts (with the ones
#: of its subagents) are under CLAUDE_PROJECTS_DIR, by default ~/.claude/projects, and
#: each message counts once, by its id. The comment (docs/process-design.md §13) has as
#: its first line the marker <!-- method:plan-tokens <session> -->, then the other
#: issues planned in the same session (--with, the numbers separated by commas) and a
#: table of the tokens with cache, a line per agent and model with its effort, and at
#: the end a hidden line per agent and model with the whole numbers,
#: <!-- method:tokens-raw <agent> <model> <effort> <input> <cache write> <cache read>
#: <output> -->, that report.sh reads ("n/a" when the effort is not available). The
#: agent "planejamento" is the session, and --effort is its effort (low, medium, high,
#: xhigh or max), as the app reports it; without it, the effort is "not available". The
#: other agents are its subagents, named as in close-phase.sh.
#: Run again in the same session, it edits the comment of that session on the issue
#: instead of posting another one. Prints the URL of the comment. With no session or
#: no transcript, it posts nothing and exits 1.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/tokens.sh
source "$HERE/lib/tokens.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

case "${1:-}" in
  -h|--help) print_help "$0"; exit 0 ;;
  '') die "usage: plan-tokens.sh <issue> [--with <n,m>] [--effort <effort>]" 2 ;;
esac
issue="${1#\#}"
case "$issue" in ''|*[!0-9]*) die "the issue must be a number, not: $1" 2 ;; esac
shift
with=() effort=""
while [ $# -gt 0 ]; do
  case "$1" in
    --with)
      [ $# -ge 2 ] || die "--with needs a value" 2
      IFS=, read -r -a numbers <<<"$2"
      # An empty --with is no other issue; the guard keeps bash 3.2 from an unbound array.
      for number in ${numbers[@]+"${numbers[@]}"}; do
        number="${number//[[:space:]]/}"
        number="${number#\#}"
        case "$number" in ''|*[!0-9]*) die "--with takes issue numbers separated by commas, not: $2" 2 ;; esac
        [ "$number" = "$issue" ] || with+=("#$number")
      done
      shift 2 ;;
    --effort)
      [ $# -ge 2 ] || die "--effort needs a value" 2
      case "$2" in low|medium|high|xhigh|max) effort="$2" ;; *) die "--effort must be low, medium, high, xhigh or max, not: $2" 2 ;; esac
      shift 2 ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done

sid="${CLAUDE_CODE_SESSION_ID:-}"
[ -n "$sid" ] || die "no session (CLAUDE_CODE_SESSION_ID is not set), so nothing was posted"
files=()
while IFS= read -r file; do files+=("$file"); done < <(session_files)
[ "${#files[@]}" -gt 0 ] || die "no transcript of the session $sid, so nothing was posted"
rows="$(token_rows planejamento "$effort" "${files[@]}")" || rows=""
[ -n "$rows" ] || die "the transcripts of the session $sid have no tokens, so nothing was posted"

marker="<!-- method:plan-tokens $sid -->"
{
  echo "$marker"
  echo "**Tokens do planejamento**, com cache, por agente e modelo. Contou 1 sessão (\`$sid\`) e $((${#files[@]} - 1)) subagente(s) dela."
  echo
  if [ "${#with[@]}" -gt 0 ]; then
    echo "Planejadas juntas: $(printf '%s\n' "${with[@]}" | awk '!seen[$0]++' | paste -sd ' ' -)."
  else
    echo "Planejada sozinha."
  fi
  echo
  echo "| Agente | Modelo | Esforço | Total | Entrada | Escrita de cache | Leitura de cache | Saída |"
  echo "|---|---|---|--:|--:|--:|--:|--:|"
  awk -F '\t' -v mark=, "$SHORT_AWK"'{ printf "| %s | %s | %s | %s | %s | %s | %s | %s |\n", $1, $2, $3, short($4 + $5 + $6 + $7), short($4), short($5), short($6), short($7) }' <<<"$rows"
  echo
  awk -F '\t' '{ printf "<!-- method:tokens-raw %s %s %s %s %s %s %s -->\n", $1, $2, ($3 == "não disponível") ? "n/a" : $3, $4, $5, $6, $7 }' <<<"$rows"
} >"$tmp/comment.md"
jq -n --rawfile body "$tmp/comment.md" '{body: $body}' >"$tmp/request.json"
cd "$ROOT"

id="$(gh api "repos/{owner}/{repo}/issues/$issue/comments" --paginate \
  --jq ".[] | select(.body | split(\"\\n\")[0] == \"$marker\") | .id" | tail -n 1)" ||
  die "could not read the comments of the issue #$issue (gh api failed; does the issue exist?)"
if [ -n "$id" ]; then
  gh api -X PATCH "repos/{owner}/{repo}/issues/comments/$id" --input "$tmp/request.json" --jq '.html_url' ||
    die "could not edit the comment with the tokens on the issue #$issue (gh api failed)"
else
  gh api -X POST "repos/{owner}/{repo}/issues/$issue/comments" --input "$tmp/request.json" --jq '.html_url' ||
    die "could not comment on the issue #$issue (gh api failed)"
fi
