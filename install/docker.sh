#!/bin/bash

set -e

apt update
apt upgrade -y
apt install -y curl apt-transport-https ca-certificates software-properties-common gnupg

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" \
  | tee /etc/apt/sources.list.d/docker.list > /dev/null

apt update
apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
systemctl status docker --no-pager

# Earlier versions of this script exposed the Docker API with no authentication on tcp://0.0.0.0:2375,
# using a "hosts" entry in daemon.json plus a systemd override that dropped `-H fd://`.
# Undo both so dockerd only listens on its default unix socket.
changed=false
if grep -qs 'tcp://0.0.0.0:2375' /etc/docker/daemon.json; then
  python3 - <<'EOF'
import json, os
path = "/etc/docker/daemon.json"
with open(path) as f:
    config = json.load(f)
config.pop("hosts", None)
if config:
    with open(path, "w") as f:
        json.dump(config, f, indent=2)
        f.write("\n")
else:
    os.remove(path)
EOF
  changed=true
fi
override=/etc/systemd/system/docker.service.d/override.conf
if [ -f "$override" ] && [ "$(tr -d ' \n' < "$override")" = '[Service]ExecStart=ExecStart=/usr/bin/dockerd' ]; then
  rm "$override"
  rmdir --ignore-fail-on-non-empty /etc/systemd/system/docker.service.d
  changed=true
fi
if [ "$changed" = true ]; then
  systemctl daemon-reload
  systemctl restart docker.service
fi
