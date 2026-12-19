#!/bin/bash
# Copies the Homepage config into $CONFIG/homepage and fills in every placeholder
# listed in .homepage.env.example with its value from the environment (run it through bin/with-env).
# Your own design goes in homepage/ in the private settings repo: its files replace the ones here, or are added to them.
# What is in its images/ goes to $CONFIG/images.
set -euo pipefail

: "${CONFIG:?CONFIG is not set (see .env)}"
dest="$CONFIG/homepage"
mkdir -p "$dest"
# A custom.css written by hand there is kept: ours starts with "dockarr:", and Homepage creates an empty one.
css="$dest/custom.css"
if [ -s "$css" ] && ! grep -q 'dockarr:' <<< "$(head -n 1 "$css")"; then
  find homepage -maxdepth 1 -type f ! -name custom.css -exec cp -t "$dest" {} +
  echo "Homepage: kept your own $css"
else
  cp homepage/* "$dest/"
fi
own="${DOCKARR_ENV:-../../dockarr-env}/homepage"
if [ -d "$own" ]; then
  find "$own" -maxdepth 1 -type f -exec cp -t "$dest" {} +
  if [ -d "$own/images" ]; then mkdir -p "$CONFIG/images"; cp -R "$own/images/." "$CONFIG/images/"; fi
  echo "Homepage: used your own files from $own"
fi

# Leave out the tiles of optional services this host doesn't use.
if [ -z "${KOMODO_HREF:-}" ]; then
  sed -i '/# only with KOMODO_HREF/,/# end/d' "$dest/services.yaml"
fi
if [ -z "${DATA:-}" ]; then
  sed -i '/# only with DATA/,/# end/d' "$dest/widgets.yaml"
fi
stacks="$(../bin/stacks)"
tiles="$(awk -v stacks="$stacks" '
  BEGIN { n = split(stacks, list, "\n"); for (i = 1; i <= n; i++) runs[list[i]] = 1 }
  /^- / { group = $0; indent = 0; skip = 0; next }   # printed with its first tile, so empty groups disappear
  /^ +- / && (!indent || match($0, /-/) == indent) {  # a tile: as far in as the first one of its group
    indent = match($0, /-/); skip = 0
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

files=("$dest"/{settings,services,widgets,bookmarks}.yaml)
missing=()
while IFS='=' read -r name _; do
  name="${name%$'\r'}"
  [ -n "$name" ] || continue
  grep -q "\b$name\b" "${files[@]}" || continue
  if [ -z "${!name:-}" ]; then missing+=("$name"); continue; fi
  # \b keeps SONARR_HREF from matching inside SONARR_ANIME_HREF.
  sed -i "s@\b$name\b@$(escape "${!name}")@g" "${files[@]}"
done < ../.homepage.env.example

if [ "${#missing[@]}" -gt 0 ]; then
  echo "Not set in .homepage.env, left as placeholders: ${missing[*]}" >&2
fi
