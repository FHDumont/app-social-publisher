#!/usr/bin/env bash
#: git-guard.sh: the PreToolUse hook of Claude Code on Bash that blocks the git rules
#: of AGENTS.md and killing a process by name (docs/process-design.md §12).
#:
#: Usage: git-guard.sh < <PreToolUse JSON>
#:
#: Reads tool_input.command and cwd from the JSON on stdin. Splits the command in
#: parts by ;, &&, ||, |, & and new lines; the body of a heredoc and the text between
#: quotes are data, never a command. The target folder of a git command comes from
#: git -C <dir> or from an earlier cd <dir> on the same line; without them, from cwd.
#: Exits 2, with the rule of AGENTS.md on stderr, for:
#:   git commit on the branch main
#:   git add -A, --all and .
#:   git commit -a, --all and -am
#:   git push --force, -f and --force-with-lease
#:   git reset --hard
#:   gh pr merge (the merge belongs to close-phase.sh, memory-pr.sh and adopt.sh merge)
#:   an AI signature (Co-Authored-By of Claude or Anthropic, "Generated with [Claude
#:   Code]") in the message of git commit (-m, -F <file>, heredoc), in the body of
#:   gh pr create|edit|comment (--body, --body-file), in close-phase.sh pr --body-file
#:   and in memory-pr.sh --commit|--body
#:   pkill and killall
#:   kill fed by pgrep: kill $(pgrep ...), kill `pgrep ...`, and xargs whose
#:   command is kill, pkill or killall (pgrep ... | xargs kill)
#: Exits 0 for everything else. Commands run inside scripts are not seen.
# shellcheck disable=SC1003,SC2016,SC2088  # backslashes, backticks and ~ are data here
set -uo pipefail
# Byte indexing keeps the scan linear on long messages.
export LC_ALL=C

case "${1:-}" in
  -h|--help) sed -n 's/^#: \{0,1\}//p' "$0"; exit 0 ;;
esac

RULE_MAIN='AGENTS.md, Git: "Nunca commitar na `main`; cada fase tem branch e worktree."'
RULE_ADD='AGENTS.md, Git: "Nunca `git add -A`, `git add .` nem `git commit -a`; adicione arquivos pelo nome."'
RULE_HISTORY='AGENTS.md, Git: "Merge só pelo portão, por rebase; nunca `--squash`, `--admin`, `git push --force` nem `git reset --hard`."'
RULE_MERGE='AGENTS.md, Git: "Merge só pelo portão, por rebase" (o merge é do close-phase.sh, do memory-pr.sh e do adopt.sh merge).'
RULE_KILL='AGENTS.md, Regras 17: "Nenhum chat mata processo por nome ou padrão; cada coisa para pelo que a subiu."'
RULE_SIGNATURE='AGENTS.md, Regras 10: "Nenhuma assinatura de IA em commits, PRs, issues ou comentários, nem a linha de atribuição que o aplicativo pede."'

block() { # block <what> <rule>
  printf 'blocked by the git guard: %s\n%s\n' "$1" "$2" >&2
  exit 2
}

