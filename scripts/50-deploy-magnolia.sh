#!/usr/bin/env bash
# Deploys (or updates) the Magnolia container on one or all instances.
#   scripts/50-deploy-magnolia.sh all|author|public1|public2 [image-tag]
# Publics are updated one at a time; first start on an empty DB takes 10-30 minutes.
. "$(dirname "$0")/lib.sh"

TARGET="${1:-all}"
TAG="${2:-$(cat "$BUILD_DIR/LATEST_TAG" 2>/dev/null || true)}"
[ -n "$TAG" ] || die "No image tag - run 10-build-image.sh first"
IMAGE="$IMAGE_NAME:$TAG"
TARBALL="$BUILD_DIR/$IMAGE_NAME-$TAG.tar.gz"
[ -f "$TARBALL" ] || die "Missing $TARBALL"
[ -f "$STATE_DIR/instances.env" ] || die "Run 30-instances.sh first"
. "$STATE_DIR/instances.env"

DB_HOST=$(db_endpoint)
DB_PORT=$(lsail get-relational-database --relational-database-name "$DB_NAME" --query 'relationalDatabase.masterEndpoint.port' --output text)

push_image() { # instance
  if rssh "$1" "sudo docker image inspect '$IMAGE' >/dev/null 2>&1"; then
    ok "$1 already has $IMAGE"
  else
    log "Uploading $IMAGE to $1"
    rscp "$TARBALL" "$1" "/tmp/magnolia-image.tar.gz"
    rssh "$1" "gunzip -c /tmp/magnolia-image.tar.gz | sudo docker load && rm -f /tmp/magnolia-image.tar.gz"
  fi
}

wait_started() { # instance
  log "Waiting for Magnolia on $1 (Tomcat 'Server startup')"
  for _ in $(seq 1 180); do
    if rssh "$1" "sudo docker logs magnolia 2>&1 | grep -q 'Server startup in'"; then
      ok "$1: Tomcat + Magnolia started"
      rssh "$1" "sudo docker logs magnolia 2>&1 | grep -E 'ERROR|SEVERE' | tail -n 5" || true
      return 0
    fi
    if [ "$(rssh "$1" "sudo docker inspect -f '{{.State.Running}}' magnolia" 2>/dev/null)" != "true" ]; then
      rssh "$1" "sudo docker logs --tail 80 magnolia" || true
      die "$1: container stopped - see log above"
    fi
    sleep 15
  done
  die "$1: Magnolia did not start within 45 minutes (sudo docker logs magnolia)"
}

deploy() { # instance role dbuser heap receivers
  local name="$1" role="$2" dbuser="$3" heap="$4" receivers="${5:-}"
  push_image "$name"
  log "Starting Magnolia ($role) on $name"
  local remote
  remote=$(cat <<EOF
set -eu
umask 077
sudo tee /etc/magnolia/magnolia.env >/dev/null <<'ENV'
MGNL_ROLE=$role
HEAP=$heap
DB_URL=jdbc:postgresql://$DB_HOST:$DB_PORT/$dbuser
DB_USER=$dbuser
DB_PASSWORD=$(secret "db-$dbuser")
RECEIVERS=$receivers
ENV
sudo chmod 600 /etc/magnolia/magnolia.env
sudo docker network inspect mgnl-net >/dev/null 2>&1 || sudo docker network create mgnl-net >/dev/null
sudo docker rm -f magnolia >/dev/null 2>&1 || true
if [ "$role" = "author" ]; then PORTS="127.0.0.1:8080:8080"; else PORTS="8080:8080"; fi
sudo docker run -d --name magnolia --restart unless-stopped \
  --network mgnl-net -p "\$PORTS" \
  --env-file /etc/magnolia/magnolia.env \
  -v /srv/magnolia:/magnolia \
  '$IMAGE' >/dev/null
EOF
)
  printf '%s\n' "$remote" | rssh "$name" 'bash -s'
  wait_started "$name"
}

AUTHOR_HOST=$(author_host)

deploy_caddy() {
  log "TLS proxy (Caddy) for https://$AUTHOR_HOST on $AUTHOR_NAME"
  local remote
  remote=$(cat <<EOF
set -eu
sudo tee /etc/magnolia/Caddyfile >/dev/null <<'CADDY'
{
  email $ALERT_EMAIL
}
$AUTHOR_HOST {
  encode gzip
  reverse_proxy magnolia:8080
}
CADDY
sudo docker rm -f caddy >/dev/null 2>&1 || true
sudo docker run -d --name caddy --restart unless-stopped --network mgnl-net \
  -p 80:80 -p 443:443 \
  -v /etc/magnolia/Caddyfile:/etc/caddy/Caddyfile:ro \
  -v caddy_data:/data -v caddy_config:/config \
  caddy:2 >/dev/null
EOF
)
  printf '%s\n' "$remote" | rssh "$AUTHOR_NAME" 'bash -s'
  ok "Caddy started - the Let's Encrypt certificate is issued on first request"
}

RECEIVERS="public1=http://$PUBLIC1_PRIVATE_IP:8080,public2=http://$PUBLIC2_PRIVATE_IP:8080"

case "$TARGET" in
  author)  deploy "$AUTHOR_NAME" author mgnl_author "$AUTHOR_HEAP" "$RECEIVERS"; deploy_caddy ;;
  public1) deploy "$PUBLIC1_NAME" public mgnl_public1 "$PUBLIC_HEAP" ;;
  public2) deploy "$PUBLIC2_NAME" public mgnl_public2 "$PUBLIC_HEAP" ;;
  all)
    deploy "$AUTHOR_NAME" author mgnl_author "$AUTHOR_HEAP" "$RECEIVERS"; deploy_caddy
    deploy "$PUBLIC1_NAME" public mgnl_public1 "$PUBLIC_HEAP"
    deploy "$PUBLIC2_NAME" public mgnl_public2 "$PUBLIC_HEAP"
    ;;
  *) die "Usage: $0 all|author|public1|public2 [tag]" ;;
esac

ok "Deployed $IMAGE to $TARGET. Author: https://$AUTHOR_HOST/.magnolia/admincentral"
echo "   Next (first time): scripts/55-publishing-keys.sh, then 60-loadbalancer.sh"
