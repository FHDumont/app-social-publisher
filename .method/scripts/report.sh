#!/usr/bin/env bash
#: report.sh: the measures of the method (docs/process-design.md §13), as tables.
#:
#: Usage:
#:   report.sh [--repo <owner/name>]...
#:
#: With no --repo, it reads every repository of the gh account (gh repo list) that has
#: the folder .method/scripts/. Everything comes from GitHub, so it is the same on any
#: machine.
#:
#: Phases: a line per merged pull request of a branch issue-<n>, by repository and number.
#:   REPO      the repository
#:   PHASE     #<n>, the number of the branch issue-<n>
#:   TIME      from the first commit of the pull request (the earliest author date of
#:             its commits) to its mergedAt
#:   WORK      the sum of the seconds of work of every <!-- method:time-raw <work>
#:             <wait> --> line in the comments of the pull request (one per machine
#:             that closed the phase, by close-phase.sh); "-" with no such line
#:   WAIT      the same sum for the seconds of wait for the owner; "-" with no line
#:   CI        the runs of the workflow CI on the branch issue-<n> (gh run list), each
#:             rerun counted (the attempts); n/a when the runs cannot be read
#:   REVIEWS   the verdicts of the reviewer on the pull request: the comments of the gh
#:             account whose first line is <!-- method:verdict <approved|rejected> <commit> -->
#:   REJECTED  how many of those verdicts are rejected
#:   ACCEPTED  "yes" when the owner merged the pull request over the verdict: a comment of
#:             the gh account whose first line is <!-- method:owner-accepted <commit> -->
#:             (close-phase.sh merge); else "-"
#:   TOKENS    by agent and model, with the effort, the sum of every
#:             <!-- method:tokens-raw <agent> <model> <effort> <input> <cache write>
#:             <cache read> <output> --> line in the comments of the pull request (one
#:             comment per machine that closed the phase), with cache, as
#:             "<agent> <model>·<effort> <total>". The old line, <!-- method:tokens-raw
#:             <model> <input> <cache write> <cache read> <output> -->, is the agent
#:             "fase", with the effort of the line "Esforço: <effort>." of its comment
#:             (n/a with none)
#:   REVIEWER  the total of the agent "reviewer" in those lines, or "-" with none
#:   OFF-SPEC  the lines that are not blank in the section "Diferente da spec" of the
#:             body of the pull request
#:   ISSUES    the issues whose body has "Aberta pela fase #<n>" (open-issue.sh --phase)
#: Plannings: a line per comment <!-- method:plan-tokens <session> --> (plan-tokens.sh).
#:   REPO      the repository
#:   ISSUE     #<n>, the issue that has the comment
#:   WITH      the other issues planned in the same session ("Planejadas juntas")
#:   EFFORT    the effort of the agent "planejamento" in the comment (the old comment
#:             says it in the line "Esforço"), or not available
#:   TOKENS    as in the phases, from the <!-- method:tokens-raw ... --> lines of the comment
#: At the end, the rate of rejection of the reviewer: the rejected verdicts over all the
#: verdicts of the phases listed. Then "Owner accepted over the reviewer: <k> of <m>
#: phases", k being the phases listed with ACCEPTED yes and m all of them. Then the line of the planning reviewer, "Planning
#: reviewer: <k> of <m> reviewed specs sent back": m are the issues with at least one
#: review of the spec, a comment of the gh account whose first line is
#: <!-- method:spec-review <approved|rejected> <blob> --> (spec.sh review), and k those
#: with at least one rejected; the issues closed as not planned are out. The numbers of
#: the tokens are short, as in close-phase.sh (3.1k, 2.7M); a cell with nothing to show
#: is "-".
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/tokens.sh
source "$HERE/lib/tokens.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

