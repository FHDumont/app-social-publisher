#!/usr/bin/env bash
#: close-phase.sh: close a phase, from its worktree: open its pull request, then merge it.
#:
#: Usage:
#:   close-phase.sh pr <issue> --title <title> --body-file <file>
#:   close-phase.sh checks <issue>
#:   close-phase.sh review <issue> --commit <commit> --verdict approved|rejected --body-file <file>
#:   close-phase.sh gate <issue>
#:   close-phase.sh merge <issue> [--effort <effort>] [--owner-ok]
#:
#: pr runs in the worktree of the phase, on the branch issue-<n>, with nothing left
#: to commit. It runs .github/validate-repo.sh and refuses to open the pull request
#: when it fails; the output, the status and the duration of the validation are kept
#: in <git dir>/phase-validation. Then it pushes the branch and opens the pull request
#: to main, with "Closes #<n>" on the first line of the body (added when the first
#: line does not have it). When the branch already has an open pull request, it
#: updates its body only when it changed (trailing new lines aside), before the push,
#: because the policy of the CI at the push reads the body of the event. Before
#: sending anything, it runs ci-policy.sh (origin/main..HEAD, with the final body) and
#: refuses with its output when the commits or the body are out of the policy.
#: Prints the URL of the pull request.
#:
#: checks waits for the check CI of the open pull request of the branch issue-<n>
#: (docs/process-design.md §5.2), for the commit the branch is at: while the pull
#: request is at another commit, the check is the one of an older run and it keeps
#: waiting. Only the checks of the newest run of the workflow CI for that commit
#: count (gh run list): a run the concurrency of ci.yml cancelled, red, gives way to the
#: newer one, and it waits while the newer one has no check CI yet; a run cancelled
#: with no newer one is red. Exits 0 when it is green and 1 when it is red,
#: naming the boxes that failed and the script that reruns only them (ci-rerun.sh).
#: When the CI runs on self-hosted (the variable CI_RUNS_ON, or a private repository
#: without it) and no runner is online, it exits 3 with a warning after
#: CLOSE_PHASE_NO_RUNNER_WAIT seconds in the queue (120). With a runner online and
#: busy, it waits and prints only "queued, behind N jobs", N being the other runs of
#: the repository queued or in progress, when N changes and is not 0. It reads the checks every
#: CLOSE_PHASE_POLL seconds (15) and gives up with 1 after CLOSE_PHASE_TIMEOUT (3600).
#:
#: review posts on the open pull request of the branch issue-<n> the verdict of the
#: reviewer (docs/process-design.md §6.2), a comment whose first line is the marker
#: <!-- method:verdict <approved|rejected> <commit> -->, the commit being the one the
#: branch is at, followed by the reasons of the file. --commit is the commit the reviewer
#: read at the start (git rev-parse issue-<n>). It refuses, posting nothing, when the
#: branch is no longer at that commit (naming the two commits), when the branch has no
#: worktree, and when the worktree of the branch (in git worktree list, wherever review
#: runs) has a tracked file changed (naming each path); a file that is not tracked does
#: not refuse, since it does not go into the merge. It also refuses when the pull
#: request is not at the commit of the branch (push it first with pr). Prints the URL of the comment and
#: "round: <k>", k being how many verdicts the pull request has. A verdict counts only
#: when the gh account of the script posted it.
#:
#: gate says what the merge of the open pull request of the branch issue-<n> still
#: needs, for the commit the branch is at, the base being origin/main after a fetch:
#:   review: needed|not needed       needed unless ci-changes.sh says review=false
#:                                   (a diff only of docs)
#:   verdict: approved|rejected|none  the last verdict for that commit
#:   sensitive: <path>               a line per sensitive path (lib/sensitive.sh) the
#:                                   diff touches and the "Área sensível" section of the
#:                                   approved spec does not declare
#: The section declares a path with a text in backticks that is the path, a folder of
#: it ending in /, or a glob that matches it and is a line of .method/sensitive-paths
#: or of .github/sensitive-paths; the text out of backticks declares nothing. Exits 0
#: when the merge can go on with no card, 5 when the review is needed and the verdict is not approved, and else
#: 4 when a sensitive path needs the ok of the owner.
#:
#: merge runs in the worktree of the phase or in the main checkout. It refuses an
#: open pull request whose check CI is not SUCCESS for the commit of the branch, one
#: whose review is needed and whose verdict for that commit is not approved, and one
#: that touches a sensitive path the spec does not declare, unless --owner-ok says the
#: owner gave the ok (the three as in gate). It merges the open pull request
#: of the branch issue-<n> by rebase and checks that it is MERGED. A pull request already
#: MERGED is not merged again: the cleanup and the statistics run on it. When the owner
#: merged it on GitHub over the verdict (the review needed, as in gate, and the last
#: verdict for the commit of the branch not approved, rejected or none), merge posts on
#: it the comment of the acceptance of the owner, whose first line is the marker
#: <!-- method:owner-accepted <commit> -->, citing the URL of that last verdict (or
#: saying there was none); it posts it once: not when the gh account of the script
#: already posted the marker on the pull request.
#: Then, from the main checkout: brings down the lab recorded in the worktree
#: .worktrees/issue-<n> (lab.sh down <n>; when it fails the worktree stays, with a
#: warning that says what to fix), removes the worktree, updates
#: main with `git pull --ff-only`, deletes the remote branch, and deletes the local
#: branch only when `git cherry origin/main issue-<n>` has no "+" line (every commit
#: of it is in main). It ends with `git fetch --prune`, so the remote reference of the
#: branch GitHub already deleted does not stay on the machine. It closes the issue when it is still open and posts on the pull
#: request the marked comment with the tokens of the session (<!-- method:tokens -->):
#: a table with a line per agent and model, with the effort of each, then a hidden line
#: per agent and model with the whole numbers, <!-- method:tokens-raw <agent> <model>
#: <effort> <input> <cache write> <cache read> <output> -->, that report.sh sums ("n/a"
#: when the effort is not available), and a hidden line with the time,
#: <!-- method:time-raw <seconds of work> <seconds of wait for the owner> -->. The agent
#: "fase" is the session, and --effort is its effort (low, medium, high, xhigh or max),
#: as the app reports it; without it, the effort is "not available". The other agents
#: are the subagents of the session, by the agentType of their meta.json ("subagente"
#: with no meta.json), with the effort of the meta.json or of the frontmatter of
#: .claude/agents/<agent>.md. When the transcript of the session (not the ones of its
#: subagents) has, after the cut, Bash commands with "spec.sh post <n>" in command position (at
#: the start of the command or after "&&", ";", "||" or a new line; heredoc bodies and
#: quoted text do not count; a post that failed still counts), the comment
#: says the session counted includes the planning of those issues, in increasing order
#: and each once; the tokens-raw lines do not change.
#: Prints the statistics, one line each:
#:   PR: #<n> <url>
#:   Commits: <how many went into main>
#:   Files and lines: <git diff --shortstat from the base to the tip>
#:   Tests: <passed or failed> in <seconds>s (<sum of the "N/M passed" lines>; the parentheses
#:     only appear when the validation printed such lines)
#:   Phase time: <total> (work <t>, owner wait <t>)
#:     the total from the first message of the session to the merge; the wait for the
#:     owner sums, for each message of the owner but the first, the time from the last
#:     entry of the assistant before it, and for each card, the time from the tool_use
#:     of AskUserQuestion to its tool_result, in the transcript of the session only (no
#:     other tool counts); the work is the rest
#:   Tokens <agent> <model> · <effort>: <total> (input <n>, cache write <n>, cache read <n>, output <n>)
#:     one line per agent and model; the effort is "not available" when nobody told it
#: The numbers of the tokens are short: up to 999 as they are, above that with "k" or
#: "M" and one decimal, without ".0" (3.1k, 2.7M); in the comment the decimal mark is a
#: comma (3,1k).
#:   Remaining phases: <the other open phases of integrate.sh status, or none>
#: CLOSE_PHASE_NOW, for tests, fixes the time of the merge (seconds since the epoch, only
#: digits; anything else is refused at the start with status 2): it is the end of the Phase time
#: and the cut of the session; without it, the real clock.
#: The session is CLAUDE_CODE_SESSION_ID, and its transcripts (with the ones of its
#: subagents) are under CLAUDE_PROJECTS_DIR, by default ~/.claude/projects; each
#: message counts once, by its id. With no session or no transcript, the time and the
#: tokens say "not available" and no comment is posted. After the merge, it records the
#: instant of the close, the cut of the session, in <git common dir>/method-session-cut/
#: <session>. With a cut recorded, the next close of the same session counts the tokens
#: only of the messages after it (of the session and of the subagents with an entry
#: after it), the time of the phase starts at the first message of the owner after it
#: (the interval before that message is neither work nor wait), only the wait after it
#: counts, and the comment says it counted since the previous close. A step of the cleanup that
#: fails is a warning; the others still run, and the exit status is 1.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"
# shellcheck source=.method/scripts/lib/memory.sh
source "$HERE/lib/memory.sh"
# shellcheck source=.method/scripts/lib/sensitive.sh
source "$HERE/lib/sensitive.sh"
# shellcheck source=.method/scripts/lib/tokens.sh
source "$HERE/lib/tokens.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# issue_number <value>: dies unless it is a number.
issue_number() {
  case "${1#\#}" in ''|*[!0-9]*) die "the issue must be a number, not: ${1:-nothing}" 2 ;; esac
  printf '%s' "${1#\#}"
}

