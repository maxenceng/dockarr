# shellcheck shell=sh
# Qdrant migrates one minor version at a time: https://qdrant.tech/documentation/upgrades/
check() {
  version_le 1.20 "$OLD" || die "Qdrant can't skip a version, and $NEW needs 1.20 first. Deploy it from release 3.12.0 of this repo (git checkout v3.12.0), then come back to this one."
}
