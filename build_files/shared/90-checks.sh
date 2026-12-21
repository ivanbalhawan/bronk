#!/bin/bash
# Smoke checks for the shared steps: fail the build if an installed tool
# doesn't run, or a file or service the earlier scripts set up is missing
# (IVA-23). Desktop-only checks are in desktop/91-checks.sh.

set -ouex pipefail

# Keep in sync with the dnf5 install list in 30-packages.sh: "<package> <command to run>"
# Except glab: it creates $HOME/.config on every start, even for --version, and
# /root (a symlink to /var/roothome) points nowhere until boot, so it can't run here.
# The build has no terminal; TERM is set because some tools need one even for --version.
while read -r pkg cmd; do
    if ! out=$(TERM=xterm-256color bash -c "$cmd" </dev/null 2>&1); then
        set +x
        echo "ERROR: ${pkg}: '${cmd}' failed:" >&2
        echo "$out" >&2
        exit 1
    fi
done <<'CHECKS'
bat      bat --version
btop     btop --version
eza      eza --version
fastfetch fastfetch --version
fd-find  fd --version
fzf      fzf --version
gh       gh --version
neovim   nvim --version
pipx     pipx --version
ripgrep  rg --version
tailscale tailscale version
tldr     tldr --version
uv       uv --version
zoxide   zoxide --version
CHECKS
grep -qxF '  ghcr.io/ivanbalhawan/bronk:' /etc/containers/registries.d/bronk.yaml
systemctl is-enabled podman.socket
systemctl is-enabled tailscaled.service
