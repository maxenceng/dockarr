#!/bin/bash
# Installs or updates Periphery, Komodo's agent, as a systemd user service. No root needed.
# Run it after `task komodo-up`, and again whenever the komodo-core version changes.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -n "${DOCKARR_ENV_LOADED:-}" ] || exec "$here/../bin/with-env" "$0" "$@"

VERSION=v2.4.0
SHA=ff36cbf8310cdb2497c57189eaa445b3830a0a82580881c41d74b037a4baf369
grep -q "komodo-core:${VERSION#v}\$" "$here/../services/komodo/docker-compose.yml" \
  || { echo "VERSION in $0 doesn't match services/komodo/docker-compose.yml" >&2; exit 1; }

bin="$HOME/.local/bin"; config="$HOME/.config/komodo"; units="$HOME/.config/systemd/user"
mkdir -p "$bin" "$config" "$units" "$HOME/komodo"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

if ! echo "$SHA  $bin/periphery" | sha256sum --check --status 2>/dev/null; then
  curl -fsSL -o "$bin/periphery.new" "https://github.com/moghtech/komodo/releases/download/$VERSION/periphery-x86_64"
  echo "$SHA  $bin/periphery.new" | sha256sum --check --quiet
  chmod 755 "$bin/periphery.new"; mv "$bin/periphery.new" "$bin/periphery"
fi

if [ ! -f "$config/periphery.config.toml" ]; then
  key="$("$here/komodo-setup.py" onboarding-key)"
  (umask 077; cat > "$config/periphery.config.toml" <<TOML
root_directory = "$HOME/komodo"
core_address = "ws://127.0.0.1:9120"
connect_as = "local"
onboarding_key = "$key"
# No shell access from the web interface.
disable_terminals = true
disable_container_terminals = true
TOML
  )
fi

cat > "$units/komodo-periphery.service" <<'UNIT'
[Unit]
Description=Komodo Periphery (deploys the dockarr stacks)

[Service]
ExecStart=%h/.local/bin/periphery --config-path %h/.config/komodo/periphery.config.toml
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
UNIT
loginctl enable-linger   # keep it running after logout
systemctl --user daemon-reload
systemctl --user enable --quiet komodo-periphery
systemctl --user restart komodo-periphery
echo "Periphery $VERSION is running"