# on_phase_branch <issue>: dies unless the checkout is the worktree of the phase.
on_phase_branch() {
  local current
  current="$(git symbolic-ref --short -q HEAD || true)"
  [ "$current" = "issue-$1" ] ||
    die "run it in the worktree of the phase, on the branch issue-$1 (now on: ${current:-a detached HEAD})"
}

open_pr() {
  local issue="$1" title="" body_file=""
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --title) [ $# -ge 2 ] || die "--title needs a value" 2; title="$2"; shift 2 ;;
      --body-file) [ $# -ge 2 ] || die "--body-file needs a value" 2; body_file="$2"; shift 2 ;;
      *) die "unknown option: $1 (see --help)" 2 ;;
    esac
  done
  [ -n "$title" ] || die "--title is required" 2
  [ -n "$body_file" ] || die "--body-file is required" 2
  [ -f "$body_file" ] || die "no such file: $body_file" 2
  body_file="$(cd "$(dirname "$body_file")" && pwd)/$(basename "$body_file")"

  local root branch="issue-$issue"
  root="$(checkout_root)"
  cd "$root"
  on_phase_branch "$issue"
  [ -z "$(git status --porcelain --untracked-files=no)" ] ||
    die "the worktree has changes that are not committed; commit them or drop them first"

  # The validation, kept for the statistics of the merge.
  local record status=0 start output
  record="$(git rev-parse --absolute-git-dir)/phase-validation"
  start="$SECONDS"
  output="$(.github/validate-repo.sh 2>&1)" || status=$?
  { echo "status: $status"; echo "seconds: $((SECONDS - start))"; echo "---"; printf '%s\n' "$output"; } >"$record"
  if [ "$status" != 0 ]; then
    printf '%s\n' "$output" | tail -n 20 >&2
    die "the validation failed (status $status), so the pull request was not opened; the output is in $record"
  fi

  # The body, with "Closes #<n>" on its first line.
  if head -n 1 "$body_file" | grep -Eqi "(^|[^[:alnum:]])closes #$issue([^0-9]|$)"; then
    cp "$body_file" "$tmp/body.md"
  else
    { echo "Closes #$issue"; echo; cat "$body_file"; } >"$tmp/body.md"
  fi

  # The policy of the CI, on the commits and on this body, before anything is sent. No
  # fetch: origin/main may be behind, and the CI checks again on the push.
  "$HERE/ci-policy.sh" origin/main HEAD --body-file "$tmp/body.md" >"$tmp/policy.out" 2>&1 || {
    cat "$tmp/policy.out" >&2
    die "the policy refused the commits or the body, so nothing was pushed or edited"
  }

  local open number url current
  open="$(gh pr list --head "$branch" --state open --json number,url --jq '.[0] | select(.) | "\(.number) \(.url)"')" ||
    die "could not list the pull requests of the branch $branch (gh pr list failed)"
  if [ -n "$open" ]; then
    # The body is edited only when it changed, and before the push: the policy of the
    # push (synchronize) reads the body of the event, so it must already be the new one.
    number="${open%% *}" url="${open#* }"
    current="$(gh pr view "$number" --json body --jq '.body')" ||
      die "could not read the body of the pull request #$number (gh pr view failed)"
    if [ "$current" != "$(cat "$tmp/body.md")" ]; then
      gh pr edit "$number" --body-file "$tmp/body.md" >/dev/null ||
        die "could not update the body of the pull request #$number (gh pr edit failed)"
    fi
    git push -q -u origin "$branch" || die "the push of the branch $branch failed"
    echo "$url"
  else
    git push -q -u origin "$branch" || die "the push of the branch $branch failed"
    gh pr create --base main --head "$branch" --title "$title" --body-file "$tmp/body.md" ||
      die "the pull request was not opened (gh pr create failed); the branch $branch is pushed"
  fi
}

