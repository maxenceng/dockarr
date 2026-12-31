# Services

Each app is a stack in `services/<name>/`. Start or update it with `task <name>-up`, stop it with `task <name>-down`.

## How a stack works

- **Tailscale sidecar.** Most stacks have a `tailscale` container, and the app shares its network. It serves the app over
  HTTPS at `https://<name>.<tailnet>.ts.net`, as described in `services/<name>/config/serve.json`. Only your own Tailscale
  network can reach it. Its identity is kept in `$CONFIG/ts/state/<name>`.
- **Published ports.** `servarr`, `transmission`, `file-gator`, `cloudbeaver`, `freshrss`, `tududi` and `speedtest-tracker`
  have no sidecar. Anyone on your local
  network can reach them, so give each one a password.
- **Guard.** Apps whose upgrades are hard to undo have a `guard` container that checks and backs up their data before a new
  version starts ([upgrades.md](upgrades.md)). It shows as "Exited (0)" afterwards, which is normal.
- **Optional apps.** `cloudflared`, `freshrss`, `tududi`, `speedtest-tracker`, `ntfy` and `uptime-kuma` only run if you list them in
  [`STACKS`](setup.md#optional).
- **Apps that call each other.** From an app behind a sidecar, reach the published ones with the server's address
  (`http://<server>:8989`), and the others with their Tailscale address.

## Addresses

| Stack | Address | Guard |
|---|---|---|
| `cloudbeaver` | `http://<server>:8978` | yes |
| `cloudflared` | none, it gives addresses to other apps | no |
| `embeddings` | `https://embeddings.<tailnet>.ts.net` | no |
| `file-gator` | `http://<server>:8080` | no |
| `freshrss` | `http://<server>:3003` | yes |
| `grimmory` | `https://grimmory.<tailnet>.ts.net` | yes |
| `home-assistant` | `https://home-assistant.<tailnet>.ts.net` | yes |
| `homepage` | `https://homepage.<tailnet>.ts.net` | no |
| `jellyfin` | `https://jellyfin.<tailnet>.ts.net` | yes |
| `jellyseerr` | `https://jellyseerr.<tailnet>.ts.net` | yes |
| `komodo` | `https://komodo.<tailnet>.ts.net` | no |
| `mealie` | `https://mealie.<tailnet>.ts.net` | yes |
| `n8n` | `https://n8n.<tailnet>.ts.net` | yes |
| `ntfy` | `https://ntfy.<tailnet>.ts.net` | yes |
| `pihole` | `https://pihole.<tailnet>.ts.net/admin/` | no |
| `prowlarr` | `https://prowlarr.<tailnet>.ts.net` | yes |
| `qdrant` | `https://qdrant.<tailnet>.ts.net` | yes |
| `servarr` | `http://<server>:` + the ports [below](#servarr) | yes, except Jackett and FlareSolverr |
| `shelfmark` | `https://shelfmark.<tailnet>.ts.net` | no |
| `speedtest-tracker` | `http://<server>:8090` | yes |
| `stirling` | `https://stirling.<tailnet>.ts.net` | yes |
| `transmission` | `http://<server>:9091` | no |
| `tududi` | `http://<server>:3002` | yes |
| `uptime-kuma` | `https://uptime-kuma.<tailnet>.ts.net` | yes |
| `vaultwarden` | `https://vaultwarden.<tailnet>.ts.net` | yes |

## Media

### jellyfin

Plays your films and series. [Documentation](https://jellyfin.org/docs/)

- **Data:** `$CONFIG/jellyfin`. Reads `movies`, `tv`, `movies-anime` and `tv-anime` from `$DATA`.
- **First start:** create the admin account, then add a library for each of `/movies`, `/tv`, `/movies-anime` and `/tv-anime`.
- **Good to know:** the two `JELLYFIN_FFmpeg__` settings make it analyse more of each file, so it finds all the tracks.
  With an NVIDIA graphics card, `task convert-media` makes the library smaller ([monitoring.md](monitoring.md#smaller-videos)).

### jellyseerr

Seerr (formerly Jellyseerr): request films and series, which it sends to Radarr and Sonarr.
[Documentation](https://docs.seerr.dev/)

- **Data:** `$CONFIG/jellyseerr`.
- **First start:** log in with Jellyfin, then add Sonarr and Radarr with the server's address and their API keys.

### servarr

Finds, downloads and sorts films and series. All in one stack, on the host's ports:

| App | Port | What it does | Data in `$CONFIG` |
|---|---|---|---|
| Sonarr | 8989 | Series, in `$DATA/tv` | `sonarr` |
| Sonarr (anime) | 9989 | Anime series, in `$DATA/tv-anime` | `sonarr-anime` |
| Radarr | 7878 | Films, in `$DATA/movies` | `radarr` |
| Radarr (anime) | 8878 | Anime films, in `$DATA/movies-anime` | `radarr-anime` |
| Prowlarr | 9696 | Manages the torrent sites for the others | `prowlarr` |
| Jackett | 9117 | Alternative to Prowlarr | `jackett` |
| FlareSolverr | 8191 | Gets past Cloudflare checks on torrent sites | none |
| Bazarr | 6767 | Subtitles for `$DATA/movies` and `$DATA/tv` | `bazarr` |

[Documentation of the \*arr apps](https://wiki.servarr.com/) and of [Bazarr](https://wiki.bazarr.media/)

- **First start:** set a login in each app. Add Transmission as download client in Sonarr and Radarr (server's address,
  port 9091). Add your sites in Prowlarr, then Sonarr and Radarr under its applications. In Prowlarr, add FlareSolverr as
  a proxy for the sites that need it. Connect Bazarr to one Sonarr and one Radarr.
- **Good to know:** downloads are at `/downloads` in both Transmission and these apps, so no path mapping is needed.
- **Permissions:** `PUID` and `PGID` aren't set here, so these apps write files as user 911. The media and download
  directories must be writable by that user.
- **Prowlarr elsewhere:** with `PROWLARR_STACK=prowlarr`, it runs as the [`prowlarr`](#prowlarr) stack instead.

### prowlarr

The same Prowlarr, with the same data in `$CONFIG/prowlarr`, but behind Tailscale instead of on port 9696. Only used with
`PROWLARR_STACK=prowlarr`. When changing that setting on a running server, first run `task servarr-down`, then change it,
then run `task servarr-up` and `task prowlarr-up`.

### transmission

Downloads torrents, only through the VPN. [Transmission](https://transmissionbt.com/) uses the network of
[Gluetun](https://github.com/qdm12/gluetun-wiki), so it has no connection when the VPN is down.

- **Data:** `$CONFIG/transmission` and `$CONFIG/gluetun`. Downloads go to `$DOWNLOADS`.
- **Settings:** the `GLUETUN_` ones ([setup.md](setup.md#for-some-apps)).
- **Ports:** 9091 (web page) and 51413 (torrents). 8888 and 8388 are for Gluetun's proxies, which are off by default.
- **Good to know:** `task clean-torrents` removes the public torrents and the private ones older than 6 months, with their
  files ([monitoring.md](monitoring.md#old-torrents)).

## Books

### grimmory

Library and reader for ebooks and comics. [Documentation](https://github.com/grimmory-tools/grimmory)

- **Data:** `$CONFIG/grimmory`, and its MariaDB database in `$CONFIG/grimmory-mariadb`. Books are in `$DATA/books`.
- **First start:** create the admin account and a library for `/books`. Anything put in `$DATA/bookdrop` is offered for import.
- **Good to know:** the database has a fixed address (`10.250.0.10`), because Docker's names don't resolve behind the
  sidecar. If `10.250.0.0/24` is already used on your network, change both in the Compose file.

### shelfmark

Searches for books and downloads them. [Documentation](https://github.com/calibrain/shelfmark)

- **Data:** `$CONFIG/shelfmark`. Finished books go to `$DATA/bookdrop`, where Grimmory picks them up.
- **First start:** add Prowlarr and Transmission as sources, with the server's address.

## Home

### home-assistant

Home automation. [Documentation](https://www.home-assistant.io/docs/)

- **Data:** `$CONFIG/home-assistant`.
- **First start:** create the account, then add your devices.
- **Good to know:** `configuration.yaml` comes from `config/home-assistant/` and is overwritten by `task setup-config`. It
  trusts the sidecar as a proxy, without which the HTTPS address doesn't work. The container isn't on the host's network, so
  devices that rely on automatic discovery may have to be added by address.

### mealie

Recipes, meal plans and shopping lists. [Documentation](https://docs.mealie.io/)

- **Data:** `$CONFIG/mealie`.
- **First start:** log in with the default account from Mealie's documentation and change its password. Nobody can sign up
  alone (`ALLOW_SIGNUP` is off): invite people from the app.
- **French recipes:** `task mealie-ingredients` splits ingredients into quantity, unit and food, and sorts them by supermarket
  aisle. Its commands and messages are in French. It needs `MEALIE_KEY` ([setup.md](setup.md#settings-in-homepageenv)), from
  an administrator of the group.
  ```sh
  task mealie-ingredients -- rayons                      # first: create the aisles. Replaces Mealie's English labels.
  task mealie-ingredients -- decouper --tout --essai     # show what would change in every recipe
  task mealie-ingredients -- decouper --tout             # do it
  task mealie-ingredients -- --install                   # do it every night at 03:00 for new recipes
  ```
  Each recipe is saved in `$CONFIG/mealie/backups/ingredients/` before it's changed. `restaurer` puts them back, and
  `pluriels` fixes plurals: see the top of `services/mealie/scripts/mealie_ingredients.py`.

### homepage

Dashboard with all the apps. [Documentation](https://gethomepage.dev/)

- **Data:** `$CONFIG/homepage`, generated from `config/homepage/` and `.homepage.env` by `task setup-config`. Images are in
  `$CONFIG/images`.
- **Your own design:** put your files in `../dockarr-env/homepage/`, the [private settings repo](secrets.md) (a plain
  directory works too). They are used instead of the ones with the same name in `config/homepage/`, and others such as
  `custom.css` are added or used instead. A `services.yaml` there replaces all the tiles: you then get new ones by copying them yourself.
  - Use the names from `.homepage.env.example` for keys and passwords, for example `key: SONARR_KEY`. Never write the values
    in these files.
  - End a tile's first line with `# stack <name>` to hide it when that app isn't in `STACKS`.
  - What you put in `homepage/images/` goes to `$CONFIG/images`, including web pages for an `iframe` widget: its address is
    `/images/<file>`. Run `docker restart homepage` after adding one.
  - Your media disk is at `/data`, for a `resources` widget with `disk: /data`.

  Then run `task setup-config`, and `docker restart homepage`. Removing one of your files there doesn't remove it from `$CONFIG`.
- **Background:** put a picture in `homepage/images/` of the private settings repo, or straight in `$CONFIG/images`, and set
  `IMAGE_PATH` to `/images/<file>`. A WebP of 1 or 2 MB loads much faster than a large PNG. `custom.css` puts dark panels behind
  the text, so any picture works. `opacity` in `settings.yaml` makes the picture darker or lighter, and `--picture-blur` in
  `custom.css` softer or sharper.
- **Good to know:** it only shows the apps in `STACKS`, and the free space of the media disk if `DATA` is set. It can read the Docker socket, which gives it wide access to the
  server: don't expose it outside Tailscale.

### freshrss

RSS reader: follows news sites and blogs. [Documentation](https://freshrss.github.io/FreshRSS/en/). Optional: add it to `STACKS`.

- **Data:** `$CONFIG/freshrss`.
- **First start:** open it and follow the setup page, with the SQLite database. Do it before putting it on the internet:
  until then, anyone who opens the page can create the administrator.
- **Good to know:** feeds are refreshed twice an hour. The Homepage widget needs API access turned on in FreshRSS's
  authentication settings, and an API password in your profile.

### tududi

Tasks, projects and notes. [Documentation](https://docs.tududi.com/). Optional: add it to `STACKS`.

- **Data:** `$CONFIG/tududi`.
- **Settings:** the `TUDUDI_` ones ([setup.md](setup.md#for-some-apps)). The email and password create the first account.
  Changing them later doesn't change its password.
- **Good to know:** this repo stays on version 1. Version 2 needs a PostgreSQL database, and your data has to be
  [exported and imported by hand](https://github.com/chrisvel/tududi/blob/main/docs/30-moving-to-postgres.md).

## Tools

### stirling

Stirling-PDF: merges, splits, converts and edits PDF files. [Documentation](https://docs.stirlingpdf.com/)

- **Data:** `$CONFIG/stirling` (settings only).
- **Good to know:** it has no login (`DOCKER_ENABLE_SECURITY` is off).

### file-gator

FileGator: web file manager for `$DOWNLOADS`. [Documentation](https://docs.filegator.io/)

- **Data:** `$CONFIG/file-gator`, with the accounts in `users.json`.
- **First start:** log in as `admin` with `FILEGATOR_PASSWORD` ([setup.md](setup.md#for-some-apps)). `task show -- FILEGATOR_PASSWORD`
  prints it.
- **Good to know:** change that password in the app. The setting only replaces the public default one, at the first start.
  Uploads are refused when less than 10% of the disk is free: Admin → Files → Minimum free space changes that.

### speedtest-tracker

Measures your internet speed regularly and keeps the history. [Documentation](https://docs.speedtest-tracker.dev/).
Optional: add it to `STACKS`.

- **Data:** `$CONFIG/speedtest-tracker`.
- **Settings:** the `SPEEDTEST_` ones ([setup.md](setup.md#for-some-apps)).
- **Good to know:** each test uses a lot of data, so think about `SPEEDTEST_SCHEDULE` on a limited connection.

### n8n

Automates tasks between apps. [Documentation](https://docs.n8n.io/)

- **Data:** `$CONFIG/n8n`. The `config` file in it has the key that encrypts your saved credentials: without it they're lost.
- **First start:** create the owner account.
- **Time zone:** workflows that don't set their own use `TZ`.
- **Converting audio or video:** set `N8N_FFMPEG=true` to get ffmpeg, the Execute Command node and a work folder,
  `/home/node/.n8n-files/audio`. Anyone who can edit your workflows can then run commands in n8n's container, where your
  saved credentials are. Run `task n8n-down` before changing this setting, then `task n8n-up`.

### cloudbeaver

Database manager in the browser. [Documentation](https://dbeaver.com/docs/cloudbeaver/)

- **Data:** `$CONFIG/cloudbeaver`.
- **First start:** create the administrator in the setup page, before anyone else on your network does.
- **Good to know:** all of `$CONFIG` is available at `/db`, to open the apps' SQLite databases. Its administrators can
  therefore read and change every app's data.

### vaultwarden

Password manager that works with the Bitwarden apps. [Documentation](https://github.com/dani-garcia/vaultwarden/wiki)

- **Data:** `$CONFIG/vaultwarden`.
- **First start:** create your account, and set the server address in the Bitwarden apps.
- **Good to know:** anyone on your tailnet can create an account. Set `SIGNUPS_ALLOWED` to `"false"` in the Compose file
  once everyone has one.

## Network

### cloudflared

Puts apps on the internet through a [Cloudflare Tunnel](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/),
without opening a port on your router. You need a domain managed by Cloudflare. Optional: add it to `STACKS`.

- **Data:** none. The addresses are set in Cloudflare's dashboard.
- **First start:** create a tunnel in Cloudflare's dashboard and put its token in `CLOUDFLARED_TOKEN`. Then add a public
  hostname for each app, with the server's address and the app's port as the service, for example `http://<server>:3003`.
- **Good to know:** anyone on the internet can reach an app you add, so only add those with a login, and keep them up to
  date. Cloudflare Access can ask for another login first. Never add Homepage, CloudBeaver, Transmission or FileGator. For
  your own devices, Tailscale is safer.

### pihole

Blocks ads by answering DNS requests. [Documentation](https://docs.pi-hole.net/)

- **Data:** `$CONFIG/etc-pihole` and `$CONFIG/etc-dnsmasq.d`.
- **First start:** set a password with `docker exec -it pihole pihole setpassword`. Then add its Tailscale address as a
  nameserver in Tailscale's DNS page.
- **Good to know:** it only answers on Tailscale, not on your local network. It starts first, because the other sidecars may
  use it as DNS. It waits for its own sidecar to *start*, not to be *healthy*: Tailscale reports unhealthy while its DNS
  server is down, so waiting would block both.

## AI

### qdrant

Vector database, for searching text by meaning. [Documentation](https://qdrant.tech/documentation/)

- **Data:** `$CONFIG/qdrant`.
- **Settings:** `QDRANT_API_KEY`, needed for every request. The web interface is at `/dashboard`.

### embeddings

Turns text into vectors for Qdrant, with the small `BAAI/bge-small-en-v1.5` model on the processor.
[Documentation](https://huggingface.co/docs/text-embeddings-inference)

- **Data:** `$CONFIG/embeddings` (the downloaded model).
- **Good to know:** it has no web page and no login. Changing the model means rebuilding what's stored in Qdrant.

## Monitoring

### ntfy

Sends alerts to your phone. [Documentation](https://docs.ntfy.sh). Optional: add it to `STACKS`. What sends alerts to it is
in [monitoring.md](monitoring.md).

- **Data:** `$CONFIG/ntfy`.
- **Settings:** before the first start, set `NTFY_TOKEN` and `NTFY_PASSWORD_HASH` ([setup.md](setup.md#for-some-apps)):
  ```sh
  echo "tk_$(openssl rand -hex 15 | cut -c1-29)"                                        # NTFY_TOKEN
  docker run --rm -it binwiederhier/ntfy:v2.38.4 user hash                              # NTFY_PASSWORD_HASH, from a password you choose
  ```
  Nobody can read or send anything without that account or token. Changing them only takes `task ntfy-up`.
- **On your phone:** install the ntfy app, add your server `https://ntfy.<tailnet>.ts.net` with the user `admin` and your
  password, then subscribe to the topic `dockarr`. The phone has to be on your Tailscale network.
- **Good to know:** on iPhones, ntfy.sh wakes the app up when an alert arrives. It only gets a message ID and a hash of the
  topic, never the message. `NTFY_UPSTREAM=` (empty) turns that off, and iPhones then only see alerts when the app is open.
  The scripts on the server reach ntfy at `http://127.0.0.1:2586`.

### uptime-kuma

Checks that the apps answer, and sends an alert when one doesn't. [Documentation](https://github.com/louislam/uptime-kuma/wiki).
Optional: add it to `STACKS`.

- **Data:** `$CONFIG/uptime-kuma`.
- **First start:** open it straight away and create the account. Until then, anyone on your Tailscale network can.
- **Alerts:** in Settings, Notifications, add an ntfy one: server `http://ntfy`, topic `dockarr`, access token `NTFY_TOKEN`
  (`task show -- NTFY_TOKEN`). Tick "Default enabled" so new checks use it.
- **Status page:** create one with the slug `dockarr` and add your checks to it. The Homepage tile then shows how many apps are
  up and down. The page itself is at `https://uptime-kuma.<tailnet>.ts.net/status/dockarr`, on your Tailscale network only.
- **Scheduled jobs:** push checks tell you when the backup, the disk check or the cleanup stops running
  ([monitoring.md](monitoring.md#jobs-that-stop-running)). The jobs reach it at `http://127.0.0.1:3001`.
- **Checks:** add one per app in its web page, with the same addresses Homepage uses: the Tailscale ones, such as
  `https://jellyfin.<tailnet>.ts.net`, or `http://<server>:<port>`. They are kept in its database, not in this repo.

## Optional

### komodo

Deploys the other stacks from git. It isn't part of `task start`. See [komodo.md](komodo.md).

- **Data:** `$CONFIG/komodo`: its MongoDB database, and the key that encrypts the secrets in it.
