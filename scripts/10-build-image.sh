#!/usr/bin/env bash
# Builds the Magnolia image for linux/amd64 (Lightsail instances are x86_64)
# and exports it as build/<image>-<tag>.tar.gz for transfer to the instances.
. "$(dirname "$0")/lib.sh"

TAG="${1:-$(date +%Y%m%d-%H%M)}"
IMAGE="$IMAGE_NAME:$TAG"
TARBALL="$BUILD_DIR/$IMAGE_NAME-$TAG.tar.gz"

log "Building $IMAGE (linux/amd64) - the first build downloads Magnolia from nexus.magnolia-cms.com"
docker build --platform linux/amd64 -t "$IMAGE" "$PROJECT_DIR"

log "Exporting to $TARBALL"
docker save "$IMAGE" | gzip > "$TARBALL"
echo "$TAG" > "$BUILD_DIR/LATEST_TAG"
ok "Image $IMAGE ready ($(du -h "$TARBALL" | cut -f1)). Next: scripts/20-database.sh"
