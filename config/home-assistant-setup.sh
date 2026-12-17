#!/bin/bash
# Copies the Home Assistant configuration into $CONFIG/home-assistant. Run it through bin/with-env.
set -euo pipefail

: "${CONFIG:?CONFIG is not set (see .env)}"
dest="$CONFIG/home-assistant"
mkdir -p "$dest/themes"
cp home-assistant/* "$dest/"
# configuration.yaml includes these. Home Assistant starts in recovery mode if one is missing.
for file in automations scripts scenes; do
  [ -e "$dest/$file.yaml" ] || touch "$dest/$file.yaml"
done
