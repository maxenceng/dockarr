# Release reports

How each release went: what changed and why, what went well, what went wrong, and what follows from it. What to do when
updating is in the [changelog](../CHANGELOG.md), not here.

A report is written with its release. If a problem only shows up afterwards, it's added to the same report.
The reports for 2.0.0 to 3.6.1 were written afterwards, from the notes made during the work.

## 3.15.1

**What changed.** `task convert-media` could give up on a video that would have become much smaller. It now measures how much is
done correctly, says which size it expected when it stops early, and tries again the videos that 3.15.0 stopped.

**What went well**
- One stopped film was converted to the end, to check the estimate. It would have become 53% smaller. The film itself wasn't touched.
- The rule for stopping was right, only the time given to it was wrong. With the right time, the estimate for that film stayed within
  7% of the real size. It wouldn't have stopped the five videos converted before either.

**What went wrong**
- 3.15.0 used the time that ffmpeg reports. With subtitles that have long silences, that time stands still for minutes while the
  file grows, so the result looked too big. The tests of 3.15.0 only used clips without such subtitles.

**To follow up**
- Not tested before the release: the new version on a whole film and on a GTX 16 card. It was tested on an RTX 3070, with one clip
  that has such subtitles and one that deserves to be stopped. Those tests were done by hand, none was added to the repo.
- `--replace` on real films and a full night of conversions haven't been tried yet.

## 3.15.0

