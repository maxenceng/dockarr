# dockarr

Docker Compose homelab, see README.md. This repo is public: never commit hostnames, IPs, secrets or anything from
`../dockarr-env` (private).

- Image updates and breaking changes are your job: use the `review-upgrades` skill, never raise `upgrades/reviewed.txt` without it.
- A push to master is deployed to the live server by Komodo within 15 minutes.
- Other servers use this repo with plain `.env` files and without Komodo. Keep both optional.
- Everything is documented in `docs/`. Update it in the same commit as the change.
- Check changes with `bash tests/guard.sh`, `bash tests/docs.sh` and shellcheck.

## Changelog and releases

- Every change that reaches master gets an entry in CHANGELOG.md, in the same commit, written for someone who runs this
  repo on their own server: what changes for them, not how it was built.
- When pushing to master, rename `## Unreleased` to `## X.Y.Z - YYYY-MM-DD` (rules at the top of the file). CI publishes
  the GitHub release from it once the checks pass. Never edit a version that is already released.
- Every release gets a report at the top of `docs/releases.md`, in the same commit: what changed and why, what went well, what
  went wrong, what to follow up. Be honest, including about your own mistakes and what wasn't tested. If a problem shows up
  after the release, add it to that report. This repo is public: nothing about a particular server or person.
- If an update needs anything done by hand, it is a major version, with the exact commands under "Before updating".
