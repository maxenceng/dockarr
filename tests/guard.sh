#!/bin/bash
# Checks that every stack is valid, then runs real upgrades through the guard with a tiny fake app.
# Needs Docker. Uses its own project name and a temporary directory, and removes both.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
export CONFIG="$tmp/configs" DATA="$tmp/data" DOWNLOADS="$tmp/downloads" BACKUPS="$tmp/backups" TZ=UTC PUID=1000 PGID=1000
export TS_AUTHKEY=x TS_DOMAIN=example.ts.net QDRANT_API_KEY=x GRIMMORY_DB_PASSWORD=x GRIMMORY_DB_ROOT_PASSWORD=x
export GLUETUN_PROVIDER=x GLUETUN_TYPE=x GLUETUN_USER=x GLUETUN_PASSWORD=x GLUETUN_COUNTRIES=x
export FILEGATOR_PASSWORD=x CLOUDFLARED_TOKEN=x TUDUDI_SESSION_SECRET=x TUDUDI_USER_EMAIL=x TUDUDI_USER_PASSWORD=x TUDUDI_ALLOWED_ORIGINS=x
export SPEEDTEST_APP_KEY=x SPEEDTEST_ADMIN_EMAIL=x SPEEDTEST_ADMIN_PASSWORD=x NTFY_PASSWORD_HASH=x NTFY_TOKEN=x
export KOMODO_DB_PASSWORD=x KOMODO_JWT_SECRET=x KOMODO_ADMIN_PASSWORD=x COMPOSE_PROFILES=prowlarr,n8n DOCKARR_ENV_LOADED=1
failures=0
pass() { echo "ok    $*"; }
fail() { echo "FAIL  $*"; failures=$((failures + 1)); }
cleanup() {
  docker compose -f "$tmp/repo/services/fake/docker-compose.yml" down -v --timeout 1 > /dev/null 2>&1 || true
  docker run --rm -v "$tmp:/tmp/t" alpine:3.25.1 sh -c 'rm -rf /tmp/t/*' > /dev/null 2>&1 || true
  rm -rf "$tmp"
}
trap cleanup EXIT