# remaining_phases <issue>: the other open phases (integrate.sh status), or "none".
remaining_phases() {
  local lines status=0 found
  lines="$("$HERE/integrate.sh" status 2>/dev/null)" || status=$?
  case "$status" in
    0) echo none; return ;;
    1) ;;
    *) echo "not available"; return ;;
  esac
  found="$(awk -v own="#$1" '$1 != own { print $1 }' <<<"$lines" | paste -sd ' ' -)"
  if [ -n "$found" ]; then echo "$found"; else echo none; fi
}

# ci_boxes <pull request> <commit>: the check runs of the workflow CI, one "<name> <state>"
# line each, the state being PENDING while any run of that name is not over, or else the
# conclusion of the last one (SUCCESS, FAILURE, CANCELLED, SKIPPED...). While the head of
# the pull request is not <commit>, the checks are of another commit, so it is "CI PENDING".
# Only the check runs of the newest run of the workflow CI for <commit> count: a run the
# concurrency of ci.yml cancelled leaves its gate red, and the newer run decides. The list
# of the runs is read after the checks, so it already has the run that cancelled the one
# the checks show; while that run has no checks, there is no line of the gate (NONE).
# With no run listed, every check run counts.
ci_boxes() {
  local rollup newest
  rollup="$(gh pr view "$1" --json statusCheckRollup,headRefOid)" || return 1
  newest="$(gh run list --commit "$2" --workflow CI --json databaseId --jq 'map(.databaseId) | max // empty')" || return 1
  jq -r --arg commit "$2" --arg run "$newest" 'if .headRefOid != $commit then "CI PENDING" else
    [.statusCheckRollup[]? | select(.workflowName == "CI" and .name)
      | select($run == "" or ((.detailsUrl // "") | contains("/actions/runs/\($run)/")))]
    | group_by(.name)[]
    | if any(.[]; .status != "COMPLETED") then "\(.[0].name) PENDING"
      else (sort_by(.completedAt) | last | "\(.name) \(.conclusion | ascii_upcase)") end end' <<<"$rollup"
}

# gate_of: the state of the check CI in the lines of ci_boxes on stdin, or NONE.
gate_of() { awk '$1 == "CI" { print $2; found = 1 } END { if (!found) print "NONE" }'; }

# self_hosted: does the CI of this repository run on a self-hosted runner?
self_hosted() {
  local target
  if target="$(gh variable get CI_RUNS_ON 2>/dev/null)" && [ -n "$target" ]; then
    [ "$target" = self-hosted ]
  else
    [ "$(gh repo view --json isPrivate --jq '.isPrivate' 2>/dev/null)" = true ]
  fi
}

wait_checks() {
  local issue="$1" branch="issue-$1" number
  number="$(gh pr list --head "$branch" --state open --json number --jq '.[0].number // empty')" ||
    die "could not list the pull requests of the branch $branch (gh pr list failed)"
  [ -n "$number" ] || die "the branch $branch has no open pull request; open it first (close-phase.sh pr $issue)"
  local expected
  expected="$(git rev-parse -q --verify "refs/heads/$branch")" || die "there is no local branch $branch"

  local poll="${CLOSE_PHASE_POLL:-15}" no_runner_wait="${CLOSE_PHASE_NO_RUNNER_WAIT:-120}"
  local timeout="${CLOSE_PHASE_TIMEOUT:-3600}" start="$SECONDS" queued_since="" behind="" local_runner=no
  if self_hosted; then local_runner=yes; fi
  while :; do
    local boxes gate
    boxes="$(ci_boxes "$number" "$expected")" || die "could not read the checks of the pull request #$number (gh pr view or gh run list failed)"
    gate="$(gate_of <<<"$boxes")"
    case "$gate" in
      SUCCESS) echo "CI passed on the pull request #$number"; return 0 ;;
      PENDING|NONE) ;;
      *)
        local failed
        failed="$(awk '$1 != "CI" && $2 != "SUCCESS" && $2 != "SKIPPED" && $2 != "NEUTRAL" { print $1 }' <<<"$boxes" | paste -sd ' ' -)"
        echo "CI is $gate on the pull request #$number; failed: ${failed:-the gate itself}" >&2
        echo "rerun only the failed boxes with .method/scripts/ci-rerun.sh $number (at most two rounds)" >&2
        return 1
        ;;
    esac

    if [ "$local_runner" = yes ]; then
      local runners online busy
      if runners="$(gh api 'repos/{owner}/{repo}/actions/runners' --jq '"\([.runners[] | select(.status == "online")] | length) \([.runners[] | select(.status == "online" and .busy)] | length)"' 2>/dev/null)"; then
        read -r online busy <<<"$runners"
        if [ "$online" = 0 ]; then
          [ -n "$queued_since" ] || queued_since="$SECONDS"
          if [ $((SECONDS - queued_since)) -ge "$no_runner_wait" ]; then
            echo "warning: the CI of the pull request #$number is queued and no self-hosted runner is online; ask the infra bot for a runner (skill ask-bot) or move the CI to GitHub (.method/scripts/ci-target.sh github)" >&2
            return 3
          fi
        else
          queued_since=""
          if [ "$busy" -ge "$online" ]; then
            local ahead
            ahead="$(gh run list --limit 100 --json databaseId,status,headBranch --jq "[.[] | select((.status == \"queued\" or .status == \"in_progress\") and .headBranch != \"$branch\")] | length" 2>/dev/null || echo "")"
            if [ -n "$ahead" ] && [ "$ahead" != 0 ] && [ "$ahead" != "$behind" ]; then echo "queued, behind $ahead jobs"; behind="$ahead"; fi
          fi
        fi
      fi
    fi

    [ $((SECONDS - start)) -lt "$timeout" ] ||
      die "the check CI of the pull request #$number did not end in ${timeout}s (now: $gate)"
    sleep "$poll"
  done
}

VERDICT_MARKER='^<!-- method:verdict (approved|rejected) ([0-9a-f]{40}) -->[[:space:]]*$'

# verdict_lines <pull request>: the verdicts the gh account posted on the pull request,
# oldest first, one "<approved|rejected> <commit>" line each.
verdict_lines() {
  local login
  login="$(gh api user --jq '.login')" || die "could not read the gh account (gh api user failed)"
  gh api "repos/{owner}/{repo}/issues/$1/comments" --paginate \
    --jq ".[] | select(.user.login == \"$login\") | .body | split(\"\\n\")[0]" >"$tmp/markers" ||
    die "could not read the comments of the pull request #$1 (gh api failed)"
  sed -n -E "s/$VERDICT_MARKER/\\1 \\2/p" "$tmp/markers"
}

review_pr() {
  local issue="$1" verdict="" body_file="" read_commit="" word
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --commit) [ $# -ge 2 ] || die "--commit needs a value" 2; read_commit="$2"; shift 2 ;;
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
  [ -n "$read_commit" ] || die "--commit is required: the commit read at the start of the review (git rev-parse issue-$issue)" 2
  [ -n "$body_file" ] || die "--body-file is required" 2
  [ -f "$body_file" ] || die "no such file: $body_file" 2
  grep -q '[^[:space:]]' "$body_file" || die "the body file is empty; the verdict needs its reasons" 2

  local branch="issue-$issue" commit open number head url lines read worktree changed
  checkout_root >/dev/null
  commit="$(git rev-parse -q --verify "refs/heads/$branch")" || die "there is no local branch $branch"
  read="$(git rev-parse -q --verify "$read_commit^{commit}")" || die "--commit is not a commit: $read_commit" 2

  # What the reviewer read is what goes into the merge: the branch did not move and no
  # tracked file of its worktree changed during the review.
  [ "$read" = "$commit" ] ||
    die "the branch $branch moved during the review: it was at ${read:0:7} (--commit) and is at ${commit:0:7}, so the verdict was not posted"
  worktree="$(git worktree list --porcelain | awk -v ref="branch refs/heads/$branch" '
    /^worktree / { path = substr($0, 10) } $0 == ref { print path; exit }')"
  [ -n "$worktree" ] || die "the branch $branch has no worktree, so the verdict was not posted"
  changed="$(git -C "$worktree" status --porcelain --untracked-files=no)" ||
    die "could not read the status of the worktree $worktree"
  [ -z "$changed" ] ||
    die "the worktree of the branch $branch ($worktree) has tracked files changed during the review, so the verdict was not posted: $(cut -c4- <<<"$changed" | paste -sd ' ' -)"
  open="$(gh pr list --head "$branch" --state open --json number,headRefOid --jq '.[0] | select(.) | "\(.number) \(.headRefOid)"')" ||
    die "could not list the pull requests of the branch $branch (gh pr list failed)"
  [ -n "$open" ] || die "the branch $branch has no open pull request; open it first (close-phase.sh pr $issue)"
  number="${open%% *}" head="${open#* }"
  [ "$head" = "$commit" ] ||
    die "the pull request #$number is at ${head:0:7} and the branch $branch at ${commit:0:7}; push the branch first (close-phase.sh pr $issue)"
  { echo "<!-- method:verdict $verdict $commit -->"; echo "**Parecer do revisor: $word** para o commit \`${commit:0:7}\`."; echo; cat "$body_file"; } >"$tmp/verdict.md"
  url="$(gh pr comment "$number" --body-file "$tmp/verdict.md")" ||
    die "the verdict was not posted on the pull request #$number (gh pr comment failed)"
  lines="$(verdict_lines "$number")"
  echo "$url"
  echo "round: $(grep -c . <<<"$lines" || true)"
}

# verdict_of <pull request> <commit>: approved, rejected or none, by the last verdict of
# the gh account for the commit.
verdict_of() {
  local lines
  lines="$(verdict_lines "$1")"
  awk -v sha="$2" '$2 == sha { v = $1 } END { print (v != "" ? v : "none") }' <<<"$lines"
}

# declared_words <issue>: the texts in backticks of the "Área sensível" section of the
# approved spec, one per line; nothing when the issue has no approved spec. The markdown
# out of backticks (a "*" of a list, an emphasis) never becomes a glob.
declared_words() {
  "$HERE/spec.sh" show "$1" >"$tmp/spec.md" 2>/dev/null || return 0
  [ "$(head -n 1 "$tmp/spec.md")" = "status: approved" ] || return 0
  # shellcheck disable=SC2016  # the backticks are of the markdown
  section_text "$tmp/spec.md" "Área sensível" | grep -o '`[^`]*`' | tr -d '`' |
    sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | grep -v '^$' || true
}

# is_declared <file> <words> <patterns>: is one of the words the file, a folder of it,
# or a glob that matches it and is one of the patterns of the sensitive paths?
is_declared() {
  local word
  while IFS= read -r word; do
    [ -n "$word" ] || continue
    [ "$word" != "$1" ] || return 0
    case "$word" in
      */) case "$1" in "$word"*) return 0 ;; esac ;;
      *[*?[]*)
        if grep -qxF -- "$word" <<<"$3"; then
          # shellcheck disable=SC2254  # the word is a glob on purpose
          case "$1" in $word) return 0 ;; esac
        fi ;;
    esac
  done <<<"$2"
  return 1
}

