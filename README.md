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
| Tools | Stirling-PDF, FileGator, n8n, CloudBeaver, Vaultwarden, Komodo (optional, deploys from git) |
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
bin/                                 deploy, backup, restore and rollback scripts
upgrades/                            reviewed versions and per-app migrations, run by the guard containers
backup/                              image used by the nightly backup
komodo/                              Komodo stacks and the deployment schedule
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
   - `STACKS`: the apps to run, separated by spaces, named after the directories in `services/`
     (for example `STACKS=pihole homepage servarr transmission`). Leave it empty to run all of them.
     Homepage only shows these, after `task setup-config` and `task homepage-up`.
   - `PROWLARR_STACK`: where Prowlarr runs. `servarr` (default) runs it inside the `servarr` stack with
     the other *arr apps. `prowlarr` runs the standalone `services/prowlarr` stack behind Tailscale instead.
   - `TZ`, `PUID` and `PGID`: timezone and the user/group the containers write files as. They are required;
     `docker compose` refuses to start a stack that uses them if they're missing.
   - `BACKUPS`: where backups go, ideally on another disk (default `$CONFIG/backups`). `RESTIC_PASSWORD` encrypts them.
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
   task start            # Pi-hole first (the other sidecars use it as DNS), then the other stacks in STACKS
   ```

## Usage

```sh
task                  # list tasks
task <service>-up     # create or update one stack (e.g. task jellyfin-up)
task <service>-down   # stop and remove one stack
task start            # bring up the stacks in STACKS (default: all of them)
task teardown         # stop and remove every dockarr stack
```

Removing an app from `STACKS` doesn't stop it: run `task <service>-down` too. Its data stays in `$CONFIG`.

### Closing the old Docker API on port 2375

Hosts set up with an older `install/docker.sh` expose the Docker API with no authentication on port 2375.
To close it without restarting the running containers:

```sh
task close-docker-api -- --check   # report what would change, change nothing
task close-docker-api              # close it (asks for your sudo password)
```

The script turns on Docker's `live-restore` with a reload, so containers keep running while the daemon restarts.
Only the containers that mount the Docker socket (Homepage) are restarted at the end, for a few seconds.
`live-restore` stays on afterwards. On a host that is already clean, the script does nothing.

A new directory under `services/` is picked up by `task start` and `task teardown` automatically.
Add it to `komodo/resources.toml` and its image to `upgrades/reviewed.txt` too.
The Tailscale image is set once, in `common/tailscale.yml`.

## Upgrades

Image tags are pinned to exact versions, and Renovate opens pull requests to update them. Three things stand
between a new version and your data:

1. **Review.** `upgrades/reviewed.txt` lists the newest release line of each image whose release notes have been read.
   CI and `task <stack>-up` refuse anything newer. In Claude Code, `/review-upgrades` does this review: it reads the
   release notes, prepares the migration and raises the limit.
2. **Check.** Before updating, `bin/pre-deploy` runs the stack's guard container in check mode. If the upgrade isn't
   possible (unreviewed, a skipped step, not enough disk space), the update stops and the old version keeps running.
3. **Backup and migration.** The guard runs again once the old version is stopped. It saves the app's data to
   `$BACKUPS/upgrades` (the last 3 are kept) and runs `upgrades/apps/<app>.sh`. The new version only starts if that worked.

Stacks without a guard (Pi-hole, Jackett, Shelfmark, Transmission and the stateless ones) only get the review,
and rely on the nightly backup.

To go back after a bad upgrade:

```sh
task rollback -- jellyfin   # puts the data back
git revert <commit>         # puts the version back; push it if Komodo deploys from this repo
task jellyfin-up
```

Do both quickly, or pause the `deploy-changes` procedure in Komodo, so it doesn't upgrade again in between.

### Updating a server that is several versions behind

Read "Before updating" in the [releases](https://github.com/maxenceng/dockarr/releases) you skipped.

Plain `.env` files keep working, and Komodo and the encrypted secrets are optional.

1. Install `jq` (`sudo apt install jq`) and check that `$CONFIG/backups` has enough space, or set `BACKUPS` to another disk.
2. Run `git pull`. Don't run `task teardown` first: the running containers tell the guards which versions the data is from.
3. Update one stack at a time with `task <stack>-up` and check the app. `task start` updates everything at once, and
   stops at the first stack that is refused.
4. n8n 1.x is refused until it has been through 2.x. The message gives the version to deploy first.

## Backups

```sh
task backup -- --install      # every night at 04:00
task backup                   # now
task backup -- --list
task restore -- vaultwarden   # extracts the latest backup next to the live data, changes nothing live
```

Everything in `$CONFIG` goes to an encrypted [restic](https://restic.net) repository in `$BACKUPS/restic`: 7 daily,
4 weekly and 6 monthly backups. SQLite databases are copied through SQLite, and Grimmory's MariaDB and Komodo's MongoDB
are dumped, so the copies are consistent while the apps run. Stirling-PDF and CloudBeaver use H2 databases, which are
copied as they are. A failed backup shows a notification in Home Assistant. Media files are not backed up.

Restoring the dumps, from the `.dumps/` directory of a restore:

```sh
zcat grimmory.sql.gz | docker exec -i grimmory-mariadb sh -c 'MYSQL_PWD="$MYSQL_PASSWORD" mariadb -u grimmory grimmory'
docker exec -i komodo-mongo sh -c 'mongorestore --archive --gzip --drop -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin' < komodo.archive.gz
```

## Encrypted secrets (optional)

Instead of `.env` and `.homepage.env`, the configuration can live in a separate **private** repo cloned next to this one:

```
../dockarr-env/config.env    plain settings
../dockarr-env/secrets.env   secrets, encrypted with SOPS
../dockarr-env/.sops.yaml    the age keys that can decrypt them, one per machine ("- age1... # name")
```

`bin/with-env` uses it when it exists, and decrypts the secrets in memory only. Each machine keeps its private key in
`~/.config/sops/age/keys.txt`.

```sh
task tools                 # installs sops and age in ~/.local/bin
task secrets               # edit the secrets, then commit and push in ../dockarr-env
task roll-key -- server    # replace the key of one machine
bin/with-env docker compose -f services/n8n/docker-compose.yml config    # any command that needs the environment
```

After changing a value, redeploy the stacks that use it (`task <stack>-up`, or Deploy in Komodo).
If a key leaks, also change the secrets themselves: old versions in git can still be read with it.

## Automatic deployment with Komodo (optional)

[Komodo](https://komo.do) checks this repo every 15 minutes and redeploys the stacks whose files changed.

```sh
task komodo-up        # the server, at https://komodo.<tailnet>.ts.net (user "admin")
task komodo-agent     # its agent, as a systemd user service on this host
task komodo-setup     # creates the stacks from komodo/resources.toml
```

- It uses the checkout on the server, and discards uncommitted changes to tracked files there.
- It deploys every stack in `komodo/resources.toml` and ignores `STACKS`.
- A failed check stops the deployment and shows in Komodo. The old version keeps running.
- Komodo doesn't update itself. Run `task komodo-up`, then `task komodo-agent`, after changing its version.
- Anyone who can push to this repo controls the server. Protect the GitHub account with two-factor authentication.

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
  `.env` files may still have CRLF line endings on an existing host; `bin/with-env` handles that.
- `.env` and `.homepage.env` contain secrets and are git-ignored.
