#!/usr/bin/env bash
# Shared by the scripts that read the sensitive paths (docs/process-design.md §6.3):
# the lines of .method/sensitive-paths (the gate, of the method) and of
# .github/sensitive-paths (the ones of the repository), and the files of a diff that
# match them. A line of those files is a path, a folder ending in / or a glob; #
# starts a comment.
# Load with: source "$HERE/lib/sensitive.sh" (in a git checkout).

# sensitive_patterns <base> <head>: the patterns of the two files of <base> and of the
# two of <head>, one per line, sorted and without repeats; nothing when none exists.
sensitive_patterns() {
  local rev file
  for rev in "$1" "$2"; do
    for file in .method/sensitive-paths .github/sensitive-paths; do
      git show "$rev:$file" 2>/dev/null || true
    done
  done |
    sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | grep -v '^$' | sort -u || true
}

# path_matches <path> <pattern>: does the path match the pattern of a line? A folder
# ending in / matches what is under it; any other line is a glob.
# shellcheck disable=SC2254  # the pattern is a glob on purpose
path_matches() {
  case "$2" in
    */) case "$1" in "$2"*) return 0 ;; esac ;;
    *) case "$1" in $2) return 0 ;; esac ;;
  esac
  return 1
}

# sensitive_touched <base> <head>: the files of the diff from the merge base of <base>
# and <head> to <head> that match a pattern, one per line.
sensitive_touched() {
  local patterns file pattern
  patterns="$(sensitive_patterns "$1" "$2")"
  [ -n "$patterns" ] || return 0
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    while IFS= read -r pattern; do
      # shellcheck disable=SC2254  # the pattern is a glob on purpose
      case "$pattern" in
        */) case "$file" in "$pattern"*) echo "$file"; break ;; esac ;;
        *) case "$file" in $pattern) echo "$file"; break ;; esac ;;
      esac
    done <<<"$patterns"
  done < <(git diff --no-renames --name-only "$1...$2")
}
