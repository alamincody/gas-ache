#!/usr/bin/env bash
# Pushes this run's logs to a separate branch (for example ci-logs-app) so they
# can be read with plain git. Never touches main.
set -euo pipefail
BRANCH="$1"
cd "${LOGS:?}"
{
  echo "commit: ${GITHUB_SHA:-unknown}"
  echo "run: ${GITHUB_SERVER_URL:-}/${GITHUB_REPOSITORY:-}/actions/runs/${GITHUB_RUN_ID:-}"
  echo "date: $(date -u +%FT%TZ)"
} > run.txt
git init -q
git checkout -q -b "$BRANCH"
git add -A
git -c user.name="gas-ache-ci" -c user.email="ci@users.noreply.github.com" commit -qm "Logs for ${GITHUB_SHA:-unknown}"
git push -qf "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" "HEAD:$BRANCH"
