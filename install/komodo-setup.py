#!/usr/bin/env python3
"""Configures Komodo through its API. Run it through bin/with-env.

  komodo-setup.py onboarding-key   print a key that lets the agent on this host register (valid 1 hour)
  komodo-setup.py setup            create or update the repo and the sync, then the stacks: those in STACKS, or the default ones
  komodo-setup.py homepage-key     print read-only API credentials for the Homepage widget
"""
import base64
import json
import os
import pathlib
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request

URL = "http://127.0.0.1:9120"
ROOT = pathlib.Path(__file__).resolve().parent.parent


def post(path, body, token=None):
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = f"Bearer {token}"
    request = urllib.request.Request(URL + path, json.dumps(body).encode(), headers)
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        sys.exit(f"Komodo refused {path}: {error.code} {error.read().decode()[:500]}")
    except OSError as error:
        sys.exit(f"Komodo is not reachable at {URL} ({error}). Start it with: task komodo-up")


def login():
    response = post("/auth/login/LoginLocalUser",
                    {"username": "admin", "password": os.environ["KOMODO_ADMIN_PASSWORD"]})
    token = response.get("jwt") or response.get("data", {}).get("jwt")
    return token or sys.exit("Komodo asks for a second factor: finish this setup in its web interface.")


def wait(token, update):
    update_id = update["_id"]["$oid"]
    for _ in range(120):
        update = post("/read/GetUpdate", {"id": update_id}, token)
        if update["status"] == "Complete":
            break
        time.sleep(1)
    if not update["success"]:
        logs = "\n".join(f"[{log['stage']}] {log['stderr'] or log['stdout']}" for log in update["logs"])
        sys.exit(f"{update['operation']} failed:\n{logs}")


def create_or_update(token, kind, name, config):
    existing = [item for item in post(f"/read/List{kind}s", {}, token) if item["name"] == name]
    if existing:
        post(f"/write/Update{kind}", {"id": existing[0]["id"], "config": config}, token)
    else:
        post(f"/write/Create{kind}", {"name": name, "config": config}, token)
    print(f"{kind} {name}: {'updated' if existing else 'created'}")


def stack_names(*args):
    result = subprocess.run([str(ROOT / "bin/stacks"), *args], stdout=subprocess.PIPE, text=True)
    return result.stdout.split() if result.returncode == 0 else sys.exit(result.returncode)


def definitions(wanted):
    """The files Komodo reads. Without STACKS it is the whole directory, so default stacks added later are deployed too.
    The optional stacks have their file in services/<name>/ instead."""
    optional = [name for name in wanted if (ROOT / f"services/{name}/komodo.toml").exists()]
    paths = ["komodo"]
    if os.environ.get("STACKS", "").strip(" ,\t"):
        paths = ["komodo/procedures.toml"] + [f"komodo/stacks/{name}.toml" for name in wanted if name not in optional]
    return paths + [f"services/{name}/komodo.toml" for name in optional]


def unwanted_stacks(token, wanted):
    """Stacks of this repo that Komodo has but shouldn't deploy. Deleting one also removes its containers, so this stops
    if it has any: that has to be asked for, with `task <name>-down`."""
    ours = {path.parent.name for path in ROOT.glob("services/*/docker-compose.yml")}
    unwanted = [stack for stack in post("/read/ListStacks", {}, token)
                if stack["name"] in ours and stack["name"] not in wanted]
    deployed = stack_names("--deployed") if unwanted else []
    active = sorted(stack["name"] for stack in unwanted if stack["name"] in deployed)
    if active:
        sys.exit("Nothing was changed. These apps still have containers, but this server's settings leave them out: "
                 f"{', '.join(active)}.\nAdd them to STACKS, or remove their containers (the data stays): "
                 + " && ".join(f"task {name}-down" for name in active))
    return unwanted


def setup(token):
    def git(*args):
        return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True).strip()
    repo = re.search(r"github\.com[:/](.+?)(?:\.git)?$", git("remote", "get-url", "origin")).group(1)
    branch = git("branch", "--show-current")

    servers = [item for item in post("/read/ListServers", {}, token) if item["name"] == "local"]
    if not servers:
        sys.exit("The agent has not registered yet. Run: task komodo-agent")
    wanted = stack_names()
    unwanted = unwanted_stacks(token, wanted)
    create_or_update(token, "Repo", "dockarr", {
        "server_id": servers[0]["id"], "repo": repo, "branch": branch, "path": str(ROOT),
        "on_pull": {"path": "", "command": "bin/pull-env"}})
    create_or_update(token, "ResourceSync", "dockarr", {
        "repo": repo, "branch": branch, "resource_path": definitions(wanted)})
    for stack in unwanted:
        post("/write/DeleteStack", {"id": stack["id"]}, token)
        print(f"Stack {stack['name']}: removed")
    alerter(token, wanted)
    wait(token, post("/execute/RunSync", {"sync": "dockarr"}, token))
    stacks = post("/read/ListStacks", {}, token)
    print(f"{len(stacks)} stacks: {', '.join(sorted(stack['name'] for stack in stacks))}")


def alerter(token, wanted):
    """Sends Komodo's alerts to ntfy, when this server runs it. Only the ones worth acting on."""
    if "ntfy" not in wanted or not os.environ.get("NTFY_TOKEN"):
        return
    # Komodo's ntfy alerter has no token setting, but ntfy also takes it in the address.
    auth = base64.urlsafe_b64encode(f"Bearer {os.environ['NTFY_TOKEN']}".encode()).decode().rstrip("=")
    create_or_update(token, "Alerter", "ntfy", {
        "enabled": True,
        "endpoint": {"type": "Ntfy", "params": {"url": f"http://ntfy/dockarr?auth={auth}"}},
        "alert_types": ["Test", "ServerUnreachable", "ServerDockerUnavailable", "StackUnhealthy", "ProcedureFailed"]})


def homepage_key(token):
    users = [user for user in post("/read/ListUsers", {}, token) if user["username"] == "homepage"]
    user = users[0] if users else post(
        "/write/CreateServiceUser", {"username": "homepage", "description": "Homepage widget, read only"}, token)
    user_id = user["_id"]["$oid"]
    for resource in ("Server", "Stack"):
        post("/write/UpdatePermissionOnResourceType", {
            "user_target": {"type": "User", "id": user_id}, "resource_type": resource, "permission": "Read"}, token)
    key = post("/write/CreateApiKeyForServiceUser", {"user_id": user_id, "name": "homepage"}, token)
    print(f"KOMODO_KEY={key['key']}\nKOMODO_SECRET={key['secret']}")


def main():
    command = sys.argv[1] if len(sys.argv) == 2 else ""
    if command not in ("onboarding-key", "setup", "homepage-key"):
        sys.exit(__doc__)
    token = login()
    if command == "onboarding-key":
        key = post("/write/CreateOnboardingKey",
                   {"name": "local", "expires": int(time.time() + 3600) * 1000}, token)
        print(key["private_key"])
    elif command == "setup":
        setup(token)
    else:
        homepage_key(token)


if __name__ == "__main__":
    main()
