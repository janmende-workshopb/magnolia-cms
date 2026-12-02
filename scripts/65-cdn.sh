#!/usr/bin/env bash
# Lightsail CDN distribution (CloudFront-based) in front of the load balancer,
# with a custom domain also a TLS certificate (DNS-validated in Route 53) and the DNS record;
# without one the site is served on the CDN's own https://<id>.cloudfront.net address.
# Lightsail distributions and their certificates are managed in us-east-1.
. "$(dirname "$0")/lib.sh"

CDN_BUNDLE="${CDN_BUNDLE:-medium_1_0}"

log "CDN bundles (set CDN_BUNDLE in config.env to change; using $CDN_BUNDLE)"
lsail_use1 get-distribution-bundles --query 'bundles[?isActive].[bundleId,name,price,transferPerMonthInGb]' --output table

# ---------- certificate (only with a custom domain) ----------
issue_certificate() {
  if lsail_use1 get-certificates --certificate-name "$CDN_CERT_NAME" --query 'certificates[0].certificateName' --output text 2>/dev/null | grep -q "$CDN_CERT_NAME"; then
    ok "Certificate $CDN_CERT_NAME exists"
  else
    log "Requesting certificate for $SITE_DOMAIN"
    lsail_use1 create-certificate --certificate-name "$CDN_CERT_NAME" --domain-name "$SITE_DOMAIN" >/dev/null
    sleep 10
  fi

  log "DNS validation records -> Route 53"
  lsail_use1 get-certificates --certificate-name "$CDN_CERT_NAME" --include-certificate-details \
    --query 'certificates[0].certificateDetail.domainValidationRecords[].resourceRecord.[name,type,value]' --output text |
  while read -r rname rtype rvalue; do
    [ -n "$rname" ] && [ "$rname" != "None" ] && r53_upsert "$rname" "$rtype" "$rvalue" 300
  done

  cert_status() { lsail_use1 get-certificates --certificate-name "$CDN_CERT_NAME" --include-certificate-details --query 'certificates[0].certificateDetail.status' --output text; }
  wait_for_state "Certificate $CDN_CERT_NAME" ISSUED 3600 cert_status

}

use_route53 && issue_certificate

# ---------- distribution ----------
CACHE_SETTINGS=$(jq -n -c '{
  defaultTTL: 300, minimumTTL: 0, maximumTTL: 86400,
  allowedHTTPMethods: "GET,HEAD,OPTIONS,PUT,PATCH,POST,DELETE",
  cachedHTTPMethods: "GET,HEAD",
  forwardedCookies: {option: "none"},
  forwardedHeaders: {option: "allow-list", headersAllowList: ["Host"]},
  forwardedQueryStrings: {option: true}
}')
CACHE_BEHAVIORS=$(jq -n -c '[
  {path: "/.resources/*", behavior: "cache"},
  {path: "/dam/*",        behavior: "cache"},
  {path: "/.magnolia/*",  behavior: "dont-cache"},
  {path: "/.rest/*",      behavior: "dont-cache"}
]')

if lsail_use1 get-distributions --distribution-name "$CDN_NAME" >/dev/null 2>&1; then
  ok "Distribution $CDN_NAME exists"
else
  price=$(lsail_use1 get-distribution-bundles --query "bundles[?bundleId=='$CDN_BUNDLE'].price | [0]" --output text)
  confirm "Create CDN distribution $CDN_NAME (bundle $CDN_BUNDLE, ~$price USD/month) in front of $LB_NAME?"
  lsail_use1 create-distribution \
    --distribution-name "$CDN_NAME" \
    --origin "name=$LB_NAME,regionName=$AWS_REGION,protocolPolicy=http-only" \
    --default-cache-behavior behavior=cache \
    --cache-behavior-settings "$CACHE_SETTINGS" \
    --cache-behaviors "$CACHE_BEHAVIORS" \
    --bundle-id "$CDN_BUNDLE" \
    --tags key=project,value=magnolia >/dev/null
fi

# Status text varies ("InProgress" while changing); treat Deployed/Enabled as done.
dist_status() {
  case "$(lsail_use1 get-distributions --distribution-name "$CDN_NAME" --query 'distributions[0].status' --output text)" in
    Deployed|Enabled) echo ready ;; *) echo in-progress ;;
  esac
}
wait_for_state "Distribution $CDN_NAME" ready 3600 dist_status

CDN_DOMAIN=$(lsail_use1 get-distributions --distribution-name "$CDN_NAME" --query 'distributions[0].domainName' --output text)
echo "CDN_DOMAIN=\"$CDN_DOMAIN\"" > "$STATE_DIR/cdn.env"

if use_route53; then
  log "Attaching certificate (enables $SITE_DOMAIN on the distribution)"
  lsail_use1 attach-certificate-to-distribution --distribution-name "$CDN_NAME" --certificate-name "$CDN_CERT_NAME" >/dev/null || true
  wait_for_state "Distribution $CDN_NAME" ready 3600 dist_status
  confirm "Point $SITE_DOMAIN (CNAME) at $CDN_DOMAIN in Route 53?"
  r53_upsert "$SITE_DOMAIN" CNAME "$CDN_DOMAIN" 300
  ok "Site: https://$SITE_DOMAIN/ (DNS can take a few minutes) and https://$CDN_DOMAIN/"
else
  ok "Site: https://$CDN_DOMAIN/"
fi
echo "   Next: scripts/90-ops.sh"
