# shellcheck shell=sh disable=SC2034
# "Backward-incompatible changes" in https://www.home-assistant.io/blog/categories/core/
EXCLUDES="./deps ./tts"

# yaml <grep -E pattern> <message>: warn if the YAML configuration matches
yaml() {
  hits="$(find /data -maxdepth 3 -name '*.yaml' ! -path '*/.storage/*' ! -path '*/custom_components/*' \
    -exec grep -lE "$1" {} + 2>/dev/null | sed 's#^/data/##' | tr '\n' ' ')"
  [ -z "$hits" ] || warn "$2 ($hits)"
}

check() {
  if ! version_le 2026.11 "$OLD"; then
    yaml 'entered_home|left_home|is_home|is_not_home' "2026.5 removed these home triggers and conditions"
    yaml '(^|[[:space:]])(color_temp|min_mireds|max_mireds):' "2026.3 removed mired colour temperatures, use kelvin"
    yaml 'platform:[[:space:]]*template' "2026.6 removed the legacy template platform syntax"
    yaml 'platform:[[:space:]]*telegram' "2026.11 removed the Telegram notify platform from YAML"
    yaml '^[[:space:]]*offset:' "2026.11 changed the sign of sun and calendar offsets"
    warn "2026.10 makes usernames lowercase. Log in with the lowercase form."
  fi
}
