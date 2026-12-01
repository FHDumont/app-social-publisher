#!/usr/bin/env bash
#: migrate-bots.sh: join the old copies of the bot keys into the bots file of the machine.
#:
#: Usage: migrate-bots.sh [--write] [<.env file>...]
#:
#: Reads ${DUMONTECH_HOME:-$HOME/.dumontech}/projetos/*/.env and the files given, and
#: takes from them BOT_WEBHOOK_<SLUG>_URL and BOT_WEBHOOK_<SLUG>_SECRET, the old copies
#: of each bot. Prints one line per bot: the slug, "same" when every file that has the
#: bot has the same URL and the same secret or "DIFFERENT" otherwise, and the files
#: where it is. The values are compared, never printed. Without --write, nothing is
#: written.
#:
#: --write refuses while any bot is DIFFERENT. Otherwise it adds each bot to
#: ${DUMONTECH_HOME:-$HOME/.dumontech}/shared/bots.env (created mode 600 when missing;
#: an existing one must be 600), in the format of ask-bot.sh --help:
#:   BOT_<SLUG>_NAME  the slug          BOT_<SLUG>_URL  the old URL
#:   BOT_<SLUG>_ROLE  empty             BOT_<SLUG>_KEY  the old secret
#: and says what is left to fill in. A bot already in the file is never overwritten.
#: The old copies stay where they are.
#: Exits 1 when --write is refused or a file cannot be read; 2 on a wrong usage.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

HOME_DIR="${DUMONTECH_HOME:-$HOME/.dumontech}"
BOTS_FILE="$HOME_DIR/shared/bots.env"

# file_mode <file>: the permission bits, as 600 (GNU stat, then BSD stat).
file_mode() { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }

write=0
given=()
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) print_help "$0"; exit 0 ;;
    --write) write=1; shift ;;
    -*) die "unknown option: $1 (see --help)" 2 ;;
    *) [ -f "$1" ] && [ -r "$1" ] || die "cannot read the file: $1"; given+=("$1"); shift ;;
  esac
done

# The inputs: the .env of each project, then the files given, each once.
inputs=()
seen=$'\n'
for file in "$HOME_DIR"/projetos/*/.env ${given[@]+"${given[@]}"}; do
  [ -f "$file" ] || continue
  case "$seen" in *$'\n'"$file"$'\n'*) continue ;; esac
  seen="$seen$file"$'\n'
  inputs+=("$file")
done
[ "${#inputs[@]}" -gt 0 ] || { echo "no .env to read: none in $HOME_DIR/projetos/*/ and no file given"; exit 0; }

# The bots already in the bots file, by the names of its variables only.
existing="|"
if [ -f "$BOTS_FILE" ]; then
  mode="$(file_mode "$BOTS_FILE")" || die "could not read the mode of $BOTS_FILE"
  [ "$mode" = 600 ] || die "$BOTS_FILE has mode $mode; it holds keys and must be 600 (chmod 600 \"$BOTS_FILE\")"
  while IFS= read -r slug; do existing="$existing$slug|"; done < <(
    sed -n -E 's/^[[:space:]]*(export[[:space:]]+)?BOT_([A-Z0-9_]+)_(NAME|ROLE|URL|KEY)[[:space:]]*=.*/\2/p' "$BOTS_FILE")
fi

if [ "$write" = 1 ]; then
  umask 077
fi

# The values live only inside awk: compared there and, with --write, written from there
# straight to the bots file. awk prints only slugs, files and names of variables.
status=0
awk -v write="$write" -v out="$BOTS_FILE" -v dir="$(dirname "$BOTS_FILE")" -v existing="$existing" '
  function trim(s) { sub(/^[ \t\r]+/, "", s); sub(/[ \t\r]+$/, "", s); return s }
  function unquote(v,    a, z) {
    a = substr(v, 1, 1); z = substr(v, length(v), 1)
    if (length(v) >= 2 && a == z && (a == "\"" || a == "\047")) v = substr(v, 2, length(v) - 2)
    return v
  }
  FNR == 1 { file++ }
  {
    line = trim($0)
    sub(/^export[ \t]+/, "", line)
    if (line !~ /^BOT_WEBHOOK_[A-Z0-9_]+_(URL|SECRET)[ \t]*=/) next
    eq = index(line, "=")
    name = trim(substr(line, 1, eq - 1))
    field = name; sub(/^.*_/, "", field)
    bot = name; sub(/^BOT_WEBHOOK_/, "", bot); sub(/_(URL|SECRET)$/, "", bot)
    if (!(bot in known)) { known[bot] = 1; order[++count] = bot }
    if (!((bot, file) in has)) {
      has[bot, file] = 1
      where[bot] = where[bot] (where[bot] == "" ? "" : ", ") FILENAME
    }
    value[bot, file, field] = unquote(trim(substr(line, eq + 1)))
  }
  END {
    if (count == 0) { print "no BOT_WEBHOOK_<SLUG>_URL or _SECRET in the files read"; exit 0 }
    different = 0
    for (i = 1; i <= count; i++) {
      bot = order[i]; first = 0; same = 1
      for (f = 1; f <= file; f++) {
        if (!((bot, f) in has)) continue
        if (!first) { first = f; url[bot] = value[bot, f, "URL"]; key[bot] = value[bot, f, "SECRET"] }
        else if (value[bot, f, "URL"] != url[bot] || value[bot, f, "SECRET"] != key[bot]) same = 0
      }
      slug = tolower(bot); gsub(/_/, "-", slug)
      if (!same) different++
      note = index(existing, "|" bot "|") ? "  (already in the bots file: left as it is)" : ""
      printf "%s  %s  %s%s\n", slug, same ? "same" : "DIFFERENT", where[bot], note
    }
    if (!write) { print "nothing written; with --write the bots go to " out; exit 0 }
    if (different) { print "refused: " different " bot(s) DIFFERENT; make the copies of each bot equal and run again"; exit 3 }
    system("mkdir -p \047" dir "\047")
    added = 0
    for (i = 1; i <= count; i++) {
      bot = order[i]
      if (index(existing, "|" bot "|")) continue
      slug = tolower(bot); gsub(/_/, "-", slug)
      printf "BOT_%s_NAME=\"%s\"\nBOT_%s_ROLE=\"\"\nBOT_%s_URL=\"%s\"\nBOT_%s_KEY=\"%s\"\n", \
        bot, slug, bot, bot, url[bot], bot, key[bot] >> out
      added++
      todo = "BOT_" bot "_ROLE"
      if (url[bot] == "") todo = todo ", BOT_" bot "_URL"
      if (key[bot] == "") todo = todo ", BOT_" bot "_KEY"
      print "added " slug " to " out "; fill in: " todo " (and BOT_" bot "_NAME, if the slug is not the name)"
    }
    if (added) close(out)
    print added " bot(s) added"
  }
' "${inputs[@]}" || status=$?

case "$status" in
  0) [ "$write" = 0 ] || [ ! -f "$BOTS_FILE" ] || chmod 600 "$BOTS_FILE" ;;
  3) exit 1 ;;
  *) die "could not read the .env files (awk failed)" ;;
esac
