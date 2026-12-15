#!/bin/sh
# Runs in a one-shot container before an app starts. The app depends on this one succeeding, so it
# never starts on a version that was not reviewed, backed up and prepared first.
#
#   MODE=check     (bin/pre-deploy, while the old version is still running) changes nothing
#   MODE=migrate   (default, once the old version is stopped) backs up, runs the app's migration
#
# Mounts: /data = the app's data, /state = deployed versions, /backup = backups, /upgrades = this directory
set -eu
. /upgrades/lib.sh

: "${APP:?}" "${IMAGE:?}"
MODE="${MODE:-migrate}"
KEEP=3
NEW_TAG="${IMAGE##*:}"
OLD_TAG="$(cat "/state/$APP" 2>/dev/null || true)"
OLD="$(version_of "$OLD_TAG")"; NEW="$(version_of "$NEW_TAG")"

log()  { echo "[$APP] $*"; }
warn() { echo "[$APP] WARNING: $*"; }
die()  { echo "[$APP] BLOCKED: $*" >&2; exit 1; }
record() { [ "$MODE" = check ] || echo "$NEW_TAG" > "/state/$APP"; }

# upgrades/apps/<app>.sh can override these. They can use $OLD, $NEW, warn and die.
EXCLUDES=""       # tar patterns to leave out of the backup, relative to /data (e.g. ./cache)
check() { :; }    # read-only: refuse or warn about this upgrade
migrate() { :; }  # change /data, after the backup
# shellcheck disable=SC1090
[ ! -f "/upgrades/apps/$APP.sh" ] || . "/upgrades/apps/$APP.sh"

[ "$OLD_TAG" != "$NEW_TAG" ] || exit 0

if [ -z "$OLD_TAG" ]; then
  [ -z "$(ls -A /data)" ] || die "there is existing data, but no container to tell which version it is from. If you know the version, write its image tag to \$CONFIG/.upgrades/$APP (for example: echo $NEW_TAG > .../.upgrades/$APP), then deploy again."
  log "new install of $NEW_TAG"
  record; exit 0
fi

log "$OLD_TAG -> $NEW_TAG"
why="$(reviewed "$IMAGE" /upgrades/reviewed.txt)" || die "$why"
if [ "$OLD" = "$NEW" ]; then log "same version, rebuilt image"; record; exit 0; fi
version_le "$OLD" "$NEW" || die "this is a downgrade. Restore the backup first: task rollback -- $APP"
check

set --
for pattern in $EXCLUDES; do set -- "$@" --exclude "$pattern"; done
need="$(du -sk /data | cut -f1)"
free="$(df -Pk /backup | awk 'NR == 2 { print $4 }')"
[ "$free" -gt "$need" ] || die "the backup may need $((need / 1024)) MB, only $((free / 1024)) MB is free"

if [ "$MODE" = check ]; then log "checks passed"; exit 0; fi

file="/backup/$APP-$OLD_TAG-$(date +%Y%m%d-%H%M%S).tar.gz"
log "backing up to $(basename "$file")"
# Only the backup is private: files that migrate() creates must stay readable by the app.
(umask 077; tar czf "$file.part" "$@" -C /data .)
mv "$file.part" "$file"
# Same owner as the backup directory, so it can be managed without root.
chown "$(stat -c %u:%g /backup)" "$file"
# shellcheck disable=SC2012
ls -1t /backup/"$APP"-[0-9v]*.tar.gz | tail -n +$((KEEP + 1)) | xargs -r rm -f

migrate
record
log "ready for $NEW_TAG"