for file in "$root"/services/*/docker-compose.yml; do
  name="$(basename "$(dirname "$file")")"
  if docker compose -f "$file" config --quiet 2> "$tmp/err"; then pass "$name is valid"; else fail "$name: $(cat "$tmp/err")"; fi
  [ "$name" != komodo ] || continue
  definition="komodo/stacks/$name.toml"
  if [ -f "$root/services/$name/komodo.toml" ]; then
    [ ! -f "$root/$definition" ] || fail "$name has two Komodo definitions"
    definition="services/$name/komodo.toml"
  fi
  if [ "$(grep -cE "^name = \"$name\"$|^run_directory = \"services/$name\"$|bin/pre-deploy $name\"$" "$root/$definition" 2>/dev/null)" != 3 ]; then
    fail "$name isn't defined correctly in $definition (services/$name/komodo.toml for an optional app)"
  fi
done

# Settings that choose between two services of a stack.
runs() { env -u COMPOSE_PROFILES "$@" "$root/bin/with-env" docker compose -f "$root/services/$stack/docker-compose.yml" config --services | grep -E "^$stack|^prowlarr" | sort | paste -sd' '; }
both() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1: expected '$3', got '$2'"; fi; }
stack=n8n
both "n8n is the official image by default" "$(runs N8N_FFMPEG=)" "n8n"
both "N8N_FFMPEG=true runs the one with ffmpeg" "$(runs N8N_FFMPEG=true)" "n8n-ffmpeg"
stack=servarr
both "Prowlarr runs in servarr by default" "$(runs PROWLARR_STACK=)" "prowlarr"
both "PROWLARR_STACK=prowlarr takes it out" "$(runs PROWLARR_STACK=prowlarr)" ""

# A copy of the repo with one fake stack, whose "app" images are Alpine releases.
mkdir -p "$tmp/repo/services/fake" "$CONFIG/fake"
cp -R "$root/bin" "$root/common" "$root/upgrades" "$tmp/repo/"
sed -i '/^alpine /d' "$tmp/repo/upgrades/reviewed.txt"
echo "alpine minor 3.25" >> "$tmp/repo/upgrades/reviewed.txt"
cat > "$tmp/repo/upgrades/apps/fake.sh" <<'HOOK'
EXCLUDES="./cache"
check() { [ ! -f /data/refuse ] || die "refused by the app hook"; }
migrate() {
  before="$(wc -l < /data/log)"; sleep 2
  [ "$before" = "$(wc -l < /data/log)" ] || die "the app is still running"
  echo "$OLD>$NEW" >> /data/migrations
}
HOOK
stack() { # stack <alpine version>
  cat > "$tmp/repo/services/fake/docker-compose.yml" <<YML
name: dockarr-guard-test
services:
  fake:
    image: &fake alpine:$1
    container_name: dockarr-guard-test
    init: true
    command: sh -c 'while :; do echo x >> /data/log; sleep 0.2; done'
    volumes: [ "\${CONFIG}/fake:/data" ]
    depends_on: { guard: { condition: service_completed_successfully } }
  guard:
    extends: { file: ../../common/guard.yml, service: guard }
    environment: { APP: fake, IMAGE: *fake }
    volumes: [ "\${CONFIG}/fake:/data" ]
YML
}
deploy() { "$tmp/repo/bin/deploy" fake > "$tmp/out" 2>&1; }
image() { docker inspect -f '{{.Config.Image}} {{.State.Running}}' dockarr-guard-test; }
backups() { find "$BACKUPS/upgrades" -name 'fake-*.tar.gz' | wc -l; }
expect() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1: expected '$3', got '$2'"; sed 's/^/      /' "$tmp/out"; fi; }

stack 3.22.0; deploy && code=0 || code=$?
expect "new install starts" "$code $(image) $(backups)" "0 alpine:3.22.0 true 0"

mkdir -p "$CONFIG/fake/cache" 2>/dev/null || docker run --rm -v "$CONFIG/fake:/d" alpine:3.25.1 mkdir -p /d/cache
stack 3.23.0; deploy && code=0 || code=$?
expect "upgrade backs up, migrates while stopped, starts" "$code $(image) $(backups) $(cat "$CONFIG/fake/migrations")" "0 alpine:3.23.0 true 1 3.22.0>3.23.0"
if grep -q cache <<< "$(tar tzf "$(find "$BACKUPS/upgrades" -name 'fake-3.22.0-*')")"; then fail "cache is in the backup"; else pass "backup leaves the cache out"; fi

id="$(docker inspect -f '{{.Id}}' dockarr-guard-test)"
deploy && code=0 || code=$?
expect "same version does nothing" "$code $(docker inspect -f '{{.Id}}' dockarr-guard-test) $(backups)" "0 $id 1"

stack 3.26.0; deploy && code=0 || code=$?
expect "unreviewed version refused, old one keeps running" "$code $(image)" "1 alpine:3.23.0 true"

stack 3.22.0; deploy && code=0 || code=$?
expect "downgrade refused, current one keeps running" "$code $(image)" "1 alpine:3.23.0 true"

docker run --rm -v "$CONFIG/fake:/d" alpine:3.25.1 touch /d/refuse
stack 3.24.0; deploy && code=0 || code=$?
expect "app hook can refuse, old one keeps running" "$code $(image)" "1 alpine:3.23.0 true"
docker run --rm -v "$CONFIG/fake:/d" alpine:3.25.1 rm /d/refuse

rm -f "$CONFIG/.upgrades/fake" 2>/dev/null || docker run --rm -v "$CONFIG/.upgrades:/s" alpine:3.25.1 rm /s/fake
deploy && code=0 || code=$?
expect "existing app without a recorded version is detected" "$code $(image) $(backups)" "0 alpine:3.24.0 true 2"

echo y | "$tmp/repo/bin/rollback" fake > "$tmp/out" 2>&1 && code=0 || code=$?
expect "rollback restores the data" "$code $(cat "$CONFIG/.upgrades/fake") $(cat "$CONFIG/fake/migrations")" "0 3.23.0 3.22.0>3.23.0"
stack 3.23.0; deploy && code=0 || code=$?
expect "old version starts after a rollback" "$code $(image)" "0 alpine:3.23.0 true"

# Komodo deploys in parallel, so two database dumps can start together.
dump() { (
  . "$root/bin/lib.sh"
  running() { [ "$1" = komodo-mongo ]; }
  # shellcheck disable=SC2329  # called by dump_databases
  docker() { echo start; sleep 1; echo end; }
  dump_databases "$tmp/dumps"
) }
dump 2> "$tmp/out" & first=$!
dump 2>> "$tmp/out" && code=0 || code=$?
wait "$first" || code=1
expect "parallel database dumps don't collide" "$code $(tr '\n' ' ' < "$tmp/dumps/komodo.archive.gz")" "0 start end "

# An update can restart a database while another stack dumps it.
flaky() { ( # flaky <failures before the database answers>
  . "$root/bin/lib.sh"
  running() { [ "$1" = grimmory-mariadb ]; }
  sleep() { :; }
  # shellcheck disable=SC2329  # called by dump_databases
  docker() { echo x >> "$tmp/attempts"; echo partial; [ "$(wc -l < "$tmp/attempts")" -gt "$failures_first" ]; }
  failures_first="$1"; rm -rf "$tmp/attempts" "$tmp/flaky"
  dump_databases "$tmp/flaky"
) }
flaky 3 2> "$tmp/out" && code=0 || code=$?
expect "a dump waits for a database that restarts" "$code $(wc -l < "$tmp/attempts") $(gunzip -c "$tmp/flaky/grimmory.sql.gz")" "0 4 partial"
flaky 99 2> "$tmp/out" && code=0 || code=$?
expect "a dump that keeps failing is an error" "$code $(wc -l < "$tmp/attempts") $(ls "$tmp/flaky")" "1 25 grimmory.sql.gz.part"

# Pi-hole has its own procedure, every other stack must match the pattern of deploy-changes.
pattern="$(sed -nE "s/.*pattern = '\\\\(.*)\\\\'.*/\\1/p" "$root/komodo/procedures.toml")"
definitions=("$root"/komodo/stacks/*.toml "$root"/services/*/komodo.toml)
names="$(sed -n 's/^name = "\(.*\)"/\1/p' "${definitions[@]}")"
expect "only pihole is left out of deploy-changes" "$(grep -vE "$pattern" <<< "$names")" "pihole"