# gate_state <issue> <pull request> <commit> <base>: sets review (needed or "not needed"),
# verdict (approved, rejected or none) and undeclared (the sensitive paths touched that
# the spec does not declare, one per line, each ending in a newline).
gate_state() {
  local changes words patterns touched file
  changes="$("$HERE/ci-changes.sh" "$4" "$3")" || die "ci-changes.sh $4 $3 failed"
  if grep -qx review=false <<<"$changes"; then review="not needed"; else review=needed; fi
  verdict="$(verdict_of "$2" "$3")"
  touched="$(sensitive_touched "$4" "$3")"
  words="$(declared_words "$1")"
  patterns="$(sensitive_patterns "$4" "$3")"
  undeclared=""
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    is_declared "$file" "$words" "$patterns" || undeclared="$undeclared$file"$'\n'
  done <<<"$touched"
}

gate_pr() {
  local issue="$1" branch="issue-$1" root number commit
  root="$(checkout_root)"
  cd "$root"
  git fetch -q origin || die "git fetch origin failed"
  number="$(gh pr list --head "$branch" --state open --json number --jq '.[0].number // empty')" ||
    die "could not list the pull requests of the branch $branch (gh pr list failed)"
  [ -n "$number" ] || die "the branch $branch has no open pull request; open it first (close-phase.sh pr $issue)"
  commit="$(git rev-parse -q --verify "refs/heads/$branch")" || die "there is no local branch $branch"
  gate_state "$issue" "$number" "$commit" origin/main
  echo "review: $review"
  echo "verdict: $verdict"
  printf '%s' "$undeclared" | sed 's/^/sensitive: /'
  if [ "$review" = needed ] && [ "$verdict" != approved ]; then return 5; fi
  if [ -n "$undeclared" ]; then return 4; fi
  return 0
}

