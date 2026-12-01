#!/usr/bin/env bash
#: ask-bot.sh: ask a bot of this machine on an issue and wait for its reply.
#:
#: Usage:
#:   ask-bot.sh list                                        the bots: <slug>  <name>  <role>
#:   ask-bot.sh ask <bot> <issue> "<question>" [--from "<sender>"] [--timeout s]
#:                                                          ask, then wait for the reply
#:   ask-bot.sh retry <issue> <id> [--from "<sender>"] [--timeout s]
#:                                                          call the bot again, then wait
#:   ask-bot.sh wait <issue> <id> [--timeout s]             only wait for the reply
#:
#: The bots are in ${DUMONTECH_HOME:-$HOME/.dumontech}/shared/bots.env, one variable
#: per field, NAME=value (quotes around the value are optional; # starts a comment):
#:   BOT_<SLUG>_NAME  the name of the bot
#:   BOT_<SLUG>_ROLE  what it answers
#:   BOT_<SLUG>_URL   its webhook
#:   BOT_<SLUG>_KEY   the key of the webhook
#: <SLUG> is the slug in capitals, with _ for -: the bot bot-a is BOT_BOT_A_*. The file
#: must be mode 600, or it is refused; it is read, never run. list never prints the
#: URL nor the key, and no command does.
#:
#: ask comments the question on the issue with the marker <!-- ask:<bot>:<id> --> and
#: reads it back; then it calls the webhook. The URL and the headers (Authorization:
#: Bearer <key> and X-Automation-Key: <key>) go to curl on its stdin (--config -),
#: never in an argument; the JSON body has source, bot, repo, issue, comment_url,
#: ask_id, reply_marker (<!-- bot:<slug> reply-to:<id> -->) and reply_header. 3 attempts of 10 s,
#: ASK_BOT_PAUSE seconds apart (default 5). Then it waits for a comment with the
#: reply marker posted after the question (default 15 min, read every ASK_BOT_INTERVAL
#: seconds, default 30) and prints it.
#: retry calls the webhook again for a question already on the issue, found by its
#: marker, without posting another one, and then waits. wait only resumes the wait,
#: as after a timeout or a dropped session.
#: Exits 0 with the reply; 3 on timeout; 4 when the 3 attempts fail (the question
#: stays on the issue and it says the retry command); 1 on other errors, before the
#: question is posted when the bot or its URL or key is missing.
#: The question opens with a header line in bold, so the issue reads without the method:
#:   **Pergunta <sender> para o bot <NAME> (<slug>)** · id `<id>`
#: <sender> is "da fase #n" on the branch issue-<n> of the checkout and "de um chat de
#: <owner/repo>" on any other; --from "<sender>" replaces it and must start with "do ",
#: "da " or "de " (--from "do planejamento"), or it is refused with status 2. The body of
#: the webhook also has reply_header, the header of the reply, ready to paste as its first
#: line (a bot that ignores it still works: the marker is what counts):
#:   **Resposta do bot <NAME> (<slug>) para <sender without the preposition>** · à [pergunta <id>](<url>)
#: With no <NAME> in the file, only the slug is written. retry takes the sender from the
#: header of the posted question; the branch or --from only counts for a question without one.
#: The repository is the one of the checkout, or GH_REPO.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

BOTS_FILE="${DUMONTECH_HOME:-$HOME/.dumontech}/shared/bots.env"

# file_mode <file>: the permission bits, as 600 (GNU stat, then BSD stat).
file_mode() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }

# check_bots_file: dies unless the bots file exists and is mode 600.
check_bots_file() {
  local mode
  [ -f "$BOTS_FILE" ] ||
    die "no bots file: $BOTS_FILE (see --help for the format; migrate-bots.sh joins the old copies of the keys)"
  mode="$(file_mode "$BOTS_FILE")" || die "could not read the mode of $BOTS_FILE"
  [ "$mode" = 600 ] || die "$BOTS_FILE has mode $mode, so it is refused: it holds keys and must be 600 (chmod 600 \"$BOTS_FILE\")"
}

# bot_var <slug>: the slug as it is in the variable names (bot-a: BOT_A).
bot_var() { printf '%s' "$1" | tr 'a-z-' 'A-Z_'; }

# bot_slugs: the slugs of the file, in the order they first appear. Reads only the names.
bot_slugs() {
  sed -n -E 's/^[[:space:]]*(export[[:space:]]+)?BOT_([A-Z0-9_]+)_(NAME|ROLE|URL|KEY)[[:space:]]*=.*/\2/p' "$BOTS_FILE" |
    tr 'A-Z_' 'a-z-' | awk '!seen[$0]++'
}

