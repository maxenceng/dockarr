# Contributing

Want another app in dockarr, or a fix? There are two ways:

- **Open a pull request** with the app, by following this page.
- **[Open an issue](https://github.com/maxenceng/dockarr/issues/new)** if you'd rather only suggest it: which app, a link to
  it, and what you'd use it for.

## Before you start

- **This repo is public.** Never put in a password, key, email address, domain name, IP address or server name, not even in
  the description or a screenshot. Settings only get a name here, such as `${TUDUDI_USER_EMAIL}`. The values stay in your
  `.env` or your [private settings repo](docs/secrets.md).
- **New apps are optional**: they only run on servers that list them in `STACKS`. An app that runs for everyone is something to
  agree on first, in an issue.
- **License.** What you contribute is shared under this repo's [MIT license](LICENSE). If your Compose file started from another
  project's, name it on the first line and add it to [NOTICE.md](NOTICE.md).
- **One app per pull request.** It's easier to check, and one can be merged without waiting for the other.
- Choose apps that are still maintained and have a Docker image with version numbers, if possible the official one.

## Making a pull request

1. [Fork the repo](https://github.com/maxenceng/dockarr/fork), then clone your fork on your computer. Don't work in the folder
   your server runs from: Komodo discards changes made there.
   ```sh
   git clone git@github.com:<you>/dockarr.git dockarr-dev && cd dockarr-dev
   git switch -c add-<name>
   ```
2. Make the change. For an app, see [below](#adding-an-app).
3. Run the tests. They need Docker and [Task](https://taskfile.dev/installation/), and don't touch your running apps.
   ```sh
   task test
   ```
4. Check what you're about to publish with `git diff`, then push:
   ```sh
   git add -A && git commit -m "Add <name>"
   git push -u origin add-<name>
   ```
5. Open the link that git prints, and fill in the description. Leave "Allow edits by maintainers" ticked, so small fixes can be
   made for you.

GitHub then runs the same tests. If one fails, its log says what is missing: push a fix to the same branch.

To start another change later, update your fork first (**Sync fork** on GitHub), then make a new branch from `master`.

If you use Claude Code, open it in this folder: it reads the rules in `CLAUDE.md`. You can ask it to "add <name> by
following CONTRIBUTING.md". Read the result before you push it.

## Adding an app

`<name>` is lowercase, with dashes if needed, and is the same everywhere.

1. **Create `services/<name>/docker-compose.yml`** from an app that is reached the same way:

   | Your app is opened | Start from | Also needed |
   |---|---|---|
   | at its own Tailscale address, `https://<name>.<tailnet>.ts.net` | `services/mealie` | `services/<name>/config/serve.json`, with the app's port |
   | at a port of the server, `http://<server>:<port>` | `services/freshrss` | a port that isn't in the [address table](docs/services.md#addresses) |

   - Pin the image to an exact version, such as `1.31.0`. Never `latest`.
   - Keep the app's data in `${CONFIG}/<name>`, so it's in the nightly backups.
   - Write required settings as `${NAME:?NAME is not set (see .env)}`, and optional ones as `${NAME:-default}`.
2. **Keep the `guard` service** if the app has data, and change its names and folder. It backs up the data before each upgrade.
   Without data, remove it and the `depends_on` entry.
3. **Create `services/<name>/komodo.toml`** from `services/freshrss/komodo.toml`, and change the name everywhere in it. This file
   makes the app optional. Remove `ignore_services` if there is no guard. With a Tailscale address, add the `config_files` of
   `komodo/stacks/mealie.toml`.
4. **Add the image to `upgrades/reviewed.txt`.** The top of that file explains the columns.
5. **If it has settings**, add their names to `.env.example`, without a value, and describe them in
   [setup.md](docs/setup.md#for-some-apps). Give the required ones a fake value at the top of `tests/guard.sh`, next to the others.
6. **Document it in [services.md](docs/services.md):** a `### <name>` section with its data, its settings and its first start,
   and a line in the address table.
7. **For a Homepage tile**, add it to `config/homepage/services.yaml` with `# stack <name>` at the end of its first line. Its
   address, named `<NAME>_HREF`, and its keys go in `.homepage.env.example` and [setup.md](docs/setup.md#settings-in-homepageenv).
8. **Add it to `CHANGELOG.md`**, under `## Unreleased` at the top (create that heading if it isn't there), and to the table in
   `README.md`.

[FreshRSS](services/freshrss/docker-compose.yml) is a good example of a finished one.

### Trying it

`task test` checks the files, but doesn't start the app. Do that too, on a computer or server where it isn't running yet. In
`dockarr-dev`, fill in a `.env` with `TZ`, a test folder as `CONFIG`, and the app's settings. Then:

```sh
export DOCKARR_ENV=/none    # use that .env, even if your real settings repo is next to this folder
task <name>-up
docker ps          # it should say "healthy", or keep running if it has no health check
task <name>-down
```

An app with a Tailscale address also needs `TS_AUTHKEY`, and appears in your tailnet while you try it.

## What happens next

The change is reviewed: what the app can access, how it's reached, and whether its data is safe during upgrades. Expect
questions or small edits. The version number is chosen when it's merged, and its
[report](docs/releases.md) written, so leave `## Unreleased` as it is.

Once merged, the app is available to everyone, but it only starts on your server after you:

1. update dockarr (Komodo does it by itself if it follows this repo; with a fork, sync it first);
2. add the app to `STACKS`, and its settings to your own;
3. run `task <name>-up`, or `task komodo-setup` if you use Komodo.
