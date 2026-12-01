#!/usr/bin/env bash
# Shared by the memory scripts: the files of the project memory written by the planning
# (docs/process-design.md §11.2), relative to the root of the checkout.
# Load with: source "$HERE/lib/memory.sh" (after lib/issues.sh).

# shellcheck disable=SC2034  # used by the scripts that load this file
MEMORY_PATHS=(CONTEXT.md docs/reference docs/adr docs/repo-notes.md)

# checkout_root: the root of the git checkout of the current folder.
checkout_root() {
  git rev-parse --show-toplevel 2>/dev/null || die "not inside a git checkout"
}