# Komodo can't change a running procedure, so only update-definitions may run the sync.
expect "only update-definitions runs the sync" \
  "$(awk '/^\[\[procedure\]\]/{ getline; name = $3 } /"RunSync"/{ print name }' "$root/komodo/procedures.toml" | tr -d '"')" "update-definitions"

# The one-shot container that prepares FileGator's directory, like the guards below.
expect "Komodo ignores FileGator's one-shot container" "$(grep -c '^ignore_services = \["prepare"\]' "$root/komodo/stacks/file-gator.toml")" "1"
# Komodo reports a stack as unhealthy when a guard that has finished isn't in ignore_services.
guards="$(grep -hoE '^  guard[a-z-]*:' "$root"/services/*/docker-compose.yml | tr -d ' :' | sort -u)"
missing=""
for guard in $guards; do grep -q "^ignore_services = .*\"$guard\"" "${definitions[@]}" || missing="$missing $guard"; done
expect "Komodo ignores every guard" "$missing" ""

# STACKS chooses what `task start` runs and what Homepage shows.
stacks() { STACKS="$1" PROWLARR_STACK="${2:-servarr}" "$root/bin/stacks" 2> "$tmp/out" | paste -sd' '; }
# shellcheck disable=SC2012
every="$(cd "$root/komodo/stacks" && ls -- *.toml | sed 's/\.toml$//' | grep -vx pihole | paste -sd' ')"
expect "without STACKS, every stack runs except the optional ones" "$(stacks "")" "pihole $every"
expect "STACKS limits them, Pi-hole first" "$(stacks "servarr, homepage pihole")" "pihole homepage servarr"
expect "STACKS can leave Pi-hole out" "$(stacks "servarr")" "servarr"
expect "standalone Prowlarr can be listed" "$(stacks "prowlarr jellyfin" prowlarr)" "jellyfin prowlarr"
expect "optional stacks can be listed" "$(stacks "tududi homepage cloudflared")" "cloudflared homepage tududi"
expect "a typo in STACKS is refused" "$(stacks "jelyfin" || true)$(grep -c "no stack called 'jelyfin'" "$tmp/out")" "1"
komodo() { # what install/komodo-setup.py makes Komodo read
  STACKS="$1" PROWLARR_STACK="${2:-servarr}" python3 -B -c '
import importlib.util, sys
spec = importlib.util.spec_from_file_location("setup", sys.argv[1])
setup = importlib.util.module_from_spec(spec); spec.loader.exec_module(setup)
print(*setup.definitions(setup.stack_names()))' "$root/install/komodo-setup.py" 2> "$tmp/out"
}
expect "without STACKS, Komodo deploys every stack" "$(komodo "")" "komodo"
expect "STACKS limits what Komodo deploys" "$(komodo "homepage, pihole")" \
  "komodo/procedures.toml komodo/stacks/pihole.toml komodo/stacks/homepage.toml"
