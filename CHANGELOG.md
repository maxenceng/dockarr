# Changelog

Each version here becomes a GitHub release when it reaches master. Versions follow what it takes to update a server:

- **major**: something to do by hand first, listed under "Before updating";
- **minor**: new features or app updates, `git pull` and `task <stack>-up` are enough;
- **patch**: fixes.

## 3.15.1 - 2026-12-31

### Fixed

- `task convert-media` could stop early on a video that would have become much smaller, if it has subtitles with long silences. It
  thought that less of the video was done than in reality. The videos stopped by 3.15.0 are tried again by themselves.

### Changed

- When it stops early, it now says which final size it expected and what the limit was.

## 3.15.0 - 2026-12-31

### Changed

- `task convert-media` now makes 10-bit videos, also from 8-bit originals. Dark scenes and skies are smoother, for about the same size,
  but it takes longer. Nearly every device that plays H.265 plays these too. For one that doesn't, set
  `CONVERT_MEDIA_10BIT=false`. Videos you already converted don't change.
- It leaves alone the videos that are already small for their picture size: under 2500 kb/s for a 1080p film, less for a
  smaller picture. Change that with `CONVERT_MEDIA_MIN_BITRATE`, or turn it off with `0`. The first list after this update reads
  the videos to convert once more.
- It now also waits while Sonarr or Radarr reads the files of a title, as documented. It only waited for imports.
- It stops early on a video that clearly won't be 20% smaller, instead of converting it to the end.

### Added

- After a conversion, it asks the Sonarr or Radarr that has the title to read its files again, so it shows the new size and
  format at once. If that isn't possible, the conversion still counts.

## 3.14.0 - 2026-12-31

### Added