# known_bot <slug>: is the bot in the file?
known_bot() {
  local slug
  while IFS= read -r slug; do [ "$slug" != "$1" ] || return 0; done < <(bot_slugs)
  return 1
}

# read_var <name>: the value of the variable in the file, without the quotes around it;
# the last line wins, as in a shell. Nothing when the variable is not there.
read_var() {
  local line name value=""
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line#"${line%%[![:space:]]*}"}"
    case "$line" in export[[:space:]]*) line="${line#export}"; line="${line#"${line%%[![:space:]]*}"}" ;; esac
    case "$line" in *=*) ;; *) continue ;; esac
    name="${line%%=*}"
    name="${name%"${name##*[![:space:]]}"}"
    [ "$name" = "$1" ] || continue
    value="${line#*=}"
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    case "$value" in
      \"*\"|\'*\') [ "${#value}" -lt 2 ] || value="${value:1:${#value}-2}" ;;
    esac
  done <"$BOTS_FILE"
  printf '%s' "$value"
}

# bot_field <slug> <field>: one field of a bot (NAME, ROLE, URL or KEY).
bot_field() { read_var "BOT_$(bot_var "$1")_$2"; }

# check_bot <slug>: dies unless the bot is in the file with a URL and a key.
check_bot() {
  known_bot "$1" || die "unknown bot: $1 (see ask-bot.sh list)"
  [ -n "$(bot_field "$1" URL)" ] || die "the bot $1 has no BOT_$(bot_var "$1")_URL in $BOTS_FILE"
  [ -n "$(bot_field "$1" KEY)" ] || die "the bot $1 has no BOT_$(bot_var "$1")_KEY in $BOTS_FILE"
}

# issue_number <value>: dies unless it is a number.
issue_number() {
  case "${1#\#}" in ''|*[!0-9]*) die "the issue must be a number, not: ${1:-nothing}" 2 ;; esac
  printf '%s' "${1#\#}"
}

# ask_id <value>: dies unless it is an id of question (14 digits, a dash and digits).
ask_id() {
  printf '%s' "$1" | grep -Eqx '[0-9]{14}-[0-9]+' || die "invalid question id: ${1:-nothing} (14 digits, a dash and digits)" 2
  printf '%s' "$1"
}

# parse_timeout <args...>: sets timeout from --timeout (default 900) and, when from_ok=1,
# sender from --from; dies on any other option.
parse_timeout() {
  timeout=900 sender=""
  while [ $# -gt 0 ]; do
    case "$1" in
      --timeout)
        [ $# -ge 2 ] || die "--timeout needs a value" 2
        case "$2" in ''|*[!0-9]*) die "--timeout takes a number of seconds, not: $2" 2 ;; esac
        timeout="$2"; shift 2 ;;
      --from)
        [ "${from_ok:-0}" = 1 ] || die "unknown option: $1 (see --help)" 2
        [ $# -ge 2 ] || die "--from needs a value" 2
        case "$2" in
          "do "?*|"da "?*|"de "?*) ;;
          *) die "--from must start with \"do \", \"da \" or \"de \", as in --from \"do planejamento\" or --from \"da fase #73\", not: $2" 2 ;;
        esac
        sender="$2"; shift 2 ;;
      *) die "unknown option: $1 (see --help)" 2 ;;
    esac
  done
}

# default_sender: "da fase #n" on the branch issue-<n> of the checkout; otherwise neutral.
default_sender() {
  local branch repo
  branch="$(git -C "$ROOT" branch --show-current 2>/dev/null || true)"
  case "$branch" in
    issue-*[!0-9]*|issue-) ;;
    issue-?*) printf 'da fase #%s' "${branch#issue-}"; return 0 ;;
  esac
  repo="$(cd "$ROOT" && gh repo view --json nameWithOwner --jq .nameWithOwner)" ||
    die "could not read the repository of this checkout (gh repo view failed); pass --from"
  printf 'de um chat de %s' "$repo"
}

# addressee <sender>: the sender as the one who is answered: "da fase #73" is "a fase #73",
# "do planejamento" is "o planejamento", "de um chat de X" is "um chat de X".
addressee() {
  case "$1" in
    do\ *) printf 'o %s' "${1#do }" ;;
    da\ *) printf 'a %s' "${1#da }" ;;
    *) printf '%s' "${1#de }" ;;
  esac
}

