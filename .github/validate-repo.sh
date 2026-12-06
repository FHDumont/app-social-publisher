#!/usr/bin/env bash
#: validate-repo.sh: the lint and the tests of this repository (docs/process-design.md §5.1).
#:
#: Usage: .github/validate-repo.sh
#:
#: Installs the dependencies from package-lock.json when node_modules is missing or
#: older than the lockfile, then runs ESLint, the TypeScript check (tsc --noEmit),
#: the Prettier check of the product (.claude/, the files of the method, stays out),
#: the Vitest suite and next build. Exits 1 when one fails.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

case "${1:-}" in
  -h|--help) sed -n 's/^#: \{0,1\}//p' "$0"; exit 0 ;;
  '') ;;
  *) echo "error: unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

if [ ! -d node_modules ] || [ package-lock.json -nt node_modules ]; then
  echo "npm ci"
  npm ci --no-audit --no-fund
fi

echo "lint"
npm run --silent lint
echo "typecheck"
npm run --silent typecheck
echo "format:check"
npx --no-install prettier --check . '!.claude/**'
echo "test"
npm run --silent test
echo "build"
NEXT_TELEMETRY_DISABLED=1 npm run --silent build

echo "validation passed"
