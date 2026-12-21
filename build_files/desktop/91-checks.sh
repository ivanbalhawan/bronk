#!/bin/bash
# Smoke checks for the desktop steps (IVA-23). Shared checks are in
# shared/90-checks.sh.

set -ouex pipefail

kanata --version
systemd-sysusers --dry-run /usr/lib/sysusers.d/bronk-groups.conf
# Device rules for kanata and the ZSA keyboard (IVA-48). Their groups only exist
# after sysusers runs at boot, so look names up late (as udevd does when it has to).
# Then the input group kanata needs.
udevadm verify --resolve-names=late /usr/lib/udev/rules.d/50-zsa.rules /usr/lib/udev/rules.d/99-kanata.rules
grep -q '^input:' /etc/group
grep -q '^input:' /etc/gshadow
systemctl is-enabled bronk-flatpak-preinstall.service
ls /usr/share/flatpak/preinstall.d/*.preinstall
if rpm -q firefox; then echo "ERROR: firefox package still installed" >&2; exit 1; fi
