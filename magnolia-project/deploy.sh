#!/usr/bin/env bash
# Deploy the workshop module into the RUNNING containers - no Docker image rebuild.
#
#   ./deploy.sh            build workshop-module.jar, copy it into author + public, restart both
#   ./deploy.sh author     only the author
#
# Templates/dialogs/CSS in light-modules/workshop need no deploy at all (mounted, hot reload).
# Note: "docker compose up --build" or a re-created container brings back the jar from the image;
# run ./deploy.sh again afterwards.
set -euo pipefail
cd "$(dirname "$0")"

TARGETS="${*:-author public}"
LIB=/usr/local/tomcat/webapps/ROOT/WEB-INF/lib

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
echo "    $JAR"

for svc in $TARGETS; do
  echo "==> Deploying to $svc"
  docker compose cp "$JAR" "$svc:$LIB/$(basename "$JAR")"
  docker compose restart "$svc"
done

echo "==> Done. Magnolia restarts in about 1-2 minutes:  docker compose logs -f ${TARGETS%% *}"
