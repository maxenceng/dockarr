# shellcheck shell=bash
# Shared by the scripts in bin/. Source it, don't run it.
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

die()  { echo "ERROR: $*" >&2; exit 1; }
info() { echo "==> $*"; }

# Re-run the calling script with this host's configuration loaded (see bin/with-env).
need_env() {
  [ -n "${DOCKARR_ENV_LOADED:-}" ] || exec "$ROOT/bin/with-env" "$0" "$@"
}

# stack_dir <stack>
stack_dir() {
  [[ "$1" =~ ^[a-z0-9-]+$ ]] && [ -f "$ROOT/services/$1/docker-compose.yml" ] || die "no such stack: $1"
  echo "$ROOT/services/$1"
}

# backups_dir: the same default as common/guard.yml
backups_dir() { echo "${BACKUPS:-${CONFIG:?CONFIG is not set}/backups}"; }

running() { [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]; }

# dump_databases <directory>: consistent dumps of the database servers.
# Their files can't be copied safely while they run. SQLite files are handled in bin/backup.
dump_databases() {
  local dir="$1"
  mkdir -p "$dir"
  if running grimmory-mariadb; then
    # shellcheck disable=SC2016  # expanded inside the container
    docker exec grimmory-mariadb sh -c \
      'MYSQL_PWD="$MYSQL_PASSWORD" exec mariadb-dump -u grimmory --single-transaction grimmory' \
      | gzip > "$dir/grimmory.sql.gz.part"
    mv "$dir/grimmory.sql.gz.part" "$dir/grimmory.sql.gz"
  fi
  if running komodo-mongo; then
    # shellcheck disable=SC2016
    docker exec komodo-mongo sh -c \
      'exec mongodump --quiet --archive --gzip -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin' \
      > "$dir/komodo.archive.gz.part"
    mv "$dir/komodo.archive.gz.part" "$dir/komodo.archive.gz"
  fi
}
