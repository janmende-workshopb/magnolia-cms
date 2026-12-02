# Magnolia demo on ECS Fargate (cheap setup)

One CloudFormation stack (`mgnl-demo`) for a workshop demo: **1 author + 1 public**, as cheap as possible.

```
Visitors -> CloudFront https://<site-id>.cloudfront.net -> ALB :80   -> public1 (Fargate Spot, 1 vCPU / 2 GB)
Editors  -> CloudFront https://<author-id>.cloudfront.net -> ALB :8081 -> author  (Fargate Spot, 1 vCPU / 4 GB)
            (CloudFront Function: only ADMIN IPs)
author --publish--> public1.mgnl.local:8080 (Cloud Map, private)
author, public1 -> RDS PostgreSQL 16 db.t4g.micro (mgnl_author, mgnl_public1; binaries in DB)
author, public1 -> EFS /author, /public1 (repository FileSystem, search index, logs), /shared (publishing key)
```

Cost: about **2–2.5 USD/day running**, about **1 USD/day stopped** (RDS + ALB). `ecs/99-delete.sh` removes everything.

## Steps (run from the project folder)

| # | Command | What it does | Time |
|---|---|---|---|
| 1 | `scripts/run.sh ecs/00-preflight` | Quotas, default VPC/subnets, CloudFront prefix list, PostgreSQL 16 version | 1 min |
| 2 | `scripts/run.sh ecs/10-build-push` | Builds the image and pushes it to ECR | 3–15 min |
| 3 | `scripts/run.sh ecs/20-deploy-stack` | RDS, EFS, ALB, 2x CloudFront, ECS cluster (no tasks yet) | 20–30 min |
| 4 | `scripts/run.sh ecs/30-init-db` | Creates the `mgnl_public1` database | 2 min |
| 5 | `scripts/run.sh ecs/40-start` | Starts the author, then the public; prints the URLs | 20–40 min |

Then: log in to the author URL as `superuser` / `superuser`, **change the password**, publish a page and check the site URL.
On the public, AdminCentral is blocked for visitors (403).

## Day to day

- `ecs/status.sh` – URLs, task state, target health, last log lines
- `ecs/logs.sh author` / `ecs/logs.sh public1` – follow the log
- `ecs/50-stop.sh` / `ecs/40-start.sh` – stop between workshop days (content stays)
- New image: `ecs/10-build-push.sh`, then `ecs/40-start.sh`
- Your IP changed? `ecs/40-start.sh` re-reads it (ADMIN_CIDRS=auto) and updates the CloudFront allow-list
- `ecs/99-delete.sh` – delete the demo (RDS final snapshot + EFS are kept; delete them in the console if not needed)

## Notes

- **Fargate Spot** can stop a task with 2 minutes' notice; ECS starts a new one, and Magnolia is back after a few minutes. Set `USE_SPOT="false"` in `config.env` for an important session (about 3x the compute cost).
- Never run two tasks of the same instance at once. The services are set to max 100 % / min 0 %, so deployments stop the old task first.
- Publishing key: the author writes it to the shared EFS folder on first start; the public reads it from there. If publishing is rejected, restart the public: `aws ecs update-service --cluster mgnl --service public1 --force-new-deployment`.
- Shell inside a task (needs the Session Manager plugin): `aws ecs execute-command --cluster mgnl --task <id> --container magnolia --interactive --command /bin/bash`.
