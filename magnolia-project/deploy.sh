#!/usr/bin/env bash
# Deploy the workshop module without rebuilding the Docker image.
#
#   ./deploy.sh            build workshop-module.jar -> deploy/lib/, restart author + public
#   ./deploy.sh author     restart only the author
#
# deploy/lib is a folder on your Mac, mounted into both containers (/opt/magnolia-lib) and
# loaded before the image's WEB-INF/lib - so the deployed jar survives restarts and re-creation.
# Remove deploy/lib/*.jar to fall back to the jar inside the image.
# Templates/dialogs/CSS in light-modules/workshop need no deploy at all (mounted, hot reload).
set -euo pipefail
cd "$(dirname "$0")"

TARGETS="${*:-author public}"

echo "==> Building workshop-module"
if command -v mvn >/dev/null 2>&1; then
  mvn -B -q -pl workshop-module -am package -DskipTests
else
  # no local Maven: build in a throwaway Maven container (shares ~/.m2 as download cache)
  docker run --rm -v "$PWD":/src -v "$HOME/.m2":/root/.m2 -w /src maven:3.9-eclipse-temurin-17 \
    mvn -B -q -pl workshop-module -am package -DskipTests
fi
JAR=$(ls workshop-module/target/workshop-module-*.jar | grep -v -- '-sources\|-javadoc' | head -n 1)
[ -f "$JAR" ] || { echo "ERROR: jar not built"; exit 1; }

mkdir -p deploy/lib
# keep exactly one workshop-module jar (an old version next to a new one would load twice)
find deploy/lib -name 'workshop-module-*.jar' ! -name "$(basename "$JAR")" -delete
cp "$JAR" deploy/lib/
echo "    deploy/lib/$(basename "$JAR")"

echo "==> Restarting: $TARGETS"
# shellcheck disable=SC2086
docker compose restart $TARGETS
echo "==> Done. Magnolia is back in about 1-2 minutes:  docker compose logs -f ${TARGETS%% *}"
