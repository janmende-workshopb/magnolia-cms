#!/usr/bin/env bash
# Creates author + 2 publics (Ubuntu + Docker), daily auto snapshots, a static IP for
# the author, firewall rules and the author's DNS record.
. "$(dirname "$0")/lib.sh"

[ -s "$SSH_KEY" ] || die "SSH key missing - run 00-preflight.sh first"

create_instance() { # name bundle az
  local name="$1" bundle="$2" az="$3" price
  if exists_instance "$name"; then ok "Instance $name already exists"; return; fi
  price=$(lsail get-bundles --query "bundles[?bundleId=='$bundle'].price | [0]" --output text)
  confirm "Create instance $name ($bundle, ~$price USD/month) in $az?"
  lsail create-instances \
    --instance-names "$name" \
    --availability-zone "$az" \
    --blueprint-id "$OS_BLUEPRINT" \
    --bundle-id "$bundle" \
    --user-data "file://$PROJECT_DIR/scripts/cloud-init.sh" \
    --add-ons 'addOnType=AutoSnapshot,autoSnapshotAddOnRequest={snapshotTimeOfDay=01:30}' \
    --tags key=project,value=magnolia >/dev/null
  ok "Creating $name"
}

create_instance "$AUTHOR_NAME"  "$AUTHOR_BUNDLE" "$AZ_A"
create_instance "$PUBLIC1_NAME" "$PUBLIC_BUNDLE" "$AZ_A"
create_instance "$PUBLIC2_NAME" "$PUBLIC_BUNDLE" "$AZ_B"

for n in "$AUTHOR_NAME" "$PUBLIC1_NAME" "$PUBLIC2_NAME"; do
  wait_for_state "Instance $n" running 900 instance_state "$n"
done

log "Static IP for the author"
if ! lsail get-static-ip --static-ip-name "$AUTHOR_IP_NAME" >/dev/null 2>&1; then
  lsail allocate-static-ip --static-ip-name "$AUTHOR_IP_NAME" >/dev/null
fi
attached=$(lsail get-static-ip --static-ip-name "$AUTHOR_IP_NAME" --query 'staticIp.attachedTo' --output text)
if [ "$attached" != "$AUTHOR_NAME" ]; then
  lsail attach-static-ip --static-ip-name "$AUTHOR_IP_NAME" --instance-name "$AUTHOR_NAME" >/dev/null
fi
AUTHOR_IP=$(lsail get-static-ip --static-ip-name "$AUTHOR_IP_NAME" --query 'staticIp.ipAddress' --output text)
ok "Author static IP $AUTHOR_IP"

log "Firewalls (public side only; private traffic inside Lightsail stays open)"
ADMIN=$(cidrs_json "$ADMIN_CIDRS")
AUTHOR_PORTS=$(jq -n -c --argjson admin "$ADMIN" '[
  {fromPort:22,  toPort:22,  protocol:"tcp", cidrs:$admin},
  {fromPort:443, toPort:443, protocol:"tcp", cidrs:$admin},
  {fromPort:80,  toPort:80,  protocol:"tcp", cidrs:["0.0.0.0/0"]}
]')
PUBLIC_PORTS=$(jq -n -c --argjson admin "$ADMIN" '[
  {fromPort:22, toPort:22, protocol:"tcp", cidrs:$admin}
]')
lsail put-instance-public-ports --instance-name "$AUTHOR_NAME"  --port-infos "$AUTHOR_PORTS" >/dev/null
lsail put-instance-public-ports --instance-name "$PUBLIC1_NAME" --port-infos "$PUBLIC_PORTS" >/dev/null
lsail put-instance-public-ports --instance-name "$PUBLIC2_NAME" --port-infos "$PUBLIC_PORTS" >/dev/null
ok "Author: 22+443 from $ADMIN_CIDRS, 80 open (Let's Encrypt + redirect). Publics: 22 from $ADMIN_CIDRS"

if use_route53; then
  log "DNS: $AUTHOR_DOMAIN -> $AUTHOR_IP"
  confirm "Create/overwrite Route 53 A record $AUTHOR_DOMAIN -> $AUTHOR_IP?"
  r53_upsert "$AUTHOR_DOMAIN" A "$AUTHOR_IP" 300
fi
ok "Author address: https://$(author_host)/"

log "Waiting for cloud-init (Docker install) on all hosts"
for n in "$AUTHOR_NAME" "$PUBLIC1_NAME" "$PUBLIC2_NAME"; do
  for _ in $(seq 1 40); do
    if rssh "$n" 'test -f /var/lib/cloud-init-magnolia-done' 2>/dev/null; then ok "$n ready"; break; fi
    printf '   %s: not ready yet\n' "$n"; sleep 15
  done
  rssh "$n" 'test -f /var/lib/cloud-init-magnolia-done' || die "$n: cloud-init did not finish - check /var/log/cloud-init-output.log"
done

{
  echo "AUTHOR_IP=\"$AUTHOR_IP\""
  echo "PUBLIC1_PRIVATE_IP=\"$(instance_private_ip "$PUBLIC1_NAME")\""
  echo "PUBLIC2_PRIVATE_IP=\"$(instance_private_ip "$PUBLIC2_NAME")\""
} > "$STATE_DIR/instances.env"
cat "$STATE_DIR/instances.env"
ok "Instances ready. Next: scripts/40-create-databases.sh"
