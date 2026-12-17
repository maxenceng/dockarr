#!/bin/bash
# Publishes the newest version in CHANGELOG.md as a GitHub release, unless it already exists.
#   .github/release.sh --dry-run   only print what would be published
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

version="$(sed -nE 's/^## ([0-9]+\.[0-9]+\.[0-9]+) - [0-9]{4}-[0-9]{2}-[0-9]{2}$/\1/p' CHANGELOG.md | sed -n 1p)"
[ -n "$version" ] || { echo "no released version in CHANGELOG.md yet"; exit 0; }
notes="$(awk -v heading="## $version - " 'index($0, heading) == 1 { found = 1; next } /^## / { found = 0 } found' CHANGELOG.md)"
[ -n "${notes//[[:space:]]/}" ] || { echo "version $version has no notes" >&2; exit 1; }
repo="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-maxenceng/dockarr}"
notes+=$'\n\n'"[How this release went]($repo/blob/master/docs/releases.md#${version//./})"

if [ "${1:-}" = --dry-run ]; then printf 'v%s\n%s\n' "$version" "$notes"; exit 0; fi
if [ -n "$(git ls-remote --tags origin "refs/tags/v$version")" ]; then echo "v$version is already released"; exit 0; fi
gh release create "v$version" --title "v$version" --notes "$notes" --target "$(git rev-parse HEAD)"
