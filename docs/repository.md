# Repository

## Every file

### Root

| File | What it is |
|---|---|
| `README.md` | Overview and quick start |
| `CONTRIBUTING.md` | How to add or suggest an app |
| `CHANGELOG.md` | What changed in each version, for people who run it. Releases are made from it. |
| `LICENSE` | The MIT license |
| `NOTICE.md` | The projects some Compose files started from, and their licenses |
| `CLAUDE.md` | Rules for Claude Code in this repo |
| `Taskfile.yml` | The `task` commands ([commands.md](commands.md)) |
| `.env.example`, `.homepage.env.example` | Templates for the settings ([setup.md](setup.md)) |
| `renovate.json` | Which updates Renovate proposes, how they're grouped, and when |
| `.gitignore`, `.gitattributes` | Keep the settings files out of git, and line endings the same everywhere |

### `services/`: the apps

| File | What it is |
|---|---|
| `services/<name>/docker-compose.yml` | One stack per app ([services.md](services.md)) |
| `services/<name>/config/serve.json` | What its Tailscale sidecar serves over HTTPS |
| `services/n8n/Dockerfile` | What `N8N_FFMPEG=true` adds to n8n |
| `services/mealie/scripts/mealie_ingredients.py` | The script behind `task mealie-ingredients`, in French |

### `common/`: shared containers

| File | What it is |
|---|---|
| `common/tailscale.yml` | The Tailscale sidecar. Its version is set once, here. |
| `common/guard.yml` | The guard that checks and backs up an app's data before an upgrade |

### `bin/`: scripts behind the commands

| File | What it is |
|---|---|
| `bin/show` | Lists the names of the settings, or prints one |
| `bin/with-env` | Runs a command with the settings loaded, from `.env` or the private repo |
| `bin/stacks` | Lists the stacks this server runs (`STACKS`), or has containers for |
| `bin/deploy` | Updates one stack: check, download, start |
| `bin/pre-deploy` | The check before an update. Also run by Komodo. |
| `bin/rollback` | Puts back the data from before an upgrade |
| `bin/backup`, `bin/restore` | Nightly backups |
| `bin/check-disks` | Checks the disks and the free space, for `task disks` |
| `bin/cleanup` | Removes unused Docker images and build cache |
| `bin/clean-torrents` | Removes public and old private torrents with their files, for `task clean-torrents` |
| `bin/convert-media` | Converts the H.264 videos of the Jellyfin library to H.265, for `task convert-media` |
| `bin/mealie-ingredients` | Runs the ingredients script in Mealie, or every night |
| `bin/pull-env` | Updates the private settings repo. Run by Komodo. |
| `bin/roll-key` | Replaces the encryption key of one machine |
| `bin/lib.sh` | Functions shared by these scripts |

### `upgrades/`: upgrade safety

| File | What it is |
|---|---|
| `upgrades/reviewed.txt` | The newest release line allowed for each image |
| `upgrades/check-reviewed` | Compares the images in the repo with that list |
| `upgrades/guard.sh` | What the guard container runs |
| `upgrades/lib.sh` | Version comparison |
| `upgrades/apps/home-assistant.sh`, `upgrades/apps/jellyfin.sh`, `upgrades/apps/n8n.sh`, `upgrades/apps/qdrant.sh` | Checks, migrations and backup exclusions of one app |

### `backup/`: the image used by the backups

| File | What it is |
|---|---|
| `backup/Dockerfile` | restic with SQLite |
| `backup/snapshot.sh` | Copies the SQLite databases while the apps run |
| `disks/Dockerfile` | smartctl, for the disk check |

### `config/`: generated configuration

| File | What it is |
|---|---|
| `config/homepage-setup.sh` | Fills in the Homepage files, adds your own and leaves out the apps you don't run |
| `config/homepage/services.yaml` | The tiles. `# stack <name>` ties a tile to its stack. |
| `config/homepage/settings.yaml` | Theme and layout |
| `config/homepage/widgets.yaml` | The bar at the top |
| `config/homepage/custom.css` | Dark panels that keep the text readable on any picture |
| `config/homepage/bookmarks.yaml` | Bookmarks |
| `config/homepage/docker.yaml` | Access to Docker |
| `config/home-assistant-setup.sh` | Copies the Home Assistant configuration and creates the files it includes |
| `config/home-assistant/configuration.yaml` | Home Assistant's base configuration |

### `install/`: installers

| File | What it is |
|---|---|
| `install/docker.sh` | Docker and `jq`, on Ubuntu |
| `install/tools.sh` | `sops` and `age` |
| `install/komodo-agent.sh` | Komodo's agent |
| `install/komodo-setup.py` | Configures Komodo through its API |

### `komodo/`, tests and automation

| File | What it is |
|---|---|
| `komodo/procedures.toml` | The schedules in Komodo ([komodo.md](komodo.md)) |
| `komodo/stacks/<name>.toml` | How Komodo deploys each stack |
| `services/<name>/komodo.toml` | The same for an optional stack. Having this file is what makes a stack optional. |
| `tests/guard.sh` | Tests of the stacks, upgrades, rollbacks and app selection |
| `tests/docs.sh` | Checks that everything is documented |
| `.github/workflows/check.yml` | Runs the tests on every pull request and push, then publishes the release |
| `.github/pull_request_template.md` | What a new pull request's description starts with |
| `.github/release.sh` | Publishes the newest version in `CHANGELOG.md` |
| `.claude/skills/review-upgrades/SKILL.md` | The `/review-upgrades` command for Claude Code |
| `docs/setup.md`, `docs/services.md`, `docs/commands.md`, `docs/upgrades.md`, `docs/backups.md`, `docs/secrets.md`, `docs/komodo.md`, `docs/monitoring.md`, `docs/repository.md` | This documentation |
| `docs/releases.md` | How each release went |

## Adding an app

The steps are in [CONTRIBUTING.md](../CONTRIBUTING.md#adding-an-app). Those are for optional apps. For one that runs on every
server, create `komodo/stacks/<name>.toml` instead of `services/<name>/komodo.toml`.

`task start` and `task teardown` find it by themselves.

## Tests

`task test` needs Docker. It checks that:

- every image is in a reviewed release line;
- every stack is valid and known to Komodo;
- upgrades, refusals and rollbacks work, with a small fake app;
- `STACKS`, the Homepage tiles and what Komodo deploys match;
- every app, setting, command and file is documented, and the links between pages work.

GitHub also runs `shellcheck` on every script.

## Releases

Each change is added to `CHANGELOG.md` under `## Unreleased`. When it goes to `master`, that heading becomes
`## X.Y.Z - YYYY-MM-DD`, and GitHub publishes the release once the checks pass. The first number changes when there is
something to do by hand.

Each version also gets a report in [releases.md](releases.md), which the GitHub release links to.
