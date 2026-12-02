#!/usr/bin/env bash
# Creates the Lightsail managed PostgreSQL (high availability, not publicly accessible).
# The three Magnolia databases are created later from the author (40-create-databases.sh),
# because the database is only reachable from inside Lightsail.
. "$(dirname "$0")/lib.sh"

[ -n "$DB_BUNDLE" ] || die "DB_BUNDLE is empty in config.env (see 00-preflight.sh)"

if lsail get-relational-database --relational-database-name "$DB_NAME" >/dev/null 2>&1; then
  ok "Database $DB_NAME already exists"
else
  price=$(lsail get-relational-database-bundles --query "bundles[?bundleId=='$DB_BUNDLE'].price | [0]" --output text)
  confirm "Create Lightsail database $DB_NAME ($DB_BLUEPRINT, bundle $DB_BUNDLE, ~$price USD/month) in $AWS_REGION?"
  lsail create-relational-database \
    --relational-database-name "$DB_NAME" \
    --relational-database-blueprint-id "$DB_BLUEPRINT" \
    --relational-database-bundle-id "$DB_BUNDLE" \
    --master-database-name "$DB_MASTER_DBNAME" \
    --master-username "$DB_MASTER_USER" \
    --master-user-password "$(secret db-master)" \
    --no-publicly-accessible \
    --preferred-backup-window "01:00-01:30" \
    --preferred-maintenance-window "Sun:02:30-Sun:03:00" \
    --tags key=project,value=magnolia >/dev/null
  ok "Creation started (takes 15-30 minutes)"
fi

wait_for_state "Database $DB_NAME" available 3600 db_state
ok "Endpoint: $(db_endpoint)"
ok "Master password stored in secrets/db-master. Next: scripts/30-instances.sh"