**What changed.** Four improvements of `task convert-media`, found by comparing it with [Tdarr](https://home.tdarr.io/): it leaves
alone videos that are already small, stops early when the result would be too big, tells Sonarr or Radarr about the new file, and
makes 10-bit videos. It also waits while Sonarr or Radarr reads a title's files, which 3.14.0 was meant to do.

**What went well**
- The first real conversion, a whole film with 3.14.0 on a GTX 1660 Ti, took 19 minutes, made it 63% smaller, and hardly slowed
  the server down. Jellyfin noticed the new format by itself.
- The settings come from measurements. At the same quality setting, 10 bits gave much less banding in dark scenes, for the same
  size or a little less. On film scenes compressed to about the default bitrate limit, converting saved nothing.

**What went wrong**
- 3.14.0 only waited for imports. It looked for "Scan" in the names of the tasks, and "RescanMovie" is written with a small "s". Its
  tests only had an import. A wait with nothing to wait for looks like success, so the new test makes it wait first.
- Found after the release: it could stop early on videos with subtitles that have long silences, although they would have become
  much smaller. Their originals were kept. Fixed in 3.15.1.

**To follow up**
- Not tested before the release: the new version on a whole film and on a GTX 16 card, and the request to a real Sonarr or Radarr.
  What a scan does was read in their code. A full night of conversions still hasn't been tried.
- The gain of 10 bits depends on the player. One that cuts the picture to 8 bits without blending the shades shows the same bands.
- A video with a heavy first part and a light end can be stopped early by mistake. Its original is kept, so only the saving is lost.

## 3.14.0

**What changed.** `task convert-media` converts the H.264 videos of the Jellyfin library to H.265 on an NVIDIA graphics card. Nothing
runs unless asked, and originals are only deleted with an explicit option. It uses the ffmpeg of Jellyfin's image, which is
already on the server and works with older drivers than ffmpeg's newest builds. The code that talks to Transmission moved from
`bin/clean-torrents` to `bin/lib.sh`, since both commands use it.

**What went well**
- Tested with a real NVIDIA card (RTX 3070), short clips made from an open film, and a fake Transmission, Sonarr and Radarr. Among
  others: interruptions, a killed run, a full disk, damaged originals and results, odd file names, and a file replaced meanwhile.
- Reading Jellyfin's code first showed that it only reads a file again when its date changes. Keeping the exact date would have
  left it believing that converted files were still H.264.

**What went wrong**
- The first version accepted a damaged original, because the card skips damaged parts without an error. It also lost covers and
  marked some subtitles as default. The tests with damaged and complete files found all three.
- An interrupted run could keep its lock, so the next one refused to start. Fixed too.

**To follow up**
- Not tested before the release: a whole film, 4K, the GTX 16 series, a real Transmission, Sonarr, Radarr and Jellyfin, and a full
  night of conversions. The first run on a server is the list, then one `--try`.
- The default quality comes from one scene of one film. Grainy films and animation may need another value.

## 3.13.2

**What changed.** The repo has a license, MIT. Until now anyone could read it, but nothing gave them the right to reuse it.

**What went well**
- Each Compose file already named the project it started from, so crediting them in `NOTICE.md` was quick.

**What went wrong**
- The repo was public without a license, and used MIT examples without their copyright notices. Both should have been there from the
  start.

**To follow up**
- The Compose files of Komodo, Grimmory and FreshRSS started from GPL and AGPL projects. `NOTICE.md` says that those parts keep their
  license. Rewriting them from scratch would settle the question.

## 3.13.1

**What changed.** The database dump made before an update waits for a database that is restarting, instead of failing. This is the
most likely reason why some apps needed a second pass in 3.11.0 and 3.13.0.

**What went well**
- The failure was reproduced with a real MariaDB that was restarting. With the fix, the same dump waits and is complete.
- The tests now cover a database that comes back, and one that never does.

**What went wrong**
- The cause is deduced from the times on a server and from that test, not read in a log: Komodo's container log was lost when Komodo
  was updated, before anyone had read it.

**To follow up**
- At the next release that updates Tailscale and other apps together, check that everything goes through at the first pass.
- Read Komodo's log before updating Komodo.
- Not tested: a Komodo database that restarts during its dump. It uses the same code.

## 3.13.0

**What changed.** Security updates for Pi-hole, Qdrant and CloudBeaver, and updates of n8n, cloudflared, FileGator, Jackett,
Stirling-PDF, Tailscale, Jellyfin's image and Alpine. Qdrant has a new check: it can't skip a version, so the update is refused
from 1.19 or older.

**What went well**
- Qdrant and Pi-hole were upgraded and put back to the old version on test data: vectors, search results, lists and settings
  were kept both ways.
- n8n was upgraded on test data, with and without ffmpeg: the account, a workflow and a saved credential were kept.
- The new Qdrant check was run through the real guard: 1.20.3 passes and is backed up, 1.19.0 is refused.

**What went wrong**
- After its update, Pi-hole showed the old version number in the test, although the new one was running. It keeps that number for
  up to a day. The changelog says how to correct it.
- With Komodo, Qdrant, n8n and Stirling-PDF weren't updated by the first pass, only by the next one, 15 minutes later. They kept
  running on their old versions in between. Stirling-PDF did the same in 3.11.0. The most likely cause, fixed in 3.13.1: their
  check saves Grimmory's database, which was itself restarting for the Tailscale update.
- n8n was unavailable for almost 3 minutes during its update, much longer than on the nearly empty test data. The backup of its
  data before the update took about half of that.

**To follow up**
- Not tested before the release: cloudflared with a working tunnel, Tailscale connected to a network, logging in to FileGator
  8.1.7, the Homepage tiles. CloudBeaver, Jackett, Stirling-PDF and Jellyfin were only started as new installs.
- Qdrant 1.22 will have an image without a shell. Nothing here uses it today, but a healthcheck would.

## 3.12.0

**What changed.** `task clean-torrents` removes the public torrents and the private ones older than 6 months from Transmission,
with their files, and can run every month. It was done twice by hand before. Each time, the same steps came back: list the
torrents, check with Sonarr and Radarr that each one was imported, then remove them with their data. The script repeats them.

**What went well**
- The rules come from the two cleanups done by hand, including the check that each torrent was imported first, which is what
  makes removing the data safe.
- Tested against a fake Transmission and a fake Sonarr: which torrents are picked, a torrent grabbed but not imported is kept,
  `--dry-run` changes nothing, a Sonarr that doesn't answer keeps its torrents and makes the job fail, a wrong Transmission
  password stops it before anything is removed.

**What went wrong**
- The first test run failed because the fake Transmission expected the wrong password, an error in the test and not in the script.
- Not tested before the release: a real Transmission, Sonarr and Radarr. The first run on a server is a `--dry-run`.

**To follow up**
- A torrent that Shelfmark or another app finished just before the monthly run is removed straight away, perhaps before that
  app copied it. Sonarr and Radarr are checked, other apps aren't.
- The addresses of Sonarr and Radarr are the ports of the servarr stack on the same server. Another setup isn't supported.

## 3.11.0

**What changed.** FileGator 8, MongoDB 9 for Komodo, and small updates of Stirling-PDF, Bazarr, Jackett and Tailscale. FileGator 8
is a rewrite without PHP, with other paths and another user, so its compose file changed with it: the script that set the
password is gone, and a one-shot `prepare` container gives the app its data folder.

**What went well**
- The upgrade guard blocked FileGator 8 and MongoDB 9 until they were reviewed. Merged as proposed, FileGator 8 would not have worked.
- FileGator was upgraded and put back to version 7 on test data: the accounts, passwords and files were kept both ways.
- MongoDB was upgraded and put back to 8.3 under a running Komodo, on test data, and nothing was lost.

**What went wrong**
- Stirling-PDF's check before the update failed once, while Komodo was updating all the apps at the same time. The app kept running
  on its old version, and Komodo's next pass, 15 minutes later, updated it. The same check passed when run alone. The cause isn't
  known: Komodo recorded the failure without any message.

**To follow up**
- If a check fails again during a large update, find out why its message doesn't reach Komodo's log.
- Not tested before the release: FileGator 8 in a browser, uploads and large files; Tailscale connected to a network.
- Komodo doesn't say that it supports MongoDB 9. Only its database driver does.
- MongoDB keeps its data in the 8.3 format (`featureCompatibilityVersion`), which is what makes going back possible. Raise it later,
  once version 9 has proved itself.
- Tududi stays on 1.x. Version 2 needs PostgreSQL and moving the data by hand, so it would be a major version of its own.

## 3.10.3

**What changed.** Renovate can open pull requests all weekend. It was only allowed to on Saturdays before 9:00, and on
19 December that window passed without any, although updates were waiting.

**What went well**
- Renovate's own validator accepts the new schedule.

**What went wrong**
- The cause isn't confirmed. Renovate runs at times this repo doesn't control, so it probably didn't run during those hours,
  but its logs weren't checked.

**To follow up**
- Check after the next weekend that the pull requests were opened.

## 3.10.2

**What changed.** On Homepage, the labels System and Media in the top bar are above their figures and start at the first icon.
Homepage centres them underneath and shifts them to the right, which looked misaligned.

**What went well**
- The positions were measured on a running Homepage, in the browser only, before the release: label and icon start at the same
  point, on a desktop and on a phone.

**What went wrong**
- The labels came with 3.10.0, and the misalignment was visible in its screenshots. It's the third release of the same design
  in one day: looking at every part of the page first would have avoided two of them.

**To follow up**
- The styles rely on Homepage's own page structure, so a Homepage update can break them without an error. Look at the page after
  updating it.

## 3.10.1

**What changed.** On Homepage, the last row of a group fills the whole width, however many apps a server runs. The background
picture is slightly blurred, because a sharp one drew attention away from the tiles.

**What went well**
- Both changes were tried on a running Homepage, in the browser only, before the release. The rows were measured at desktop,
  laptop and tablet sizes, and two strengths of blur were compared.
- This closes a follow-up of 3.10.0: the tiles were checked with real numbers on a running server.

**What went wrong**
- 3.10.0 removed the blur and left the hole, so it needed a second release on the same day.

**To follow up**
- Jackett, FreshRSS and Speedtest Tracker still haven't been seen with numbers: that server has no password set for Jackett and
  doesn't run the other two.
- Nothing warns yet when a tile breaks, because Homepage hides the errors (`hideErrors`).

## 3.10.0

**What changed.** Homepage has a new design. With a detailed background picture, the text was hard to read, and most group
titles were hidden, so the download apps appeared under "Management". The tiles are now in four groups with titles, on dark
panels, and the top bar shows the time and the free space of the media disk.

**What went well**
- The design was compared before and after on a separate Homepage, in the version used here, at desktop, laptop and phone sizes.
- `task setup-config` now copies a `custom.css`, which could have replaced one written by hand. It keeps that one, and this was
  tested.

**What went wrong**
- The tiles were tested with made-up answers from the apps, not with real ones. Grimmory, Jackett, FreshRSS, Tududi and
  Speedtest Tracker weren't seen with numbers.
- Uptime Kuma and ntfy lose the row they got in 3.8.1. They are now in the Server group, which isn't folded.
- Found after the release: nine apps in rows of five left a hole in the Downloads group. It was visible in the test
  screenshots and wasn't treated as a problem. Fixed in 3.10.1.

**To follow up**
- Check the tiles with numbers on a running server.
- Nothing warns yet when a tile breaks, because Homepage hides the errors (`hideErrors`).

## 3.9.2

**What changed.** The Mealie tile on Homepage works again. Newer Mealie versions need `version: 2` in its settings.

**What went well**
- Every tile with numbers was checked on a running server, by asking Homepage for the same data as the page does. This closes
  the follow-up of 3.7.1 and 3.9.1.
- On that server, Mealie refused the old address and answered on the new one.

**What went wrong**
- It's the third tile with the same cause, after Jellyfin and Pi-hole. Checking them all after the first one would have
  avoided two releases.

**To follow up**
- The Jackett tile shows no numbers when Jackett has an admin password and `JACKETT_KEY` is empty. `task setup-config` only
  says that the setting is missing.
- FreshRSS and Speedtest Tracker weren't checked: that server doesn't run them.
- Nothing warns when a tile breaks, because Homepage hides the errors (`hideErrors`).

## 3.9.1

**What changed.** The Pi-hole tile on Homepage works again. Pi-hole 6 and newer need `version: 6` in its settings.

**What went well**
- The cause was confirmed with a separate Homepage and Pi-hole, in the versions used here: the old settings got an error, the
  new ones got the numbers.

**What went wrong**
- It's the same mistake as the Jellyfin tile in 3.7.1. That report said the other tiles still had to be checked, and it wasn't
  done before a user noticed this one.
- The test Pi-hole was new and empty, and the tile wasn't looked at in a browser.

**To follow up**
- The other tiles still haven't been checked in Homepage's log.

## 3.9.0

**What changed.** Uptime Kuma does more than ping the apps. Its Homepage tile shows how many are up and down, from a status
page called `dockarr`. The backup, the disk check and the cleanup report to it after each run, so a job that stops running is
noticed, not only one that fails. That was the blind spot left by 3.8.0: a removed cron line or a server that was off at night
sent nothing. The status page widget comes from Christian Lempa's own Homepage. His setup has nothing else beyond the basics.

**What went well**
- The reports are optional and never stop a job. Without the settings nothing is sent. If Uptime Kuma doesn't answer, the job
  prints a warning and carries on.
- Tested on a throwaway Uptime Kuma: a report with the right token marked the check up, and a wrong one printed the warning.

**What went wrong**
- The groups, the status page and the push checks are created in Uptime Kuma itself, not from the repo, like the checks in
  3.8.0. A new server has to create them by hand, following the docs.
- The first throwaway tests ran against an empty database twice, once too early and once in a folder that wasn't shared. No
  harm done, but it cost time.
- The Homepage tile wasn't looked at in a browser before the release.

**To follow up**
- The cleanup now loads the settings like the other jobs, so a server without them gets the usual error instead of running.
- The disk check only reports when it's run with `--alert`, which is what the daily job does. A disk problem doesn't send the
  report: you get the problem alert instead, then the late-report alert a day later.

## 3.8.1

**What changed.** On Homepage, Uptime Kuma and ntfy get their own row. In 3.8.0 they were added to Management, which is laid
out for exactly 5 tiles, so they made a second row of two.

**What went well**
- The generated dashboard was checked with and without the two apps: Management keeps its 5 tiles, and no empty row appears
  on a server without them.

**What went wrong**
- 3.8.0 checked that the tiles were generated, not how they looked. Nobody looked at the page before the release.

**To follow up**
- After 3.8.0, setting up Uptime Kuma, ntfy and the phone took several tries: the short name `http://ntfy` with https, a
  subscription on ntfy.sh instead of the server, and a mistyped password. The docs say what to do, but a check that the phone
  is subscribed would help.

## 3.8.0

**What changed.** Optional ntfy and Uptime Kuma apps, alerts on your phone, a daily disk check and a weekly cleanup. Until now
nobody was told when a deployment, a backup or a disk failed.

**What went well**
- Each part was tried before the release, with test values. ntfy ran from its real Compose file, and refused access without the
  token or the password. Komodo's alerter was tried in a separate Komodo, whose test alert reached ntfy. The cleanup was tried
  in a separate Docker, the disk check on two computers.
- The disk check found two real things: a server whose disks all had SMART turned off, and an SSD with reallocated sectors.

**What went wrong**
- The first ntfy trial passed for the wrong reason. The password hash was empty, so ntfy started without any login and
  accepted everything. Caught by reading the results, then redone properly.
- The disk check first found no SMART data on SATA disks: inside a container, smartctl lists them as SCSI. Fixed before the
  release.
- Komodo's ntfy alerter has no token setting, so the token is in its address. Anyone who can read Komodo's settings can see it.

**To follow up**
- Not tried on a real server before the release: alerts going through Tailscale, an Uptime Kuma alert reaching ntfy, the phone
  app, and `task disks -- --enable`.
- Uptime Kuma's checks are added by hand in its web page, so they aren't in this repo and must be set up on each server.


**What changed.** Reports for 2.0.0 to 3.2.0, so every release since 2.0.0 has one. `task show` lists the names of
the settings, because there was no easy way to find them.

**What went well**
- They're based on the notes and test results kept from that work, not on memory.

**What went wrong**
- Read together, they show a pattern: most problems came from several deployments running at once, or from changes to Komodo
  that were released without a trial in Komodo.

**To follow up**
- The list in `task show` has no automated test. It was tried with encrypted settings, but not with a plain `.env`.
- Found after the release: `task show | head` makes Task print "Failed to run task", because `head` stops reading early.
  The names shown are right.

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

## 3.2.0

**What changed.** Documentation for every app, setting, command and file, and the removal of what nothing used any more.

**What went well**
- A new test fails when something isn't documented. It was tried by leaving things out.
- Writing everything down exposed real problems. Home Assistant started in recovery mode on a new server, because some files
  were missing. That was fixed here and tried on a fresh install.

**What went wrong**
- FileGator was found to go back to its public default password each time its container was recreated. This release only
  documented it. The fix came in 3.7.0.
- The "first start" steps of the apps were written from their configuration, without trying each one.

**To follow up**
- The new test doesn't cover everything: it missed the README in 3.4.0.

## 3.1.0

**What changed.** `STACKS` chooses which apps run on a server. Until now `task start` started all of them.

**What went well**
- Without `STACKS`, nothing changes: the same apps and the same Homepage tiles, checked by comparing before and after.
- The live server took the update at the next pass without problems.

**What went wrong**
- A colon in a description broke the Taskfile, and with it every `task` command. It was found by running the real command, and
  fixed before the release.
- Komodo ignored the setting and kept deploying every app. This was known, and fixed in 3.3.0.

**To follow up**
- `task start` and `task teardown` were only tried as dry runs.

## 3.0.0

**What changed.** Komodo applies its own definitions in a separate procedure. This repairs a problem caused by 2.1.1.

**What went well**
- The apps kept running the whole time. Only new deployments were blocked.
- All three procedures were followed on their new schedule on the live server, and ran without errors.
- A test now checks that only `update-definitions` applies the definitions.

**What went wrong**
- The new procedure was released without having been tried in Komodo first. It worked, but 2.1.1 had been released the same
  way.
- The changelog went out with the title "Unreleased", so a second commit was needed to publish the release.

**To follow up**
- Changes to Komodo's procedures should be tried in a separate Komodo before a release. This was done from 3.3.0 on.

## 2.1.1

**What changed.** Fixes for three problems seen while 2.1.0 was being deployed.

**What went well**
- The new test for the database backups failed on the old code with the same error as on the live server, and passes now.
- Pi-hole's separate schedule worked the first time.

**What went wrong**
- **It blocked every later deployment with Komodo.** It changed the `deploy-changes` procedure, which applied its own
  definition as a step, and Komodo can't change a procedure while it runs. Two passes failed, until `task komodo-setup` was
  run by hand. Version 3.0.0 fixes the cause.
- It was released as a patch with nothing to do by hand, which turned out to be wrong for anyone using Komodo.

## 2.1.0

**What changed.** Updates for about 14 apps and components, with security fixes for Home Assistant, Mealie, Transmission and
CloudBeaver. Bazarr's data is now backed up before its upgrades.

**What went well**
- The release notes were read before the update, and most new versions were tried with empty test data.
- FileGator 8 and MongoDB 9 were left out: the first is a complete rewrite, and Komodo doesn't say it supports the second.
- When some updates failed, the old versions kept running, and Komodo finished the job by itself 15 minutes later.

**What went wrong**
- Four stacks failed at the first pass. Two upgrades at the same time wrote to the same temporary database backup, which stopped
  one. Pi-hole restarted during the pass, which very likely cut the server's DNS for the three others. Both are fixed in 2.1.1.
- Komodo showed `servarr` as unhealthy, because Bazarr's new guard was missing from its list of containers to ignore.

**To follow up**
- The new Jellyfin image wasn't tried before the release, and Jackett's many small releases were only searched for breaking
  changes, not read one by one.

## 2.0.1

**What changed.** Jackett and restic updates get their own pull requests, and Renovate's list of pending updates is visible.

**What went well**
- The problem was found with a trial run of Renovate, before it had opened any pull request.

**What went wrong**
- Nothing in the repo showed that Renovate was doing nothing at all: its service had been set to "Silent", a mode without pull
  requests or issues. That had to be changed on its website.

## 2.0.0

**What changed.** How a server is run. Guards check and back up an app's data before an upgrade, backups run every night, Komodo
can deploy from git, and secrets can be encrypted. Before, updates were done by hand over SSH. The old `migrate/` scripts
did nothing after a `git pull`, because the new version was already in the files.

**What went well**
- Komodo was tried on a separate computer first. It kept the old version running when an upgrade was refused.
- The first real backup was checked by restoring Vaultwarden next to the live one: every entry was there.
- An update without Komodo or encrypted secrets was simulated too, with a plain `.env` and an older CloudBeaver. That led to
  three fixes, among them a check for `jq`.

**What went wrong**
- Komodo's first pass on the live server failed for every app, because all the deployments updated the private settings repo at
  the same time. No container was touched. Fixed before the release, and the second try worked.
- The trial on the separate computer had deployed only one app, so it couldn't show this. Problems with several deployments at
  once came back in 2.1.0.
- Replacing a key didn't work in the first trial. Also fixed before the release.

**To follow up**
- Backups stay on the same server. A copy elsewhere is still missing.
- Nobody is told when a deployment fails.
