#!/bin/bash
# Copies the Homepage config into $CONFIG/homepage and fills in every placeholder
# listed in .homepage.env.example with its value from the environment (run it through bin/with-env).
set -euo pipefail

: "${CONFIG:?CONFIG is not set (see .env)}"
dest="$CONFIG/homepage"
mkdir -p "$dest"
cp homepage/* "$dest/"

# Leave out the tiles of optional services this host doesn't use.
if [ -z "${KOMODO_HREF:-}" ]; then
  sed -i '/# only with KOMODO_HREF/,/# end/d' "$dest/services.yaml"
fi
stacks="$(../bin/stacks)"
tiles="$(awk -v stacks="$stacks" '
  BEGIN { n = split(stacks, list, "\n"); for (i = 1; i <= n; i++) runs[list[i]] = 1 }
  /^- / { group = $0; next }             # printed with its first tile, so empty groups disappear
  /^    - / {
    skip = 0
    if (match($0, / # stack .*/)) {
      skip = 1; m = split(substr($0, RSTART + 9), names, " ")
      for (i = 1; i <= m; i++) if (names[i] in runs) skip = 0
      $0 = substr($0, 1, RSTART - 1)
    }
    if (!skip && group != "") { print group; group = "" }
  }
  /^[^ ]/ { skip = 0 }
  !skip { print }' "$dest/services.yaml")"
printf '%s\n' "$tiles" > "$dest/services.yaml"

# Escape a value for the replacement side of a sed s@...@...@ expression.
escape() { printf '%s' "$1" | sed -e 's/[\\&@]/\\&/g'; }

missing=()
while IFS='=' read -r name _; do
  name="${name%$'\r'}"
  [ -n "$name" ] || continue
  grep -q "\b$name\b" "$dest/settings.yaml" "$dest/services.yaml" || continue
  if [ -z "${!name:-}" ]; then missing+=("$name"); continue; fi
  # \b keeps SONARR_HREF from matching inside SONARR_ANIME_HREF.
  sed -i "s@\b$name\b@$(escape "${!name}")@g" "$dest/settings.yaml" "$dest/services.yaml"
done < ../.homepage.env.example

if [ "${#missing[@]}" -gt 0 ]; then
  echo "Not set in .homepage.env, left as placeholders: ${missing[*]}" >&2
fi
