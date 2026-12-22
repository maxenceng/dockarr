# Alerts and maintenance (optional)

Everything here is optional. Without it, dockarr works as before, but nobody is told when something goes wrong.

## Alerts on your phone

[ntfy](services.md#ntfy) receives the alerts and sends them to the ntfy app on your phone. Run it, then:

| What fails | Who sends the alert | Set up with |
|---|---|---|
| A deployment, a server or Docker that doesn't answer, an app that stays unhealthy | Komodo | `task komodo-setup`, once ntfy runs |
| An app that stops answering | [Uptime Kuma](services.md#uptime-kuma) | its web page |
| The nightly backup | `bin/backup` | nothing more |
| A disk that fails or fills up | `bin/check-disks` | `task disks -- --install` |

The alerts go to the `dockarr` topic. Without ntfy, the backup and disk alerts go to Home Assistant instead, if
`HOME_ASSISTANT_HREF` and `HOME_ASSISTANT_KEY` are set. Komodo and Uptime Kuma need ntfy.

## Jobs that stop running

An alert when a job fails doesn't help if the job doesn't run at all: a removed cron line, a server that was off at night.
With [Uptime Kuma](services.md#uptime-kuma), each job can report after a successful run, and you get an alert when a report is
late. For each one, add a check of type **Push** in Uptime Kuma, with this interval, then save its token (the end of its push
address) in your settings:

| Job | Setting | Interval |
|---|---|---|
| Nightly backup | `UPTIME_KUMA_PUSH_BACKUP` | 25 hours, `90000` seconds |
| Daily disk check | `UPTIME_KUMA_PUSH_DISKS` | 25 hours, `90000` seconds |
| Weekly cleanup | `UPTIME_KUMA_PUSH_CLEANUP` | 7 days and 1 hour, `608400` seconds |
| Monthly torrent cleanup | `UPTIME_KUMA_PUSH_TORRENTS` | 32 days, `2764800` seconds |

The scripts reach Uptime Kuma at `http://127.0.0.1:3001`. A failed backup or disk problem is still sent straight away, and
the push check adds a second alert once the report is late.

To try it: `bin/with-env bash -c '. bin/lib.sh; notify "Test" "Hello from dockarr"'`.

## Disks

```sh
task disks                  # show the health of the disks and the free space
task disks -- --install     # check every day at 07:00, and send an alert if something is wrong
task disks -- --enable      # turn SMART on, where a disk has it off
```

Some disks come with SMART turned off, and then record nothing. `task disks` says so. `--enable` turns it on, a setting
each disk keeps, and changes nothing else.

- **Health:** reads each disk's SMART data, in a privileged container (`disks/Dockerfile`). It reports a disk that says it is
  failing, and any increase of the counters that only go up on a dying disk: reallocated, pending and uncorrectable
  sectors, or media errors on NVMe. A count that is already above 0 is reported once, then only when it grows.
- **Space:** warns when `/`, `$CONFIG`, `$DATA` or `$BACKUPS` is 90% full, or `DISK_ALERT_PERCENT`.
- A sleeping disk isn't woken up: it is checked another day. Disks behind some USB adapters have no SMART data.

The last run is logged in `~/.local/state/dockarr-disks.log`.

## Cleanup

```sh
task cleanup                # now
task cleanup -- --install   # every Sunday at 05:00
```

It removes the Docker images that no container uses and the build cache, when they are more than a week old. Containers,
volumes and app data are never touched. An image that was removed is downloaded again when it's needed.

Container logs are kept by Docker without a size limit. They are usually small, but a noisy app can fill a disk. To cap them,
create `/etc/docker/daemon.json` with the content below, then run `sudo systemctl restart docker`, which restarts every app.
The limit applies to containers created afterwards, so to each app at its next update.

```json
{ "log-driver": "local", "log-opts": { "max-size": "20m", "max-file": "3" } }
```

## Old torrents

```sh
task clean-torrents -- --dry-run   # list what would be removed, change nothing
task clean-torrents                # now
task clean-torrents -- --install   # on the 1st of every month at 06:00
```

It removes from Transmission every public torrent, and the private ones added more than 6 months ago (`TORRENTS_PRIVATE_DAYS`,
`183` days). Their `.torrent` file and their data in `$DOWNLOADS` are deleted with them. Private torrents added since then
keep seeding, which private trackers expect.

- **Only finished torrents.** One that is still downloading, or stopped halfway, is left alone.
- **Imported first.** For each torrent, it asks every Sonarr and Radarr whose API key is set. One they downloaded but haven't
  imported into the library yet is kept, since its data may be the only copy. A torrent they don't know, added by hand or by
  Shelfmark, is removed without this check.
- **If Sonarr or Radarr doesn't answer**, the torrents it might know are kept, and the job ends with an error. It then doesn't
  report to Uptime Kuma, so you hear about it.

It reaches Transmission at `http://127.0.0.1:9091`, with `TRANSMISSION_KEY` as its password, and the four Sonarr and Radarr at
their ports on this server. The last run is logged in `~/.local/state/dockarr-torrents.log`.
