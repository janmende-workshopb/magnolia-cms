#!/usr/bin/env bash
# Lightsail load balancer in front of the two publics (HTTP 8080, health check on /health/).
# TLS ends at the CDN (65-cdn.sh), so the load balancer itself needs no certificate.
. "$(dirname "$0")/lib.sh"

if lsail get-load-balancer --load-balancer-name "$LB_NAME" >/dev/null 2>&1; then
  ok "Load balancer $LB_NAME already exists"
else
  confirm "Create Lightsail load balancer $LB_NAME (18 USD/month)?"
  lsail create-load-balancer \
    --load-balancer-name "$LB_NAME" \
    --instance-port 8080 \
    --health-check-path "/health/index.html" \
    --tags key=project,value=magnolia >/dev/null
fi

lb_state() { lsail get-load-balancer --load-balancer-name "$LB_NAME" --query 'loadBalancer.state' --output text; }
wait_for_state "Load balancer $LB_NAME" active 900 lb_state

lsail attach-instances-to-load-balancer --load-balancer-name "$LB_NAME" \
  --instance-names "$PUBLIC1_NAME" "$PUBLIC2_NAME" >/dev/null || true

log "Target health (can take a few minutes to turn healthy)"
for _ in $(seq 1 30); do
  health=$(lsail get-load-balancer --load-balancer-name "$LB_NAME" \
    --query 'loadBalancer.instanceHealthSummary[].instanceHealth' --output text)
  echo "   $health"
  case "$health" in *unhealthy*|*initial*|"") sleep 20 ;; *) break ;; esac
done

LB_DNS=$(lsail get-load-balancer --load-balancer-name "$LB_NAME" --query 'loadBalancer.dnsName' --output text)
echo "LB_DNS=\"$LB_DNS\"" > "$STATE_DIR/lb.env"
ok "Load balancer: http://$LB_DNS/ . Next: scripts/65-cdn.sh"
