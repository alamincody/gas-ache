#!/usr/bin/env bash
# Type-checks and tests the Cloud Functions, then tests the Firestore rules
# against the local emulator.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
LOGS="${LOGS:-$ROOT/ci-logs}"
mkdir -p "$LOGS"
: > "$LOGS/summary.txt"
status=0

run() {
  local name="$1"; shift
  echo "::group::$name"
  if "$@" > "$LOGS/$name.log" 2>&1; then
    echo "PASS $name" | tee -a "$LOGS/summary.txt"
  else
    echo "FAIL $name" | tee -a "$LOGS/summary.txt"
    status=1
  fi
  tail -n 120 "$LOGS/$name.log"
  echo "::endgroup::"
}

cd "$ROOT/firebase/functions"
run functions-install npm ci
run functions-build npm run build
run functions-test npm test

cd "$ROOT/firebase/rules-tests"
run rules-install npm ci
run rules-test npm run test:emulator

echo "---"
cat "$LOGS/summary.txt"
exit $status
