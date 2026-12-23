#!/bin/bash
# Tailscale from its own repo: Fedora's package can lag behind upstream
# security fixes. bronk-server gets it from the same repo through ucore.
# The repo file is in system_files/desktop/ and stays disabled on the image.

set -ouex pipefail

# --repo limits dnf5 to Tailscale's repo, so this can't change Fedora packages
dnf5 install -y --repo=tailscale-stable tailscale
