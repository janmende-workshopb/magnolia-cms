#!/usr/bin/env bash
# Follows the CloudWatch log of a Magnolia task:  ecs/logs.sh author|public1 [since, e.g. 30m]
. "$(dirname "$0")/lib.sh"
who="${1:-author}"
awsr logs tail "/ecs/$PREFIX" --log-stream-name-prefix "$who/" --since "${2:-30m}" --follow --format short
