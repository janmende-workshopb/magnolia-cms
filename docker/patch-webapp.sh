#!/bin/sh
# Build-time patch of the exploded Magnolia webapp:
#  1. Jackrabbit PostgreSQL config -> JNDI DataSource (jdbc/magnolia from Tomcat)
#  2. Binaries in PostgreSQL (DbDataStore) instead of the file system
#  3. Magnolia paths under /magnolia (the persistent volume)
# Fails the image build loudly if the WAR layout differs from what we expect.
set -eu

ROOT="$1"
CONF="$ROOT/WEB-INF/config/repo-conf/jackrabbit-bundle-postgres-search.xml"
PROPS="$ROOT/WEB-INF/config/default/magnolia.properties"

if [ ! -f "$CONF" ]; then
  echo "ERROR: $CONF not found. Repo configs in this WAR:" >&2
  ls -1 "$ROOT/WEB-INF/config/repo-conf" >&2 || true
  exit 1
fi
if [ ! -f "$PROPS" ]; then
  echo "ERROR: $PROPS not found. Config files in this WAR:" >&2
  find "$ROOT/WEB-INF/config" -name 'magnolia*.properties' >&2 || true
  exit 1
fi

# 1. DataSource -> JNDI
perl -0pi -e 's{<DataSource name="magnolia">.*?</DataSource>}{<DataSource name="magnolia">
      <param name="driver" value="javax.naming.InitialContext"/>
      <param name="url" value="java:comp/env/jdbc/magnolia"/>
      <param name="databaseType" value="postgresql"/>
    </DataSource>}s' "$CONF"
if ! grep -q 'java:comp/env/jdbc/magnolia' "$CONF"; then
  echo "ERROR: no <DataSource name=\"magnolia\"> block found to patch in $CONF" >&2
  exit 1
fi

# 2. DataStore -> DbDataStore (binaries in PostgreSQL)
DBDS='<DataStore class="org.apache.jackrabbit.core.data.db.DbDataStore">
    <param name="dataSourceName" value="magnolia"/>
    <param name="schemaObjectPrefix" value="ds_"/>
    <param name="minRecordLength" value="1024"/>
    <param name="copyWhenReading" value="true"/>
  </DataStore>'
export DBDS
if grep -q '<DataStore' "$CONF"; then
  perl -0pi -e 's{<DataStore\b.*?</DataStore>}{$ENV{DBDS}}s' "$CONF"
else
  # DTD order (Jackrabbit 2.0): DataStore comes after Versioning/SearchIndex/Cluster -> append at the end
  perl -0pi -e 's{\n</Repository>}{\n  $ENV{DBDS}\n</Repository>}' "$CONF"
fi
if ! grep -q 'core.data.db.DbDataStore' "$CONF"; then
  echo "ERROR: DbDataStore could not be inserted into $CONF" >&2
  exit 1
fi

# 3. Magnolia properties (later lines override earlier ones)
cat >> "$PROPS" <<'EOF'

# >>> lightsail (build time)
magnolia.repositories.jackrabbit.config=WEB-INF/config/repo-conf/jackrabbit-bundle-postgres-search.xml
magnolia.repositories.home=/magnolia/repositories
magnolia.logs.dir=/magnolia/logs
magnolia.resources.dir=/magnolia/light-modules
magnolia.author.key.location=/magnolia/magnolia-activation-keypair.properties
magnolia.update.auto=true
magnolia.develop=false
# <<< lightsail (build time)
EOF

echo "Patched $CONF and $PROPS"
