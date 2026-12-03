#!/usr/bin/env bash
# Waits until author and public have finished starting.
#   scripts/wait-for-magnolia.sh [timeout-seconds]      default 1800
#   author: login page answers (200, or 302/401 = login required)
#   public: the workshop CSS is served with 200 (anonymous access works = fully started)
set -euo pipefail
AUTHOR_URL="${AUTHOR_URL:-http://localhost:8080}"
PUBLIC_URL="${PUBLIC_URL:-http://localhost:8081}"
TIMEOUT="${1:-1800}"
start=$(date +%s)

wait_for() { # label url accepted-codes
  echo "Waiting for $1 ($2) ..."
  while :; do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$2" || true)
    case " $3 " in *" $code "*) echo "  $1 is ready (HTTP $code after $(( $(date +%s) - start ))s)"; return 0 ;; esac
    if [ $(( $(date +%s) - start )) -gt "$TIMEOUT" ]; then
      echo "ERROR: $1 not ready after ${TIMEOUT}s (last HTTP status: $code)" >&2
      exit 1
    fi
    echo "  $(( $(date +%s) - start ))s  HTTP ${code:-none} - still starting"
    sleep 10
  done
}

wait_for author "$AUTHOR_URL/.magnolia/admincentral" "200 302 401"
wait_for public "$PUBLIC_URL/.resources/workshop/webresources/css/workshop.css" "200"