ACCEPTED_MARKER='^<!-- method:owner-accepted [0-9a-f]{40} -->'

# owner_acceptance <pull request> <commit>: the body of the comment of the acceptance of
# the owner, or nothing: the pull request needs the review (ci-changes.sh), the last
# verdict of the gh account for <commit> is not approved, and that account has not
# posted the marker of the acceptance on it yet.
owner_acceptance() {
  local changes login first link last="" last_url="" posted=no
  changes="$("$HERE/ci-changes.sh" origin/main "$2")" || die "ci-changes.sh origin/main $2 failed"
  ! grep -qx review=false <<<"$changes" || return 0
  login="$(gh api user --jq '.login')" || die "could not read the gh account (gh api user failed)"
  gh api "repos/{owner}/{repo}/issues/$1/comments" --paginate \
    --jq ".[] | select(.user.login == \"$login\") | \"\(.body | split(\"\\n\")[0])\t\(.html_url // \"\")\"" >"$tmp/marked" ||
    die "could not read the comments of the pull request #$1 (gh api failed)"
  while IFS=$'\t' read -r first link; do
    if [[ $first =~ $ACCEPTED_MARKER ]]; then posted=yes; fi
    if [[ $first =~ $VERDICT_MARKER ]] && [ "${BASH_REMATCH[2]}" = "$2" ]; then
      last="${BASH_REMATCH[1]}" last_url="$link"
    fi
  done <"$tmp/marked"
  [ "$posted" = no ] && [ "$last" != approved ] || return 0
  echo "<!-- method:owner-accepted $2 -->"
  echo "**Aceite do dono**: o merge foi feito pelo GitHub sem parecer aprovado para o commit \`${2:0:7}\`."
  echo
  if [ -n "$last" ]; then
    echo "Último parecer desse commit (reprovado): ${last_url:-sem URL}"
  else
    echo "Não havia parecer para esse commit."
  fi
}

