# Upgrades

Every app is pinned to an exact version. Upgrading means changing that version in git, then deploying.

## Updating your server

1. If your server is still on a version before 2.0.0, update to [3.1.0](https://github.com/maxenceng/dockarr/releases/tag/v3.1.0)
   first (`git checkout v3.1.0`): it has the checks for those older upgrades, which were removed afterwards.
   Then read "Before updating" in the [releases](https://github.com/maxenceng/dockarr/releases) you skipped.
2. Run `git pull`. Don't run `task teardown` first: the existing containers tell which version your data is from.
3. Run `task <name>-up` for one app at a time and check it, or `task start` for all of them.

With [Komodo](komodo.md), steps 2 and 3 are automatic.

## What protects your data

1. **Review.** `upgrades/reviewed.txt` lists the newest release line of each image whose release notes have been read.
   Anything newer is refused, by the tests and on the server.
2. **Check.** Before updating, `bin/pre-deploy` runs the app's guard container in check mode, while the old version is still
   running. It refuses downgrades, skipped steps and upgrades without enough disk space. The old version then keeps running.
3. **Backup and migration.** The old version stops, and the guard runs again. It saves the app's data in
   `$BACKUPS/upgrades` (the last 3 are kept) and runs `upgrades/apps/<app>.sh` if there is one. The new version only starts
   if that worked.

Apps without a guard ([list](services.md#addresses)) only get the review, and rely on the [nightly backup](backups.md).
Grimmory's and Komodo's databases are also dumped in `$BACKUPS/upgrades/databases` before an upgrade.

The version each app's data is on is recorded in `$CONFIG/.upgrades/<app>`.

## Going back

```sh
task rollback -- jellyfin   # puts the data back, after asking
git revert <commit>         # puts the version back; push it if Komodo deploys from this repo
task jellyfin-up
```

- Everything the app saved since the upgrade is lost. The current data is kept in `$CONFIG/<app>.before-rollback`.
- Do it quickly, or pause the `deploy-changes` procedure in Komodo, so it doesn't upgrade again in between.
- For Grimmory, also restore its database ([command](backups.md#databases)), from
  `$BACKUPS/upgrades/databases/grimmory.sql.gz`.

## Messages

| Message | What to do |
|---|---|
| `release … has not been reviewed yet` | The version is newer than `upgrades/reviewed.txt` allows. Use a [release](https://github.com/maxenceng/dockarr/releases) of this repo, or [review it](#reviewing-an-update). |
| `this is a downgrade` | Use `task rollback` first. An old version often can't read newer data. |
| `there is existing data, but no container to tell which version it is from` | Write the version's image tag in the file shown in the message, then deploy again. |
| `the backup may need … MB` | Free some space, or set `BACKUPS` to another disk. |

## Reviewing an update

[Renovate](https://docs.renovatebot.com/) opens pull requests for new versions on Saturday mornings, once they are 5 days
old. Small updates are grouped, and major ones are labelled `needs-review`.

In Claude Code, `/review-upgrades` reads the release notes, prepares the migration and raises the limit. By hand:

1. Read the release notes of every version in between.
2. Change the Compose file if needed, and write `upgrades/apps/<app>.sh` if the data needs a check or a migration.
   It can define `EXCLUDES` (left out of the backup), `check()` (refuses with `die`, or warns with `warn`) and `migrate()`
   (changes `/data`).
3. Raise the image's line in `upgrades/reviewed.txt`. `major` only compares the first number of the version, `minor` the
   first two.
4. Add it to `CHANGELOG.md` and run `task test`.
