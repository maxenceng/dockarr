# Backups

```sh
task backup -- --install      # every night at 04:00
task backup                   # now
task backup -- --list
```

They need `RESTIC_PASSWORD`. **Keep a copy of it somewhere else**: without it, the backups can't be read.

## What is saved

Everything in `$CONFIG` goes to an encrypted [restic](https://restic.net) repository in `$BACKUPS/restic`. It keeps 7 daily,
4 weekly and 6 monthly backups.

- **SQLite databases** are copied through SQLite, and Grimmory's MariaDB and Komodo's MongoDB are dumped. The copies are
  consistent even though the apps are running.
- **Stirling-PDF and CloudBeaver** use H2 databases, which are copied as they are.
- **Not saved:** media, downloads, caches, the secrets files, and FileGator's accounts.

`$BACKUPS` is on the same server. To survive losing the whole machine, copy it somewhere else too.

## Checking that it works

The last run is logged in `~/.local/state/dockarr-backup.log`. If a backup fails, a notification appears in Home Assistant,
provided `HOME_ASSISTANT_HREF` and `HOME_ASSISTANT_KEY` are set.

## Restoring an app

```sh
task restore -- vaultwarden             # from the latest backup
task restore -- vaultwarden 1a2b3c4d    # from another one, with its ID from the list
```

This extracts the app's directory to `$BACKUPS/restored/` and changes nothing live. To use it:

1. Stop the app: `task vaultwarden-down`.
2. Move `$CONFIG/vaultwarden` away, and put the restored directory in its place.
3. Start the app: `task vaultwarden-up`.

### Databases

Grimmory's and Komodo's databases are in the `.dumps/` directory of any restore. With the app running:

```sh
zcat grimmory.sql.gz | docker exec -i grimmory-mariadb sh -c 'MYSQL_PWD="$MYSQL_PASSWORD" mariadb -u grimmory grimmory'
docker exec -i komodo-mongo sh -c 'mongorestore --archive --gzip --drop -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin' < komodo.archive.gz
```

## Other copies

`$BACKUPS/upgrades` has the copies made just before each upgrade. `task rollback` uses them ([upgrades.md](upgrades.md#going-back)).
