# shellcheck shell=sh
# https://docs.n8n.io/2-0-breaking-changes/ and the n8n@3.0.0 release notes
check() {
  if [ "$(major "$OLD")" -lt 2 ] && [ "$(major "$NEW")" -ge 3 ]; then
    die "n8n must go through 2.x first. Deploy n8nio/n8n:2.49.1, fix what its v3 migration report flags, then deploy $NEW."
  fi
  if [ "$(major "$OLD")" -lt 2 ]; then
    warn "2.0 disables Execute Command nodes, env access in nodes and Python (Pyodide) code by default."
  fi
  [ -f /data/config ] || warn "no encryption key file in the data directory. Make sure N8N_ENCRYPTION_KEY is saved somewhere."
}
