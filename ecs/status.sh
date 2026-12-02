#!/usr/bin/env bash
# Shows URLs, service/task state, target health and the last log lines.
. "$(dirname "$0")/lib.sh"

awsr cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].[StackStatus]' --output text | sed 's/^/Stack: /'
echo "Site:   $(stack_output SiteUrl)"
echo "Author: $(stack_output AuthorUrl)"
CLUSTER=$(stack_output ClusterName)

log "Services"
awsr ecs describe-services --cluster "$CLUSTER" --services author public1 \
  --query 'services[].[serviceName,desiredCount,runningCount,pendingCount,deployments[0].rolloutState]' --output table

log "Stopped tasks (last reasons)"
for s in author public1; do
  for t in $(awsr ecs list-tasks --cluster "$CLUSTER" --service-name "$s" --desired-status STOPPED --query 'taskArns[0:2]' --output text); do
    [ "$t" = "None" ] && continue
    awsr ecs describe-tasks --cluster "$CLUSTER" --tasks "$t" --query 'tasks[0].[stoppedAt,stoppedReason,containers[0].exitCode]' --output text | sed "s/^/   $s: /"
  done
done

log "Load balancer target health"
for tg in $(awsr elbv2 describe-target-groups --names "${PREFIX}-public" "${PREFIX}-author" --query 'TargetGroups[].TargetGroupArn' --output text); do
  echo "   ${tg##*targetgroup/}: $(awsr elbv2 describe-target-health --target-group-arn "$tg" --query 'TargetHealthDescriptions[].TargetHealth.State' --output text)"
done

for s in author public1; do
  log "Last log lines: $s"
  awsr logs tail "/ecs/$PREFIX" --log-stream-name-prefix "$s/" --since 2h --format short 2>/dev/null | tail -n 15 || true
done
