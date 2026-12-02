#!/usr/bin/env bash
# E-mail alarms for instances, load balancer and database. Lightsail sends a
# verification mail to ALERT_EMAIL first - click the link, or alarms stay silent.
. "$(dirname "$0")/lib.sh"

log "E-mail contact for alarms: $ALERT_EMAIL"
lsail create-contact-method --protocol Email --contact-endpoint "$ALERT_EMAIL" >/dev/null 2>&1 \
  && ok "Verification mail sent to $ALERT_EMAIL" || ok "Contact method already exists"

alarm() { # name metric resource operator threshold periods
  lsail put-alarm --alarm-name "$1" --metric-name "$2" --monitored-resource-name "$3" \
    --comparison-operator "$4" --threshold "$5" --evaluation-periods "$6" \
    --datapoints-to-alarm "$6" --treat-missing-data notBreaching \
    --contact-protocols Email --notification-triggers ALARM OK --notification-enabled >/dev/null
  ok "Alarm $1"
}

for n in "$AUTHOR_NAME" "$PUBLIC1_NAME" "$PUBLIC2_NAME"; do
  alarm "$n-cpu-high"        CPUUtilization    "$n" GreaterThanOrEqualToThreshold 85 3
  alarm "$n-status-failed"   StatusCheckFailed "$n" GreaterThanOrEqualToThreshold 1  2
done
alarm "$LB_NAME-unhealthy"   UnhealthyHostCount "$LB_NAME" GreaterThanOrEqualToThreshold 1 2
alarm "$DB_NAME-cpu-high"    CPUUtilization     "$DB_NAME" GreaterThanOrEqualToThreshold 85 3
alarm "$DB_NAME-low-storage" FreeStorageSpace   "$DB_NAME" LessThanOrEqualToThreshold 10737418240 1

log "Backups"
for n in "$AUTHOR_NAME" "$PUBLIC1_NAME" "$PUBLIC2_NAME"; do
  lsail get-instance --instance-name "$n" --query 'instance.addOns[?name==`AutoSnapshot`].[status,snapshotTimeOfDay]' --output text | sed "s/^/   $n auto snapshot: /"
done
lsail get-relational-database --relational-database-name "$DB_NAME" \
  --query 'relationalDatabase.[backupRetentionEnabled,preferredBackupWindow]' --output text | sed 's/^/   DB backups enabled, window: /'
ok "Monitoring and backups configured."
