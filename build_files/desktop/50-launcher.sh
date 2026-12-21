#!/bin/bash
# App grid cleanup (IVA-67). Runs after 25-removals.sh and 30-packages.sh.
# Folders come from system_files/desktop/etc/dconf/db/local.d/10-bronk-app-folders.

set -ouex pipefail

# Hide from the app grid; the apps stay installed and runnable.
#   btop, nvim: terminal apps, run from Ptyxis
#   Yelp (Help): kept installed for the Help links in apps (IVA-47)
# Tour, Parental Controls and System Monitor are removed in 25-removals.sh.
HIDDEN=(
    btop
    org.neovim.nvim  # nvim.desktop before neovim 0.13
    org.gnome.Yelp
)
for app in "${HIDDEN[@]}"; do
    f="/usr/share/applications/${app}.desktop"
    [[ -f "$f" ]] || { echo "ERROR: $f not found; update HIDDEN" >&2; exit 1; }
    sed -i -e '/^NoDisplay=/d' -e '/^\[Desktop Entry\]$/a NoDisplay=true' "$f"
done
update-desktop-database /usr/share/applications

# Compile the dconf defaults (app folders) into /etc/dconf/db/local
dconf update

### Checks
set +x
for app in "${HIDDEN[@]}"; do
    grep -qx "NoDisplay=true" "/usr/share/applications/${app}.desktop" \
        || { echo "ERROR: ${app} isn't hidden" >&2; exit 1; }
done
for pkg in htop nvtop gnome-tour malcontent-control gnome-system-monitor; do
    if rpm -q "$pkg" >/dev/null; then echo "ERROR: $pkg still installed" >&2; exit 1; fi
done
folders=$(DCONF_PROFILE=/dev/stdin dconf read /org/gnome/desktop/app-folders/folder-children <<<"system-db:local")
[[ "$folders" == "['Utilities', 'System', 'Tweaks']" ]] \
    || { echo "ERROR: app folders not in the dconf db (got: ${folders})" >&2; exit 1; }
# yelp and its docs must stay: they open the Help links in Settings, Files, Disks and Software
rpm -q yelp gnome-user-docs >/dev/null || { echo "ERROR: yelp or gnome-user-docs is missing" >&2; exit 1; }
echo "Launcher checks passed"
