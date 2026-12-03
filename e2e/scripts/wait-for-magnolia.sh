#!/usr/bin/env bash
# Waits until author and public have finished starting (workshop CSS is served).
#   scripts/wait-for-magnolia.sh [timeout-seconds]      default 1800
set -euo pipefail
AUTHOR_URL="${AUTHOR_URL:-http://localhost:8080}"
PUBLIC_URL="${PUBLIC_URL:-http://localhost:8081}"
TIMEOUT="${1:-1800}"
start=$(date +%s)

for url in "$AUTHOR_URL" "$PUBLIC_URL"; do
  probe="$url/.resources/workshop/webresources/css/workshop.css"
  echo "Waiting for $url ..."
  until [ "$(curl -s -o /dev/null -w '%{http_code}' "$probe" || true)" = "200" ]; do
    if [ $(( $(date +%s) - start )) -gt "$TIMEOUT" ]; then
      echo "ERROR: $url not ready after ${TIMEOUT}s" >&2
      exit 1
    fi
    sleep 10
  done
  echo "  $url is ready ($(( $(date +%s) - start ))s)"
done
