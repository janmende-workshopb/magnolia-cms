#!/usr/bin/env bash
# Creates one PostgreSQL role + database per Magnolia instance:
#   mgnl_author, mgnl_public1, mgnl_public2
# Runs psql in a throwaway container on the author (the DB is not publicly accessible).
# Idempotent: existing roles/databases are kept, passwords are (re)set.
. "$(dirname "$0")/lib.sh"

[ "$(db_state)" = "available" ] || die "Database $DB_NAME is not available yet (20-database.sh)"
DB_HOST=$(db_endpoint)
PG_MAJOR=$(echo "$DB_BLUEPRINT" | tr -dc '0-9')
[ -n "$PG_MAJOR" ] || PG_MAJOR=16

SQL=""
for role in mgnl_author mgnl_public1 mgnl_public2; do
  pw=$(secret "db-$role")
  SQL="$SQL
SELECT 'CREATE ROLE $role LOGIN' WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname='$role')\\gexec
ALTER ROLE $role PASSWORD '$pw';
GRANT $role TO $DB_MASTER_USER;
SELECT 'CREATE DATABASE $role OWNER $role ENCODING ''UTF8''' WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname='$role')\\gexec
REVOKE ALL ON DATABASE $role FROM PUBLIC;"
done
SQL="$SQL
SELECT datname FROM pg_database WHERE datname LIKE 'mgnl_%' ORDER BY 1;"

# Remote script goes over SSH stdin; the password sits in a 0600 temp env-file, never on a command line.
REMOTE=$(cat <<EOF
set -eu
umask 077
f=\$(mktemp)
trap 'rm -f "\$f"' EXIT
printf 'PGPASSWORD=%s\n' '$(secret db-master)' > "\$f"
sudo docker run --rm -i --env-file "\$f" postgres:$PG_MAJOR \
  psql -h '$DB_HOST' -U '$DB_MASTER_USER' -d '$DB_MASTER_DBNAME' -v ON_ERROR_STOP=1 -q -tA <<'SQL'
$SQL
SQL
EOF
)

log "Creating roles and databases on $DB_HOST (via $AUTHOR_NAME)"
printf '%s\n' "$REMOTE" | rssh "$AUTHOR_NAME" 'bash -s'
ok "Databases ready (listed above). Passwords in secrets/db-mgnl_*. Next: scripts/50-deploy-magnolia.sh all"
