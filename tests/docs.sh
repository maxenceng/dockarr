#!/bin/bash
# Checks that every stack, setting, command and file is documented, and that links between pages work.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
failures=0
fail() { echo "FAIL  $*"; failures=$((failures + 1)); }

for dir in services/*/; do
  name="$(basename "$dir")"
  grep -qx "### $name" docs/services.md || fail "$name has no section in docs/services.md"
  grep -q "^| \`$name\` |" docs/services.md || fail "$name is not in the address table of docs/services.md"
done
while read -r name; do
  [ -d "services/$name" ] || fail "docs/services.md describes $name, which doesn't exist"
done < <(sed -n 's/^### //p' docs/services.md)

while read -r name; do
  grep -q "\`$name\`" docs/setup.md || fail "the setting $name is not in docs/setup.md"
done < <(sed -nE 's/^([A-Z][A-Z0-9_]*)=.*/\1/p' .env.example .homepage.env.example)

while read -r name; do
  case "$name" in default | \*-up | \*-down) continue ;; esac
  grep -qE "\`(sudo )?task ${name}[\` ]" docs/commands.md || fail "task $name is not in docs/commands.md"
done < <(sed -n '/^tasks:/,$p' Taskfile.yml | sed -nE "s/^  '?([a-z*-]+)'?:\$/\1/p")
while read -r name; do
  case "$name" in komodo-up) continue ;; esac
  grep -q "^  $name:" Taskfile.yml || fail "docs/commands.md describes task $name, which doesn't exist"
done < <(grep -oE '^\| `(sudo )?task [a-z][a-z-]*' docs/commands.md | sed 's/.*task //')

while read -r file; do
  case "$file" in services/*/docker-compose.yml | services/*/config/serve.json | services/*/komodo.toml | komodo/stacks/*.toml) continue ;; esac
  grep -qF "\`$file\`" docs/repository.md || fail "$file is not in docs/repository.md"
done < <(git ls-files --cached --others --exclude-standard | sort -u | while read -r file; do [ ! -e "$file" ] || echo "$file"; done)
# shellcheck disable=SC2016  # literal backticks
while read -r file; do
  [ -e "$file" ] || fail "docs/repository.md describes $file, which doesn't exist"
done < <(grep '^| `' docs/repository.md | cut -d'|' -f2 | grep -oE '`[^`<]+`' | tr -d '`')

version="$(sed -nE 's/^## ([0-9]+\.[0-9]+\.[0-9]+) - .*/\1/p' CHANGELOG.md | sed -n 1p)"
grep -qxF "## $version" docs/releases.md || fail "$version has no report in docs/releases.md"

# anchors <page>: the link targets of its headings, the way GitHub makes them
anchors() { sed -nE 's/^#+ //p' "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9 _-]//g; s/ /-/g'; }
for page in README.md CONTRIBUTING.md docs/*.md; do
  while read -r link; do
    case "$link" in http*) continue ;; esac
    target="${link%%#*}"; anchor=""
    [ "$link" = "$target" ] || anchor="${link#*#}"
    if [ -n "$target" ]; then target="$(dirname "$page")/$target"; else target="$page"; fi
    if [ ! -e "$target" ]; then fail "$page: broken link to $link"
    elif [ -n "$anchor" ] && ! grep -qx -- "$anchor" <<< "$(anchors "$target")"; then fail "$page: no heading for $link"; fi
  done < <(grep -oE '\]\([^)]+\)' "$page" | sed 's/^](//; s/)$//')
done

[ "$failures" = 0 ] || { echo "$failures failed"; exit 1; }
echo "docs: everything is documented"
