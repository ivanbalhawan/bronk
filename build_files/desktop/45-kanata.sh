#!/bin/bash
# kanata keyboard remapper binary (IVA-71).
# The binary and the input group here; the udev rule is in
# system_files/desktop/usr/lib/udev/rules.d/99-kanata.rules and the uinput group in
# system_files/desktop/usr/lib/sysusers.d/bronk-groups.conf (IVA-48).
# The config and user service come from the dotfiles.

set -ouex pipefail

# Renovate bumps this (customManagers in .github/renovate.json5).
# renovate: datasource=github-releases depName=jtroo/kanata
KANATA_VERSION="v1.12.0"

release="https://github.com/jtroo/kanata/releases/download/${KANATA_VERSION}"
work=$(mktemp -d)

# Checksums come from the same release, as for the Nerd Fonts (40-fonts.sh).
curl -fsSL --retry 3 -o "$work/sha256sums" "${release}/sha256sums"
curl -fsSL --retry 3 -o "$work/linux-binaries-x64.zip" "${release}/linux-binaries-x64.zip"
(cd "$work" && grep -E '^[0-9a-f]{64}  linux-binaries-x64\.zip$' sha256sums | sha256sum -c -)

# The plain build, not kanata_linux_cmd_allowed_x64: the keymap doesn't use cmd actions,
# and the plain build can't run shell commands from a config.
unzip -q -d "$work" "$work/linux-binaries-x64.zip" kanata_linux_x64
install -m755 "$work/kanata_linux_x64" /usr/bin/kanata
rm -rf "$work"

kanata --version

# kanata reads the keyboard from /dev/input/event*, so the user needs the input group.
# Fedora Atomic keeps input in /usr/lib/group only, and `usermod -aG input` fails
# until it is in /etc/group too. Fresh installs start from the image's /etc/group,
# so copy it there (IVA-48). systemd's basic.conf already declares it for sysusers.
grep -q '^input:' /etc/group || grep '^input:' /usr/lib/group >> /etc/group
grep -q '^input:' /etc/gshadow || echo 'input:!::' >> /etc/gshadow
