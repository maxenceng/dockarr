# shellcheck shell=sh
check() {
  [ -f /data/config ] || warn "no encryption key file in the data directory. Make sure N8N_ENCRYPTION_KEY is saved somewhere."
}
