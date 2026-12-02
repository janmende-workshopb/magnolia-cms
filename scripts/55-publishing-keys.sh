#!/usr/bin/env bash
# Copies the author's publishing key pair to both publics so they accept its publications.
# The author writes the file to magnolia.author.key.location (/magnolia/... in the container,
# /srv/magnolia/... on the host) during its first start.
. "$(dirname "$0")/lib.sh"

KEYFILE=/srv/magnolia/magnolia-activation-keypair.properties
TMP="$SECRETS_DIR/magnolia-activation-keypair.properties"

rssh "$AUTHOR_NAME" "sudo test -s $KEYFILE" || die "Author has no $KEYFILE yet.
  Log in to https://$AUTHOR_DOMAIN/.magnolia/admincentral once, then re-run.
  If it still does not appear, check 'magnolia.author.key.location' in the Magnolia publishing docs for 6.4."

log "Fetching key pair from the author"
rssh "$AUTHOR_NAME" "sudo cat $KEYFILE" > "$TMP"
chmod 600 "$TMP"

for n in "$PUBLIC1_NAME" "$PUBLIC2_NAME"; do
  log "Installing key pair on $n and restarting Magnolia"
  rscp "$TMP" "$n" /tmp/keypair.properties
  rssh "$n" "sudo install -m 600 /tmp/keypair.properties $KEYFILE && rm -f /tmp/keypair.properties && sudo docker restart magnolia >/dev/null"
done
ok "Key pair installed. Test: publish a page in the author's Pages app and check both publics."
echo "   Next: scripts/60-loadbalancer.sh"