merge_pr() {
  local issue="$1" branch="issue-$1" warnings=0 owner_ok=no effort=""
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --owner-ok) owner_ok=yes; shift ;;
      --effort)
        [ $# -ge 2 ] || die "--effort needs a value" 2
        case "$2" in low|medium|high|xhigh|max) effort="$2" ;; *) die "--effort must be low, medium, high, xhigh or max, not: $2" 2 ;; esac
        shift 2 ;;
      *) die "unknown option: $1 (see --help)" 2 ;;
    esac
  done
  case "${CLOSE_PHASE_NOW:-}" in *[!0-9]*) die "CLOSE_PHASE_NOW must be only digits (seconds since the epoch), not: $CLOSE_PHASE_NOW" 2 ;; esac
  warn() { echo "warning: $1" >&2; warnings=$((warnings + 1)); }
  checkout_root >/dev/null
  local common main path
  common="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)"
  main="$(dirname "$common")"
  path="$main/.worktrees/$branch"
  cd "$main"
  git fetch -q origin || die "git fetch origin failed"

  local found number state url
  found="$(gh pr list --head "$branch" --state all --json number,state,url --jq '.[0] | select(.) | "\(.number) \(.state) \(.url)"')" ||
    die "could not list the pull requests of the branch $branch (gh pr list failed)"
  [ -n "$found" ] || die "the branch $branch has no pull request; open it first (close-phase.sh pr $issue)"
  read -r number state url <<<"$found"
  [ "$state" != CLOSED ] || die "the pull request #$number is closed without a merge"
  git show-ref -q --verify "refs/heads/$branch" || die "there is no local branch $branch"
  if [ "$state" = OPEN ]; then
    [ "$(git rev-parse "$branch")" = "$(git rev-parse -q --verify "refs/remotes/origin/$branch" || true)" ] ||
      die "the branch $branch is not the same as origin/$branch; run close-phase.sh pr $issue again"
    local boxes gate
    boxes="$(ci_boxes "$number" "$(git rev-parse "$branch")")" || die "could not read the checks of the pull request #$number (gh pr view or gh run list failed)"
    gate="$(gate_of <<<"$boxes")"
    [ "$gate" = SUCCESS ] ||
      die "the check CI of the pull request #$number is $gate, not SUCCESS; wait for it with close-phase.sh checks $issue"
    gate_state "$issue" "$number" "$(git rev-parse "$branch")" origin/main
    if [ "$review" = needed ] && [ "$verdict" != approved ]; then
      die "the pull request #$number has code and its verdict for the commit $(git rev-parse --short "$branch") is $verdict, not approved; the reviewer posts it with close-phase.sh review $issue"
    fi
    if [ -n "$undeclared" ] && [ "$owner_ok" != yes ]; then
      die "the pull request #$number touches sensitive paths the spec does not declare, so it needs the ok of the owner (--owner-ok): $(printf '%s' "$undeclared" | paste -sd ' ' -)"
    fi
  else
    # Merged on GitHub: the acceptance of the owner when it was over the verdict.
    owner_acceptance "$number" "$(git rev-parse "$branch")" >"$tmp/accepted.md"
  fi

  # What goes in, measured before the merge, while the worktree and its scripts exist.
  local base commits lines record="" tests="not available" remaining
  base="$(git merge-base origin/main "$branch")"
  commits="$(git rev-list --count "$base..$branch")"
  lines="$(git diff --shortstat "$base" "$branch" | sed 's/^ *//')"
  [ ! -d "$path" ] || record="$(git -C "$path" rev-parse --absolute-git-dir)/phase-validation"
  if [ -n "$record" ] && [ -f "$record" ]; then
    local status seconds sums result
    status="$(sed -n 's/^status: //p' "$record" | head -n 1)"
    seconds="$(sed -n 's/^seconds: //p' "$record" | head -n 1)"
    sums="$(sed '1,/^---$/d' "$record" | { grep -Eo '[0-9]+/[0-9]+ passed' || true; } |
      awk -F '[/ ]' '{ n += $1; m += $2 } END { if (NR) print n "/" m " passed" }')"
    if [ "$status" = 0 ]; then result=passed; else result=failed; fi
    tests="$result in ${seconds}s${sums:+ ($sums)}"
  fi
  remaining="$(remaining_phases "$issue")"

  if [ "$state" = OPEN ]; then
    gh pr merge "$number" --rebase >/dev/null || die "the merge of the pull request #$number failed (gh pr merge)"
  fi
  state="$(gh pr view "$number" --json state --jq '.state')" || die "could not read the state of the pull request #$number"
  [ "$state" = MERGED ] || die "the pull request #$number is $state after the merge, not MERGED"
  if [ -s "$tmp/accepted.md" ]; then
    gh pr comment "$number" --body-file "$tmp/accepted.md" >/dev/null || warn "the comment of the acceptance of the owner was not posted"
  fi
  local now
  now="${CLOSE_PHASE_NOW:-$(date +%s)}"

  # The cleanup, from the main checkout.
  if [ -d "$path" ]; then
    local lab_out
    if ! lab_out="$(lab_down_before_remove "$path" "$issue")"; then
      warn "the lab in the worktree $path did not come down, so the worktree was not removed; fix it (scripts/lab.sh down said: $(tr '\n' ' ' <<<"$lab_out")) and run .method/scripts/lab.sh down $issue"
    else
      git worktree remove "$path" || warn "the worktree $path was not removed (it has files that are not committed?)"
    fi
  fi
  if [ "$(git symbolic-ref --short -q HEAD || true)" = main ]; then
    git pull -q --ff-only || warn "main was not updated (git pull --ff-only failed)"
  else
    git fetch -q origin || true
    warn "the main checkout is not on main, so main was not updated"
  fi
  if git ls-remote -q --exit-code --heads origin "$branch" >/dev/null; then
    git push -q origin --delete "$branch" || warn "the remote branch $branch was not deleted"
  fi
  if git show-ref -q --verify "refs/heads/$branch"; then
    local cherry
    cherry="$(git cherry origin/main "$branch")"
    if grep -q '^+' <<<"$cherry"; then
      warn "the branch $branch has commits that are not in main, so it was kept: $(sed -n 's/^+ //p' <<<"$cherry" | paste -sd ' ' -)"
    else
      git branch -q -D "$branch" || warn "the local branch $branch was not deleted"
    fi
  fi
  git fetch -q --prune origin || warn "the remote references were not pruned (git fetch --prune failed)"
  local issue_state
  issue_state="$(gh issue view "$issue" --json state --jq '.state')" || { warn "could not read the state of the issue #$issue"; issue_state=""; }
  if [ "$issue_state" = OPEN ]; then
    gh issue close "$issue" >/dev/null || warn "the issue #$issue was not closed"
  fi

  # The time and the tokens of the session, since the cut of the previous close in it.
  local files=() file phase_time="not available" token_lines="Tokens: not available"
  local sid="${CLAUDE_CODE_SESSION_ID:-}" cut_dir="$common/method-session-cut" cut="" since=()
  if [ -n "$sid" ] && [ -f "$cut_dir/$sid" ]; then
    cut="$(head -n 1 "$cut_dir/$sid")"
    case "$cut" in ''|*[!0-9]*) warn "the cut of the session in $cut_dir/$sid is not a number, so the whole session counts"; cut="" ;; esac
  fi
  [ -z "$cut" ] || since=(--since "$cut")
  while IFS= read -r file; do
    # A subagent with nothing after the cut belongs to a phase already closed.
    if [ -n "$cut" ] && [ "${#files[@]}" -gt 0 ] && ! has_after "$file" "$cut"; then continue; fi
    files+=("$file")
  done < <(session_files)
  if [ "${#files[@]}" -gt 0 ]; then
    local started rows total wait="" work
    started="$(phase_start "${files[0]}" "$cut" 2>/dev/null || true)"
    if [ -n "$started" ]; then
      total=$((now - started))
      [ "$total" -ge 0 ] || total=0
      wait="$(owner_wait "${files[0]}" "$cut" 2>/dev/null)" || wait=0
      [ "$wait" -le "$total" ] || wait="$total"
      work=$((total - wait))
      phase_time="$(duration "$total") (work $(duration "$work"), owner wait $(duration "$wait"))"
    fi
    rows="$(token_rows ${since[@]+"${since[@]}"} fase "$effort" "${files[@]}")" || rows=""
    local planned="" plan_line=""
    case "${files[0]}" in
      */subagents/*) ;;
      *) planned="$(planned_issues "${files[0]}" "$cut" 2>/dev/null | sed 's/^/#/' | paste -sd ',' - | sed 's/,/, /g')" || planned="" ;;
    esac
    case "$planned" in
      '') ;;
      *,*) plan_line="A sessão contada inclui o planejamento das issues $planned." ;;
      *) plan_line="A sessão contada inclui o planejamento da issue $planned." ;;
    esac
    if [ -n "$rows" ]; then
      token_lines="$(awk -F '\t' -v mark=. "$SHORT_AWK"'{ effort = ($3 == "não disponível") ? "not available" : $3
        printf "Tokens %s %s · %s: %s (input %s, cache write %s, cache read %s, output %s)\n", $1, $2, effort, short($4 + $5 + $6 + $7), short($4), short($5), short($6), short($7) }' <<<"$rows")"
      {
        echo "<!-- method:tokens -->"
        echo "**Tokens da fase #$issue**, com cache, por agente e modelo. Contou 1 sessão (\`$CLAUDE_CODE_SESSION_ID\`) e $((${#files[@]} - 1)) subagente(s) dela${cut:+, desde o fecho anterior desta sessão}; outras sessões da fase não entram.${plan_line:+ $plan_line}"
        echo
        echo "| Agente | Modelo | Esforço | Total | Entrada | Escrita de cache | Leitura de cache | Saída |"
        echo "|---|---|---|--:|--:|--:|--:|--:|"
        awk -F '\t' -v mark=, "$SHORT_AWK"'{ printf "| %s | %s | %s | %s | %s | %s | %s | %s |\n", $1, $2, $3, short($4 + $5 + $6 + $7), short($4), short($5), short($6), short($7) }' <<<"$rows"
        echo
        awk -F '\t' '{ printf "<!-- method:tokens-raw %s %s %s %s %s %s %s -->\n", $1, $2, ($3 == "não disponível") ? "n/a" : $3, $4, $5, $6, $7 }' <<<"$rows"
        [ -z "$wait" ] || echo "<!-- method:time-raw $work $wait -->"
      } >"$tmp/tokens.md"
      gh pr comment "$number" --body-file "$tmp/tokens.md" >/dev/null || warn "the comment with the tokens was not posted"
    fi
  fi
  # The cut: the next close in the same session counts only what comes after it.
  if [ -n "$sid" ]; then
    { mkdir -p "$cut_dir" && echo "$now" >"$cut_dir/$sid"; } || warn "the cut of the session was not recorded in $cut_dir/$sid"
  fi

  echo "PR: #$number $url"
  echo "Commits: $commits"
  echo "Files and lines: ${lines:-none}"
  echo "Tests: $tests"
  echo "Phase time: $phase_time"
  echo "$token_lines"
  echo "Remaining phases: $remaining"
  [ "$warnings" = 0 ]
}

command="${1:-}"
case "$command" in
  -h|--help) print_help "$0"; exit 0 ;;
  pr)
    [ $# -ge 2 ] || die "usage: close-phase.sh pr <issue> --title <title> --body-file <file>" 2
    issue="$(issue_number "$2")"
    shift 2
    open_pr "$issue" "$@"
    ;;
  checks)
    [ $# -eq 2 ] || die "usage: close-phase.sh checks <issue>" 2
    wait_checks "$(issue_number "$2")"
    ;;
  review)
    [ $# -ge 2 ] || die "usage: close-phase.sh review <issue> --commit <commit> --verdict approved|rejected --body-file <file>" 2
    issue="$(issue_number "$2")"
    shift 2
    review_pr "$issue" "$@"
    ;;
  gate)
    [ $# -eq 2 ] || die "usage: close-phase.sh gate <issue>" 2
    gate_pr "$(issue_number "$2")"
    ;;
  merge)
    [ $# -ge 2 ] || die "usage: close-phase.sh merge <issue> [--effort <effort>] [--owner-ok]" 2
    issue="$(issue_number "$2")"
    shift 2
    merge_pr "$issue" "$@"
    ;;
  '') die "missing command: pr, checks, review, gate or merge (see --help)" 2 ;;
  *) die "unknown command: $command (see --help)" 2 ;;
esac