# bot_label <slug>: the name of the bot with the slug in parentheses; only the slug with no name.
bot_label() {
  local name
  name="$(bot_field "$1" NAME)"
  if [ -n "$name" ]; then printf '%s (%s)' "$name" "$1"; else printf '%s' "$1"; fi
}

# conf_quote <value>: the value escaped for a quoted string of curl's config (\ and ").
conf_quote() {
  local v="${1//\\/\\\\}"
  printf '%s' "${v//\"/\\\"}"
}

# curl_config <url> <key>: curl's config with the URL and the headers. printf is a
# builtin, so the key is in no process argument.
curl_config() {
  local url key
  url="$(conf_quote "$1")" key="$(conf_quote "$2")"
  printf 'url = "%s"\nheader = "Authorization: Bearer %s"\nheader = "X-Automation-Key: %s"\nheader = "Content-Type: application/json"\n' \
    "$url" "$key" "$key"
}

# notify <bot> <issue> <comment url> <id> <sender>: calls the webhook, 3 attempts. Exits 4
# when all fail. curl's own messages are dropped: they can carry the URL.
notify() {
  local bot="$1" issue="$2" comment="$3" id="$4" sender="$5" url key repo payload attempt code status header
  url="$(bot_field "$bot" URL)" key="$(bot_field "$bot" KEY)"
  repo="$(printf '%s' "$comment" | sed -n -E 's#^https?://[^/]+/([^/]+/[^/]+)/(issues|pull)/.*#\1#p')"
  [ -n "$repo" ] || die "the comment URL does not name a repository: $comment"
  header="**Resposta do bot $(bot_label "$bot") para $(addressee "$sender")** · à [pergunta $id]($comment)"
  payload="$(jq -cn --arg bot "$bot" --arg repo "$repo" --arg issue "$issue" --arg url "$comment" \
    --arg id "$id" --arg marker "<!-- bot:$bot reply-to:$id -->" --arg header "$header" \
    '{source: "ask-bot", bot: $bot, repo: $repo, issue: ($issue | tonumber), comment_url: $url,
      ask_id: $id, reply_marker: $marker, reply_header: $header}')"
  for attempt in 1 2 3; do
    status=0
    code="$(curl_config "$url" "$key" |
      curl --silent --fail --max-time 10 --output /dev/null --write-out '%{http_code}' \
        --config - --data "$payload" 2>/dev/null)" || status=$?
    if [ "$status" = 0 ]; then
      echo "notified $bot (attempt $attempt)"
      return 0
    fi
    echo "attempt $attempt of 3 to call $bot failed (curl exit $status, HTTP ${code:-none})" >&2
    [ "$attempt" = 3 ] || sleep "${ASK_BOT_PAUSE:-5}"
  done
  echo "error: could not call the webhook of $bot after 3 attempts; the question is on #$issue ($comment)" >&2
  echo "try again, without posting another question: .method/scripts/ask-bot.sh retry $issue $id" >&2
  exit 4
}