- `task convert-media` makes your Jellyfin library smaller: it converts the H.264 (x264) videos to H.265 (x265) on an NVIDIA
  graphics card. Sound, subtitles, chapters and file names stay the same, and a result is only used after it was checked and if
  it saves at least 20%. On its own, it only lists what it would convert. `task convert-media -- --try <file>` converts one and
  keeps the original, so you can compare. `task convert-media -- --replace` converts everything and **deletes the originals**, and
  `-- --install --replace` does it every night. It waits while Transmission, Sonarr, Radarr or the backup are busy. Optional
  settings: `CONVERT_MEDIA_QUALITY`, and `UPTIME_KUMA_PUSH_CONVERT` to be alerted when it stops running. If your Sonarr or Radarr
  scores x265, read [this](docs/monitoring.md#smaller-videos) first. Without an NVIDIA card, it changes nothing.

## 3.13.2 - 2026-12-28

### Added

- A license: dockarr is now under the [MIT license](LICENSE), so you can use, change and share it freely. The projects that some
  Compose files started from are listed in [NOTICE.md](NOTICE.md). Nothing changes on your server.

## 3.13.1 - 2026-12-28

### Fixed

- When many apps were updated at once, some updates could fail and only go through at the next try. Before an app changes version,
  Grimmory's and Komodo's databases are saved, and this failed if one of them was restarting. It now tries again for about
  2 minutes. The nightly backup does the same. Nothing to do on your server, and no app restarts.

## 3.13.0 - 2026-12-28

### Security

These updates fix published vulnerabilities, so don't wait too long to install them:

- **Pi-hole** 2026.11.0 → 2026.12.0. Among others, anyone who could open its page could stop it, and your DNS with it. Your
  lists and settings are kept.
  - If you pause blocking for a while and Pi-hole restarts, blocking is on again. Before, it could stay off for good.
  - Its page can show the old version number for up to a day. `docker exec pihole pihole updatechecker` corrects it.
- **Qdrant** 1.20.3 → 1.21.0. Your data is kept, and nothing is rebuilt.
  - It refuses vectors with invalid numbers (NaN or infinite).
  - If you use its Greek word stemming, recreate those text indexes
    ([upgrade guide](https://qdrant.tech/documentation/upgrades/#upgrading-to-v121)).
  - The update is refused from Qdrant 1.19 or older, because Qdrant can't skip a version. The message says what to do.
- **CloudBeaver** 26.3.0 → 26.3.1.

### Changed

- **n8n** 3.6.4 → 3.7.4. Its MongoDB nodes no longer work with MongoDB 4.2 or older. The update changes n8n's database, so going
  back takes `task rollback -- n8n`.
- **cloudflared** 2026.12.0 → 2026.12.2. It needs TLS 1.3 to reach Cloudflare, which only matters if a firewall or proxy
  inspects your server's connections.
- **FileGator** 8.1.1 → 8.1.7. An account that can upload but not write can no longer replace an existing file.
- **Jackett** 0.25.164 → 0.25.232: updated sites. AstraTorrent, AlingPT, TR4KER, TorrentProject2 and Deep Water are gone.
- **Stirling-PDF** 3.6.1 → 3.6.2: repairs more broken files, and can add a table of contents when merging.
- **Tailscale** 1.106.5 → 1.106.6. Every app with its own Tailscale address restarts once.
  Komodo doesn't update itself: if you use it, run `task komodo-up` when it suits you. Until then it keeps working on 1.106.5.
- A rebuilt **Jellyfin** 12.4 image, and Alpine 3.25.0 → 3.25.1 for this repo's own tools: nothing to change.

## 3.12.0 - 2026-12-22

### Added

- `task clean-torrents` frees disk space in Transmission. It removes every public torrent, and the private ones added more than
  6 months ago, with their `.torrent` file and their data in `$DOWNLOADS`. It only removes finished torrents. If a torrent came
  from Sonarr or Radarr, it waits until the file is imported into your library. Run `task clean-torrents -- --dry-run` first
  to see what it would remove, then `task clean-torrents -- --install` to run it on the 1st of every month. You can change the
  6 months with `TORRENTS_PRIVATE_DAYS`. Optional: `UPTIME_KUMA_PUSH_TORRENTS` alerts you when it stops running
  ([monitoring.md](docs/monitoring.md#old-torrents)).

## 3.11.0 - 2026-12-20

### Changed

- **FileGator** 7.16.9 → 8.1.1, a complete rewrite with a new interface. Your files, accounts and passwords are kept.
  - Change the password of `admin` in the app from now on. `FILEGATOR_PASSWORD` only replaces the public default password, so
    changing the setting later does nothing.
  - Uploads are refused when less than 10% of the disk is free. To change it: Admin → Files → Minimum free space.
  - Settings from a `configuration.php` of your own aren't read any more.
- **MongoDB** 8.3.18 → 9.0.9, Komodo's database. Komodo doesn't update itself: run `task backup`, then `task komodo-up`.
- **Stirling-PDF** 3.5.0 → 3.6.1, with a tool to check and fix the accessibility of a PDF.
- **Bazarr** 1.6.2 → 1.6.3. The providers Subs4Free and Subs4Series are gone, because their sites no longer work. Its status page
  now suggests a list of allowed host names. That is optional: without one, everything works as before.
- **Jackett** 0.25.126 → 0.25.164: updated sites. RuDub is gone.
- **Tailscale** 1.106.4 → 1.106.5, with security fixes. Every app with its own Tailscale address restarts once.

## 3.10.3 - 2026-12-19

### Changed

- Renovate can propose updates all weekend, instead of only on Saturday mornings. Nothing to do on your server. It only
  matters if you use Renovate on your own copy of this repo.

## 3.10.2 - 2026-12-19

### Fixed

- Homepage: the labels System and Media in the top bar are above their figures and aligned with them. Run `task setup-config`,
  then `docker restart homepage`, to see it.

## 3.10.1 - 2026-12-19

### Changed

- Homepage: the background picture is slightly blurred, so it distracts less from the tiles. To change it, set `--picture-blur`
  in your own copy of `custom.css` ([services.md](docs/services.md#homepage)).

### Fixed

- Homepage: the last row of a group fills the whole width, instead of leaving a hole when the number of apps doesn't match
  the number of columns. Run `task setup-config`, then `docker restart homepage`, to see it.

## 3.10.0 - 2026-12-19

### Changed

- Homepage has a new design. Dark panels keep the text readable on any background picture, the picture itself is brighter and
  no longer blurred, and the page uses the full width of the screen.
- The tiles are in four groups, each with its title: Media, Everyday, Downloads and Server. Before, the download apps
  appeared under the title Management, which was itself folded.
- The top bar also shows the date, the time and the free space of your media disk (if `DATA` is set).
- Names and descriptions of the tiles are corrected, and Jackett's icon is visible on the dark background.

Run `task setup-config`, then `docker restart homepage`, to see it. A `custom.css` you wrote in `$CONFIG/homepage` is kept.
If you have your own `settings.yaml` but not your own `services.yaml`, rename the groups in its `layout`: `Life Style`, `Utils`,
`Monitoring` and `Management` are now `Everyday` and `Server`.

## 3.9.2 - 2026-12-18

### Fixed

- The Mealie tile on Homepage shows its numbers again. It still used an address that newer Mealie versions removed.
  Run `task setup-config`, then `docker restart homepage`, after updating. If you have your own `services.yaml`, add
  `version: 2` under `type: mealie`.

## 3.9.1 - 2026-12-18

### Fixed

- The Pi-hole tile on Homepage shows its numbers again. It still used an address that Pi-hole 6 removed.
  Run `task setup-config`, then `docker restart homepage`, after updating. If you have your own `services.yaml`, add
  `version: 6` under `type: pihole`.

## 3.9.0 - 2026-12-18

### Added

- The Uptime Kuma tile on Homepage shows how many apps are up and down, from a status page with the slug `dockarr`
  ([services.md](docs/services.md#uptime-kuma)).
- The backup, the disk check and the cleanup can tell Uptime Kuma each time they run, so you get an alert when one stops
  running. Optional: it needs a push check per job and three new settings ([monitoring.md](docs/monitoring.md#jobs-that-stop-running)).

### Changed

- Uptime Kuma restarts once with this update: it now also listens on `127.0.0.1:3001` of the server, for these jobs.
- `task cleanup` loads your settings like the other commands, so it stops with the usual error on a server without them.

## 3.8.1 - 2026-12-18

### Fixed

- Homepage: Uptime Kuma and ntfy have their own row, next to Stirling-PDF and Home Assistant, instead of a second row of
  two tiles under Management. Run `task setup-config`, then `docker restart homepage`, to see it.

## 3.8.0 - 2026-12-18

### Added

- Optional apps: **ntfy**, which sends alerts to your phone, and **Uptime Kuma**, which checks that your apps answer. To use
  them, add them to `STACKS` and follow [monitoring.md](docs/monitoring.md). ntfy needs two new settings first, `NTFY_TOKEN`
  and `NTFY_PASSWORD_HASH`.
- With ntfy, you get an alert when a Komodo deployment fails (after `task komodo-setup`), when the nightly backup fails, or
  when a disk has a problem.
- `task disks` shows the health of your disks and the free space, and `task disks -- --install` checks them every day.
- `task cleanup` removes unused Docker images and build cache, and `task cleanup -- --install` does it every Sunday.

## 3.7.2 - 2026-12-17

### Added

- `task show` without a name lists all your settings and passwords, without their values. A wrong name now gives a clear message.
- [Reports](docs/releases.md) for 2.0.0 to 3.2.0, so every release since 2.0.0 has one.

## 3.7.1 - 2026-12-17

### Fixed

- The Jellyfin tile on Homepage shows what is playing again. It still used an address that newer Jellyfin versions removed.
  Run `task setup-config` after updating. If you have your own `services.yaml`, add `version: 2` under `type: jellyfin`.

## 3.7.0 - 2026-12-17

### Before updating

FileGator no longer starts with the public login `admin` / `admin123`. Its password is now a setting:

1. Add `FILEGATOR_PASSWORD` to your settings, with at least 8 characters. Until then, FileGator can't be updated: the old one
   keeps running, with its current password.
2. Only if you added other accounts in FileGator, copy them before updating:
   ```sh
   sudo mkdir -p "$CONFIG/file-gator"    # $CONFIG is the folder from your settings
   sudo docker cp file-gator:/var/www/filegator/private/users.json "$CONFIG/file-gator/users.json"
   ```
3. Run `task file-gator-up`, or let Komodo do it. Then log in as `admin` with the new password.

### Added

- `task show -- <NAME>` prints one setting or password, for example `task show -- KOMODO_ADMIN_PASSWORD`.

### Fixed

- FileGator's accounts are kept in `$CONFIG/file-gator`. They are in the nightly backup, and stopping the app no longer brings
  back the default password.

## 3.6.2 - 2026-12-17

### Added

- [Release reports](docs/releases.md): what went well and what went wrong in each version, linked from the GitHub releases.
  Nothing changes on your server.

## 3.6.1 - 2026-12-17

### Added

- [CONTRIBUTING.md](CONTRIBUTING.md): how to add an app through a pull request, or suggest one. Nothing changes on your server.

## 3.6.0 - 2026-12-17

### Added

- Your own Homepage design: files in `homepage/` in your private settings repo replace the ones from this repo, or are added
  to them. See [services.md](docs/services.md#homepage).
- Homepage can show how full your media disk is: `$DATA` is mounted read-only at `/data`.
- `PROWLARR_HTTP2=false`, for indexers that fail with HTTP/2 errors.

Nothing to do. Homepage and Prowlarr restart once.

## 3.5.0 - 2026-12-17

### Added

- `N8N_FFMPEG=true` adds ffmpeg to n8n, and lets workflows run commands. Off by default. Run `task n8n-down` before changing
  it, then `task n8n-up`.
- `task mealie-ingredients`, for recipes in French: splits ingredients into quantity, unit and food, and sorts them by
  supermarket aisle, on demand or every night. See [services.md](docs/services.md#mealie).

### Fixed

- n8n workflows without their own time zone now use `TZ`. They used New York's, so a workflow scheduled at 18:00 ran at
  midnight in Paris. Check the hours of your scheduled workflows if you had adjusted them for that.

## 3.4.0 - 2026-12-17

### Added

- Four optional apps: **cloudflared** (puts apps on the internet through a Cloudflare Tunnel), **FreshRSS** (news reader),
  **Tududi** (tasks) and **Speedtest Tracker** (history of your internet speed). They only run if you add them to `STACKS`,
  so nothing changes for you otherwise. Their settings are in [setup.md](docs/setup.md#for-some-apps).

## 3.3.0 - 2026-12-17

### Added

- Komodo only deploys the apps listed in `STACKS`, and can run Prowlarr as its own stack (`PROWLARR_STACK=prowlarr`). After
  changing either setting, run `task komodo-setup`. Without them, nothing changes.

### Changed

- The Komodo definitions are now one file per app, in `komodo/stacks/`.

## 3.2.0 - 2026-12-17

### Before updating

- Only if your server is still on a version before 2.0.0: update to 3.1.0 first (`git checkout v3.1.0`), run
  `task close-docker-api`, update your apps, then come back with `git checkout master`. This version no longer has the checks
  for older n8n, Jellyfin and Home Assistant upgrades, nor the command that closes Docker's old open port (2375).
- Otherwise, there is nothing to do.

### Added

- Documentation for everything, in `docs/`: setup and every setting, every app, every command, upgrades, backups, encrypted
  secrets, Komodo, and every file of the repo.

### Fixed

- Home Assistant no longer starts in recovery mode on a new server. `task setup-config` now creates the files its
  configuration needs.

### Removed

- `task close-docker-api`, which is only needed once.
- The upgrade checks for n8n before 2.0, Jellyfin before 12 and Home Assistant before 2026.11.
- `TS_CLIENT` in `.env.example`, and a Stirling-PDF setting. Nothing used them.

## 3.1.0 - 2026-12-16

### Added

- `STACKS` in `.env` chooses which apps run on your server, for example `STACKS=pihole homepage servarr transmission`.
  `task start` only starts these, and Homepage only shows these. Leave it empty to run everything, as before.

### Changed

- `task teardown` only goes through the stacks that have containers, so it no longer needs the settings of apps you don't run.

## 3.0.0 - 2026-12-16

### Before updating

- Without Komodo, there is nothing to do.
- If you deploy with Komodo, run `task komodo-setup` on the server as soon as this version is on the branch it deploys.
  Until you do, Komodo can't deploy anything.

### Fixed

- With Komodo, a release that changes the `deploy-changes` procedure no longer blocks every later deployment. A separate
  procedure, `update-definitions`, now applies `komodo/resources.toml`. Version 2.1.1 had this problem too, and the same
  command fixes it.

## 2.1.1 - 2026-12-16

### Fixed

- Two upgrades at the same time no longer fail on the database backup.
- With Komodo, Pi-hole is now updated on its own, between two passes. Its restart could cut the server's DNS while other apps were downloading.
- Komodo no longer shows the `servarr` stack as unhealthy because of the new Bazarr guard.

## 2.1.0 - 2026-12-16

### Security

These updates fix published vulnerabilities, so don't wait too long to install them:

- Home Assistant 2026.11.2 → 2026.12.2
- Mealie 3.31.0 → 3.33.0
- Transmission 4.1.4 → 4.1.5
- CloudBeaver 26.2.5 → 26.3.0

### Changed

- Home Assistant 2026.12 removes the Crownstone and Fitbit integrations, and Z-Wave needs zwave-js-server 3.12.0 or newer. The update warns you if you use one of them. All changes: https://www.home-assistant.io/blog/2026/12/02/release-202612/
- Stirling-PDF 3.3.0 → 3.5.0: no longer converts PDF to `.doc` (use `.docx` or `.odt`), or from `.wpd`, `.wps`, `.lwp`, `.abw`, `.hwp` and `.xps`. The PostScript conversions are gone too.
- CloudBeaver no longer includes the Databend driver.
- Jackett 0.24.3081 → 0.25.126: some trackers were removed or need their settings checked.
- n8n 3.3.0 → 3.6.4, Prowlarr 3.0.2 → 3.1.0, Qdrant 1.20.2 → 1.20.3, Homepage 2.8.0 → 2.10.0, text-embeddings-inference 1.9.4 → 1.10.1, Tailscale 1.104.7 → 1.106.4, and a rebuilt Jellyfin 12.4 image: nothing to change.

### Added

- Bazarr's data is now backed up before each upgrade, because Bazarr 1.6.3 changes its database in a way 1.6.2 can't read.

## 2.0.1 - 2026-12-15

### Fixed

- Renovate: Jackett and restic updates that need a review no longer hold back the other small updates.

## 2.0.0 - 2026-12-15

### Before updating

- Install `jq` (`sudo apt install jq`).
- Check the free space in `$CONFIG/backups`, or set `BACKUPS` in `.env` to another disk. Upgrades save the app's data there first.
- Don't run `task teardown` before the first update: the existing containers tell which version your data is from.
- Portainer is no longer part of this repo. A running one keeps running, but nothing updates it anymore. To remove it:
  `docker rm -f portainer tailscale-portainer`.
- n8n 1.x has to go through 2.x first, and Jellyfin needs 10.10.7 or newer. The update is refused otherwise, and the old version keeps running.

### Added

- Guard containers check, back up and migrate an app's data before a new version starts. `task rollback` puts the data back.
- `upgrades/reviewed.txt`: versions whose release notes nobody has read yet can't be deployed.
- `task backup` and `task restore`: encrypted nightly backups of the app data. Off until you set `RESTIC_PASSWORD` and run `task backup -- --install`.
- Optional: automatic deployment from git with Komodo.
- Optional: secrets encrypted with SOPS in a private repo, with `task roll-key` to replace a key.
- Renovate pull requests for image updates, and checks on every pull request.

### Changed

- Komodo replaces Portainer on the Homepage dashboard. The tile only shows if `KOMODO_HREF` is set.

### Removed

- The `migrate/` scripts, replaced by the guard containers.
- The Portainer stack.