repos=()
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help "$0"; exit 0 ;;
    --repo)
      [ $# -ge 2 ] || die "--repo needs a value" 2
      case "$2" in */*) repos+=("$2") ;; *) die "--repo must be <owner>/<name>, not: $2" 2 ;; esac
      shift 2 ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done

login="$(gh api user --jq '.login')" || die "could not read the gh account (gh api user failed)"
if [ "${#repos[@]}" -eq 0 ]; then
  all="$(gh repo list --limit 1000 --json nameWithOwner --jq '.[].nameWithOwner')" ||
    die "could not list the repositories of the gh account (gh repo list failed)"
  while IFS= read -r repo; do
    [ -n "$repo" ] || continue
    if gh api "repos/$repo/contents/.method/scripts" >/dev/null 2>&1; then repos+=("$repo"); fi
  done <<<"$all"
  [ "${#repos[@]}" -gt 0 ] || die "no repository of the gh account $login has .method/scripts/"
fi

# The rows, tab separated: "phase\t<repo>\t#<n>\t<seconds|->\t<work|->\t<wait|->\t<ci>\t<reviews>\t<rejected>\t<tokens>\t<reviewer|->\t<off-spec>\t<issues>\t<yes|->"
# and "plan\t<repo>\t#<n>\t<with>\t<effort>\t<tokens>", the tokens being "<agent> <model>·<effort> <total>"
# triples separated by ";", or "-". Apart, in reviews: "<repo>\t#<n>\t<1 when sent back, else 0>"
# per issue with a review of the spec.
: >"$tmp/rows"
: >"$tmp/reviews"
for repo in "${repos[@]}"; do
  gh pr list -R "$repo" --state merged --limit 1000 --json number,headRefName,mergedAt,body >"$tmp/prs.json" ||
    die "could not list the pull requests of $repo (gh pr list failed)"
  # The first commit of each phase, apart: the commits do not fit in the list of the pull requests.
  : >"$tmp/firsts.json"
  for number in $(jq -r '.[] | select(.headRefName | test("^issue-[0-9]+$")) | .number' "$tmp/prs.json"); do
    gh api "repos/$repo/pulls/$number/commits?per_page=100" --paginate \
      --jq "{n: $number, first: ([.[].commit.author.date | select(.)] | min)}" >>"$tmp/firsts.json" 2>/dev/null ||
      die "could not read the commits of the pull request #$number of $repo (gh api failed)"
  done
  gh api "repos/$repo/issues/comments" --paginate \
    --jq '.[] | {n: (.issue_url | split("/") | last), login: .user.login, body: (.body // "")}' >"$tmp/comments.json" ||
    die "could not read the comments of $repo (gh api failed)"
  gh issue list -R "$repo" --state all --limit 1000 --json number,body,stateReason >"$tmp/issues.json" ||
    die "could not list the issues of $repo (gh issue list failed)"
  ci=yes
  gh run list -R "$repo" --workflow CI --limit 1000 --json headBranch,attempt >"$tmp/runs.json" 2>/dev/null || { ci=no; echo '[]' >"$tmp/runs.json"; }

  jq -rn --arg repo "$repo" --arg login "$login" --arg ci "$ci" \
    --slurpfile prs "$tmp/prs.json" --slurpfile comments "$tmp/comments.json" \
    --slurpfile issues "$tmp/issues.json" --slurpfile runs "$tmp/runs.json" --slurpfile firsts "$tmp/firsts.json" '
    def rows($agent): . as $body
      | (($body | capture("Esforço: (?<e>low|medium|high|xhigh|max)\\.") | .e) // "n/a") as $old
      | [$body | scan("<!-- method:tokens-raw ([^ ]+) ([^ ]+) ([^ ]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) -->")
          | {agent: .[0], model: .[1], effort: .[2], total: (.[3:] | map(tonumber) | add)}]
        + [$body | scan("<!-- method:tokens-raw ([^ ]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) -->")
          | {agent: $agent, model: .[0], effort: $old, total: (.[1:] | map(tonumber) | add)}];
    def tokens: group_by([.agent, .model, .effort])
      | map("\(.[0].agent) \(.[0].model)·\(.[0].effort) \(map(.total) | add)")
      | if length == 0 then "-" else join(";") end;
    def reviewer: [.[] | select(.agent == "reviewer") | .total] | if length == 0 then "-" else add | tostring end;
    def times: [scan("<!-- method:time-raw ([0-9]+) ([0-9]+) -->") | map(tonumber)]
      | if length == 0 then ["-", "-"] else [(map(.[0]) | add | tostring), (map(.[1]) | add | tostring)] end;
    def section($title): gsub("\r"; "") | gsub("<!--[\\s\\S]*?-->"; "") | split("\n")
      | reduce .[] as $line ({inside: false, lines: []};
          if ($line | test("^##[ \t]+")) then .inside = ($line | sub("^##[ \t]+"; "") | sub("[ \t]+$"; "") == $title)
          elif .inside then .lines += [$line] else . end)
      | .lines;
    ($prs[0] | map(select(.headRefName | test("^issue-[0-9]+$"))) | sort_by(.headRefName | ltrimstr("issue-") | tonumber))[] as $pr
    | ($pr.headRefName | ltrimstr("issue-")) as $n
    | [$comments[] | select(.n == ($pr.number | tostring))] as $mine
    | [$mine[] | select(.login == $login) | .body | split("\n")[0]
        | capture("^<!-- method:verdict (?<v>approved|rejected) [0-9a-f]{40} -->[[:space:]]*$") | .v] as $verdicts
    | ([$firsts[] | select(.n == $pr.number) | .first | select(.)] | min) as $first
    | ["phase", $repo, "#\($n)",
       (if $first and $pr.mergedAt then (($pr.mergedAt | fromdate) - ($first | fromdate) | tostring) else "-" end),
       ([$mine[].body] | join("\n") | times[]),
       (if $ci == "yes" then ([$runs[0][] | select(.headBranch == "issue-\($n)") | .attempt // 1] | add // 0 | tostring) else "n/a" end),
       ($verdicts | length | tostring),
       ($verdicts | map(select(. == "rejected")) | length | tostring),
       ([$mine[].body | rows("fase")] | add // [] | tokens),
       ([$mine[].body | rows("fase")] | add // [] | reviewer),
       ($pr.body // "" | section("Diferente da spec") | map(select(test("[^[:space:]]"))) | length | tostring),
       ([$issues[0][] | select((.body // "") | test("Aberta pela fase #\($n)(?![0-9])")) | "#\(.number)"]
         | if length == 0 then "-" else join(" ") end),
       (if any($mine[]; .login == $login and (.body | split("\n")[0] | test("^<!-- method:owner-accepted [0-9a-f]{40} -->")))
        then "yes" else "-" end)]
    | @tsv' >>"$tmp/rows"

  jq -rn --arg repo "$repo" --slurpfile comments "$tmp/comments.json" '
    def rows($agent): . as $body
      | (($body | capture("Esforço: (?<e>low|medium|high|xhigh|max)\\.") | .e) // "n/a") as $old
      | [$body | scan("<!-- method:tokens-raw ([^ ]+) ([^ ]+) ([^ ]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) -->")
          | {agent: .[0], model: .[1], effort: .[2], total: (.[3:] | map(tonumber) | add)}]
        + [$body | scan("<!-- method:tokens-raw ([^ ]+) ([0-9]+) ([0-9]+) ([0-9]+) ([0-9]+) -->")
          | {agent: $agent, model: .[0], effort: $old, total: (.[1:] | map(tonumber) | add)}];
    def tokens: group_by([.agent, .model, .effort])
      | map("\(.[0].agent) \(.[0].model)·\(.[0].effort) \(map(.total) | add)")
      | if length == 0 then "-" else join(";") end;
    $comments[] | select(.body | split("\n")[0] | test("^<!-- method:plan-tokens [^ ]+ -->[[:space:]]*$"))
    | (.body | rows("planejamento")) as $rows
    | ["plan", $repo, "#\(.n)",
       ((.body | capture("Planejadas juntas: (?<w>[^\n]*?)\\.?(\n|$)") | .w) // "-"),
       ([$rows[] | select(.agent == "planejamento" and .effort != "n/a") | .effort] | first // "not available"),
       ($rows | tokens)]
    | @tsv' >>"$tmp/rows"

  jq -rn --arg repo "$repo" --arg login "$login" --slurpfile comments "$tmp/comments.json" --slurpfile issues "$tmp/issues.json" '
    ([$issues[0][] | select(.stateReason == "NOT_PLANNED") | .number | tostring]) as $dropped
    | [$comments[] | select(.login == $login)
        | {n, v: (.body | split("\n")[0]
            | capture("^<!-- method:spec-review (?<v>approved|rejected) ([0-9a-f]{40}|[0-9a-f]{64}) -->[[:space:]]*$") | .v)}
        | select(.n as $n | $dropped | index([$n]) | not)]
    | group_by(.n)[]
    | [$repo, "#\(.[0].n)", (if any(.[]; .v == "rejected") then "1" else "0" end)]
    | @tsv' >>"$tmp/reviews"
done

# table <title> <header>: the rows on stdin (tab separated) under the header, the
# columns padded to their widest cell. The width is in characters, not bytes (the "·"
# of the tokens has two), the same in any awk: LC_ALL=C and the continuation bytes of
# UTF-8 out of the count.
table() {
  echo "$1"
  { printf '%s\n' "$2"; cat; } | LC_ALL=C awk -F '\t' '
    function ulen(s,   t) { t = s; gsub(/[\200-\277]/, "", t); return length(t) }
    { rows[NR] = $0; for (i = 1; i <= NF; i++) if (ulen($i) > width[i]) width[i] = ulen($i); if (NF > cols) cols = NF }
    END {
      for (r = 1; r <= NR; r++) {
        n = split(rows[r], cell, "\t"); line = ""
        for (i = 1; i <= n; i++) {
          line = line cell[i]
          if (i < n) { pad = width[i] - ulen(cell[i]) + 2; while (pad-- > 0) line = line " " }
        }
        print line
      }
    }'
}

# The cells of the time and the tokens, short.
FORMAT_AWK="$SHORT_AWK"'
function dur(s) {
  if (s == "-") return s
  if (s >= 3600) return int(s / 3600) "h " int(s % 3600 / 60) "m"
  if (s >= 60) return int(s / 60) "m"
  return s "s"
}
function tokens(t,   n, pair, i, out, part) {
  if (t == "-") return t
  n = split(t, pair, ";"); out = ""
  for (i = 1; i <= n; i++) { split(pair[i], part, " "); out = out (i > 1 ? ", " : "") part[1] " " part[2] " " short(part[3] + 0) }
  return out
}'

awk -F '\t' -v OFS='\t' -v mark=. "$FORMAT_AWK"'
  $1 == "phase" { print $2, $3, dur($4), dur($5), dur($6), $7, $8, $9, $14, tokens($10), ($11 == "-" ? "-" : short($11 + 0)), $12, $13 }' "$tmp/rows" >"$tmp/phases"
awk -F '\t' -v OFS='\t' -v mark=. "$FORMAT_AWK"'
  $1 == "plan" { print $2, $3, $4, $5, tokens($6) }' "$tmp/rows" >"$tmp/plans"

if [ -s "$tmp/phases" ]; then
  table "Phases" "$(printf 'REPO\tPHASE\tTIME\tWORK\tWAIT\tCI\tREVIEWS\tREJECTED\tACCEPTED\tTOKENS\tREVIEWER\tOFF-SPEC\tISSUES')" <"$tmp/phases"
else
  echo "Phases: none merged"
fi
echo
if [ -s "$tmp/plans" ]; then
  table "Plannings" "$(printf 'REPO\tISSUE\tWITH\tEFFORT\tTOKENS')" <"$tmp/plans"
else
  echo "Plannings: none"
fi
echo
awk -F '\t' '$1 == "phase" { all += $8; rejected += $9 }
  END {
    if (all == 0) print "Reviewer rejection rate: no verdicts"
    else printf "Reviewer rejection rate: %d/%d verdicts (%d%%)\n", rejected, all, int(rejected * 100 / all + 0.5)
  }' "$tmp/rows"
awk -F '\t' '$1 == "phase" { phases++; if ($14 == "yes") accepted++ }
  END { printf "Owner accepted over the reviewer: %d of %d phases\n", accepted, phases }' "$tmp/rows"
awk -F '\t' '{ reviewed++; back += $3 }
  END { printf "Planning reviewer: %d of %d reviewed specs sent back\n", back, reviewed }' "$tmp/reviews"
