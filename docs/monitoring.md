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
| Nightly video conversion | `UPTIME_KUMA_PUSH_CONVERT` | 32 hours, `115200` seconds |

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

## Smaller videos

Converts the H.264 (x264) videos of the Jellyfin library to H.265 (x265), which takes less space for almost the same picture.
It needs an NVIDIA graphics card that encodes H.265 with B-frames (GTX 16, RTX 20 or newer), its driver with the encoding library
(`libnvidia-encode`, version 520 or newer) and `nvidia-container-toolkit`. Without them, it says so and changes nothing.

```sh
task convert-media                              # list what would be converted, change nothing
task convert-media -- --try "/path/to/a film.mkv"       # convert one, and keep the original as "a film.mkv.original"
task convert-media -- --undo "/path/to/a film.mkv"      # put the original back
task convert-media -- --accept "/path/to/a film.mkv"    # keep the result, delete the original
task convert-media -- --replace --limit 5       # convert the 5 biggest and DELETE their originals
task convert-media -- --replace                 # the same for all of them
task convert-media -- --install --replace       # every night from 01:00 to 07:00
```

**The originals can't be recovered after `--replace` or `--accept`**: the nightly backup doesn't contain your films and series.
Start with a few `--try`: the result takes the original's place, so you can watch it in Jellyfin on your usual devices. They must
be able to play H.265. For those that can't, Jellyfin converts while you watch, which is heavy for the processor.

The first list reads every file and can take a while. What it learns is kept in `~/.local/state/dockarr-convert-media`, with the
files that were tried and kept, so they aren't tried every night. `task convert-media -- --retry` forgets those, for example after
changing the quality. The last nightly run is logged in `~/.local/state/dockarr-convert.log`.

### What it converts

Only the picture, in the `mkv` and `mp4` files of the folders that Jellyfin reads in `$DATA`. The sound, subtitles, chapters, fonts,
covers, titles and languages are copied. 8-bit stays 8-bit and 10-bit stays 10-bit. The file keeps its name, owner and
rights. Its date moves by 2 seconds, otherwise Jellyfin wouldn't see that it changed.

It leaves alone the videos that are interlaced, HDR or 3D, those already in another format than H.264, and the files with a track
that can't be copied. A result replaces the original only if:

- it saves at least 20%;
- it has the same tracks, languages, titles, chapters and attached files;
- it plays from start to end, with as many pictures as were converted and the length of the original;
- ffmpeg found nothing damaged in the original, and the original didn't change in the meantime.

### When it waits

It converts one file at a time, with the lowest priority, and checks before each one. It waits while Transmission downloads, or
takes more than 5 seconds to answer, while Sonarr or Radarr imports or reads its files, from 45 minutes before the nightly
backup until its end, and before replacing a video that somebody is watching. It stops when the disk would have less than 20 GB
free. If it's interrupted, the file being converted stays as it was, and the next run starts it again. Temporary files are in
`$DATA/.convert-media`.

It reaches Transmission, Sonarr and Radarr like [the torrent cleanup](#old-torrents). A Sonarr or Radarr without an API key in your
settings isn't checked.

### Quality

`CONVERT_MEDIA_QUALITY` goes from `1` (best) to `51`, `28` by default. On a scene of a 1080p film at 6 Mb/s (Tears of Steel):

| Setting | Size compared to the original | Likeness ([VMAF](https://github.com/Netflix/vmaf), out of 100) |
|---|---|---|
| `24` | 85% | 97.5 |
| `26` | 64% | 96.6 |
| `28` | 48% | 95.4 |
| `30` | 37% | 93.8 |

Other videos give other results, mostly grainy ones, which stay bigger. A lower setting also means that more files are
kept as they were, because they'd save less than 20%.

### Sonarr, Radarr and Jellyfin

- **Jellyfin** keeps what you watched, since the file's path is the same. It reads the file again at its next scan, and makes
  its own preview images again if you use them.
- **Sonarr and Radarr** see the new size and format at their next scan, and keep the quality and release name they know. The file
  name can still say `x264`.
- **Custom formats:** they are scored on the original release name, so a converted file normally keeps its score. It can change if
  you score x265 and let Sonarr or Radarr rename files with their format in the name. If x265 then counts against a file, they
  could download it again, in a loop. Set that score to 0 first.
- If they later find a better release, they replace the converted file as they would any other, and it's converted too.
