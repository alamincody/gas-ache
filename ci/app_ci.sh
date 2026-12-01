#!/usr/bin/env bash
# Builds and checks the Flutter app. Runs every phase even if an earlier one
# fails, so one run reports every problem. Exit code is non-zero if any failed.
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
  elif [[ "$name" == build-* ]] && grep -qE "status code (429|5[0-9][0-9])|Could not GET|Connection reset|timed out" "$LOGS/$name.log"; then
    # Package servers sometimes rate-limit CI machines; wait and try once more.
    echo "RETRY $name (network)" | tee -a "$LOGS/summary.txt"
    sleep 90
    if "$@" > "$LOGS/$name.log" 2>&1; then
      echo "PASS $name" | tee -a "$LOGS/summary.txt"
    else
      echo "FAIL $name" | tee -a "$LOGS/summary.txt"
      status=1
    fi
  else
    echo "FAIL $name" | tee -a "$LOGS/summary.txt"
    status=1
  fi
  tail -n 120 "$LOGS/$name.log"
  echo "::endgroup::"
}

cd "$ROOT/app"
flutter --version > "$LOGS/flutter-version.log" 2>&1

run areas-match cmp ../shared/areas.json assets/areas.json
run create flutter create --org com.gasache --project-name gas_ache --platforms android,ios .
# `flutter create` adds a sample counter test when none exists; it doesn't apply here.
if [ -f test/widget_test.dart ] && grep -q "MyApp" test/widget_test.dart; then rm test/widget_test.dart; fi
run prepare python3 tool/prepare_platforms.py
run pub-get flutter pub get
run icons dart run flutter_launcher_icons
run analyze flutter analyze --no-fatal-infos
run test flutter test --reporter expanded

DEFINES=()
[ -n "${SUPPORT_EMAIL:-}" ] && DEFINES+=("--dart-define=SUPPORT_EMAIL=$SUPPORT_EMAIL")
[ -n "${ADMOB_REWARDED_ANDROID:-}" ] && DEFINES+=("--dart-define=ADMOB_REWARDED_ANDROID=$ADMOB_REWARDED_ANDROID")

if [ "${SKIP_BUILD:-0}" != "1" ]; then
  run build-apk flutter build apk --release "${DEFINES[@]}"
  if [ -f android/key.properties ]; then
    run build-aab flutter build appbundle --release "${DEFINES[@]}"
  fi
fi

echo "---"
cat "$LOGS/summary.txt"
exit $status
