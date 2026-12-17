# Encrypted secrets (optional)

Instead of `.env` and `.homepage.env`, the settings can be in a separate **private** repo, cloned next to this one:

```
../dockarr-env/config.env    plain settings
../dockarr-env/secrets.env   secrets, encrypted with SOPS
../dockarr-env/.sops.yaml    the public keys that can decrypt them, one per machine
../dockarr-env/homepage/     optional, your own Homepage design (see services.md)
```

`bin/with-env` uses it as soon as `secrets.env` exists there, and then ignores `.env` and `.homepage.env`. Secrets are
only decrypted in memory. To keep the repo elsewhere, set `DOCKARR_ENV` to its path.

## Creating it

On your computer:

1. Run `task tools`, then create a key for each machine. A third one, kept offline, lets you recover if you lose the others.
   ```sh
   age-keygen -o pc.txt; age-keygen -o server.txt; age-keygen -o recovery.txt
   ```
2. Create a private git repo, and in it `.sops.yaml` with the three public keys. The names after `#` are used by `task roll-key`.
   ```yaml
   creation_rules:
     - path_regex: secrets\.env$
       key_groups:
         - age:
             - age1... # pc
             - age1... # server
             - age1... # recovery
   ```
3. Put the plain settings in `config.env` and the secrets in `secrets.env`, with the same names as in `.env.example` and
   `.homepage.env.example`. Encrypt the second one **before** committing:
   ```sh
   sops encrypt --in-place secrets.env
   ```
4. On each machine, put its private key in `~/.config/sops/age/keys.txt` (`chmod 600`) and clone the repo next to dockarr.
   The server only needs read access, with a deploy key.
5. Check it: `bin/with-env true` prints nothing if it works.

## Using it

```sh
task secrets               # edit the secrets, then commit and push in ../dockarr-env
task show                  # list the names of the settings and passwords
task show -- <NAME>        # print one of them
task roll-key -- server    # replace the key of one machine, step by step
```

After changing a value, pull the repo on the server and run `task <name>-up` for the apps that use it, or Deploy in Komodo.

If a key leaks, replacing it isn't enough: also change the secrets themselves, since old versions in git can still be read
with it.
