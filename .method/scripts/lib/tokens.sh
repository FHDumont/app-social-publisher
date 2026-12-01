#!/usr/bin/env bash
# Shared by the scripts that measure a session (docs/process-design.md §13): its
# transcripts, its tokens by model, the wait for the owner and the short form of the
# numbers.
# Load with: source "$HERE/lib/tokens.sh"

# duration <seconds>: "1h 5m", "12m" or "40s".
duration() {
  if [ "$1" -ge 3600 ]; then echo "$(($1 / 3600))h $(($1 % 3600 / 60))m"
  elif [ "$1" -ge 60 ]; then echo "$(($1 / 60))m"
  else echo "$1s"; fi
}

# session_files: the transcript of the session first, then the ones of its subagents.
# The session is CLAUDE_CODE_SESSION_ID, under CLAUDE_PROJECTS_DIR (~/.claude/projects).
session_files() {
  local sid="${CLAUDE_CODE_SESSION_ID:-}" dir="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}" file
  [ -n "$sid" ] || return 0
  for file in "$dir"/*/"$sid.jsonl"; do [ -f "$file" ] && echo "$file"; done
  for file in "$dir"/*/"$sid"/subagents/*.jsonl; do [ -f "$file" ] && echo "$file"; done
  return 0
}

# OWNER_JQ: jq code with secs (a timestamp in seconds since the epoch) and owner (the
# entry is a message of the owner: of type user, not isMeta, with text, a string or a
# text block, and no tool_result).
# shellcheck disable=SC2016  # jq code, not shell
OWNER_JQ='def secs: sub("\\.[0-9]+"; "") | fromdateiso8601;
  def owner: .type == "user" and ((.isMeta // false) | not)
    and ((.message | type) == "object") and (.message.content as $c
      | if ($c | type) == "string" then ($c | length) > 0
        elif ($c | type) == "array" then any($c[]; .type? == "text") and all($c[]; .type? != "tool_result")
        else false end);'

# phase_start <file> [<since>]: the second since the epoch the phase started in the
# transcript of the session. With no <since>, its first entry with a timestamp; with
# it, the first message of the owner after it, else <since>. Nothing with no entry.
phase_start() {
  jq -rn --arg since "${2:-}" "$OWNER_JQ"'
    ($since | if . == "" then null else tonumber end) as $from
    | if $from == null then first(inputs | .timestamp? // empty | strings | secs)
      else (first(inputs | objects | select((.timestamp? | type) == "string") | select(owner)
          | .timestamp | secs | select(. > $from)) // $from) end' "$1"
}

# has_after <file> <since>: whether the file has an entry with a timestamp after <since>.
has_after() {
  jq -en --argjson from "$2" "$OWNER_JQ"'
    first(inputs | objects | .timestamp? | strings | secs | select(. > $from)) // false' "$1" >/dev/null 2>&1
}

# owner_wait <file> [<since>]: the seconds the session waited for the owner, from the
# transcript of the session (not the ones of its subagents). For each message of the
# owner but the first (it opens the phase), the time from the last entry of the
# assistant before it, when there is one since the previous message of the owner; for
# each card, the time from the tool_use of AskUserQuestion to the tool_result of the same
# id. No other tool counts. A message of the owner is an entry of type user, not
# isMeta, with text (a string or a text block) and no tool_result (OWNER_JQ). With <since> (seconds
# since the epoch), only the entries after it count, and the first message of the owner
# after it opens the phase.
owner_wait() {
  jq -rn --arg since "${2:-}" "$OWNER_JQ"'
    def blocks: if (.message | type) == "object" and (.message.content | type) == "array" then .message.content[] | objects else empty end;
    ($since | if . == "" then null else tonumber end) as $from
    | [inputs | objects | select((.timestamp? | type) == "string") | . + {at: (.timestamp | secs)}
        | select($from == null or .at > $from)]
    | reduce .[] as $e ({sum: 0, seen: false, last: null, asks: {}};
        if $e.type == "assistant" then
          .last = $e.at
          | reduce ($e | blocks | select(.type == "tool_use" and .name == "AskUserQuestion" and (.id | type) == "string")) as $b (.; .asks[$b.id] = $e.at)
        elif ($e | owner) then
          (if .seen and .last != null then .sum += ([$e.at - .last, 0] | max) else . end)
          | .seen = true | .last = null
        elif $e.type == "user" then
          reduce ($e | blocks | select(.type == "tool_result" and (.tool_use_id | type) == "string")) as $b (.;
            if .asks[$b.tool_use_id] != null then
              (if .seen then .sum += ([$e.at - .asks[$b.tool_use_id], 0] | max) else . end)
              | del(.asks[$b.tool_use_id])
            else . end)
        else . end)
    | .sum' "$1"
}

# planned_issues <file> [<since>]: the issues the session posted a spec of, in increasing
# order, one per line, each once: the numbers after "spec.sh post" in the commands of the
# Bash tool_use entries of the transcript of the session (not the ones of its
# subagents). Only a "spec.sh post <n>" in command position counts: at the start of the
# command or after "&&", ";", "||" or a new line, with the path that comes before it. The
# bodies of heredocs and the text between quotes are data: they go out before the match,
# the heredocs first, so a quote inside a heredoc body does not unpair the quotes. A post
# that failed still counts. With <since> (seconds since the epoch), only the entries
# after it count.
planned_issues() {
  jq -rn --arg since "${2:-}" "$OWNER_JQ"'
    def code: split("\n")
      | reduce .[] as $l ({out: [], end: null};
          if .end != null then
            (if ($l | sub("^[ \t]+"; "")) == .end then .end = null else . end)
          else
            .out += [$l]
            | ($l | capture("(?<!<)<<-?[ \t]*[\u0027\"]?(?<d>[A-Za-z_][A-Za-z0-9_]*)") // null) as $m
            | if $m then .end = $m.d else . end
          end)
      | .out | join("\n")
      | gsub("\"[^\"]*\"|\u0027[^\u0027]*\u0027"; "");
    ($since | if . == "" then null else tonumber end) as $from
    | inputs | objects | select(.type == "assistant" and (.timestamp? | type) == "string")
    | select($from == null or (.timestamp | secs) > $from)
    | select((.message | type) == "object" and (.message.content | type) == "array")
    | .message.content[] | objects | select(.type == "tool_use" and .name == "Bash")
    | .input.command? | strings | code
    | scan("(?:^|&&|;|\\|\\||\n)[ \t]*(?:[^[:space:]&;|]*/)?spec\\.sh[ \t]+post[ \t]+#?([0-9]+)") | .[0]' "$1" | sort -n -u
}

