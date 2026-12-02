#!/usr/bin/env bash
# Deletes the whole demo. RDS leaves a final snapshot and EFS is retained (both cost a little):
# delete them in the console afterwards if you don't need them.
. "$(dirname "$0")/lib.sh"
EFS_ID=$(stack_output EfsId 2>/dev/null || echo "?")
confirm "DELETE stack $STACK (Magnolia, database, load balancer, CloudFront)?"
awsr cloudformation delete-stack --stack-name "$STACK"
log "Deleting (CloudFront takes 10-20 minutes)"
awsr cloudformation wait stack-delete-complete --stack-name "$STACK"
ok "Stack deleted."
echo "   Left over on purpose: RDS final snapshot, EFS file system $EFS_ID, ECR repo $ECR_REPO"
