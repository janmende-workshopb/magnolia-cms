#!/usr/bin/env bash
# Shared helpers for the Lightsail scripts. Compatible with macOS bash 3.2.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG_FILE="$PROJECT_DIR/config.env"
STATE_DIR="$PROJECT_DIR/state"
SECRETS_DIR="$PROJECT_DIR/secrets"
KEYS_DIR="$PROJECT_DIR/keys"
BUILD_DIR="$PROJECT_DIR/build"

if [ ! -f "$CONFIG_FILE" ]; then
  echo "Missing $CONFIG_FILE - copy config.env.example to config.env and fill it in." >&2
  exit 1
fi
# shellcheck disable=SC1090
. "$CONFIG_FILE"

mkdir -p "$STATE_DIR" "$SECRETS_DIR" "$KEYS_DIR" "$BUILD_DIR"
chmod 700 "$SECRETS_DIR" "$KEYS_DIR"

# "auto" -> current public IP of this Mac
if [ "${ADMIN_CIDRS:-}" = "auto" ]; then
  ADMIN_CIDRS="$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')/32"
fi
# Domains are optional; without HOSTED_ZONE_NAME nothing is written to Route 53.
use_route53() { [ -n "${HOSTED_ZONE_NAME:-}" ]; }
# Author host name: custom domain, or <ip-with-dashes>.sslip.io once the static IP exists
author_host() {
  if [ -n "${AUTHOR_DOMAIN:-}" ]; then echo "$AUTHOR_DOMAIN"; return; fi
  local ip
  ip=$(lsail get-static-ip --static-ip-name "$AUTHOR_IP_NAME" --query 'staticIp.ipAddress' --output text 2>/dev/null || true)
  [ -n "$ip" ] && [ "$ip" != "None" ] || die "Author static IP not allocated yet (30-instances.sh)"
  echo "$(echo "$ip" | tr '.' '-').sslip.io"
}

# ---------- names ----------
DB_NAME="${PREFIX}-db"
DB_MASTER_USER="dbmasteruser"
DB_MASTER_DBNAME="maindb"
AUTHOR_NAME="${PREFIX}-author"
PUBLIC1_NAME="${PREFIX}-public1"
PUBLIC2_NAME="${PREFIX}-public2"
AUTHOR_IP_NAME="${PREFIX}-author-ip"
LB_NAME="${PREFIX}-public-lb"
CDN_NAME="${PREFIX}-cdn"
CDN_CERT_NAME="${PREFIX}-site-cert"
SSH_KEY="$KEYS_DIR/lightsail-default-${AWS_REGION}.pem"
SSH_USER="ubuntu"

# ---------- output ----------
log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m OK\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARN\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR\033[0m %s\n' "$*" >&2; exit 1; }

# ---------- AWS wrappers ----------
lsail()     { aws --profile "$AWS_PROFILE" --region "$AWS_REGION" lightsail "$@"; }
lsail_use1(){ aws --profile "$AWS_PROFILE" --region us-east-1 lightsail "$@"; }   # CDN + its certificate
r53()       { aws --profile "$AWS_PROFILE" route53 "$@"; }

require_cmd() { for c in "$@"; do command -v "$c" >/dev/null 2>&1 || die "'$c' is not installed"; done; }

# Ask before anything that costs money or changes DNS. Set ASSUME_YES=1 to skip.
confirm() {
  [ "${ASSUME_YES:-0}" = "1" ] && return 0
  printf '\n\033[1;33m?\033[0m %s\n  Type "yes" to continue: ' "$*"
  read -r answer
  [ "$answer" = "yes" ] || die "Aborted by user."
}

# random alphanumeric secret, stored once in secrets/<name>
secret() {
  local f="$SECRETS_DIR/$1"
  if [ ! -s "$f" ]; then
    LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32 > "$f"
    chmod 600 "$f"
  fi
  cat "$f"
}

# wait_until "<description>" <timeout-seconds> <command...>  (command must print the current state)
wait_for_state() {
  local what="$1" want="$2" timeout="$3"; shift 3
  local start now state
  start=$(date +%s)
  while :; do
    state=$("$@" 2>/dev/null || echo "unknown")
    [ "$state" = "$want" ] && { ok "$what is $want"; return 0; }
    now=$(date +%s)
    [ $((now - start)) -gt "$timeout" ] && die "$what still '$state' after ${timeout}s"
    printf '   %s: %s (waiting)\n' "$what" "$state"
    sleep 20
  done
}

instance_state()      { lsail get-instance --instance-name "$1" --query 'instance.state.name' --output text; }
instance_public_ip()  { lsail get-instance --instance-name "$1" --query 'instance.publicIpAddress' --output text; }
instance_private_ip() { lsail get-instance --instance-name "$1" --query 'instance.privateIpAddress' --output text; }
exists_instance()     { lsail get-instance --instance-name "$1" >/dev/null 2>&1; }

db_state()    { lsail get-relational-database --relational-database-name "$DB_NAME" --query 'relationalDatabase.state' --output text; }
db_endpoint() { lsail get-relational-database --relational-database-name "$DB_NAME" --query 'relationalDatabase.masterEndpoint.address' --output text; }

# ---------- SSH ----------
ssh_opts() {
  echo "-i $SSH_KEY -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=$STATE_DIR/known_hosts -o ConnectTimeout=15"
}
# rssh <instance-name> <command...>
rssh() {
  local name="$1"; shift
  local ip; ip=$(instance_public_ip "$name")
  # shellcheck disable=SC2046
  ssh $(ssh_opts) "$SSH_USER@$ip" "$@"
}
# rscp <local-file> <instance-name> <remote-path>
rscp() {
  local ip; ip=$(instance_public_ip "$2")
  # shellcheck disable=SC2046
  scp $(ssh_opts) "$1" "$SSH_USER@$ip:$3"
}

# ---------- Route 53 ----------
hosted_zone_id() {
  r53 list-hosted-zones-by-name --dns-name "$HOSTED_ZONE_NAME." \
    --query "HostedZones[?Name=='$HOSTED_ZONE_NAME.'].Id | [0]" --output text | sed 's|/hostedzone/||'
}
# r53_upsert <name> <type> <value> [ttl]
r53_upsert() {
  local name="$1" type="$2" value="$3" ttl="${4:-300}" zone
  zone=$(hosted_zone_id)
  [ -n "$zone" ] && [ "$zone" != "None" ] || die "Hosted zone $HOSTED_ZONE_NAME not found in Route 53"
  r53 change-resource-record-sets --hosted-zone-id "$zone" --change-batch "$(cat <<EOF
{"Changes":[{"Action":"UPSERT","ResourceRecordSet":{"Name":"$name","Type":"$type","TTL":$ttl,"ResourceRecords":[{"Value":"$value"}]}}]}
EOF
)" >/dev/null
  ok "Route 53: $name $type $value"
}

# comma-separated CIDRs -> JSON array
cidrs_json() { echo "$1" | tr ',' '\n' | sed 's/^ *//;s/ *$//' | grep -v '^$' | jq -R . | jq -s -c .; }

