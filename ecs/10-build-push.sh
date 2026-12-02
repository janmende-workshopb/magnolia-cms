#!/usr/bin/env bash
# Builds the Magnolia image (linux/amd64) and pushes it to ECR.
#   ecs/10-build-push.sh [tag]
. "$(dirname "$0")/lib.sh"

[ -n "${ACCOUNT_ID:-}" ] || die "Run ecs/00-preflight.sh first"
TAG="${1:-$(date +%Y%m%d-%H%M)}"
REGISTRY="$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
URI="$REGISTRY/$ECR_REPO:$TAG"

log "ECR repository $ECR_REPO"
if ! awsr ecr describe-repositories --repository-names "$ECR_REPO" >/dev/null 2>&1; then
  awsr ecr create-repository --repository-name "$ECR_REPO" --image-scanning-configuration scanOnPush=false >/dev/null
  awsr ecr put-lifecycle-policy --repository-name "$ECR_REPO" --lifecycle-policy-text \
    '{"rules":[{"rulePriority":1,"description":"keep 3 images","selection":{"tagStatus":"any","countType":"imageCountMoreThan","countNumber":3},"action":{"type":"expire"}}]}' >/dev/null
  ok "created (keeps the last 3 images)"
else
  ok "exists"
fi

log "Building $URI (linux/amd64)"
docker build --platform linux/amd64 -t "$URI" "$PROJECT_DIR"

log "Pushing to ECR"
awsr ecr get-login-password | docker login --username AWS --password-stdin "$REGISTRY" >/dev/null
docker push "$URI"
set_state IMAGE_URI "$URI"
ok "Pushed $URI. Next: ecs/20-deploy-stack.sh"
