#!/usr/bin/env bash
#: adopt.sh: take the method from a tag of the template to a repository, the adopter.
#:
#: Usage:
#:   adopt.sh adopt|update [--from <owner/name>] [--tag <tag>] [--target <checkout>]
#:                         [--validate-file <file>] [--no-tests] [--pr-note <file>] [--dry-run]
#:   adopt.sh merge <pull request> [--target <checkout>]
#:   adopt.sh protect [--target <checkout>]
#:   adopt.sh readopt --keep-file <file> [--from <owner/name>] [--tag <tag>] [--target <checkout>]
#:                    [--validate-file <file>] [--no-tests] [--pr-note <file>] [--dry-run]
#:   adopt.sh try-validate --validate-file <file> [--keep-file <file>] [--from <owner/name>] [--tag <tag>]
#:                         [--target <checkout>] [--with-ci]
#:
#: The adopter is the checkout of --target (by default, the one of the current
#: folder), and the change is made from its origin/main. --from is the repository of
#: the template: by default, the first field of .github/method-origin of the checkout
#: of this script, or else the repository of that checkout. --tag is the version: by
#: default, the last release of the template. The files of the tag come by gh, as the
#: tarball, never from a local checkout.
#:
#:   adopt   on a new branch method/<tag> of the adopter: copies each "method" file of
#:           .method/manifest of the tag, creates each "seed" the adopter lacks (from
#:           .method/templates/seed/ of the tag; a seed is never overwritten), adds
#:           the hook git-guard.sh and the empty attribution to .claude/settings.json
#:           keeping the rest, puts .worktrees/ in .gitignore, writes
#:           .github/method-origin as "<owner/name> <tag>" and commits. Then it pushes
#:           the branch, opens the pull request to main and prints its URL.
#:   update  the same, and it also deletes each "method" file of the manifest of the
#:           tag in .github/method-origin of the adopter that is not in the new one.
#:           Refuses an adopter without .github/method-origin.
#:
#: --validate-file <file> is the .github/validate-repo.sh of the commit, executable: the
#: lint and the tests of the adopter, written for it. Without it, the commit keeps the
#: file of the adopter, or gets the seed of the method, which tests nothing. So the
#: three commands refuse, with exit 4 and before any push or tag (in --dry-run too,
#: after its lines), when that file is the seed of the tag and the tree as it stays has
#: a test file outside .method/: *.test.*, *.spec.*, test_*, *_test.*, or a file under
#: test/, tests/, __tests__/ or e2e/. --no-tests is for a repository with no tests: it
#: turns the refusal off. --pr-note <file> adds the file to the body of the pull request:
#: what stops running, for one.
#:
#: Before it pushes, the adopter needs a place to run the CI: a public repository runs
#: it on GitHub; a private one needs the variable CI_RUNS_ON or a runner online. With
#: none, it exits 3 without pushing and names the two ways out: ask the infra bot for
#: a runner (skill ask-bot) or "CI no GitHub" (skill ci-target).
#: --dry-run changes nothing in the adopter: it prints, one per line, "overwrite <path>"
#: for each file of the adopter the method would overwrite (one that differs from the
#: new tag and, in update, from the old one: a change of the adopter) and "delete
#: <path>" for each one update would delete, or "none"; with --validate-file, it also
#: prints "overwrite .github/validate-repo.sh" when the file differs from the one of the
#: adopter (in readopt, after the counts, and only when that file stays). Then, in the three commands (in
#: readopt, after the counts), it prints what the adopter has as the tree stays: "lab:
#: present" when scripts/lab.sh is executable (mode 100755) and "lab: missing" without
#: it (lab.sh refuses then), "deploy: present|missing" for scripts/deploy.sh (without
#: it, integrate skips the build and the deploy), with "deploy-workflow <path>" after
#: "deploy: missing" for each .github/workflows/deploy*.yml that stays (no deploy runs
#: after the merge), one line "ci-job <id>" for each
#: job of .github/workflows/ci.yml of the adopter that the ci.yml of the tag lacks, when
#: the tag has that file as a method file: the method overwrites it, so the job stops
#: running, and one line "broken-ref <file>:<line> <path>" for each path of origin/main
#: that leaves (in readopt, by the list; in update, by the manifest) and that a text
#: file that stays, outside docs/ and the .md, names on that line, with " comment" at
#: the end when the line starts with # or //. Each file is read as it stays: a method
#: file and a seed created from the tag, the validation from --validate-file, the rest
#: from origin/main. The path counts only between characters that are not of a path, or
#: right after "./". It only lists: the commands run as without it.
#:
#:   merge   runs with the adopter on main and merges the pull request of a branch
#:           method/*: waits for the check CI to appear (every ADOPT_POLL seconds, 5,
#:           up to ADOPT_CHECK_WAIT seconds, 120) and to pass (gh pr checks --watch),
#:           and refuses with no CI or a red one; then merges by rebase deleting the
#:           branch, checks that the pull request is MERGED, updates main (git pull
#:           --ff-only, git fetch --prune) and runs .method/scripts/sync-labels.sh of
#:           the adopter. Prints "merged: <URL>".
#:   protect protects main of the adopter on GitHub, as in the template: the check CI
#:           required (without requiring the branch up to date), linear history, the
#:           rules for the admins too, and the repository takes only merges by rebase.
#:   readopt the adoption of a repository that came from the method before this one, in
#:           the same repository. The keep file has one path per line, a file or a
#:           folder (with or without the final /); # starts a comment. Each file git
#:           tracks on origin/main that no line names leaves. --dry-run prints
#:           "keep <path>" and "remove <path>", one per file, then "keep: <n> files"
#:           and "remove: <n> files", then the lines of the environment (above), and
#:           changes nothing. Without --dry-run, it first
#:           tags origin/main with pre-method-vYYYY.MM.DD (.2, .3 and on when that day
#:           already has one) and pushes the tag; then, on the branch method/<tag>, one
#:           commit removes the files that leave and adopts the method, and one pull
#:           request takes it to main. Prints the tag and the URL. A keep line that
#:           names no file is a warning on stderr.
#:   try-validate runs a --validate-file on the tree as the adoption leaves it, in a
#:           temporary worktree of origin/main of the adopter (detached: no branch, no
#:           commit, no push, no tag; the checkout of the adopter is not touched). With
#:           --keep-file it is the tree of readopt (the files outside the list leave);
#:           without it, of update when the adopter has .github/method-origin, and of
#:           adopt otherwise. It applies the method of the tag, puts the file in
#:           .github/validate-repo.sh and runs it without the variable CI, printing its
#:           output and then "try: local status <s> seconds <n>". With --with-ci it runs
#:           it again with CI=true and prints "try: ci status <s> seconds <n>". It removes
#:           the worktree and exits with the status of the local run, or, with
#:           --with-ci, 0 only when both pass.
#:
#: Exits 1 on error, 2 on wrong usage, 3 with no place to run the CI and 4 when the
#: validation of the adoption would test nothing.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=.method/scripts/lib/issues.sh
source "$HERE/lib/issues.sh"