# wait_reply <issue> <id> <timeout>: prints the replies to the question and returns;
# exits 3 on timeout. Only a comment with the reply marker counts, not its author:
# the owner, the agents and the bots can share one account.
wait_reply() {
  local issue="$1" id="$2" timeout="$3" interval="${ASK_BOT_INTERVAL:-30}" start comments asked replies
  start="$(date +%s)"
  while :; do
    comments="$(gh api "repos/{owner}/{repo}/issues/$issue/comments" --paginate --slurp)" ||
      die "could not read the comments of #$issue (gh api failed)"
    asked="$(printf '%s' "$comments" | jq -r --arg id "$id" '
      add // [] | map(select(.body | test("<!-- ask:[a-z0-9-]+:" + $id + " -->"))) | first | .created_at // empty')"
    [ -n "$asked" ] || die "no question with <!-- ask:<bot>:$id --> on #$issue: nothing to wait for"
    replies="$(printf '%s' "$comments" | jq -r --arg id "$id" --arg asked "$asked" '
      add // [] | .[] | select(.created_at >= $asked)
      | select(.body | test("<!-- bot:[a-z0-9-]+ reply-to:" + $id + " -->"))
      | "--- " + .html_url + "\n" + .body')"
    if [ -n "$replies" ]; then
      printf '%s\n' "$replies"
      return 0
    fi
    if [ $(($(date +%s) - start + interval)) -gt "$timeout" ]; then
      echo "timeout: no reply to $id on #$issue after ${timeout}s; resume the wait with: .method/scripts/ask-bot.sh wait $issue $id" >&2
      exit 3
    fi
    sleep "$interval"
  done
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

command="${1:-}"
case "$command" in
  -h|--help) print_help "$0"; exit 0 ;;
  list)
    [ $# -eq 1 ] || die "usage: ask-bot.sh list" 2
    check_bots_file
    while IFS= read -r slug; do
      printf '%s  %s  %s\n' "$slug" "$(bot_field "$slug" NAME)" "$(bot_field "$slug" ROLE)"
    done < <(bot_slugs)
    ;;
  ask)
    [ $# -ge 4 ] || die "usage: ask-bot.sh ask <bot> <issue> \"<question>\" [--timeout s]" 2
    bot="$2" issue="$(issue_number "$3")" text="$4"
    shift 4
    from_ok=1 parse_timeout "$@"
    [ -n "${text//[[:space:]]/}" ] || die "the question is empty" 2
    check_bots_file
    check_bot "$bot"
    [ -n "$sender" ] || sender="$(default_sender)"
    cd "$ROOT"
    id="$(date +%Y%m%d%H%M%S)-$$"
    marker="<!-- ask:$bot:$id -->"
    printf '**Pergunta %s para o bot %s** · id %s%s%s\n\n%s\n\n%s\n' \
      "$sender" "$(bot_label "$bot")" '`' "$id" '`' "$text" "$marker" >"$tmp/question.md"
    jq -n --rawfile body "$tmp/question.md" '{body: $body}' >"$tmp/request.json"
    posted="$(gh api -X POST "repos/{owner}/{repo}/issues/$issue/comments" --input "$tmp/request.json" \
      --jq '"\(.id) \(.html_url)"')" ||
      die "the question was not posted on #$issue (gh api failed); the bot was not called"
    cid="${posted%% *}" url="${posted#* }"
    # A posted comment is only proof once it is read back with the marker.
    body="$(gh api "repos/{owner}/{repo}/issues/comments/$cid" --jq '.body')" ||
      die "could not read back the question $cid of #$issue (gh api failed); the bot was not called"
    case "$body" in *"$marker"*) ;; *) die "the question $cid of #$issue has no marker on read back; the bot was not called" ;; esac
    echo "asked $bot on #$issue (id $id): $url"
    notify "$bot" "$issue" "$url" "$id" "$sender"
    wait_reply "$issue" "$id" "$timeout"
    ;;
  retry)
    [ $# -ge 3 ] || die "usage: ask-bot.sh retry <issue> <id> [--timeout s]" 2
    issue="$(issue_number "$2")" id="$(ask_id "$3")"
    shift 3
    from_ok=1 parse_timeout "$@"
    check_bots_file
    cd "$ROOT"
    comments="$(gh api "repos/{owner}/{repo}/issues/$issue/comments" --paginate --slurp)" ||
      die "could not read the comments of #$issue (gh api failed)"
    # "<bot> <url> <sender>", tab-separated, of the question with this id; the sender is
    # read from its header and is empty when the question has none.
    found="$(printf '%s' "$comments" | jq -r --arg id "$id" '
      add // [] | map(select(.body | test("<!-- ask:[a-z0-9-]+:" + $id + " -->"))) | first // empty
      | (.body | capture("<!-- ask:(?<bot>[a-z0-9-]+):" + $id + " -->").bot) + "\t" + .html_url + "\t"
        + (.body | capture("^\\*\\*Pergunta (?<s>(do|da|de) [^\n]*?) para o bot ").s // "")')"
    [ -n "$found" ] || die "no question with <!-- ask:<bot>:$id --> on #$issue (nothing was posted)"
    IFS=$'\t' read -r bot url posted_sender <<<"$found"
    check_bot "$bot"
    # The header of the posted question wins: retry can run from another chat or branch.
    if [ -n "$posted_sender" ]; then sender="$posted_sender"; elif [ -z "$sender" ]; then sender="$(default_sender)"; fi
    echo "calling $bot again for the question on #$issue (id $id): $url"
    notify "$bot" "$issue" "$url" "$id" "$sender"
    wait_reply "$issue" "$id" "$timeout"
    ;;
  wait)
    [ $# -ge 3 ] || die "usage: ask-bot.sh wait <issue> <id> [--timeout s]" 2
    issue="$(issue_number "$2")" id="$(ask_id "$3")"
    shift 3
    parse_timeout "$@"
    cd "$ROOT"
    wait_reply "$issue" "$id" "$timeout"
    ;;
  '') die "missing command: list, ask, retry or wait (see --help)" 2 ;;
  *) die "unknown command: $command (see --help)" 2 ;;
esac
