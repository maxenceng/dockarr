# Changelog

Each version here becomes a GitHub release when it reaches master. Versions follow what it takes to update a server:

- **major**: something to do by hand first, listed under "Before updating";
- **minor**: new features or app updates, `git pull` and `task <stack>-up` are enough;
- **patch**: fixes.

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