# shellcheck disable=SC2016  # the variable is for Claude Code to expand, not this script
GUARD='"$CLAUDE_PROJECT_DIR"/.method/scripts/hooks/git-guard.sh'
tmp="$(mktemp -d)"
target="" worktree=""
cleanup() {
  if [ -n "$worktree" ]; then git -C "$target" worktree remove --force "$worktree" >/dev/null 2>&1 || true; fi
  rm -rf "$tmp"
}
trap cleanup EXIT

valid_repo() { printf '%s' "$1" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$'; }
valid_tag() { printf '%s' "$1" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9._-]*$'; }

# check_manifest <file>: each line is "method <path>" or "seed <path>", with a path
# inside the repository.
check_manifest() {
  local bad
  bad="$(awk '!/^#/ && NF {
      if (NF != 2 || ($1 != "method" && $1 != "seed") || $2 ~ /^\// || $2 ~ /(^|\/)\.\.(\/|$)/ || $2 ~ /^\.git(\/|$)/) print
    }' "$1")"
  [ -z "$bad" ] || die "malformed line in the manifest of the method: $(printf '%s' "$bad" | head -n 1)"
}

# manifest_paths <manifest> <kind>: the paths of the kind (method, seed or all), sorted.
manifest_paths() {
  awk -v kind="$2" '!/^#/ && NF && (kind == "all" || $1 == kind) { print $2 }' "$1" | LC_ALL=C sort -u
}

# download <owner/name> <tag> <folder>: the files of the tag, from the tarball of GitHub.
download() {
  gh api "repos/$1/tarball/$2" >"$tmp/tarball" || die "could not download the tag $2 of $1 (gh api failed)"
  mkdir -p "$3"
  tar -xzf "$tmp/tarball" -C "$3" --strip-components 1 || die "could not unpack the tag $2 of $1"
  [ -f "$3/.method/manifest" ] || die "the tag $2 of $1 has no .method/manifest"
  check_manifest "$3/.method/manifest"
}

# blob <path>: the blob of the path in the base of the adopter, or nothing.
blob() { awk -F '\t' -v p="$1" '$1 == p { print $2; exit }' "$tmp/base.tsv"; }
hash_of() { git -C "$target" hash-object -- "$1"; }

# default_from: the origin of the method of this checkout, or the repository of it.
default_from() {
  if [ -f "$ROOT/.github/method-origin" ]; then
    awk 'NF { print $1; exit }' "$ROOT/.github/method-origin"
  else
    (cd "$ROOT" && gh repo view --json nameWithOwner --jq .nameWithOwner) ||
      die "could not read the repository of this checkout (gh repo view failed); pass --from"
  fi
}

# stays <path>: the path is in the tree as it stays (in readopt, only a kept file).
stays() {
  if [ "$command" = readopt ]; then
    awk -F '\t' -v p="$1" '$1 == "keep" && $2 == p { found = 1 } END { exit !found }' "$tmp/sorted"
  else
    [ -n "$(blob "$1")" ]
  fi
}
mode_of() { awk -F '\t' -v p="$1" '$1 == p { print $3; exit }' "$tmp/base.tsv"; }

# job_ids: the ids of the jobs of a workflow on stdin, sorted.
job_ids() {
  awk '
    /^jobs:[ \t]*(#.*)?$/ { in_jobs = 1; indent = -1; next }
    in_jobs && /^[^ \t#]/ { in_jobs = 0 }
    in_jobs && /^ +[A-Za-z0-9_-]+:[ \t]*(#.*)?$/ {
      match($0, /^ +/); n = RLENGTH
      if (indent < 0) indent = n
      if (n == indent) { id = $0; sub(/^ +/, "", id); sub(/:.*/, "", id); print id }
    }' | LC_ALL=C sort -u
}

# environment <new> <old or "">: the lab, the deploy, the workflows of a deploy that is
# missing, the jobs of the CI the adopter loses and the references to the files that leave.
environment() {
  local ci=.github/workflows/ci.yml
  tree_paths "$1" "$2" >"$tmp/tree"
  if stays scripts/lab.sh && [ "$(mode_of scripts/lab.sh)" = 100755 ]; then echo "lab: present"; else echo "lab: missing"; fi
  if stays scripts/deploy.sh; then echo "deploy: present"; else
    echo "deploy: missing"
    { grep -E '^\.github/workflows/deploy[^/]*\.yml$' "$tmp/tree" || true; } | sed 's/^/deploy-workflow /'
  fi
  if manifest_paths "$1/.method/manifest" method | grep -qxF -- "$ci" && stays "$ci"; then
    LC_ALL=C comm -23 <(git show "$base:$ci" | job_ids) <(if [ -f "$1/$ci" ]; then job_ids <"$1/$ci"; fi) |
      sed 's/^/ci-job /'
  fi
  broken_refs "$1"
}

# broken_refs <new>: "broken-ref <file>:<line> <path>", with " comment" when the line
# starts with # or //, for each path of the base that leaves the tree ($tmp/tree) and
# that a text file of the tree, outside docs/ and the .md, names. Each file is read as
# it stays: a method file and a seed created from the tag, the validation from
# --validate-file, the rest from the base. A path counts only between characters that
# are not of a path, or right after "./".
broken_refs() {
  local new="$1" path
  LC_ALL=C comm -23 <(cut -f 1 "$tmp/base.tsv" | LC_ALL=C sort -u) "$tmp/tree" >"$tmp/leaving"
  [ -s "$tmp/leaving" ] || return 0
  { grep -v -e '^docs/' -e '\.md$' "$tmp/tree" || true; } >"$tmp/scan"
  {
    manifest_paths "$new/.method/manifest" method | awk -v d="$new" '{ print $0 "\t" d "/" $0 }'
    while IFS= read -r path; do
      { [ -n "$validate_file" ] && [ "$path" = "$VALIDATE" ]; } || stays "$path" || printf '%s\t%s\n' "$path" "$new/.method/templates/seed/$path"
    done < <(manifest_paths "$new/.method/manifest" seed)
    [ -z "$validate_file" ] || printf '%s\t%s\n' "$VALIDATE" "$validate_file"
  } >"$tmp/overlay"
  {
    { git grep --no-color -I -n -z -F -f "$tmp/leaving" "$base" || true; } | tr '\0' '\t' |
      awk -v b="$base:" 'index($0, b) == 1 { print "b\t" substr($0, length(b) + 1) }'
    while IFS=$'\t' read -r path src; do
      [ -f "$src" ] || continue
      { grep -I -n -F -f "$tmp/leaving" -- "$src" || true; } |
        awk -v f="$path" '{ i = index($0, ":"); print "o\t" f "\t" substr($0, 1, i - 1) "\t" substr($0, i + 1) }'
    done <"$tmp/overlay"
  } | awk -F '\t' '
    FILENAME == ARGV[1] { leaving[++n] = $0; next }
    FILENAME == ARGV[2] { scan[$0] = 1; next }
    FILENAME == ARGV[3] { overlay[$1] = 1; next }
    {
      file = $2; line = $3
      if (!(file in scan) || ($1 == "b" && (file in overlay))) next
      text = $0; sub(/^[^\t]*\t[^\t]*\t[^\t]*\t/, "", text)
      lead = text; sub(/^[ \t]+/, "", lead)
      note = (lead ~ /^(#|\/\/)/) ? " comment" : ""
      for (i = 1; i <= n; i++) {
        p = leaving[i]; at = 0
        while ((k = index(substr(text, at + 1), p)) > 0) {
          at += k
          before = at > 1 ? substr(text, at - 1, 1) : ""
          after = substr(text, at + length(p), 1)
          if ((before !~ /[A-Za-z0-9_.\/-]/ || (at > 2 && substr(text, at - 2, 2) == "./")) && after !~ /[A-Za-z0-9_.\/-]/) {
            print file "\t" line "\t" p "\t" note; break
          }
        }
      }
    }' "$tmp/leaving" "$tmp/scan" "$tmp/overlay" - |
    LC_ALL=C sort -t $'\t' -k1,1 -k2,2n -k3,3 |
    awk -F '\t' '{ print "broken-ref " $1 ":" $2 " " $3 $4 }'
}

VALIDATE=.github/validate-repo.sh
# validate_plan: the overwrite of the validation of the adopter by --validate-file.
validate_plan() {
  [ -n "$validate_file" ] && stays "$VALIDATE" || return 0
  [ "$(blob "$VALIDATE")" = "$(hash_of "$validate_file")" ] || echo "overwrite $VALIDATE"
}

# tree_paths <new> <old or "">: the paths of the tree as it stays, with the method.
tree_paths() {
  {
    if [ "$command" = readopt ]; then awk -F '\t' '$1 == "keep" { print $2 }' "$tmp/sorted"; else cut -f 1 "$tmp/base.tsv"; fi
    manifest_paths "$1/.method/manifest" all
  } | LC_ALL=C sort -u | if [ -n "$2" ]; then LC_ALL=C comm -23 - <(removed_paths "$1" "$2"); else cat; fi
}

# test_files <new> <old or "">: the test files of the tree as it stays, outside .method/.
test_files() {
  tree_paths "$1" "$2" | awk '
    /^\.method\// { next }
    {
      name = $0; sub(/.*\//, "", name)
      if ($0 ~ /(^|\/)(test|tests|__tests__|e2e)\// || name ~ /\.(test|spec)\./ || name ~ /^test_/ || name ~ /_test\./) print
    }'
}

# refuse_untested <new> <old or "">: exit 4 when the validation of the commit is the
# seed of the tag and the tree as it stays has a test file.
refuse_untested() {
  local seed="$1/.method/templates/seed/$VALIDATE" final found
  [ "$no_tests" = 0 ] && [ -f "$seed" ] || return 0
  if [ -n "$validate_file" ]; then final="$(hash_of "$validate_file")"
  elif stays "$VALIDATE"; then final="$(blob "$VALIDATE")"
  else final="$(hash_of "$seed")"; fi
  [ "$final" = "$(hash_of "$seed")" ] || return 0
  found="$(test_files "$1" "$2" | head -n 1)"
  [ -n "$found" ] || return 0
  echo "error: the $VALIDATE of the adoption is the seed of the method, which tests nothing, but the repository has tests ($found); nothing was pushed or tagged" >&2
  echo "write the validation of the repository and pass it with --validate-file <file>, or pass --no-tests if the repository has no tests" >&2
  exit 4
}

# plan <new> <old or "">: the "overwrite <path>" and "delete <path>" lines.
plan() {
  local new="$1" old="$2" path have
  while IFS= read -r path; do
    have="$(blob "$path")"
    [ -n "$have" ] || continue
    [ "$have" != "$(hash_of "$new/$path")" ] || continue
    if [ -n "$old" ] && manifest_paths "$old/.method/manifest" method | grep -qxF -- "$path" &&
      [ -f "$old/$path" ] && [ "$have" = "$(hash_of "$old/$path")" ]; then
      continue
    fi
    echo "overwrite $path"
  done < <(manifest_paths "$new/.method/manifest" method)
  [ -n "$old" ] || return 0
  while IFS= read -r path; do
    [ -z "$(blob "$path")" ] || echo "delete $path"
  done < <(removed_paths "$new" "$old")
}

# removed_paths <new> <old>: the method files of the old manifest that left the new one.
removed_paths() {
  LC_ALL=C comm -23 <(manifest_paths "$2/.method/manifest" method) <(manifest_paths "$1/.method/manifest" all)
}

# merge_settings <file>: the hook git-guard.sh and the empty attribution, keeping the rest.
merge_settings() {
  local file="$1"
  mkdir -p "$(dirname "$file")"
  [ -f "$file" ] || echo '{}' >"$file"
  jq --arg cmd "$GUARD" '
    .attribution = ((.attribution // {}) + {commit: "", pr: ""})
    | if ([.hooks.PreToolUse[]?.hooks[]?.command] | index($cmd)) != null then .
      else .hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{matcher: "Bash", hooks: [{type: "command", command: $cmd}]}])
      end' "$file" >"$tmp/settings.json" ||
    die "the .claude/settings.json of the adopter is not valid JSON"
  cat "$tmp/settings.json" >"$file"
}

# apply <new> <old or ""> <worktree>: the method in the worktree, staged by name.
apply() {
  local new="$1" old="$2" wt="$3" path
  : >"$tmp/stage"
  while IFS= read -r path; do
    [ -f "$new/$path" ] || die "the manifest of the tag lists $path, but the tag has no such file"
    mkdir -p "$(dirname "$wt/$path")"
    rm -f "$wt/$path"
    cp -p "$new/$path" "$wt/$path"
    echo "$path" >>"$tmp/stage"
  done < <(manifest_paths "$new/.method/manifest" method)
  if [ -n "$old" ]; then
    while IFS= read -r path; do
      [ ! -e "$wt/$path" ] || git -C "$wt" rm -q -- "$path"
    done < <(removed_paths "$new" "$old")
  fi
  while IFS= read -r path; do
    [ ! -e "$wt/$path" ] || continue
    [ -f "$new/.method/templates/seed/$path" ] || die "the tag has no content for the seed $path"
    mkdir -p "$(dirname "$wt/$path")"
    cp -p "$new/.method/templates/seed/$path" "$wt/$path"
    echo "$path" >>"$tmp/stage"
  done < <(manifest_paths "$new/.method/manifest" seed)
  if [ -n "$validate_file" ]; then
    mkdir -p "$wt/.github"
    rm -f "$wt/.github/validate-repo.sh"
    cp "$validate_file" "$wt/.github/validate-repo.sh"
    chmod 755 "$wt/.github/validate-repo.sh"
    echo .github/validate-repo.sh >>"$tmp/stage"
  fi
  merge_settings "$wt/.claude/settings.json"
  local ignore="$wt/.gitignore"
  if ! { [ -f "$ignore" ] && grep -qxE '/?\.worktrees/?' "$ignore"; }; then
    if [ -s "$ignore" ] && [ -n "$(tail -c 1 "$ignore")" ]; then echo >>"$ignore"; fi
    echo '.worktrees/' >>"$ignore"
  fi
  mkdir -p "$wt/.github"
  printf '%s %s\n' "$from" "$tag" >"$wt/.github/method-origin"
  printf '%s\n' .claude/settings.json .gitignore .github/method-origin >>"$tmp/stage"
  local files=()
  while IFS= read -r path; do files+=("$path"); done <"$tmp/stage"
  git -C "$wt" add -- "${files[@]}"
}

# ci_ready: the adopter has a place to run the CI, or the script exits 3.
ci_ready() {
  local info slug private online
  info="$(gh repo view --json nameWithOwner,isPrivate --jq '"\(.nameWithOwner) \(.isPrivate)"')" ||
    die "could not read the repository of the adopter (gh repo view failed)"
  read -r slug private <<<"$info"
  [ "$private" = true ] || return 0
  if gh variable list --repo "$slug" --json name --jq '.[].name' | grep -qxF CI_RUNS_ON; then return 0; fi
  online="$(gh api "repos/$slug/actions/runners" --jq '[.runners[] | select(.status == "online")] | length' 2>/dev/null || echo 0)"
  [ "${online:-0}" -gt 0 ] && return 0
  echo "error: $slug has no runner online and no variable CI_RUNS_ON, so the CI of the pull request would never run; nothing was pushed" >&2
  echo "either ask the infra bot for a runner (skill ask-bot) or run the CI on GitHub (skill ci-target, \"CI no GitHub\"), then run it again" >&2
  exit 3
}

# enter_target: the root of the checkout of the adopter, as the current folder.
enter_target() {
  target="$(cd "${target:-.}" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null)" ||
    die "the target is not a git checkout: ${target:-.}"
  cd "$target"
}

# prepare: the checkout of the adopter, its origin/main and the files of it in base.tsv.
prepare() {
  enter_target
  git fetch -q origin || die "git fetch origin failed in $target"
  base="$(git rev-parse -q --verify origin/main)" || die "the adopter has no origin/main"
  git -c core.quotePath=false ls-tree -r --full-tree "$base" | awk -F '\t' '{ split($1, f, " "); print $2 "\t" f[3] "\t" f[1] }' >"$tmp/base.tsv"
}

# resolve: --from and --tag, with their defaults, and the files of the tag in $tmp/new.
resolve() {
  [ -n "$from" ] || from="$(default_from)"
  valid_repo "$from" || die "not a repository <owner/name>: $from" 2
  if [ -z "$tag" ]; then
    tag="$(gh release view --repo "$from" --json tagName --jq .tagName)" ||
      die "could not read the last release of $from (gh release view failed); pass --tag"
  fi
  valid_tag "$tag" || die "not a tag: $tag" 2
  download "$from" "$tag" "$tmp/new"
}

# check_branch: the branch method/<tag> is new, here and on origin.
check_branch() {
  branch="method/$tag"
  ! git show-ref -q --verify "refs/heads/$branch" || die "the branch $branch already exists in the adopter"
  [ -z "$(git ls-remote --heads origin "$branch")" ] || die "the branch $branch already exists on origin"
}

# open_branch: the branch method/<tag> from the base, in a worktree of its own.
open_branch() {
  check_branch
  worktree="$tmp/worktree"
  git worktree add -q -b "$branch" "$worktree" "$base" || die "could not create the branch $branch"
}

# publish <commit message> <title> <body>: the commit, the push and the pull request,
# with the --pr-note at the end of the body.
publish() {
  local body="$3"
  [ -z "$pr_note" ] || body="$body"$'\n\n'"$(cat "$pr_note")"
  git -C "$worktree" commit -q -m "$1" || die "the commit on $branch failed"
  git -C "$worktree" push -q -u origin "$branch" || die "the push of $branch failed; the commit is on the local branch"
  gh pr create --base main --head "$branch" --title "$2" --body "$body" ||
    die "the pull request was not opened (gh pr create failed); the branch $branch is pushed"
}

# sort_kept <keep file>: "keep<TAB><path>" or "remove<TAB><path>" for each file of the
# base, in $tmp/sorted; a keep line that names no file is a warning on stderr.
sort_kept() {
  awk -F '\t' '
    NR == FNR {
      line = $0; sub(/^[ \t]+/, "", line); sub(/[ \t]+$/, "", line)
      if (line == "" || line ~ /^#/) next
      sub(/\/+$/, "", line)
      keep[++n] = line; next
    }
    {
      kept = 0
      for (i = 1; i <= n; i++) if ($1 == keep[i] || index($1, keep[i] "/") == 1) { kept = 1; used[i] = 1 }
      print (kept ? "keep" : "remove") "\t" $1
    }
    END { for (i = 1; i <= n; i++) if (!used[i]) print "warning: the keep line " keep[i] " names no file" > "/dev/stderr" }
  ' "$1" "$tmp/base.tsv" >"$tmp/sorted"
}

# run_try <local|ci>: one run of the validation in the worktree, with its line.
run_try() {
  local start="$SECONDS" status=0
  if [ "$1" = ci ]; then
    (cd "$worktree" && CI=true ./.github/validate-repo.sh </dev/null) || status=$?
  else
    (cd "$worktree" && env -u CI ./.github/validate-repo.sh </dev/null) || status=$?
  fi
  echo "try: $1 status $status seconds $((SECONDS - start))"
  return "$status"
}

# try_validate: the validation on the tree as it stays, in a temporary worktree.
try_validate() {
  local local_status=0 ci_status=0
  worktree="$tmp/try"
  git worktree add -q --detach "$worktree" "$base" || die "could not create the temporary worktree"
  if [ "$command" = readopt ]; then
    awk -F '\t' '$1 == "remove" { print $2 }' "$tmp/sorted" >"$tmp/remove"
    if [ -s "$tmp/remove" ]; then
      git --literal-pathspecs -C "$worktree" rm -q --pathspec-from-file="$tmp/remove" || die "could not remove the files that leave"
    fi
  fi
  apply "$tmp/new" "$old" "$worktree"
  run_try local || local_status=$?
  if [ "$with_ci" = 1 ]; then run_try ci || ci_status=$?; fi
  git worktree remove --force "$worktree" && worktree=""
  [ "$local_status" = 0 ] || exit "$local_status"
  exit "$ci_status"
}

# tag_old_state: the tag pre-method-vYYYY.MM.DD on the base, pushed.
tag_old_state() {
  local day remote next
  day="$(date +%Y.%m.%d)"
  pre="pre-method-v$day" next=2
  remote="$(git ls-remote --tags origin 'pre-method-*' | awk '{ sub("^refs/tags/", "", $2); sub("\\^\\{\\}$", "", $2); print $2 }')" ||
    die "could not list the tags of origin (git ls-remote failed)"
  while git rev-parse -q --verify "refs/tags/$pre" >/dev/null || grep -qxF -- "$pre" <<<"$remote"; do
    pre="pre-method-v$day.$next" next=$((next + 1))
  done
  git tag "$pre" "$base" || die "could not create the tag $pre"
  git push -q origin "refs/tags/$pre" || die "the push of the tag $pre failed; nothing was removed"
  echo "tag: $pre"
}

# merge_pr <number>: the merge of the pull request of the adoption.
merge_pr() {
  local number="$1" head current state url
  case "$number" in ''|*[!0-9]*) die "merge needs the number of the pull request" 2 ;; esac
  enter_target
  current="$(git symbolic-ref --short -q HEAD || true)"
  [ "$current" = main ] || die "run it with the adopter on main (now on: ${current:-a detached HEAD})"
  head="$(gh pr view "$number" --json headRefName --jq .headRefName)" ||
    die "could not read the pull request #$number (gh pr view failed)"
  case "$head" in
    method/*) ;;
    *) die "the pull request #$number is on the branch $head, not method/*" ;;
  esac
  local poll="${ADOPT_POLL:-5}" check_wait="${ADOPT_CHECK_WAIT:-120}" start="$SECONDS"
  until gh pr checks "$number" --json name --jq '.[].name' 2>/dev/null | grep -qxF CI; do
    [ $((SECONDS - start)) -lt "$check_wait" ] ||
      die "no check CI appeared on the pull request #$number in ${check_wait}s; nothing was merged"
    sleep "$poll"
  done
  gh pr checks "$number" --watch >/dev/null || die "the check CI of the pull request #$number failed; nothing was merged"
  gh pr merge "$number" --rebase --delete-branch >/dev/null ||
    die "the merge of the pull request #$number failed (gh pr merge)"
  state="$(gh pr view "$number" --json state --jq .state)" || die "could not read the state of the pull request #$number"
  [ "$state" = MERGED ] || die "the pull request #$number is $state after the merge, not MERGED"
  git pull -q --ff-only || die "main was not updated (git pull --ff-only failed)"
  git fetch -q --prune || die "the pull request #$number is MERGED, but the remote references were not pruned (git fetch --prune failed)"
  [ -x .method/scripts/sync-labels.sh ] || die "the pull request #$number is MERGED, but main has no .method/scripts/sync-labels.sh"
  .method/scripts/sync-labels.sh || die "the pull request #$number is MERGED, but the labels were not synced (sync-labels.sh failed)"
  url="$(gh pr view "$number" --json url --jq .url)" || die "could not read the URL of the pull request #$number"
  echo "merged: $url"
}

# protect_main: the protection of main, as in the template.
protect_main() {
  local slug
  enter_target
  slug="$(gh repo view --json nameWithOwner --jq .nameWithOwner)" ||
    die "could not read the repository of the adopter (gh repo view failed)"
  gh api -X PUT "repos/$slug/branches/main/protection" --input - >/dev/null <<'EOF' ||
{"required_status_checks":{"strict":false,"contexts":["CI"]},"enforce_admins":true,"required_pull_request_reviews":null,"restrictions":null,"required_linear_history":true}
EOF
    die "could not protect main of $slug (gh api failed; it needs admin access, and a private repository a plan that protects branches)"
  gh api -X PATCH "repos/$slug" -F allow_rebase_merge=true -F allow_squash_merge=false -F allow_merge_commit=false >/dev/null ||
    die "main of $slug is protected, but the merge methods were not set (gh api failed)"
  echo "protected: main of $slug (check CI required, linear history, merge by rebase only)"
}

command="${1:-}"
case "$command" in
  -h|--help) print_help "$0"; exit 0 ;;
  merge|protect)
    shift
    number=""
    if [ "$command" = merge ]; then number="${1:-}"; [ $# -eq 0 ] || shift; fi
    while [ $# -gt 0 ]; do
      case "$1" in
        --target) [ $# -ge 2 ] || die "--target needs a value" 2; target="$2"; shift 2 ;;
        *) die "unknown option: $1 (see --help)" 2 ;;
      esac
    done
    if [ "$command" = merge ]; then merge_pr "${number#\#}"; else protect_main; fi
    exit 0
    ;;
  adopt|update|readopt|try-validate) shift ;;
  '') die "usage: adopt.sh adopt|update|merge|protect|readopt|try-validate (see --help)" 2 ;;
  *) die "unknown command: $command (see --help)" 2 ;;
esac

from="" tag="" dry=0 keep_file="" validate_file="" no_tests=0 pr_note="" with_ci=0 try=0
while [ $# -gt 0 ]; do
  case "$1" in
    --keep-file)
      [ "$command" = readopt ] || [ "$command" = try-validate ] || die "--keep-file is only for readopt and try-validate" 2
      [ $# -ge 2 ] || die "--keep-file needs a value" 2
      [ -f "$2" ] || die "no such file: $2" 2
      cp "$2" "$tmp/keep"; keep_file="$tmp/keep"; shift 2 ;;
    --from) [ $# -ge 2 ] || die "--from needs a value" 2; from="$2"; shift 2 ;;
    --tag) [ $# -ge 2 ] || die "--tag needs a value" 2; tag="$2"; shift 2 ;;
    --target) [ $# -ge 2 ] || die "--target needs a value" 2; target="$2"; shift 2 ;;
    --validate-file)
      [ $# -ge 2 ] || die "--validate-file needs a value" 2
      [ -f "$2" ] || die "no such file: $2" 2
      cp "$2" "$tmp/validate"; validate_file="$tmp/validate"; shift 2 ;;
    --no-tests) [ "$command" != try-validate ] || die "--no-tests is not for try-validate" 2; no_tests=1; shift ;;
    --pr-note)
      [ "$command" != try-validate ] || die "--pr-note is not for try-validate" 2
      [ $# -ge 2 ] || die "--pr-note needs a value" 2
      [ -f "$2" ] || die "no such file: $2" 2
      cp "$2" "$tmp/pr-note"; pr_note="$tmp/pr-note"; shift 2 ;;
    --with-ci) [ "$command" = try-validate ] || die "--with-ci is only for try-validate" 2; with_ci=1; shift ;;
    --dry-run) [ "$command" != try-validate ] || die "--dry-run is not for try-validate" 2; dry=1; shift ;;
    *) die "unknown option: $1 (see --help)" 2 ;;
  esac
done

[ "$command" != readopt ] || [ -n "$keep_file" ] || die "readopt needs --keep-file <file>" 2
if [ "$command" = try-validate ]; then
  [ -n "$validate_file" ] || die "try-validate needs --validate-file <file>" 2
  try=1
fi
prepare
if [ "$try" = 1 ]; then
  if [ -n "$keep_file" ]; then command=readopt
  elif [ -n "$(blob .github/method-origin)" ]; then command=update
  else command=adopt; fi
fi
if [ -n "$(blob .method/manifest)" ] && [ -z "$(blob .github/method-origin)" ]; then
  die "the target is the template itself (it has .method/manifest and no .github/method-origin)"
fi
old=""
if [ "$command" = update ]; then
  origin_line="$(git show "$base:.github/method-origin" 2>/dev/null | awk 'NF' || true)"
  [ -n "$origin_line" ] || die "the adopter has no .github/method-origin; adopt it first"
  read -r old_from old_tag rest <<<"$origin_line"
  if [ -n "$rest" ] || ! valid_repo "$old_from" || ! valid_tag "${old_tag:-}"; then
    die "malformed .github/method-origin: expected one line \"<owner/name> <tag>\""
  fi
fi
[ "$command" != readopt ] || sort_kept "$keep_file"
resolve
if [ "$command" = update ]; then
  if [ "$old_from $old_tag" = "$from $tag" ]; then old="$tmp/new"; else old="$tmp/old"; download "$old_from" "$old_tag" "$old"; fi
fi
[ "$try" = 0 ] || try_validate

if [ "$dry" = 1 ]; then
  if [ "$command" = readopt ]; then
    awk -F '\t' '$1 == "keep" { print "keep " $2 }' "$tmp/sorted"
    awk -F '\t' '$1 == "remove" { print "remove " $2 }' "$tmp/sorted"
    echo "keep: $(grep -c '^keep' "$tmp/sorted" || true) files"
    echo "remove: $(grep -c '^remove' "$tmp/sorted" || true) files"
    validate_plan
  else
    { plan "$tmp/new" "$old"; validate_plan; } >"$tmp/plan"
    if [ -s "$tmp/plan" ]; then cat "$tmp/plan"; else echo none; fi
  fi
  environment "$tmp/new" "$old"
  refuse_untested "$tmp/new" "$old"
  exit 0
fi

refuse_untested "$tmp/new" "$old"

ci_ready
if [ "$command" = readopt ]; then
  check_branch
  tag_old_state
  open_branch
  awk -F '\t' '$1 == "remove" { print $2 }' "$tmp/sorted" >"$tmp/remove"
  if [ -s "$tmp/remove" ]; then
    git --literal-pathspecs -C "$worktree" rm -q --pathspec-from-file="$tmp/remove" || die "could not remove the files that leave"
  fi
else
  open_branch
fi
apply "$tmp/new" "$old" "$worktree"
if git -C "$worktree" diff --cached --quiet; then
  git worktree remove --force "$worktree" && worktree=""
  git branch -q -D "$branch"
  echo "the adopter is already at $from $tag: nothing to change"
  exit 0
fi
if [ "$command" = readopt ]; then
  publish "chore(method): readopt the method from $from $tag" "Readota o método ($tag)" \
    "Readota o método de \`$from\`, na versão \`$tag\`, pelo \`.method/scripts/adopt.sh\`: fica só a lista do que fica ($(grep -c '^keep' "$tmp/sorted" || true) arquivos), saem $(grep -c '^remove' "$tmp/sorted" || true) arquivos do estado antigo e entram o método e as sementes que faltavam. O estado antigo está na tag \`$pre\`."
elif [ "$command" = adopt ]; then
  publish "chore(method): adopt the method from $from $tag" "Adota o método ($tag)" \
    "Adota o método de \`$from\`, na versão \`$tag\`, pelo \`.method/scripts/adopt.sh\`: os arquivos do método, as sementes que faltavam, o hook no \`.claude/settings.json\` e a origem do método."
else
  publish "chore(method): update the method to $from $tag" "Atualiza o método para $tag" \
    "Atualiza o método de \`$old_tag\` para \`$tag\` (\`$from\`), pelo \`.method/scripts/adopt.sh\`: sobrescreve os arquivos do método, apaga os que saíram do manifesto e cria as sementes que faltavam."
fi