# AGENTS_DIR: the .claude/agents/ of the checkout this library is in, fixed when it is
# loaded: the folder of the script may be gone by the time the tokens are counted (the
# worktree of a phase is removed before).
AGENTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)/.claude/agents"

# agent_effort <agentType>: the effort an agent declares in the frontmatter of
# .claude/agents/<agentType>.md, in AGENTS_DIR or, when the file is not there, in the
# checkout of the current folder; nothing when there is none.
agent_effort() {
  local file="$AGENTS_DIR/$1.md" top
  if [ ! -f "$file" ]; then
    top="$(git rev-parse --show-toplevel 2>/dev/null)" || return 0
    file="$top/.claude/agents/$1.md"
  fi
  [ -f "$file" ] || return 0
  awk 'NR == 1 { if ($0 != "---") exit; next } /^---[[:space:]]*$/ { exit }
    /^effort:/ { sub(/^effort:[[:space:]]*/, ""); gsub(/["\047[:space:]]/, ""); print; exit }' "$file"
}

# token_rows [--since <since>] <agent> <effort> <files...>: agent, model, effort, input,
# cache write, cache read and output, tab separated, each message counted once by its
# id; with --since (seconds since the epoch), only the messages with a timestamp after it. The transcript of
# the session is the agent <agent>, with the effort <effort>; the ones of its subagents
# (the files under /subagents/) are the agentType of the <agent>.meta.json beside them, or
# "subagente" with no such file, with the effort of the meta.json, else the one in the
# frontmatter of .claude/agents/<agentType>.md. No effort is "não disponível". The
# session comes first, then the subagents by name, each by model.
token_rows() {
  local since=""
  if [ "${1:-}" = --since ]; then since="$2"; shift 2; fi
  local agent="$1" effort="${2:-}" file meta type found map=""
  shift 2
  for file in "$@"; do
    case "$file" in
      */subagents/*)
        type="subagente" found=""
        meta="${file%.jsonl}.meta.json"
        if [ -f "$meta" ]; then
          type="$(jq -r '.agentType // "subagente"' "$meta" 2>/dev/null)" || type="subagente"
          found="$(jq -r '.effort // empty' "$meta" 2>/dev/null)" || found=""
        fi
        [ -n "$found" ] || found="$(agent_effort "$type")"
        map="$map$file	$type	${found:-não disponível}
" ;;
      *) map="$map$file	$agent	${effort:-não disponível}
" ;;
    esac
  done
  jq -rn --arg main "$agent" --arg map "$map" --arg since "$since" "$OWNER_JQ"'
    ($since | if . == "" then null else tonumber end) as $from
    | ($map | split("\n") | map(select(length > 0) | split("\t"))
      | map({key: .[0], value: {agent: .[1], effort: .[2]}}) | from_entries) as $who
    | [inputs | select((.message | type) == "object" and .message.id and .message.usage
        and .message.model and .message.model != "<synthetic>"
        and ($from == null or ((.timestamp? | type) == "string" and (.timestamp | secs) > $from)))
        | . + {who: $who[input_filename]}]
    | group_by(.message.id) | map(last)
    | group_by([(.who.agent == $main | not), .who.agent, .message.model, .who.effort])[]
    | [.[0].who.agent, .[0].message.model, .[0].who.effort,
       (map(.message.usage.input_tokens // 0) | add),
       (map(.message.usage.cache_creation_input_tokens // 0) | add),
       (map(.message.usage.cache_read_input_tokens // 0) | add),
       (map(.message.usage.output_tokens // 0) | add)] | @tsv' "$@"
}

# SHORT_AWK: awk code with short(n): up to 999 the number as it is, above that "k" or "M"
# with one decimal and no ".0", the decimal mark being the awk variable mark.
# shellcheck disable=SC2034  # used by the scripts that load this file
SHORT_AWK='function short(n,   v) {
  if (n < 1000) return n
  v = sprintf("%.1f", n / 1000)
  if (v + 0 < 1000) return tidy(v) "k"
  return tidy(sprintf("%.1f", n / 1000000)) "M"
}
function tidy(v) { sub(/\.0$/, "", v); sub(/\./, mark, v); return v }'
