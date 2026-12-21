#!/bin/bash
# Systemd units to enable on the desktop image only. 91-checks.sh checks each
# one is enabled.

set -ouex pipefail

# Installs the Flatpak apps in /usr/share/flatpak/preinstall.d at boot (IVA-43)
systemctl enable bronk-flatpak-preinstall.service
