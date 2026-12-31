# Commands

Run them from the repo's directory. `task` alone lists them. Options for a command go after `--`.

## Apps

| Command | What it does |
|---|---|
| `task start` | Starts or updates the apps in `STACKS` (default: all but the optional ones), Pi-hole first. Stops at the first one that is refused. |
| `task <name>-up` | Starts or updates one app, for example `task jellyfin-up`. Works for apps that aren't in `STACKS` too. |
| `task <name>-down` | Stops one app and removes its containers. Its data stays in `$CONFIG`. |
| `task teardown` | Does that for every app that has containers, except Komodo. |
| `task mealie-ingredients -- <command>` | Sorts and splits French ingredients in Mealie ([services.md](services.md#mealie)). |
| `task rollback -- <app>` | Puts back the data an app had before its last upgrade ([upgrades.md](upgrades.md#going-back)). |

## Server

| Command | What it does |
|---|---|
| `sudo task install` | Installs Docker, Tailscale and `jq` on Ubuntu, and creates the `dockarr` network. Safe to run again. |
| `task setup-config` | Generates the Homepage and Home Assistant configuration in `$CONFIG`, overwriting the previous one. |

## Backups

| Command | What it does |
|---|---|
| `task backup` | Backs up the apps' data now. |
| `task backup -- --install` | Does it every night at 04:00. |
| `task backup -- --list` | Lists the backups. |
| `task disks` | Shows the health of the disks and the free space. `-- --install` checks every day and alerts you ([monitoring.md](monitoring.md#disks)). |
| `task cleanup` | Removes unused Docker images and build cache older than a week. `-- --install` does it every Sunday. |
| `task clean-torrents` | Removes the public torrents and the private ones older than 6 months from Transmission, with their files. `-- --dry-run` only lists them, `-- --install` does it every month ([monitoring.md](monitoring.md#old-torrents)). |
| `task convert-media` | Lists the H.264 videos of the Jellyfin library that an NVIDIA card could convert to H.265 to save space. `-- --try <file>` converts one and keeps the original, `-- --replace` converts all and deletes the originals ([monitoring.md](monitoring.md#smaller-videos)). |
| `task restore -- <directory> [snapshot]` | Extracts a directory of `$CONFIG` from the latest backup, or from the given one. Changes nothing live. |

## Optional features

| Command | What it does |
|---|---|
| `task tools` | Installs `sops` and `age` in `~/.local/bin`, for the [encrypted secrets](secrets.md). |
| `task secrets` | Opens the encrypted secrets in your editor. |
| `task show` | Lists the names of all your settings and passwords, without their values. |
| `task show -- <NAME>` | Prints one setting or password, for example `task show -- KOMODO_ADMIN_PASSWORD`. |
| `task roll-key -- <machine>` | Replaces the key of one machine. |
| `task komodo-up` | Starts or updates [Komodo](komodo.md). |
| `task komodo-agent` | Installs or updates its agent on this server. |
| `task komodo-setup` | Creates or updates the stacks and schedules in Komodo. Run it again after changing `STACKS` or `PROWLARR_STACK`. |

## Development

| Command | What it does |
|---|---|
| `task test` | Runs the [tests](repository.md#tests). Needs Docker. |

To run any other command with the settings loaded, put `bin/with-env` in front:

```sh
bin/with-env docker compose -f services/n8n/docker-compose.yml config    # prints secrets too
```
