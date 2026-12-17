# Automatic deployment with Komodo (optional)

[Komodo](https://komo.do) checks this repo every 15 minutes and updates the apps whose files changed, with the same checks
and backups as `task <name>-up`.

## Installation

1. Set `KOMODO_DB_PASSWORD`, `KOMODO_ADMIN_PASSWORD` and `KOMODO_JWT_SECRET`. The last one must be long: `openssl rand -hex 32`.
2. Run, in this order:
   ```sh
   task komodo-up        # the server, at https://komodo.<tailnet>.ts.net (user "admin")
   task komodo-agent     # its agent, as a service of your user on this server
   task komodo-setup     # the stacks and schedules from komodo/resources.toml
   ```
3. For the Homepage tile, run `bin/with-env install/komodo-setup.py homepage-key` and save the result with `KOMODO_HREF`.

It deploys from the GitHub repo your checkout was cloned from. Anyone who can push there controls your server, so protect
that account with two-factor authentication. To decide yourself when to update, use a fork.

## What runs when

| Procedure | Minutes past the hour | What it does |
|---|---|---|
| `deploy-changes` | 0, 15, 30, 45 | Pulls the repo and deploys the stacks that changed, except Pi-hole |
| `update-definitions` | 5, 20, 35, 50 | Applies `komodo/resources.toml` |
| `deploy-pihole` | 10, 25, 40, 55 | Deploys Pi-hole, alone because its restart can cut the server's DNS |

- A refused upgrade shows as failed, and the old version keeps running. It is tried again at the next pass.
- It deploys every stack in `komodo/resources.toml` and ignores `STACKS`. The standalone `prowlarr` stack isn't in it.
- It discards uncommitted changes to the repo's files on the server.

## Updating Komodo

It doesn't update itself. When its version changes, run `task komodo-up`, then `task komodo-agent`. When only Tailscale or
MongoDB changes, `task komodo-up` is enough.

After changing the `update-definitions` procedure, run `task komodo-setup`: Komodo can't change a procedure while it runs.
