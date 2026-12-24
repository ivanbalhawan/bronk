#!/bin/bash
# Runs the numbered build scripts for one image, in order (IVA-49, IVA-98).
# VARIANT (a build argument in the Containerfile) picks the image:
#   desktop  bronk, on silverblue-main
#   server   bronk-server, on ucore-hci
# Scripts in shared/ run for both; scripts in desktop/ or server/ only for that
# image. They're merged into one list and run by number, whatever folder
# they're in:
#   shared/10-files       system_files/shared/, then system_files/$VARIANT/, onto /
#   shared/20-signing     image signature trust (docs/signing.md)
#   desktop/25-removals   Firefox package, htop, nvtop, unused GNOME apps
#   shared/30-packages    dnf5 installs, base-package guard
#   desktop/35-tailscale  Tailscale from its own repo
#   desktop/40-fonts      Nerd Fonts (IVA-66)
#   desktop/45-kanata     kanata binary (IVA-71)
#   desktop/50-launcher   app grid: hide extras, default folders (IVA-67)
#   shared/60-services    systemd units to enable
#   server/62-updates     stage updates automatically, never reboot (IVA-103);
#                         rpm-ostree checks signatures with the system policy (IVA-123)
#   server/64-cockpit     ucore's Cockpit container, on localhost for tailscale serve (IVA-102)
#   desktop/65-services   desktop-only units
#   shared/70-os-release  image name in os-release, toolbox release (IVA-65)
#   desktop/75-branding   logo, login screen, wallpapers, boot splash (IVA-65)
#   desktop/80-desktop    checks for the default shortcuts and accent color (IVA-72)
#   shared/90-checks      smoke checks for the shared steps
#   desktop/91-checks     smoke checks for the desktop steps
#   server/91-checks      smoke checks for the server: libvirt, Cockpit, headless (IVA-104)
#   desktop/99-iso-repos  Fedora repos for ISO builds; keep it last
# To add a step, add an executable NN-name.sh to the right folder; the number
# sets its place. File names must be unique across the folders.

set -ouex pipefail

here=$(dirname "$0")
case "${VARIANT:-}" in
    desktop|server) ;;
    *) echo "ERROR: VARIANT must be desktop or server, got '${VARIANT:-}'" >&2; exit 1 ;;
esac
export VARIANT

shopt -s nullglob
scripts=("$here"/shared/[0-9][0-9]-*.sh "$here/$VARIANT"/[0-9][0-9]-*.sh)
shopt -u nullglob
[[ ${#scripts[@]} -gt 0 ]] || { echo "ERROR: no numbered build scripts found" >&2; exit 1; }

# Sort by file name (not path) so the folders interleave by number.
dupes=$(printf '%s\n' "${scripts[@]##*/}" | sort | uniq -d)
[[ -z "$dupes" ]] || { echo "ERROR: build script names used twice: $dupes" >&2; exit 1; }
mapfile -t scripts < <(for s in "${scripts[@]}"; do printf '%s\t%s\n' "${s##*/}" "$s"; done | LC_ALL=C sort | cut -f2)

for script in "${scripts[@]}"; do
    "$script"
done
