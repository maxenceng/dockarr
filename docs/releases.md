# Release reports

How each release went: what changed and why, what went well, what went wrong, and what follows from it. What to do when
updating is in the [changelog](../CHANGELOG.md), not here. Reports start with 3.3.0.

A report is written with its release. If a problem only shows up afterwards, it's added to the same report.

## 3.7.1

**What changed.** The Jellyfin tile on Homepage works again. Newer Jellyfin versions need `version: 2` in its settings.

**What went well**
- The cause was confirmed with a separate Homepage and a real Jellyfin: the old addresses are gone, the new ones answer.

**What went wrong**
- The tile broke with a Jellyfin update and nobody was told. Homepage hides such errors (`hideErrors`), and the review of that
  update missed the tile, although it's on the review's checklist.

**To follow up**
- The other tiles haven't been checked in Homepage's log yet.

## 3.7.0

**What changed.** FileGator's admin password is a setting, and its accounts are kept. Until now every new install accepted the
public login `admin` / `admin123`, with access to all downloads.

**What went well**
- Tried with real containers: no password set, the default one refused, a new install, a changed setting, an extra account,
  and an old accounts file.
- If the setting is missing, the update stops before touching the running app.

**What went wrong**
- The default password had been documented since 3.2.0, with advice to change it. Advice wasn't enough: it was still
  in use on real servers.
- It needs a new setting, which would normally make it a major version. It was released as a minor one, because an update
  without the setting is refused and leaves the running app alone.

**To follow up**
- Other apps that start with a known login should be checked the same way.

## 3.6.2

**What changed.** These reports. The changelog says what to do when updating, but not how the work went.

**What went well**
- The tests refuse a release without a report, so it can't be forgotten. Tried with a fake version.

**What went wrong**
- The reports for 3.3.0 to 3.6.1 were written afterwards, so small problems from those releases may be missing.

**To follow up**
- The link from the GitHub release to its report first appears with this version.

## 3.6.1

**What changed.** A [contribution guide](../CONTRIBUTING.md), so others can propose apps themselves. The steps for adding an
app existed, but not for someone new to the repo.

**What went well**
- The guide was followed to the letter with two fake apps, and every test passed. When steps were skipped, the tests named
  most of what was missing.

**What went wrong**
- The four apps of 3.4.0 were missing from the README. No test compares it with the apps.
- The old steps left out that required settings need a fake value in the tests.
- The first draft had a trap: trying an app could use the real settings if the private settings repo was next to the folder.
  Fixed before the release.
- A test message sent optional apps to the wrong folder. Also fixed before the release.

**To follow up**
- The GitHub side, such as forks and the checklist, hasn't been used for a real pull request yet.

## 3.6.0

**What changed.** Homepage can use a personal design kept outside this public repo, and Prowlarr can avoid HTTP/2.

**What went well**
- A real personal design was tried before the release: all 25 tiles, a web page in a frame and a stylesheet worked.
- The standard dashboard comes out exactly as before. This was checked by comparing the old and new results.

**What went wrong**
- The script that prepares the dashboard only understood files indented with four spaces. The real design used two and would
  have lost its groups. Fixed before the release, with a test.
- The disk widget seemed broken in the first trial. The test folder was in memory, which Homepage ignores: the test was
  wrong, not the widget.

**To follow up**
- That script still reads YAML as plain text. Python would be safer.
- `PROWLARR_HTTP2=false` reaches Prowlarr, but wasn't tried with an indexer that needs it.

## 3.5.0

**What changed.** Optional ffmpeg in n8n, and a script that sorts French ingredients in Mealie. Both came from another server
that runs this repo.

**What went well**
- Updating n8n from 3.5.6, switching ffmpeg on and off, and undoing the ingredients script were all tried with real
  containers and test data.

**What went wrong**
- n8n had been using New York's time zone for workflows without their own, so they ran hours late. Nobody had noticed: it
  was found while reading the other server's setup.
- The upgrade check would have mistaken the name of an n8n image built on the server for a version. It now asks for the
  version.
- A test script failed at its start, and the next one then ran in the real folder instead of the test copy. It created a
  settings file there and used a real key, which stayed on that computer. Nothing was overwritten or lost. Trials now stop
  at the first error.

**To follow up**
- n8n's log warns that `WEBHOOK_URL` is being replaced by `N8N_WEBHOOK_URL`, and that the way it runs code will change.
- The version with ffmpeg hasn't been deployed through Komodo yet, and the nightly ingredients run hasn't been tested.

## 3.4.0

**What changed.** Four apps: cloudflared, FreshRSS, Tududi and Speedtest Tracker. They are the first optional ones, which only
run if listed in `STACKS`, so nobody gets apps they didn't ask for.

**What went well**
- Updating from older versions was tried with test data: a task created in Tududi 1.14.0 was still there in 1.15.1.
- Nothing restarted on the server that deploys this repo automatically, as intended.

**What went wrong**
- The README wasn't updated (fixed in 3.6.1).
- The tests had a hand-written list of the optional apps, which every new one would have had to change (also fixed in 3.6.1).

**To follow up**
- The new cloudflared version wasn't tried with a working tunnel, and none of the four has been deployed through Komodo yet.

## 3.3.0

**What changed.** Komodo follows `STACKS`. Before, it deployed every app, even those a server didn't want.

**What went well**
- It was tried in a separate Komodo first, including the update from 3.2.0. That showed how Komodo behaves: removing an app's
  definition also removes its containers. `task komodo-setup` therefore refuses while they still exist.
- On the live server, no container was replaced.

**What went wrong**
- The first trials failed because of the test setup itself, and had to be repeated until the results could be trusted.

**To follow up**
- The standalone Prowlarr was defined in the test Komodo, but not started there.
