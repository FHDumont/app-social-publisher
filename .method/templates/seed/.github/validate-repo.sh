#!/usr/bin/env bash
#: validate-repo.sh: the lint and the tests of this repository (docs/process-design.md §5.1).
#:
#: Usage: .github/validate-repo.sh
#:
#: Runs the lint and the tests of this repository. The method adds nothing here: each
#: repository writes its own. Exits 1 when one of them fails.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

case "${1:-}" in
  -h|--help) sed -n 's/^#: \{0,1\}//p' "$0"; exit 0 ;;
  '') ;;
  *) echo "error: unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

# The lint and the tests of this repository go here, each one failing the script on error.

echo "validation passed"
