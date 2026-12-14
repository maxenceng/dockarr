#!/bin/bash
# Closes the unauthenticated Docker API on tcp://0.0.0.0:2375 that earlier versions of install/docker.sh opened
# (a "hosts" entry in /etc/docker/daemon.json plus a systemd override that dropped `-H fd://`).
#
# Containers keep running: the script turns on Docker's live-restore with a reload (which restarts nothing)
# before restarting the daemon. Only the containers that mount the Docker socket (Portainer, Homepage)
# are restarted at the end, because they would otherwise keep a handle on the old, deleted socket.
# live-restore stays on afterwards.
#
# Usage: sudo bash install/close-docker-api.sh [--check]
#   --check   report what would change, change nothing

set -Eeuo pipefail

DAEMON_JSON=/etc/docker/daemon.json
OVERRIDE=/etc/systemd/system/docker.service.d/override.conf
# The override this repo used to install, with whitespace and newlines removed.
OVERRIDE_OURS='[Service]ExecStart=ExecStart=/usr/bin/dockerd'
SOCKET=/run/docker.sock

CHECK_ONLY=false
[ "${1:-}" = "--check" ] && CHECK_ONLY=true

c_red=$'\e[31m'; c_yel=$'\e[33m'; c_grn=$'\e[32m'; c_bld=$'\e[1m'; c_off=$'\e[0m'
step() { echo; echo "${c_bld}==> $*${c_off}"; }
info() { echo "    $*"; }
ok()   { echo "    ${c_grn}ok${c_off}  $*"; }
die()  { echo "${c_red}ERROR${c_off} $*" >&2; exit 1; }

DAEMON_STOPPED=false
on_error() {
  echo "${c_red}ERROR${c_off} '${BASH_COMMAND}' failed (line $1)." >&2
  if $DAEMON_STOPPED; then
    echo "      Docker may be stopped. Containers keep running (live-restore), but start Docker again with:" >&2
    echo "      sudo systemctl start docker.socket docker.service" >&2
  fi
}
trap 'on_error $LINENO' ERR

[ "$(id -u)" -eq 0 ] || die "run as root: sudo bash $0 ${1:-}"
command -v python3 >/dev/null || die "python3 is required to edit $DAEMON_JSON"

port_open() { ss -ltn | grep -qE '[:.]2375\s'; }
has_tcp_host() { grep -qs 'tcp://' "$DAEMON_JSON"; }
override_is_ours() { [ -f "$OVERRIDE" ] && [ "$(tr -d ' \t\r\n' < "$OVERRIDE")" = "$OVERRIDE_OURS" ]; }
live_restore_on() { [ "$(docker info --format '{{.LiveRestoreEnabled}}' 2>/dev/null)" = true ]; }

# json_edit <python statements on `config`>: edits daemon.json in place, deletes it if it ends up empty.
json_edit() {
  python3 - "$DAEMON_JSON" "$1" <<'EOF'
import json, os, sys
path, code = sys.argv[1], sys.argv[2]
config = {}
if os.path.exists(path):
    with open(path) as f:
        config = json.load(f)
exec(code)
if config:
    with open(path, "w") as f:
        json.dump(config, f, indent=2)
        f.write("\n")
elif os.path.exists(path):
    os.remove(path)
EOF
}

step "Preflight"
if ! port_open && ! has_tcp_host && [ ! -f "$OVERRIDE" ]; then
  ok "port 2375 is closed and no TCP host is configured: nothing to do"
  exit 0
fi
if port_open; then info "port 2375 is open"; else info "port 2375 is not listening"; fi
has_tcp_host && info "$DAEMON_JSON has a tcp:// host: $(grep -o 'tcp://[^"]*' "$DAEMON_JSON")"
if [ -f "$OVERRIDE" ]; then
  override_is_ours || die "$OVERRIDE differs from the one this repo installed; check it by hand:"$'\n'"$(cat "$OVERRIDE")"
  ok "$OVERRIDE is the one this repo installed"
fi
python3 -c "import json; json.load(open('$DAEMON_JSON'))" 2>/dev/null || [ ! -f "$DAEMON_JSON" ] \
  || die "$DAEMON_JSON is not valid JSON"
