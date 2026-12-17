# shellcheck shell=sh disable=SC2034
# "Backward-incompatible changes" in https://www.home-assistant.io/blog/categories/core/
EXCLUDES="./deps ./tts"

# yaml <grep -E pattern> <message>: warn if the YAML configuration matches
yaml() {
  hits="$(find /data -maxdepth 3 -name '*.yaml' ! -path '*/.storage/*' ! -path '*/custom_components/*' \
    -exec grep -lE "$1" {} + 2>/dev/null | sed 's#^/data/##' | tr '\n' ' ')"
  [ -z "$hits" ] || warn "$2 ($hits)"
}

# integration <domain> <message>: warn if an integration set up in the UI is affected
integration() {
  if grep -qE "\"domain\":[[:space:]]*\"$1\"" /data/.storage/core.config_entries 2>/dev/null; then warn "$2"; fi
}

check() {
  if ! version_le 2026.12 "$OLD"; then
    integration crownstone "2026.12 removed the Crownstone integration"
    integration fitbit "2026.12 removed the Fitbit integration"
    integration zwave_js "2026.12 needs zwave-js-server 3.12.0 (Z-Wave JS UI 11.26.2) or newer. Update it first."
    integration vallox "2026.12 renamed the Vallox presets and states to lowercase. Update automations that use them."
    integration unifiprotect "2026.12 replaced the UniFi Protect alarm panel with one per arm profile. Update automations."
    yaml '^[[:space:]]*db_url:' "2026.12 URL-decodes the name in database URLs. Check it if it contains a % sign."
  fi
}
