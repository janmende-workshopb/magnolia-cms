#!/usr/bin/env bash
# Checks tools, AWS access, config values and shows the sizes/prices to choose from.
# Creates nothing that costs money. Downloads the Lightsail default SSH key for the region.
. "$(dirname "$0")/lib.sh"

log "Local tools"
require_cmd aws docker jq ssh scp openssl curl
ok "aws $(aws --version 2>&1 | cut -d' ' -f1), docker, jq, ssh, openssl present"
docker info >/dev/null 2>&1 || die "Docker is installed but not running - start Docker Desktop"
ok "Docker is running"

log "AWS identity (profile $AWS_PROFILE)"
aws --profile "$AWS_PROFILE" sts get-caller-identity --output table

log "Config sanity"
case "$SITE_DOMAIN$AUTHOR_DOMAIN$HOSTED_ZONE_NAME$ALERT_EMAIL$ADMIN_CIDRS" in
  *example.de*|*203.0.113.*) die "config.env still contains example values" ;;
esac
ok "Admin access from: $ADMIN_CIDRS"
if use_route53; then
  [ -n "$SITE_DOMAIN" ] && [ -n "$AUTHOR_DOMAIN" ] || die "With HOSTED_ZONE_NAME set, also set SITE_DOMAIN and AUTHOR_DOMAIN"
  case "$SITE_DOMAIN" in *."$HOSTED_ZONE_NAME") ;; *) die "SITE_DOMAIN must be inside HOSTED_ZONE_NAME" ;; esac
  case "$AUTHOR_DOMAIN" in *."$HOSTED_ZONE_NAME") ;; *) die "AUTHOR_DOMAIN must be inside HOSTED_ZONE_NAME" ;; esac
  ZONE_ID=$(hosted_zone_id)
  [ -n "$ZONE_ID" ] && [ "$ZONE_ID" != "None" ] || die "Route 53 hosted zone '$HOSTED_ZONE_NAME' not found for this profile"
  ok "Route 53 zone $HOSTED_ZONE_NAME = $ZONE_ID"
else
  [ -z "$SITE_DOMAIN$AUTHOR_DOMAIN" ] || die "SITE_DOMAIN/AUTHOR_DOMAIN need HOSTED_ZONE_NAME (or leave all three empty)"
  ok "No custom domains: public = CDN default domain (*.cloudfront.net), author = <ip>.sslip.io"
fi

log "OS blueprints (want: $OS_BLUEPRINT)"
lsail get-blueprints --query "blueprints[?type=='os' && isActive && contains(blueprintId,'ubuntu')].[blueprintId,name,version]" --output table
lsail get-blueprints --query "blueprints[?blueprintId=='$OS_BLUEPRINT'].blueprintId" --output text | grep -q . \
  || die "OS_BLUEPRINT '$OS_BLUEPRINT' not available - pick one from the table"

log "Instance bundles with 8-32 GB RAM, Linux (want: author $AUTHOR_BUNDLE, publics $PUBLIC_BUNDLE)"
lsail get-bundles --query "bundles[?isActive && ramSizeInGb>=\`8\` && ramSizeInGb<=\`32\` && contains(supportedPlatforms,'LINUX_UNIX')].[bundleId,ramSizeInGb,cpuCount,diskSizeInGb,price]" --output table
for b in "$AUTHOR_BUNDLE" "$PUBLIC_BUNDLE"; do
  lsail get-bundles --query "bundles[?bundleId=='$b'].bundleId" --output text | grep -q . || die "Bundle '$b' not available"
done

log "PostgreSQL blueprints (want: $DB_BLUEPRINT)"
lsail get-relational-database-blueprints --query "blueprints[?engine=='postgres'].[blueprintId,engineVersion,isEngineDefault]" --output table
lsail get-relational-database-blueprints --query "blueprints[?blueprintId=='$DB_BLUEPRINT'].blueprintId" --output text | grep -q . \
  || die "DB_BLUEPRINT '$DB_BLUEPRINT' not available - pick one from the table (check Magnolia's certified stack)"

log "High-availability database bundles (set DB_BUNDLE to one of these)"
lsail get-relational-database-bundles --query "bundles[?isActive && contains(bundleId,'ha')].[bundleId,ramSizeInGb,cpuCount,diskSizeInGb,price]" --output table
if [ -z "$DB_BUNDLE" ]; then
  warn "DB_BUNDLE is empty - set it in config.env, then re-run this script"
else
  lsail get-relational-database-bundles --query "bundles[?bundleId=='$DB_BUNDLE'].bundleId" --output text | grep -q . \
    || die "DB_BUNDLE '$DB_BUNDLE' not available"
  ok "DB_BUNDLE $DB_BUNDLE available"
fi

log "Monthly list prices of the selected setup (USD, excl. CDN traffic)"
pa=$(lsail get-bundles --query "bundles[?bundleId=='$AUTHOR_BUNDLE'].price | [0]" --output text)
pp=$(lsail get-bundles --query "bundles[?bundleId=='$PUBLIC_BUNDLE'].price | [0]" --output text)
pd="0"; [ -n "$DB_BUNDLE" ] && pd=$(lsail get-relational-database-bundles --query "bundles[?bundleId=='$DB_BUNDLE'].price | [0]" --output text)
echo "   author       $pa"
echo "   public x2    $pp each"
echo "   database     $pd"
echo "   load balancer 18 (fixed)"
echo "   CDN          see 'aws lightsail get-distribution-bundles' (chosen in 65-cdn.sh)"
awk -v a="$pa" -v p="$pp" -v d="$pd" 'BEGIN{printf "   TOTAL        ~%.0f USD/month + CDN + snapshots\n", a+2*p+d+18}'

log "Lightsail default SSH key for $AWS_REGION"
if [ ! -s "$SSH_KEY" ]; then
  lsail download-default-key-pair --query 'privateKeyBase64' --output text > "$SSH_KEY"
  chmod 600 "$SSH_KEY"
  ok "saved $SSH_KEY"
else
  ok "already present: $SSH_KEY"
fi

ok "Preflight finished. Next: scripts/10-build-image.sh"
