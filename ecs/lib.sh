#!/usr/bin/env bash
# Shared helpers for the ECS demo scripts (macOS bash 3.2 compatible).
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_FILE="$PROJECT_DIR/config.env"
STATE_DIR="$PROJECT_DIR/state"
STATE_FILE="$STATE_DIR/ecs.env"
TEMPLATE="$PROJECT_DIR/ecs/stack.yaml"

[ -f "$CONFIG_FILE" ] || { echo "Missing $CONFIG_FILE (copy config.env.example)" >&2; exit 1; }
# shellcheck disable=SC1090
. "$CONFIG_FILE"
mkdir -p "$STATE_DIR"
# shellcheck disable=SC1090
[ -f "$STATE_FILE" ] && . "$STATE_FILE"

STACK="${PREFIX}-demo"
ECR_REPO="${PREFIX}/magnolia"

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m OK\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR\033[0m %s\n' "$*" >&2; exit 1; }

awsr() { aws --profile "$AWS_PROFILE" --region "$AWS_REGION" "$@"; }

confirm() {
  [ "${ASSUME_YES:-0}" = "1" ] && return 0
  printf '\n\033[1;33m?\033[0m %s\n  Type "yes" to continue: ' "$*"
  read -r answer
  [ "$answer" = "yes" ] || die "Aborted by user."
}

# "auto" or CIDRs -> comma-separated plain IPv4 addresses for the CloudFront allow-list
admin_ips() {
  local v="${ADMIN_CIDRS:-auto}"
  if [ "$v" = "auto" ]; then curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]'; return; fi
  echo "$v" | tr ',' '\n' | sed 's/^ *//;s/ *$//;s|/32$||' | grep -v '^$' | paste -sd, -
}

set_state() { # key value  (rewrites the key in state/ecs.env)
  touch "$STATE_FILE"
  grep -v "^$1=" "$STATE_FILE" > "$STATE_FILE.tmp" || true
  echo "$1=\"$2\"" >> "$STATE_FILE.tmp"
  mv "$STATE_FILE.tmp" "$STATE_FILE"
  eval "$1=\"\$2\""
}

stack_output() {
  awsr cloudformation describe-stacks --stack-name "$STACK" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue | [0]" --output text
}

# deploy_stack <author 0|1> <public 0|1>
deploy_stack() {
  [ -n "${IMAGE_URI:-}" ] || die "No image pushed yet - run ecs/10-build-push.sh"
  [ -n "${VPC_ID:-}" ] || die "Run ecs/00-preflight.sh first"
  log "Deploying stack $STACK (author=$1, public=$2, image ${IMAGE_URI##*:})"
  awsr cloudformation deploy \
    --stack-name "$STACK" \
    --template-file "$TEMPLATE" \
    --capabilities CAPABILITY_IAM \
    --no-fail-on-empty-changeset \
    --tags project=magnolia-demo \
    --parameter-overrides \
      Prefix="$PREFIX" \
      VpcId="$VPC_ID" \
      SubnetIds="$SUBNET_IDS" \
      ImageUri="$IMAGE_URI" \
      AdminIps="$(admin_ips)" \
      CloudFrontPrefixListId="$CF_PREFIX_LIST" \
      DbEngineVersion="$DB_ENGINE_VERSION" \
      UseSpot="${USE_SPOT:-true}" \
      AuthorDesiredCount="$1" \
      PublicDesiredCount="$2"
  ok "Stack $STACK is up to date"
}

# wait_magnolia <stream-prefix: author|public1> [timeout-seconds]
# Waits for Tomcat's "Server startup in" line in CloudWatch Logs (Magnolia is initialised by then).
wait_magnolia() {
  local who="$1" timeout="${2:-2700}" start now
  start=$(date +%s)
  log "Waiting for Magnolia ($who) to finish starting - first start installs all modules (10-30 min)"
  while :; do
    if awsr logs filter-log-events --log-group-name "/ecs/$PREFIX" --log-stream-name-prefix "$who/" \
         --start-time "$(( (start - 120) * 1000 ))" --filter-pattern '"Server startup in"' \
         --query 'events[0].message' --output text 2>/dev/null | grep -q 'Server startup'; then
      ok "$who started"
      return 0
    fi
    now=$(date +%s)
    [ $((now - start)) -gt "$timeout" ] && die "$who not started after ${timeout}s - check: ecs/logs.sh $who"
    printf '   %s: starting (%d min)\n' "$who" $(((now - start) / 60))
    sleep 30
  done
}
