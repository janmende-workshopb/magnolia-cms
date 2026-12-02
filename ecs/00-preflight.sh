#!/usr/bin/env bash
# Checks tools, AWS access and quotas; finds the default VPC, subnets, CloudFront prefix list
# and the current PostgreSQL 16 version. Creates nothing.
. "$(dirname "$0")/lib.sh"

log "Local tools"
for c in aws docker jq curl; do command -v "$c" >/dev/null || die "'$c' missing"; done
docker info >/dev/null 2>&1 || die "Docker Desktop is not running"
ok "aws, docker, jq, curl present; Docker running"

log "AWS identity (profile $AWS_PROFILE, region $AWS_REGION)"
awsr sts get-caller-identity --query '[Account,Arn]' --output text
ACCOUNT_ID=$(awsr sts get-caller-identity --query Account --output text)
set_state ACCOUNT_ID "$ACCOUNT_ID"

log "Fargate quotas (need 2 vCPU)"
od=$(awsr service-quotas get-service-quota --service-code fargate --quota-code L-3032A538 --query 'Quota.Value' --output text 2>/dev/null || echo "?")
sp=$(awsr service-quotas get-service-quota --service-code fargate --quota-code L-36FBB829 --query 'Quota.Value' --output text 2>/dev/null || echo "?")
echo "   On-Demand vCPU: $od   Spot vCPU: $sp"
if [ "${USE_SPOT:-true}" = "true" ]; then q="$sp"; else q="$od"; fi
case "$q" in "?") warn "Could not read the quota - continuing" ;;
  *) awk -v q="$q" 'BEGIN{exit !(q>=2)}' || die "Fargate quota $q vCPU is below 2 - request an increase in Service Quotas" ;; esac

log "Default VPC and two subnets in different AZs"
VPC_ID=$(awsr ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text)
[ "$VPC_ID" != "None" ] || die "No default VPC in $AWS_REGION (create one: aws ec2 create-default-vpc)"
SUBNET_IDS=$(awsr ec2 describe-subnets --filters Name=vpc-id,Values="$VPC_ID" Name=default-for-az,Values=true \
  --query 'sort_by(Subnets,&AvailabilityZone)[0:2].SubnetId' --output text | tr '\t' ',')
case "$SUBNET_IDS" in *,*) ;; *) die "Need 2 default subnets, found: $SUBNET_IDS" ;; esac
set_state VPC_ID "$VPC_ID"
set_state SUBNET_IDS "$SUBNET_IDS"
ok "VPC $VPC_ID, subnets $SUBNET_IDS"

log "CloudFront origin-facing prefix list"
CF_PREFIX_LIST=$(awsr ec2 describe-managed-prefix-lists \
  --filters Name=prefix-list-name,Values=com.amazonaws.global.cloudfront.origin-facing \
  --query 'PrefixLists[0].PrefixListId' --output text)
[ "$CF_PREFIX_LIST" != "None" ] || die "CloudFront prefix list not found"
set_state CF_PREFIX_LIST "$CF_PREFIX_LIST"
ok "$CF_PREFIX_LIST"

log "PostgreSQL 16 version on RDS"
DB_ENGINE_VERSION=$(awsr rds describe-db-engine-versions --engine postgres --engine-version 16 --default-only \
  --query 'DBEngineVersions[0].EngineVersion' --output text 2>/dev/null || true)
if [ -z "$DB_ENGINE_VERSION" ] || [ "$DB_ENGINE_VERSION" = "None" ]; then
  DB_ENGINE_VERSION=$(awsr rds describe-db-engine-versions --engine postgres \
    --query "DBEngineVersions[?starts_with(EngineVersion,'16.')].EngineVersion | [-1]" --output text)
fi
set_state DB_ENGINE_VERSION "$DB_ENGINE_VERSION"
ok "postgres $DB_ENGINE_VERSION"

log "Admin IP for the author: $(admin_ips)"

log "Approximate cost while running (eu-central-1, list prices, Spot can vary)"
cat <<'EOF'
   Fargate Spot  author 1 vCPU/4 GB + public 1 vCPU/2 GB  ~ 0.04 USD/h  (~1 USD/day)
   RDS db.t4g.micro single-AZ, 20 GB                      ~ 0.5 USD/day (may be covered by your Free Tier)
   ALB                                                    ~ 0.6 USD/day
   CloudFront, EFS, ECR, Secrets Manager                  cents (free tier covers most)
   ------------------------------------------------------------------------------
   about 2-2.5 USD/day running;  about 1 USD/day stopped (ecs/50-stop.sh: tasks off, DB + ALB stay)
EOF
ok "Preflight done. Next: ecs/10-build-push.sh"
