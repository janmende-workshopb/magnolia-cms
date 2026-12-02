#!/usr/bin/env bash
# Runs one step and keeps a log in logs/<step>.log (so the output can be reviewed later).
#   scripts/run.sh 00-preflight
#   scripts/run.sh 50-deploy-magnolia all
set -o pipefail
cd "$(dirname "$0")/.." || exit 1
step="${1:?usage: scripts/run.sh <step> [args], e.g. 00-preflight}"; shift
script="scripts/${step%.sh}.sh"
[ -f "$script" ] || { echo "No such step: $script"; ls scripts/[0-9]*.sh; exit 1; }
mkdir -p logs
log="logs/${step%.sh}.log"
{ echo "### $(date '+%Y-%m-%d %H:%M:%S') $script $*"; } > "$log"
bash "$script" "$@" 2>&1 | tee -a "$log"
rc=${PIPESTATUS[0]}
echo "### exit code $rc" | tee -a "$log"
exit "$rc"
