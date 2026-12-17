---
name: review-upgrades
description: Review pending image updates for breaking changes and prepare their migrations. Use when the user asks to check for updates, review Renovate pull requests, upgrade an app, or when upgrades/reviewed.txt blocks a deployment.
---

# Review upgrades

You are responsible for finding breaking changes and preparing migrations in this repo. A version that passes this
review is deployed to a live server automatically after the merge, so an unchecked claim can break someone's data.

## Find the updates

- `gh pr list --label needs-review`, then the other Renovate pull requests.
- Without Renovate pull requests, compare the tags in `services/*/docker-compose.yml`, `common/` and `backup/Dockerfile`
  with the latest releases.

## For each update

1. Read the release notes of **every** version between the current and the new one, from the project itself (GitHub
   releases, upgrade guide). For linuxserver images, also check the image's own changelog. If you can't find the notes,
   say so: don't treat missing notes as "no breaking changes".
2. Look for: required intermediate versions, irreversible database migrations, removed or renamed settings, changed
   ports, volumes, users or healthcheck commands, removed API versions, manual steps after the upgrade.
3. Compare them with how this repo uses the app: its compose file, `config/`, the Homepage widget, and the apps that call
   it (Seerr and Homepage use Jellyfin, Bazarr and Seerr use Sonarr/Radarr, Shelfmark uses Prowlarr and Transmission,
   Home Assistant uses Sonarr, Radarr and Transmission).
4. Prepare what is needed, on the pull request's branch:
   - compose changes (settings, volumes, healthcheck);
   - `upgrades/apps/<app>.sh`: `check()` refuses (`die`) or warns, `migrate()` changes `/data` after the backup. It runs
     as root in Alpine with no network, so give the files it creates the app's owner. It must be safe to run again after
     a failure. Keep older upgrade paths until the user
     confirms that every server is past them;
   - a stateful app without a guard whose upgrade can't be undone gets one (copy the block from `services/mealie`);
   - for Komodo: version and checksum in `install/komodo-agent.sh`.
5. Raise the app's line in `upgrades/reviewed.txt` **last**, only to the release line you read the notes for.
6. Add the update to CHANGELOG.md: old and new version, what changes, and anything to do by hand (see CLAUDE.md).
7. Run `task test` (or `bash tests/guard.sh`). For a real migration, also try it on dummy data in a throwaway container.

## Report

For each update: what breaks here, what you prepared, what the user must do by hand afterwards, with links to the
release notes. Separate what you verified from what you couldn't. Don't merge or deploy unless the user asks.
