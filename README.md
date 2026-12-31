# dockarr

Docker Compose setup for a single-machine homelab: a media stack, home automation and a set of self-hosted apps.

Each app is its own Compose stack under `services/<name>/`. Most of them run behind a [Tailscale](https://tailscale.com)
sidecar container, so each one gets its own HTTPS address on your private network (`https://<name>.<tailnet>.ts.net`)
without opening ports on the LAN. [Task](https://taskfile.dev) wraps the common commands.

| Area | Apps |
|---|---|
| Media | Jellyfin, Seerr, Transmission, Sonarr, Radarr, Prowlarr, Bazarr, Jackett, FlareSolverr |
| Books | Grimmory (library and reader), Shelfmark (search and download) |
| Home | Home Assistant, Mealie, Homepage |
| Tools | Stirling-PDF, FileGator, n8n, CloudBeaver, Vaultwarden |
| Network | Pi-hole |
| AI | Qdrant, text-embeddings-inference |
| Optional apps | FreshRSS, Tududi (tasks), Speedtest Tracker, cloudflared (Cloudflare Tunnel), ntfy (phone alerts), Uptime Kuma (monitoring) |
| Optional | Komodo (automatic deployment from git) |

## Quick start

On Ubuntu, with [Task](https://taskfile.dev/installation/) installed. [docs/setup.md](docs/setup.md) explains each step.

```sh
git clone https://github.com/maxenceng/dockarr.git && cd dockarr
cp .env.example .env && cp .homepage.env.example .homepage.env    # then fill them in
sudo task install     # Docker, Tailscale and the dockarr network
task setup-config     # Homepage and Home Assistant configuration
task start            # every app except the optional ones, or the ones listed in STACKS
```

## Documentation

| Page | What it covers |
|---|---|
| [Setup](docs/setup.md) | Requirements, installation, and every setting |
| [Services](docs/services.md) | Every app: address, data, settings, first start |
| [Commands](docs/commands.md) | Every `task` command |
| [Upgrades](docs/upgrades.md) | How updates are reviewed, backed up and rolled back |
| [Backups](docs/backups.md) | Nightly backups and how to restore them |
| [Encrypted secrets](docs/secrets.md) | Optional: settings in a private repo instead of `.env` |
| [Komodo](docs/komodo.md) | Optional: automatic deployment from git |
| [Alerts and maintenance](docs/monitoring.md) | Optional: phone alerts, disk checks, cleanup of Docker and old torrents, smaller videos |
| [Repository](docs/repository.md) | Every file, tests and releases |
| [Contributing](CONTRIBUTING.md) | How to add or suggest an app |
| [Release reports](docs/releases.md) | How each release went, and what went wrong |

What changed in each version is in [CHANGELOG.md](CHANGELOG.md) and the
[releases](https://github.com/maxenceng/dockarr/releases). Read "Before updating" before each `git pull`.

## License

[MIT](LICENSE): use it, change it and share it, as long as you keep the copyright notice. Parts that come from other projects are
listed in [NOTICE.md](NOTICE.md).
