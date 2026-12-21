#!/bin/bash
# Desktop-only package removals. Runs before shared/30-packages.sh, so its
# base-package guard sees the image without these packages.

set -ouex pipefail

# Replace the Firefox package with the Flathub version (in preinstall.d, IVA-43).
# Both use the org.mozilla.firefox app ID, so the dock pin and default browser
# in GNOME's defaults keep working.
dnf5 remove -y firefox firefox-langpacks
# htop and nvtop: Resources and btop cover them (IVA-67). Nothing depends on either.
dnf5 remove -y htop nvtop
# GNOME apps we don't use (IVA-47). Nothing depends on them; checked against the
# GNOME 51 base, and GNOME handles each one being missing:
#   gnome-tour: Shell skips its "Welcome, take the tour?" dialog when the Tour isn't installed
#   malcontent-control: Settings > Users hides the Parental Controls row when it's not on PATH
#     (libmalcontent stays: Flatpak, Software and Settings link against it)
#   gnome-system-monitor: Resources replaces it (IVA-67)
# Keep yelp and gnome-user-docs: they handle the Help links in Settings, Files,
# Disks and Software, which would silently do nothing without them.
REMOVED_GNOME_APPS=(gnome-tour malcontent-control gnome-system-monitor)
dnf5 remove -y "${REMOVED_GNOME_APPS[@]}"
