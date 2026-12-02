#!/usr/bin/env bash
# Creates/updates the CloudFormation stack with both Magnolia services at 0 tasks
# (database, EFS, ALB, CloudFront, ECS cluster). Takes ~20-30 minutes the first time.
. "$(dirname "$0")/lib.sh"

if ! awsr cloudformation describe-stacks --stack-name "$STACK" >/dev/null 2>&1; then
  confirm "Create stack $STACK in $AWS_REGION (RDS db.t4g.micro, ALB, EFS, 2x CloudFront, ECS cluster; ~1 USD/day without tasks)?"
fi
deploy_stack 0 0

log "Outputs"
awsr cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].Outputs[].[OutputKey,OutputValue]' --output table
ok "Next: ecs/30-init-db.sh"
