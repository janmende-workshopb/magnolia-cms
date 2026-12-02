#!/bin/bash
# Lightsail launch script (user data) for all Magnolia hosts - Ubuntu 24.04.
set -eux
export DEBIAN_FRONTEND=noninteractive
timedatectl set-timezone Europe/Berlin || true
apt-get update
apt-get install -y docker.io unattended-upgrades
systemctl enable --now docker
usermod -aG docker ubuntu
# 2 GB swap as a safety net on small plans
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
  sysctl -w vm.swappiness=10 && echo 'vm.swappiness=10' > /etc/sysctl.d/99-swappiness.conf
fi
mkdir -p /srv/magnolia /etc/magnolia
chmod 700 /etc/magnolia
# Docker log rotation
cat > /etc/docker/daemon.json <<'EOF'
{ "log-driver": "json-file", "log-opts": { "max-size": "50m", "max-file": "5" } }
EOF
systemctl restart docker
touch /var/lib/cloud-init-magnolia-done
