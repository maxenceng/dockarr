# Setup

## Requirements

- A 64-bit Ubuntu server. `task install` uses Ubuntu's package manager; on another system, install Docker with its
  Compose plugin, Tailscale and `jq` yourself.
- [Task](https://taskfile.dev/installation/), which runs every command here.
- A Tailscale account, with:
  - **MagicDNS** and **HTTPS certificates** turned on (DNS page of the admin console);
  - a tag called `tag:container` in the access rules (`tagOwners`). Every sidecar uses it;
  - an **OAuth client** that can write auth keys for `tag:container`. Its secret (`tskey-client-…`) goes in `TS_AUTHKEY`.
- For Transmission, a VPN subscription that [Gluetun](https://github.com/qdm12/gluetun-wiki) supports, with an OpenVPN
  username and password.

## Installation

1. Clone the repo and create the two settings files. Both contain secrets and are ignored by git.
   ```sh
   cp .env.example .env
   cp .homepage.env.example .homepage.env
   ```
2. Fill in `.env` ([settings](#settings-in-env)). `.homepage.env` can wait until the apps run, since it needs their API keys.
3. Install Docker, Tailscale and `jq`, and create the `dockarr` network. It also upgrades the system's packages.
   ```sh
   sudo task install
   sudo tailscale up
   sudo usermod -aG docker "$USER"    # then log out and in again
   ```
4. Generate the Homepage and Home Assistant configuration, then start the apps.
   ```sh
   task setup-config
   task start
   ```
5. Set up each app: see "First start" in [services.md](services.md).
6. In Tailscale's DNS page, add Pi-hole's Tailscale address as a nameserver to use it on all your devices.
7. Turn on the [nightly backups](backups.md).
8. Fill in `.homepage.env`, then run `task setup-config` and `task homepage-up`.

`task setup-config` overwrites the files it manages: everything from `config/homepage/` and [your own design](services.md#homepage) in `$CONFIG/homepage`, and
`configuration.yaml` in `$CONFIG/home-assistant`. Make lasting changes in `config/`, not in the copies.

## Settings in `.env`

Values are taken literally, so `$` needs no escaping. Only a space followed by `#` starts a comment: put such a value in quotes.

### Required

| Setting | What it is |
|---|---|
| `CONFIG` | Directory for the apps' data. Each app uses `$CONFIG/<name>`. Use a fast disk. |
| `DATA` | Media library, with `movies/`, `tv/`, `movies-anime/`, `tv-anime/`, `books/` and `bookdrop/` inside. |
| `DOWNLOADS` | Where Transmission puts its downloads. |
| `TZ` | Time zone, for example `Europe/Paris`. |
| `PUID`, `PGID` | User and group the apps write files as. Yours are shown by `id -u` and `id -g`. |
| `TS_AUTHKEY` | Secret of the Tailscale OAuth client (see [Requirements](#requirements)). |
| `TS_DOMAIN` | Your tailnet's domain, for example `tail1234.ts.net`. |

### For some apps

| Setting | App | What it is |
|---|---|---|
| `GLUETUN_PROVIDER` | Transmission | VPN provider, as named in Gluetun's documentation |
| `GLUETUN_TYPE` | Transmission | `openvpn`, the only type this repo passes credentials for |
| `GLUETUN_USER`, `GLUETUN_PASSWORD` | Transmission | OpenVPN credentials |
| `GLUETUN_COUNTRIES` | Transmission | Countries of the VPN servers to use, separated by commas |
| `QDRANT_API_KEY` | Qdrant | Password for every request. Choose a long random value: without it, Qdrant has no login. |
| `GRIMMORY_DB_PASSWORD`, `GRIMMORY_DB_ROOT_PASSWORD` | Grimmory | Passwords of its database. Set them before the first start: they are only applied then. |
| `FILEGATOR_PASSWORD` | FileGator | Password of its `admin` account, at least 8 characters |
| `CLOUDFLARED_TOKEN` | cloudflared | Token of your tunnel, from Cloudflare's dashboard |
| `TUDUDI_SESSION_SECRET` | Tududi | Protects the login sessions: `openssl rand -hex 64` |
| `TUDUDI_USER_EMAIL`, `TUDUDI_USER_PASSWORD` | Tududi | The first account, created at the first start |
| `TUDUDI_ALLOWED_ORIGINS` | Tududi | Every address you open it with, separated by commas: `https://tasks.example.com,http://<server>:3002` |
| `SPEEDTEST_APP_KEY` | Speedtest Tracker | Encrypts its data: `echo "base64:$(openssl rand -base64 32)"`. Keep the same one afterwards. |
| `SPEEDTEST_ADMIN_EMAIL`, `SPEEDTEST_ADMIN_PASSWORD` | Speedtest Tracker | The first account, created at the first start |
| `NTFY_TOKEN` | ntfy | The token alerts are sent with: `tk_` and 29 letters or digits ([how](services.md#ntfy)) |
| `NTFY_PASSWORD_HASH` | ntfy | A bcrypt hash of the password of its `admin` account ([how](services.md#ntfy)) |

### Optional

| Setting | Default | What it is |
|---|---|---|
| `STACKS` | every app, except the [optional ones](services.md#how-a-stack-works) | The apps to run, separated by spaces, named after the directories in `services/`. For example `STACKS=pihole homepage servarr transmission`. |
| `PROWLARR_STACK` | `servarr` | `servarr` runs Prowlarr with Sonarr and Radarr, on port 9696. `prowlarr` runs it as its own stack behind Tailscale. |
| `BACKUPS` | `$CONFIG/backups` | Where backups go, ideally on another disk. |
| `RESTIC_PASSWORD` | none | Encrypts the nightly backups, which need it. **Without this password they can't be read**, so keep a copy elsewhere. |
| `KOMODO_DB_PASSWORD`, `KOMODO_JWT_SECRET`, `KOMODO_ADMIN_PASSWORD` | none | Only for [Komodo](komodo.md). |
| `PROWLARR_HTTP2` | `true` | `false` makes Prowlarr use HTTP/1.1, if an indexer fails with HTTP/2 errors such as `COMPRESSION_ERROR`. |
| `N8N_FFMPEG` | `false` | `true` adds ffmpeg to n8n, and lets workflows run commands ([details](services.md#n8n)). |
| `TUDUDI_MCP` | `false` | `true` lets AI assistants use Tududi through MCP. |
| `SPEEDTEST_SCHEDULE` | `6 */6 * * *` | When Speedtest Tracker runs a test, in cron format. |
| `NTFY_UPSTREAM` | `https://ntfy.sh` | Wakes up the ntfy app on iPhones. Empty turns it off ([details](services.md#ntfy)). |
| `UPTIME_KUMA_PUSH_BACKUP`, `UPTIME_KUMA_PUSH_DISKS`, `UPTIME_KUMA_PUSH_CLEANUP`, `UPTIME_KUMA_PUSH_TORRENTS`, `UPTIME_KUMA_PUSH_CONVERT` | none | Tokens of Uptime Kuma push checks, which alert you when the backup, the disk check, the cleanup, the torrent cleanup or the video conversion didn't run ([how](monitoring.md#jobs-that-stop-running)). |
| `TORRENTS_PRIVATE_DAYS` | `183` | How many days a private torrent is kept by `task clean-torrents` ([monitoring.md](monitoring.md#old-torrents)). |
| `CONVERT_MEDIA_QUALITY` | `28` | Picture quality of `task convert-media`, from `1` (best, biggest files) to `51` ([monitoring.md](monitoring.md#quality)). |
| `CONVERT_MEDIA_10BIT` | `true` | `false` makes `task convert-media` keep 8-bit videos in 8 bits, for devices that can't play 10-bit H.265 ([monitoring.md](monitoring.md#dark-scenes)). |
| `CONVERT_MEDIA_MIN_BITRATE` | `2500` | Under how many kb/s, for a 1080p film, `task convert-media` leaves a video alone. `0` turns it off ([monitoring.md](monitoring.md#videos-that-are-already-small)). |
| `DISK_ALERT_PERCENT` | `90` | How full a disk can get before `task disks` warns ([monitoring.md](monitoring.md#disks)). |
| `LOG_LEVEL`, `LOG_HTML`, `CAPTCHA_SOLVER` | `info`, `false`, `none` | FlareSolverr's own settings. Not in `.env.example`. |

Removing an app from `STACKS` doesn't stop it: also run `task <name>-down`. Its data stays in `$CONFIG`.
With Komodo, [apply the change there](komodo.md#choosing-the-apps) too.

## Settings in `.homepage.env`

They fill in the Homepage dashboard. The `_HREF` values are the addresses the tiles open:
`https://<name>.<tailnet>.ts.net`, or `http://<server>:<port>` for the apps that publish a port
([list](services.md#addresses)). For those, Homepage also uses the address itself, so `localhost` doesn't work.

| Setting | Where to find it |
|---|---|
| `IMAGE_PATH` | Background image. A file in `$CONFIG/images` is `/images/<file>`. |
| `JELLYSEERR_HREF`, `JELLYSEERR_KEY` | Seerr's settings, general page |
| `JELLYFIN_HREF`, `JELLYFIN_KEY` | Jellyfin's dashboard, API keys |
| `GRIMMORY_HREF`, `GRIMMORY_USERNAME`, `GRIMMORY_PASSWORD` | A Grimmory account. A read-only one is enough. |
| `SONARR_HREF`, `SONARR_KEY`, `SONARR_ANIME_HREF`, `SONARR_ANIME_KEY` | Each Sonarr's settings, general page |
| `RADARR_HREF`, `RADARR_KEY`, `RADARR_ANIME_HREF`, `RADARR_ANIME_KEY` | Each Radarr's settings, general page |
| `PROWLARR_HREF`, `PROWLARR_KEY` | Prowlarr's settings, general page |
| `BAZARR_HREF`, `BAZARR_KEY` | Bazarr's settings, general page |
| `JACKETT_HREF`, `JACKETT_KEY` | Jackett's admin password, not its API key |
| `TRANSMISSION_HREF`, `TRANSMISSION_KEY` | Transmission's password, if it has one |
| `SHELFMARK_HREF`, `STIRLING_HREF`, `CLOUD_BEAVER_HREF`, `FILEGATOR_HREF`, `VAULTWARDEN_HREF`, `N8N_HREF`, `QDRANT_HREF` | Address only |
| `FRESHRSS_HREF`, `FRESHRSS_USERNAME`, `FRESHRSS_PASSWORD` | Your FreshRSS user, and the API password from its profile |
| `TUDUDI_HREF`, `UPTIME_KUMA_HREF`, `NTFY_HREF` | Address only |
| `SPEEDTEST_HREF`, `SPEEDTEST_KEY` | An API token, from Speedtest Tracker's settings. It also uses the address for its own links. |
| `HOME_ASSISTANT_HREF`, `HOME_ASSISTANT_KEY` | A long-lived access token, from your Home Assistant profile. Also used for the backup and disk alerts when there is no ntfy. |
| `PIHOLE_HREF`, `PIHOLE_KEY` | Pi-hole's API password |
| `MEALIE_HREF`, `MEALIE_KEY` | An API token, from your Mealie profile. Also used by `task mealie-ingredients`. |
| `KOMODO_HREF`, `KOMODO_KEY`, `KOMODO_SECRET` | Printed by `bin/with-env install/komodo-setup.py homepage-key`. Without `KOMODO_HREF`, the tile is left out. |

Both files can be replaced by a private repo with encrypted secrets: see [secrets.md](secrets.md).