input="$(cat)"
command="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)" || exit 0
[ -n "$command" ] || exit 0
cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"
[ -n "$cwd" ] || cwd="$PWD"
case "$cwd" in /*) ;; *) cwd="$PWD/$cwd" ;; esac

# ---- Scan: the command becomes segments of words, plus the heredoc bodies of each.
US=$'\x1f'
SEGS=() DOCS=()
seg="" doc="" word="" inword=0
stack=() # contexts: sq, dq, sub, bt; empty is the top level
pending=() # heredoc delimiters waiting for the next new line ("-" prefix strips tabs)
s="$command" n=${#command} i=0

end_word() { if [ "$inword" = 1 ]; then seg+="$word$US"; word="" inword=0; fi; }
end_seg() { end_word; if [ -n "$seg" ] || [ -n "$doc" ]; then SEGS+=("$seg"); DOCS+=("$doc"); fi; seg="" doc=""; }
add() { word+="$1"; inword=1; }
push() { stack+=("$1"); }
pop() { unset 'stack[${#stack[@]}-1]'; }
top() { if [ ${#stack[@]} -gt 0 ]; then printf '%s' "${stack[${#stack[@]}-1]}"; fi; }

# read_delimiter: DELIM is the heredoc delimiter that starts at i (quotes removed); i after it.
read_delimiter() {
  local d="" c q=""
  while [ "$i" -lt "$n" ]; do
    c="${s:i:1}"
    if [ -n "$q" ]; then
      if [ "$c" = "$q" ]; then q=""; else d+="$c"; fi
    else
      case "$c" in
        "'"|'"') q="$c" ;;
        '\') i=$((i + 1)); d+="${s:i:1}" ;;
        ' '|$'\t'|$'\n'|';'|'&'|'|'|'<'|'>'|'('|')') break ;;
        *) d+="$c" ;;
      esac
    fi
    i=$((i + 1))
  done
  DELIM="$d"
}

# read_bodies: at i, just after a new line, the bodies of the pending heredocs.
read_bodies() { # read_bodies <to the word: 1 | to the doc: 0>
  local delim strip line end body
  for delim in "${pending[@]}"; do
    strip=0
    case "$delim" in -*) strip=1; delim="${delim#-}" ;; esac
    body=""
    while [ "$i" -lt "$n" ]; do
      end="${s:i}"; end="${end%%$'\n'*}"
      line="$end"
      i=$((i + ${#end} + 1))
      [ "$strip" = 0 ] || line="${line#"${line%%[!$'\t']*}"}"
      [ "$line" != "$delim" ] || break
      body+="$end"$'\n'
    done
    if [ "$1" = 1 ]; then add "$body$delim"$'\n'; else doc+="$body"; fi
  done
  pending=()
}

heredoc_at() { # at i, "<<": registers the delimiter; returns 1 for "<<<"
  [ "${s:i+2:1}" != "<" ] || return 1
  local dash=""
  i=$((i + 2))
  if [ "${s:i:1}" = "-" ]; then dash="-"; i=$((i + 1)); fi
  while [ "${s:i:1}" = " " ] || [ "${s:i:1}" = $'\t' ]; do i=$((i + 1)); done
  read_delimiter
  pending+=("$dash$DELIM")
  return 0
}

while [ "$i" -lt "$n" ]; do
  c="${s:i:1}"
  ctx="$(top)"
  case "$ctx" in
    '')
      case "$c" in
        "'") push sq; inword=1 ;;
        '"') push dq; inword=1 ;;
        '\')
          i=$((i + 1))
          [ "${s:i:1}" = $'\n' ] || add "${s:i:1}" ;;
        '`') push bt; add "$c" ;;
        ' '|$'\t') end_word ;;
        $'\n')
          end_word
          i=$((i + 1))
          [ ${#pending[@]} -eq 0 ] || read_bodies 0
          end_seg
          continue ;;
        ';'|'&'|'|'|'('|')') end_seg ;;
        '#')
          if [ "$inword" = 0 ]; then
            rest="${s:i}"; rest="${rest%%$'\n'*}"; i=$((i + ${#rest})); continue
          fi
          add "$c" ;;
        '<')
          if [ "${s:i+1:1}" = "<" ] && heredoc_at; then end_word; continue; fi
          if [ "${s:i+1:1}" = "<" ]; then end_word; i=$((i + 3)); continue; fi
          end_word ;;
        '>') end_word ;;
        '$')
          if [ "${s:i+1:1}" = "(" ]; then push sub; add '$('; i=$((i + 2)); continue; fi
          add "$c" ;;
        *) add "$c" ;;
      esac ;;
    sq)
      if [ "$c" = "'" ]; then pop; [ -z "$(top)" ] || add "$c"; else add "$c"; fi ;;
    dq)
      case "$c" in
        '"') pop; [ -z "$(top)" ] || add "$c" ;;
        '\')
          if [ ${#stack[@]} -gt 1 ]; then add "$c"; fi
          i=$((i + 1)); add "${s:i:1}" ;;
        '`') push bt; add "$c" ;;
        '$')
          if [ "${s:i+1:1}" = "(" ]; then push sub; add '$('; i=$((i + 2)); continue; fi
          add "$c" ;;
        *) add "$c" ;;
      esac ;;
    sub)
      case "$c" in
        ')') pop; add "$c" ;;
        '(') push sub; add "$c" ;;
        "'") push sq; add "$c" ;;
        '"') push dq; add "$c" ;;
        '`') push bt; add "$c" ;;
        '\') add "$c"; i=$((i + 1)); add "${s:i:1}" ;;
        '<')
          if [ "${s:i+1:1}" = "<" ]; then
            start=$i
            if heredoc_at; then add "${s:start:i-start}"; continue; fi
          fi
          add "$c" ;;
        $'\n')
          add "$c"; i=$((i + 1))
          [ ${#pending[@]} -eq 0 ] || read_bodies 1
          continue ;;
        *) add "$c" ;;
      esac ;;
    bt)
      case "$c" in
        '`') pop; add "$c" ;;
        '\') add "$c"; i=$((i + 1)); add "${s:i:1}" ;;
        *) add "$c" ;;
      esac ;;
  esac
  i=$((i + 1))
done
end_seg

# ---- Rules, segment by segment.
resolve() { # resolve <base> <path>
  local p="$2"
  case "$p" in
    '~') p="$HOME" ;;
    '~/'*) p="$HOME/${p#\~/}" ;;
  esac
  case "$p" in /*) printf '%s' "$p" ;; *) printf '%s/%s' "$1" "$p" ;; esac
}
signed() { # signed <text>: has an AI signature?
  printf '%s' "$1" | grep -Eiq 'co-authored-by:.*(claude|anthropic)|generated with \[?claude code'
}
file_text() { # file_text <dir> <file> <doc>: the content of a body file ("-" is the heredoc)
  if [ "$2" = - ]; then printf '%s' "$3"; else cat "$(resolve "$1" "$2")" 2>/dev/null; fi
}
# check_signature <what> <dir> <doc> <file option...> -- <words...>
check_signature() {
  local what="$1" dir="$2" sdoc="$3" text="" w prev="" opts=()
  shift 3
  while [ "$1" != -- ]; do opts+=("$1"); shift; done
  shift
  for w in "$@"; do
    text+="$w"$'\n'
    for o in ${opts[@]+"${opts[@]}"}; do
      if [ "$prev" = "$o" ]; then text+="$(file_text "$dir" "$w" "$sdoc")"$'\n'; fi
      case "$o" in --*) case "$w" in "$o="*) text+="$(file_text "$dir" "${w#"$o="}" "$sdoc")"$'\n' ;; esac ;; esac
    done
    prev="$w"
  done
  text+="$sdoc"
  if signed "$text"; then block "AI signature in $what" "$RULE_SIGNATURE"; fi
}
# short_has <word> <letter> <letters that take a value>: a short cluster with the letter
short_has() {
  local w="$1" k c
  case "$w" in --*|-) return 1 ;; -*) ;; *) return 1 ;; esac
  for ((k = 1; k < ${#w}; k++)); do
    c="${w:k:1}"
    [ "$c" != "$2" ] || return 0
    case "$3" in *"$c"*) return 1 ;; esac
  done
  return 1
}

dir="$cwd"
for idx in "${!SEGS[@]}"; do
  IFS="$US" read -r -d '' -a w <<<"${SEGS[idx]}" || true
  # the last field carries the new line of the here-string
  if [ ${#w[@]} -gt 0 ]; then
    last="${w[${#w[@]}-1]}"; last="${last%$'\n'}"
    if [ -z "$last" ]; then unset 'w[${#w[@]}-1]'; else w[${#w[@]}-1]="$last"; fi
  fi
  sdoc="${DOCS[idx]}"
  # leading words that are not the command
  k=0
  while [ "$k" -lt "${#w[@]}" ]; do
    case "${w[k]}" in
      '{'|'}'|'!'|if|then|else|elif|do|while|until|time|command|exec|bash|sh|zsh) k=$((k + 1)) ;;
      [A-Za-z_]*=*) case "${w[k]%%=*}" in *[!A-Za-z0-9_]*) break ;; *) k=$((k + 1)) ;; esac ;;
      *) break ;;
    esac
  done
  [ "$k" -lt "${#w[@]}" ] || continue
  cmd=("${w[@]:k}")
  name="${cmd[0]##*/}"
  case "$name" in
    cd)
      if [ ${#cmd[@]} -gt 1 ]; then dir="$(resolve "$dir" "${cmd[1]}")"; else dir="$HOME"; fi ;;
    git)
      target="$dir" j=1
      while [ "$j" -lt "${#cmd[@]}" ]; do
        case "${cmd[j]}" in
          -C) j=$((j + 1)); target="$(resolve "$target" "${cmd[j]:-}")" ;;
          -c|--git-dir|--work-tree|--namespace) j=$((j + 1)) ;;
          -*) ;;
          *) break ;;
        esac
        j=$((j + 1))
      done
      sub="${cmd[j]:-}"
      args=("${cmd[@]:j+1}")
      case "$sub" in
        commit)
          branch="$(git -C "$target" symbolic-ref --short -q HEAD 2>/dev/null || true)"
          [ "$branch" != main ] || block "git commit on the branch main ($target)" "$RULE_MAIN"
          skip=0
          for a in ${args[@]+"${args[@]}"}; do
            if [ "$skip" = 1 ]; then skip=0; continue; fi
            case "$a" in
              --) break ;;
              --all) block "git commit --all" "$RULE_ADD" ;;
              -m|-F|-C|-c|-t|--message|--file|--reuse-message|--reedit-message|--template|--author|--date|--fixup|--squash|--trailer|--cleanup) skip=1 ;;
            esac
            if short_has "$a" a mFCct; then block "git commit $a" "$RULE_ADD"; fi
            case "$a" in -[!-]*) case "${a: -1}" in m|F|C|c|t) skip=1 ;; esac ;; esac
          done
          check_signature "the git commit message" "$target" "$sdoc" -F --file -- ${args[@]+"${args[@]}"} ;;
        add)
          for a in ${args[@]+"${args[@]}"}; do
            case "$a" in
              .|-A|--all) block "git add $a" "$RULE_ADD" ;;
            esac
            if short_has "$a" A ""; then block "git add $a" "$RULE_ADD"; fi
          done ;;
        push)
          for a in ${args[@]+"${args[@]}"}; do
            case "$a" in
              --force|--force-with-lease|--force-with-lease=*) block "git push $a" "$RULE_HISTORY" ;;
            esac
            if short_has "$a" f o; then block "git push $a" "$RULE_HISTORY"; fi
          done ;;
        reset)
          for a in ${args[@]+"${args[@]}"}; do
            [ "$a" != --hard ] || block "git reset --hard" "$RULE_HISTORY"
          done ;;
      esac ;;
    gh)
      if [ "${cmd[1]:-}" = pr ]; then
        case "${cmd[2]:-}" in
          merge) block "gh pr merge typed by hand" "$RULE_MERGE" ;;
          create|edit|comment)
            check_signature "the body of gh pr ${cmd[2]}" "$dir" "$sdoc" -F --body-file -- "${cmd[@]:3}" ;;
        esac
      fi ;;
    close-phase.sh)
      if [ "${cmd[1]:-}" = pr ]; then
        check_signature "the body of close-phase.sh pr" "$dir" "$sdoc" --body-file -- "${cmd[@]:2}"
      fi ;;
    memory-pr.sh)
      check_signature "memory-pr.sh" "$dir" "$sdoc" -- "${cmd[@]:1}" ;;
    pkill|killall) block "$name" "$RULE_KILL" ;;
    kill)
      for a in "${cmd[@]:1}"; do
        case "$a" in *'$(pgrep'*|*'`pgrep'*) block "kill fed by pgrep" "$RULE_KILL" ;; esac
      done ;;
    xargs)
      # the command xargs runs: the first word after its options
      j=1
      while [ "$j" -lt "${#cmd[@]}" ]; do
        case "${cmd[j]}" in
          -n|-I|-L|-P|-s|-E|-d) j=$((j + 2)) ;;
          -*) j=$((j + 1)) ;;
          *) break ;;
        esac
      done
      case "${cmd[j]:-}" in
        */*) run="${cmd[j]##*/}" ;;
        *) run="${cmd[j]:-}" ;;
      esac
      case "$run" in kill|pkill|killall) block "xargs $run" "$RULE_KILL" ;; esac ;;
  esac
done
exit 0
