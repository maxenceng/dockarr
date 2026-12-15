# shellcheck shell=sh disable=SC2034
# https://github.com/jellyfin/jellyfin/releases/tag/v12.0
EXCLUDES="./cache ./log"

check() {
  if [ "$(major "$OLD")" -lt 12 ] && [ "$(major "$NEW")" -ge 12 ]; then
    version_le 10.10.7 "$OLD" || die "Jellyfin 12 only upgrades from 10.10.7 or newer. Go to 10.11.x first."
    if [ -d /data/data/plugins ]; then
      warn "third-party plugins will be moved to data/plugins-before-12. Reinstall them from the catalogue."
    fi
    warn "after the upgrade, run Dashboard > Libraries > Scan All Libraries. Jellyfin 12 requires it."
  fi
}

migrate() {
  if [ "$(major "$OLD")" -lt 12 ] && [ "$(major "$NEW")" -ge 12 ] && [ -d /data/data/plugins ]; then
    mkdir -p /data/data/plugins-before-12
    chown "$(stat -c %u:%g /data/data/plugins)" /data/data/plugins-before-12
    for plugin in /data/data/plugins/*/; do
      [ -d "$plugin" ] && [ "$(basename "$plugin")" != configurations ] || continue
      mv "$plugin" /data/data/plugins-before-12/
    done
  fi
}
