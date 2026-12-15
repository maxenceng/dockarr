#!/bin/bash
# Installs sops and age for the current user, in ~/.local/bin. No root needed.
set -euo pipefail

SOPS=v3.13.3;  SOPS_SHA=e5bec3346a873ae91d871550f3e698c1aad962aff462a080e40f25fde17fef6b
AGE=v1.4.0;    AGE_SHA=63d2f666efd5456eff86c956449ecb322f2b6eb6c5a5af4714ebb318650867cd

[ "$(uname -m)" = x86_64 ] || { echo "only x86_64 is supported here; install sops and age yourself" >&2; exit 1; }
command -v jq > /dev/null || echo "WARNING: jq is missing and bin/pre-deploy needs it (sudo apt install jq)" >&2

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
bin="$HOME/.local/bin"; mkdir -p "$bin"

curl -fsSL -o "$tmp/sops" "https://github.com/getsops/sops/releases/download/$SOPS/sops-$SOPS.linux.amd64"
curl -fsSL -o "$tmp/age.tar.gz" "https://github.com/FiloSottile/age/releases/download/$AGE/age-$AGE-linux-amd64.tar.gz"
printf '%s  %s\n' "$SOPS_SHA" "$tmp/sops" "$AGE_SHA" "$tmp/age.tar.gz" | sha256sum --check --quiet
tar xzf "$tmp/age.tar.gz" -C "$tmp"
install -m 755 "$tmp/sops" "$tmp/age/age" "$tmp/age/age-keygen" "$bin/"
echo "installed sops $SOPS and age $AGE in $bin"
