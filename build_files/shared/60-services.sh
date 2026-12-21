#!/bin/bash
# Systemd units to enable on both images. 90-checks.sh checks each one is
# enabled. Desktop-only units are in desktop/65-services.sh.

set -ouex pipefail

systemctl enable podman.socket
# Tailscale daemon (IVA-46). Each machine logs in by hand after install with
# `sudo tailscale up`; never bake an auth key into the image. Node state lives
# in /var/lib/tailscale, so it survives image updates.
systemctl enable tailscaled.service
