#!/usr/bin/env bash
# Runs the one-off "dbinit" task: creates the mgnl_public1 database (mgnl_author exists already).
. "$(dirname "$0")/lib.sh"

CLUSTER=$(stack_output ClusterName)
TD=$(stack_output DbInitTaskDefinition)
SG=$(stack_output TaskSecurityGroup)
SUBNETS_JSON=$(echo "$SUBNET_IDS" | tr ',' '\n' | jq -R . | jq -s -c .)

log "Starting dbinit task"
TASK_ARN=$(awsr ecs run-task --cluster "$CLUSTER" --task-definition "$TD" --launch-type FARGATE \
  --network-configuration "awsvpcConfiguration={subnets=$SUBNETS_JSON,securityGroups=[\"$SG\"],assignPublicIp=ENABLED}" \
  --query 'tasks[0].taskArn' --output text)
[ -n "$TASK_ARN" ] && [ "$TASK_ARN" != "None" ] || die "Task did not start"
TASK_ID="${TASK_ARN##*/}"
ok "Task $TASK_ID"

log "Waiting for it to finish (1-3 min)"
awsr ecs wait tasks-stopped --cluster "$CLUSTER" --tasks "$TASK_ARN"
EXIT=$(awsr ecs describe-tasks --cluster "$CLUSTER" --tasks "$TASK_ARN" --query 'tasks[0].containers[0].exitCode' --output text)
REASON=$(awsr ecs describe-tasks --cluster "$CLUSTER" --tasks "$TASK_ARN" --query 'tasks[0].stoppedReason' --output text)

log "Task log"
awsr logs get-log-events --log-group-name "/ecs/$PREFIX" --log-stream-name "dbinit/psql/$TASK_ID" \
  --query 'events[].message' --output text 2>/dev/null | tr '\t' '\n' || true

[ "$EXIT" = "0" ] || die "dbinit failed (exit $EXIT, $REASON)"
ok "Databases ready. Next: ecs/40-start.sh"
