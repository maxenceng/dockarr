# Automatic deployment with Komodo (optional)

[Komodo](https://komo.do) checks this repo every 15 minutes and updates the apps whose files changed, with the same checks
and backups as `task <name>-up`.

## Installation

1. Set `KOMODO_DB_PASSWORD`, `KOMODO_ADMIN_PASSWORD` and `KOMODO_JWT_SECRET`. The last one must be long: `openssl rand -hex 32`.
2. Run, in this order:
   ```sh
   task komodo-up        # the server, at https://komodo.<tailnet>.ts.net (user "admin")
   task komodo-agent     # its agent, as a service of your user on this server
   task komodo-setup     # the stacks in STACKS and the schedules, from komodo/
   ```
3. For the Homepage tile, run `bin/with-env install/komodo-setup.py homepage-key` and save the result with `KOMODO_HREF`.

It deploys from the GitHub repo your checkout was cloned from. Anyone who can push there controls your server, so protect
that account with two-factor authentication. To decide yourself when to update, use a fork.

## What runs when

| Procedure | Minutes past the hour | What it does |
|---|---|---|
| `deploy-changes` | 0, 15, 30, 45 | Pulls the repo and deploys the stacks that changed, except Pi-hole |
| `update-definitions` | 5, 20, 35, 50 | Applies the definitions in `komodo/` |
| `deploy-pihole` | 10, 25, 40, 55 | Deploys Pi-hole, alone because its restart can cut the server's DNS |

- A refused upgrade shows as failed, and the old version keeps running. It is tried again at the next pass.
- It discards uncommitted changes to the repo's files on the server.

## Choosing the apps

Komodo deploys the apps in [`STACKS`](setup.md#optional), and Prowlarr as its own stack with `PROWLARR_STACK=prowlarr`.
Without `STACKS` it deploys every app, including those added to this repo later, except the
[optional ones](services.md#how-a-stack-works).

After changing either setting, run `task komodo-setup` on the server:

- An app you added is deployed at the next pass.
- For an app you removed, run `task <name>-down` first. `task komodo-setup` changes nothing while it still has containers,
  because removing a stack from Komodo also removes its containers. Its data stays in `$CONFIG`.

## Alerts

If this server runs [ntfy](services.md#ntfy), `task komodo-setup` sends Komodo's alerts there: a failed deployment, a server or
Docker that doesn't answer, an app that stays unhealthy. Run it again after adding ntfy.

## Updating Komodo

It doesn't update itself. When its version changes, run `task komodo-up`, then `task komodo-agent`. When only Tailscale or
MongoDB changes, `task komodo-up` is enough.

After changing the `update-definitions` procedure, run `task komodo-setup`: Komodo can't change a procedure while it runs.
