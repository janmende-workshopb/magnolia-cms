#!/usr/bin/env bash
# Starts Magnolia: author first (it creates the publishing key pair on the shared EFS folder),
# then the public. Also used to start again after ecs/50-stop.sh.
. "$(dirname "$0")/lib.sh"

deploy_stack 1 0
wait_magnolia author

deploy_stack 1 1
wait_magnolia public1

echo
ok "Magnolia is running"
echo "   Site:   $(stack_output SiteUrl)"
echo "   Author: $(stack_output AuthorUrl)   (only from $(admin_ips); login superuser / superuser - change it!)"
echo "   Logs:   ecs/logs.sh author | public1        Stop to save money: ecs/50-stop.sh"
