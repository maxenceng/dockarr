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
    docker run --rm --network none -v "$dir:/dir" alpine:3.25.1 chown "$(id -u):$(id -g)" /dir
  done
}

# notify <title> <message>: sends an alert to ntfy if this server runs it, otherwise to Home Assistant if it's set up.
# Never fails: an alert that can't be sent mustn't stop what reported it.
notify() {
  # The tokens go through stdin so they don't show in the process list.
  if [ -n "${NTFY_TOKEN:-}" ] && curl -fsS -m 20 -o /dev/null -H @- -H "Title: $1" -H "Tags: warning" -d "$2" \
    http://127.0.0.1:2586/dockarr <<< "Authorization: Bearer $NTFY_TOKEN" 2>/dev/null; then
    return 0
  fi
  if [ -n "${HOME_ASSISTANT_HREF:-}" ] && [ -n "${HOME_ASSISTANT_KEY:-}" ]; then
    jq -n --arg title "$1" --arg message "$2" '{notification_id: ("dockarr_" + ($title | ascii_downcase | gsub("[^a-z]+"; "_"))), $title, $message}' \
      | curl -fsS -m 20 -o /dev/null -H @/dev/fd/3 -H 'Content-Type: application/json' -d @- \
        "$HOME_ASSISTANT_HREF/api/services/persistent_notification/create" 3<<< "Authorization: Bearer $HOME_ASSISTANT_KEY" 2>/dev/null && return 0
  fi
  echo "WARNING: alert not sent, neither ntfy nor Home Assistant answered: $1" >&2
}

# heartbeat <setting>: tells Uptime Kuma that a scheduled job ran, through the push check whose token is in that setting.
# Its check alerts you when this doesn't come in time, so a job that stopped running is noticed too. Never fails.
heartbeat() {
  local token="${!1:-}"
  [ -n "$token" ] || return 0
  # The token goes through stdin so it doesn't show in the process list.
  curl -fsS -m 20 -o /dev/null -K - <<< "url = \"http://127.0.0.1:3001/api/push/$token?status=up&msg=OK\"" 2>/dev/null \
    || echo "WARNING: Uptime Kuma didn't answer, so it doesn't know that this job ran" >&2
}

running() { [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]; }

# The ports published by the stacks, so the addresses in the settings (made for a browser) don't matter here.
transmission=http://127.0.0.1:9091/transmission/rpc
# shellcheck disable=SC2034  # used by the scripts
arrs=("SONARR_KEY 8989" "SONARR_ANIME_KEY 9989" "RADARR_KEY 7878" "RADARR_ANIME_KEY 8878")

# The passwords go through a file descriptor so they don't show in the process list.
transmission_auth() {
  local key="${TRANSMISSION_KEY:-}"
  [ -n "$key" ] || return 0
  key="${key//\\/\\\\}"; key="${key//\"/\\\"}"
  printf 'user = ":%s"\n' "$key"
}
# transmission_session <seconds>: Transmission answers 409 with a session id first, to be sent back with each request.
transmission_session() {
  curl -sS -m "$1" -o /dev/null -D - -K <(transmission_auth) "$transmission" \
    | tr -d '\r' | awk -F': ' 'tolower($1) == "x-transmission-session-id" { print $2 }'
}
# transmission_rpc <session> <seconds> <request>
transmission_rpc() {
  curl -fsS -m "$2" -H "X-Transmission-Session-Id: $1" -K <(transmission_auth) -d @- "$transmission" <<< "$3"
}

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

# with_retries <command>...: tries again for about 2 minutes. An update can restart a database while another stack dumps it.
with_retries() {
  local attempt
  for attempt in {1..25}; do
    if "$@"; then return 0; fi
    [ "$attempt" = 25 ] || { echo "==> $1 failed, the database may be restarting. Trying again in 5 seconds." >&2; sleep 5; }
  done
  die "$1 still fails after $attempt attempts"
}

dump_grimmory() {
  # shellcheck disable=SC2016  # expanded inside the container
  docker exec grimmory-mariadb sh -c \
    'MYSQL_PWD="$MYSQL_PASSWORD" exec mariadb-dump -u grimmory --single-transaction grimmory' \
    | gzip > "$1/grimmory.sql.gz.part"
}

dump_komodo() {
  # shellcheck disable=SC2016
  docker exec komodo-mongo sh -c \
    'exec mongodump --quiet --archive --gzip -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin' \
    > "$1/komodo.archive.gz.part"
}

write_dumps() {
  local dir="$1"
  if running grimmory-mariadb; then
    with_retries dump_grimmory "$dir"
    mv "$dir/grimmory.sql.gz.part" "$dir/grimmory.sql.gz"
  fi
  if running komodo-mongo; then
    with_retries dump_komodo "$dir"
    mv "$dir/komodo.archive.gz.part" "$dir/komodo.archive.gz"
  fi
}
