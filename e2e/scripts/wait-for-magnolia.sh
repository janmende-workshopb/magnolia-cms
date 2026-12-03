#!/usr/bin/env bash
# Waits until author and public have finished starting.
#   scripts/wait-for-magnolia.sh [timeout-seconds]      default 1800
# "Ready" = Magnolia answers (200, or 302/401 = login required on the author).
# While Tomcat/Magnolia is still starting, the connection fails or returns 404/503.
set -euo pipefail
AUTHOR_URL="${AUTHOR_URL:-http://localhost:8080}"
PUBLIC_URL="${PUBLIC_URL:-http://localhost:8081}"
TIMEOUT="${1:-1800}"
start=$(date +%s)

for url in "$AUTHOR_URL" "$PUBLIC_URL"; do
  probe="$url/.magnolia/admincentral"
  echo "Waiting for $url ..."
  while :; do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$probe" || true)
    case "$code" in 200|302|401) break ;; esac
    if [ $(( $(date +%s) - start )) -gt "$TIMEOUT" ]; then
      echo "ERROR: $url not ready after ${TIMEOUT}s (last HTTP status: $code)" >&2
      exit 1
    fi
    echo "  $(( $(date +%s) - start ))s  HTTP ${code:-none} - still starting"
    sleep 10
  done
  echo "  $url is ready (HTTP $code after $(( $(date +%s) - start ))s)"
done
