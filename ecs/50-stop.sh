#!/usr/bin/env bash
# Stops both Magnolia tasks (no Fargate cost). Content stays in RDS + EFS; start again with ecs/40-start.sh.
. "$(dirname "$0")/lib.sh"
deploy_stack 0 0
ok "Magnolia stopped. Still billed: RDS (~0.5 USD/day, free tier possible) and ALB (~0.6 USD/day)."