expect "Komodo can deploy the standalone Prowlarr" "$(komodo "" prowlarr) $(komodo "prowlarr" prowlarr)" \
  "komodo services/prowlarr/komodo.toml komodo/procedures.toml services/prowlarr/komodo.toml"
expect "Komodo can deploy optional stacks" "$(komodo "tududi homepage")" \
  "komodo/procedures.toml komodo/stacks/homepage.toml services/tududi/komodo.toml"
tiles() {
  (cd "$root/config" && STACKS="$1" bash homepage-setup.sh > "$tmp/out" 2>&1) || return 1
  grep -oE '^(- |    - )[^:]+' "$CONFIG/homepage/services.yaml" | sed 's/^ *- //' | paste -sd,
}
expect "Homepage only shows the apps that run" "$(tiles "homepage jellyfin transmission")" "Media,Jellyfin,Downloads,Transmission"
own="$tmp/own-env/homepage"; mkdir -p "$own/images/weather"
cat > "$own/services.yaml" <<'EOF'
- Films:
  - Player: # stack jellyfin
      widget:
        key: JELLYFIN_KEY
        fields:
          - movies
  - Elsewhere:
      href: https://example.com
- Gone:
  - Recipes: # stack mealie
      widget:
        fields:
          - one
EOF
echo "body {}" > "$own/custom.css"; echo hi > "$own/images/weather/index.html"
(cd "$root/config" && DOCKARR_ENV="$tmp/own-env" JELLYFIN_KEY=abc STACKS=jellyfin bash homepage-setup.sh > "$tmp/out" 2>&1) || fail "own Homepage files: $(cat "$tmp/out")"
expect "your own Homepage files are used" "$(tr -d ' \n' < "$CONFIG/homepage/services.yaml")" \
  "-Films:-Player:widget:key:abcfields:-movies-Elsewhere:href:https://example.com"
expect "with their stylesheet and images" "$(cat "$CONFIG/homepage/custom.css" "$CONFIG/images/weather/index.html" | paste -sd' ')" "body {} hi"
expect "and the other files are still there" "$(cmp "$root/config/homepage/widgets.yaml" "$CONFIG/homepage/widgets.yaml" && echo same)" "same"
# shellcheck disable=SC2013
for name in $(grep -oE '# stack [a-z0-9 -]+$' "$root/config/homepage/services.yaml" | sed 's/# stack //'); do
  [ -d "$root/services/$name" ] || fail "config/homepage/services.yaml: there is no stack called $name"
done

[ "$failures" = 0 ] || { echo "$failures failed"; exit 1; }
echo "all passed"
