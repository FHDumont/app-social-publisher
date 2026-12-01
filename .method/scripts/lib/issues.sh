#!/usr/bin/env bash
# Shared by the issue scripts: the labels of .method/labels.tsv and .github/labels.tsv,
# the sections of the issue templates and the labels a script can read from an issue body without judgment.
# Load with: source "$HERE/lib/issues.sh" (sets ROOT, METHOD_LABELS_FILE, LABELS_FILE and TEMPLATE_DIR).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
METHOD_LABELS_FILE="$ROOT/.method/labels.tsv"
LABELS_FILE="$ROOT/.github/labels.tsv"
TEMPLATE_DIR="$ROOT/.github/ISSUE_TEMPLATE"

die() { # die <message> [exit status]
  echo "error: $1" >&2
  exit "${2:-1}"
}

# print_help <script>: the `#:` lines at the top of the script.
print_help() { sed -n 's/^#: \{0,1\}//p' "$1"; }

# label_rows: the rows of the two labels.tsv (the method, then the repository), without
# comments and blank lines; a file that is missing counts as empty.
label_rows() {
  local file
  for file in "$METHOD_LABELS_FILE" "$LABELS_FILE"; do
    [ -f "$file" ] && { grep -v -e '^#' -e '^[[:space:]]*$' "$file" || true; }
  done
  return 0
}

# known_label <name>: is the label in one of the labels.tsv?
known_label() { label_rows | cut -f1 | grep -qxF -- "$1"; }

# template_sections <type>: the `##` headings of the template, in order.
template_sections() { sed -n 's/^##[[:space:]]\{1,\}\(.*[^[:space:]]\)[[:space:]]*$/\1/p' "$TEMPLATE_DIR/$1.md"; }

# section_text <body file> <heading>: the text under the heading, up to the next `##`.
section_text() {
  awk -v want="$2" '
    /^##[ \t]+/ { title = $0; sub(/^##[ \t]+/, "", title); sub(/[ \t]+$/, "", title); inside = (title == want); next }
    inside { print }' "$1"
}

# strip_comments: stdin without the guide comments of the templates: a comment that
# starts a line (after spaces), of one line or of several up to the line that ends in
# `-->`. A comment in the middle of a line or inside a fenced block (``` or ~~~) stays.
strip_comments() {
  awk '
    inside { if (index($0, "-->")) inside = 0; next }
    fence != "" {
      if ($0 ~ /^[ \t]*(```|~~~)/ && substr($0, match($0, /[`~]/), 3) == fence) fence = ""
      print; next
    }
    /^[ \t]*(```|~~~)/ { fence = substr($0, match($0, /[`~]/), 3); print; next }
    /^[ \t]*<!--/ {
      rest = $0; sub(/^[ \t]*<!--/, "", rest)
      if (!index(rest, "-->")) inside = 1
      next
    }
    { print }'
}

# priority_label <body file>: the priority label written in the "Prioridade" section.
# Prints nothing when the section is missing, empty or names more than one priority.
priority_label() {
  strip_comments <"$1" | awk '
    /^##[ \t]+/ { title = $0; sub(/^##[ \t]+/, "", title); sub(/[ \t]+$/, "", title); next }
    title == "Prioridade" { text = text " " tolower($0) }
    END {
      text = text " "
      if (text ~ /[^a-z](alta|high)[^a-z]/) { found = "priority:high"; n++ }
      if (text ~ /[^a-z](média|mÉdia|media|medium)[^a-z]/) { found = "priority:medium"; n++ }
      if (text ~ /[^a-z](baixa|low)[^a-z]/) { found = "priority:low"; n++ }
      if (n == 1) print found
    }'
}

# area_labels <body file>: the area labels of the labels.tsv the body cites, one per line,
# either by name (area:docs) or by one of the path prefixes of the label (docs/).
area_labels() {
  strip_comments <"$1" | awk -F '\t' '
    # cites(text, word, tail): word is in text, not glued to a longer path or name.
    function cites(text, word, tail,    at, before, after) {
      while ((at = index(text, word)) > 0) {
        before = at == 1 ? "" : substr(text, at - 1, 1)
        after = substr(text, at + length(word), 1)
        if (before !~ /[A-Za-z0-9_.\/-]/ && (tail == "" || after !~ tail)) return 1
        text = substr(text, at + length(word))
      }
      return 0
    }
    NR == FNR {
      if ($1 ~ /^area:/) { order[++count] = $1; paths[$1] = $4 }
      next
    }
    {
      for (i = 1; i <= count; i++) {
        label = order[i]
        if (cites($0, label, "[a-z0-9-]")) hit[label] = 1
        n = split(paths[label], prefix, ",")
        for (j = 1; j <= n; j++) if (prefix[j] != "" && cites($0, prefix[j], "")) hit[label] = 1
      }
    }
    END { for (i = 1; i <= count; i++) if (hit[order[i]]) print order[i] }
  ' <(label_rows) -
}

# lab_down_before_remove <worktree> <issue>: when the lab recorded by lab.sh is in the
# worktree, brings it down, because the folder is about to go. Returns 1 with the output
# of the down on stdout when it fails; 0 with nothing to bring down or once it is down.
lab_down_before_remove() {
  local common out
  common="$(cd "$(git rev-parse --git-common-dir)" && pwd -P)" || return 0
  [ -f "$common/method-lab" ] || return 0
  [ "$(cat "$common/method-lab")" = "$(cd "$1" && pwd -P)" ] || return 0
  out="$("$(dirname "${BASH_SOURCE[0]}")/../lab.sh" down "$2" 2>&1)" || { printf '%s' "$out"; return 1; }
}