swarm="$(docker info --format '{{.Swarm.LocalNodeState}}')"
[ "$swarm" = inactive ] || die "Docker Swarm is $swarm; live-restore does not work with Swarm, so containers would restart"
ok "Swarm is inactive"
running_before="$(docker ps -q | sort)"
info "$(echo "$running_before" | grep -c . || true) containers running"
mapfile -t socket_users < <(docker ps -q | xargs -r docker inspect \
  --format '{{.Name}}{{range .Mounts}} {{.Source}}{{end}}' | grep -E ' (/var)?/run/docker\.sock( |$)' | cut -d' ' -f1 | sed 's#^/##')
info "containers mounting the Docker socket (restarted at the end): ${socket_users[*]:-none}"

if $CHECK_ONLY; then
  echo; echo "${c_grn}Check only: nothing changed.${c_off}"; exit 0
fi

stamp="$(date +%Y%m%d-%H%M%S)"
step "Back up the current config"
[ -f "$DAEMON_JSON" ] && cp -a "$DAEMON_JSON" "$DAEMON_JSON.bak-$stamp" && ok "$DAEMON_JSON.bak-$stamp"
[ -f "$OVERRIDE" ] && cp -a "$OVERRIDE" "/etc/docker/override.conf.bak-$stamp" && ok "/etc/docker/override.conf.bak-$stamp"

step "Turn on live-restore (reload only, no container restarts)"
if live_restore_on; then
  ok "already on"
else
  json_edit 'config["live-restore"] = True'
  systemctl reload docker
  for _ in $(seq 1 10); do live_restore_on && break; sleep 1; done
  live_restore_on || die "live-restore did not turn on after the reload; nothing else was changed"
  ok "live-restore is on"
fi

step "Remove the TCP host and the systemd override"
json_edit 'config.pop("hosts", None)'
ok "no hosts entry left in $DAEMON_JSON"
if [ -f "$OVERRIDE" ]; then
  rm "$OVERRIDE"
  rmdir --ignore-fail-on-non-empty "$(dirname "$OVERRIDE")"
  ok "removed $OVERRIDE"
fi
systemctl daemon-reload

step "Restart Docker (containers keep running)"
# Stop the socket unit too: the old dockerd deletes the socket file it created, and systemd only
# recreates it when docker.socket starts again. Starting the socket before the daemon means nothing
# can find the path missing and create a directory in its place.
DAEMON_STOPPED=true
systemctl stop docker.service docker.socket
[ -d "$SOCKET" ] && rmdir "$SOCKET" && info "removed a directory left at $SOCKET"
systemctl start docker.socket docker.service
DAEMON_STOPPED=false
for _ in $(seq 1 30); do docker info >/dev/null 2>&1 && break; sleep 1; done
docker info >/dev/null || die "Docker did not come back"
ok "Docker is running: $(ps -o args= -C dockerd)"

step "Restart the containers that use the Docker socket"
if [ "${#socket_users[@]}" -gt 0 ]; then
  docker restart "${socket_users[@]}" >/dev/null
  ok "restarted ${socket_users[*]}"
else
  info "none"
fi

step "Verify"
port_open && die "port 2375 is still open"
ok "port 2375 is closed"
[ -S "$SOCKET" ] || die "$SOCKET is not a socket"
ok "$SOCKET is a socket ($(stat -c '%U:%G %a' "$SOCKET"))"
running_after="$(docker ps -q | sort)"
stopped="$(comm -23 <(echo "$running_before") <(echo "$running_after"))"
if [ -n "$stopped" ]; then
  echo "    ${c_yel}WARN${c_off} these containers were running before and are not now:"
  mapfile -t stopped_ids <<< "$stopped"
  docker inspect --format '      {{.Name}} {{.State.Status}}' "${stopped_ids[@]}" || true
else
  ok "all $(echo "$running_after" | grep -c .) containers that were running still are"
fi
echo; echo "${c_grn}Done. Backups of the old config are in /etc/docker/*.bak-$stamp.${c_off}"
