#!/bin/sh
# Copies every SQLite database under /configs to /staging/sqlite, through SQLite so the copy is
# consistent while the apps run. Skips caches and .before-rollback copies.
set -u
failed=0
rm -rf /staging/sqlite; mkdir -p /staging/sqlite
find /configs -xdev -type d \( -name cache -o -name '*.before-rollback' -o -name mongo -o -name grimmory-mariadb \) -prune -o \
  -type f \( -name '*.db' -o -name '*.sqlite' -o -name '*.sqlite3' \) -print > /tmp/databases
while IFS= read -r db; do
  [ "$(head -c 15 "$db" 2>/dev/null)" = "SQLite format 3" ] || continue
  copy="/staging/sqlite/${db#/configs/}"
  mkdir -p "$(dirname "$copy")"
  if sqlite3 "$db" ".timeout 60000" ".backup '$copy'"; then
    chown "$(stat -c %u:%g "$db")" "$copy"; chmod "$(stat -c %a "$db")" "$copy"
  else
    echo "FAILED to copy $db" >&2; failed=1
  fi
done < /tmp/databases
echo "$(find /staging/sqlite -type f | wc -l) SQLite databases copied"
exit $failed
