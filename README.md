# dockarr

Docker Compose setup for a single-machine homelab: a media stack, home automation and a set of self-hosted apps.

Each service is its own Compose stack under `services/<name>/`. Most of them run behind a
[Tailscale](https://tailscale.com) sidecar container, so each one gets its own HTTPS hostname
on the tailnet (`https://<service>.<tailnet>.ts.net`) without exposing ports on the LAN.
[Task](https://taskfile.dev) wraps the common commands.

## Services

| Area | Services |
|---|---|
| Media | Jellyfin, Seerr (`jellyseerr`), Transmission, Sonarr, Radarr, Prowlarr, Bazarr, Jackett, FlareSolverr (`servarr`) |
| Books | Grimmory (library and reader), Shelfmark (search and download) |
| Network | Pi-hole (tailnet DNS) |
| Home | Home Assistant, Mealie, Homepage |
| Tools | Stirling-PDF, FileGator, n8n, CloudBeaver, Portainer, Vaultwarden |
| AI | Qdrant, text-embeddings-inference (`embeddings`) |

These stacks have no Tailscale sidecar and publish their ports on the host: `servarr`,
`transmission`, `file-gator` and `cloudbeaver`.

## Layout

```
services/<name>/docker-compose.yml   one stack per service
services/<name>/config/serve.json    Tailscale serve config for the sidecar
common/tailscale.yml                 shared Tailscale sidecar, pulled into each stack with `extends`
config/                              Homepage and Home Assistant config templates
install/                             host bootstrap (Docker, Tailscale)
migrate/                             upgrade scripts for breaking version bumps
Taskfile.yml                         task runner entry point
```

## Setup

1. Copy the env files and fill them in:
   ```sh
   cp .env.example .env
   cp .homepage.env.example .homepage.env
   ```
   The main variables in `.env`:
   - `CONFIG`: app data root; each service stores its data in `$CONFIG/<service>`.
   - `DATA`: media library root (`movies/`, `tv/`, `movies-anime/`, `tv-anime/`, `books/`, `bookdrop/`).
   - `DOWNLOADS`: Transmission download directory.
   - `TS_AUTHKEY` and `TS_DOMAIN`: Tailscale auth key and tailnet domain.
   - `GRIMMORY_DB_PASSWORD` and `GRIMMORY_DB_ROOT_PASSWORD`: passwords for Grimmory's MariaDB, set before its first start.
   - `PROWLARR_STACK`: where Prowlarr runs. `servarr` (default) runs it inside the `servarr` stack with
     the other *arr apps. `prowlarr` runs the standalone `services/prowlarr` stack behind Tailscale instead.
   - `TZ`, `PUID` and `PGID`: timezone and the user/group the containers write files as. They are required;
     `docker compose` refuses to start a stack that uses them if they're missing.
   - `.homepage.env` holds the URLs and API keys for the Homepage widgets.
2. On a fresh host, install Docker and Tailscale, then create the `dockarr` network (safe to re-run):
   ```sh
   task install
   ```
3. Generate the Homepage and Home Assistant config into `$CONFIG`:
   ```sh
   task setup-config
   ```
4. Start the stacks:
   ```sh
   task start            # Pi-hole first (the other sidecars use it as DNS), then every stack in services/
   ```

## Usage

```sh
task                  # list tasks
task <service>-up     # create or update one stack (e.g. task jellyfin-up)
task <service>-down   # stop and remove one stack
task start            # bring up every stack
task teardown         # stop and remove every dockarr stack
```

### Closing the old Docker API on port 2375

Hosts set up with an older `install/docker.sh` expose the Docker API with no authentication on port 2375.
To close it without restarting the running containers:

```sh
task close-docker-api -- --check   # report what would change, change nothing
task close-docker-api              # close it (asks for your sudo password)
```

The script turns on Docker's `live-restore` with a reload, so containers keep running while the daemon restarts.
Only the containers that mount the Docker socket (Portainer, Homepage) are restarted at the end, for a few seconds.
`live-restore` stays on afterwards. On a host that is already clean, the script does nothing.

To upgrade a service, change the image tag in its compose file, then run `task <service>-up`.
Image tags are always pinned to exact versions.
A new directory under `services/` is picked up by `task start` and `task teardown` automatically.
The Tailscale image is set once, in `common/tailscale.yml`.

## Breaking upgrades

`migrate/` has a script for each service whose upgrade can't simply be rolled back
(Jellyfin, n8n, Home Assistant, Stirling-PDF, CloudBeaver).
Each script:

1. Runs preflight checks (current version, plugins, deprecated config, disk space).
2. Stops the service and backs up its data directory.
3. Bumps the image tag in the compose file and restarts the service.
4. Waits for it to become healthy and prints rollback instructions.

```sh
task migrate-jellyfin -- --check                       # preflight only, changes nothing
BACKUP_DIR=~/backups/migrations task migrate-jellyfin  # run it
```

Backups go to `$BACKUP_DIR`, which defaults to `$CONFIG/backups/migrations`.
Point it at a different disk when `$CONFIG` is short on space.

## Books

Shelfmark saves finished downloads to `$DATA/bookdrop`, Grimmory's BookDrop folder.
Grimmory imports them into its library at `$DATA/books`.
After the first start:

- In Grimmory, create the admin account and a library pointing at `/books`.
  The Homepage widget logs in with `GRIMMORY_USERNAME` and `GRIMMORY_PASSWORD`, so a read-only user is enough.
- In Shelfmark, add Prowlarr and Transmission as sources, using the host's address (they publish their ports on the host).
  Shelfmark mounts `$DOWNLOADS` at `/downloads`, the same path Transmission uses, so no path mapping is needed.

## Notes

- The Pi-hole stack waits for its Tailscale sidecar to *start*, not to be *healthy*. Tailscale
  reports unhealthy while its DNS server (Pi-hole itself) is unreachable, so waiting for healthy
  would deadlock.
- Every file in the repo uses LF line endings (enforced by `.gitattributes`). The git-ignored
  `.env` files may still have CRLF line endings on an existing host. Docker Compose and Task handle that,
  but scripts that source them must strip the `\r` (see `migrate/lib.sh`).
- `.env` and `.homepage.env` contain secrets and are git-ignored.
