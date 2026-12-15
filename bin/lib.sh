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

# ensure_dir <directory>...: creates directories this user can write to. Goes through Docker when the parent
# belongs to root, which happens when Docker created $CONFIG itself.
ensure_dir() {
  local dir
  for dir in "$@"; do
    mkdir -p "$dir" 2>/dev/null && [ -w "$dir" ] && continue
    docker run --rm --network none -v "$dir:/dir" alpine:3.25.0 chown "$(id -u):$(id -g)" /dir
  done
}

running() { [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]; }

# dump_databases <directory>: consistent dumps of the database servers.
# Their files can't be copied safely while they run. SQLite files are handled in bin/backup.
# One at a time: Komodo deploys stacks in parallel, and they share the dumps.
dump_databases() {
  mkdir -p "$1"
  chmod 700 "$1"
  (
    flock -w 600 8 || die "another database dump is still running"
    write_dumps "$1"
  ) 8> "$1/.lock"
}

write_dumps() {
  local dir="$1"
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
