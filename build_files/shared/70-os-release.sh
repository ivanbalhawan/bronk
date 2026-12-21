#!/bin/bash
# The image's name in os-release and toolbox's default release, for both
# images (IVA-65). bronk is "bronk", bronk-server is "bronk-server". The
# desktop's logo, login screen and boot splash are in desktop/75-branding.sh.

set -ouex pipefail

case "$VARIANT" in
    desktop) name=bronk ;;
    server)  name=bronk-server ;;
esac

### os-release: the name fastfetch, hostnamectl, Cockpit, the boot menu and
# GNOME show. Only display fields change. ID, ID_LIKE, VERSION_ID, VARIANT_ID
# and CPE_NAME stay as the base sets them: dnf, distrobox and Flatpak use them
# to recognise Fedora. silverblue-main may identify as ID=fedora-remix with
# ID_LIKE=fedora, ucore as ID=fedora; we keep whichever the base says, and the
# check below accepts either. Toolbox reads only ID, so it gets its release
# from toolbox.conf (below).
# Edit the base's file in place, so its version fields stay current.
# PRETTY_NAME is rebuilt from VERSION rather than matched on the base's wording,
# which the bases change ("Fedora Linux 45 (...)" became "Fedora Remix GNOME (...)").
base_version=$(. /usr/lib/os-release; echo "${VERSION:-$VERSION_ID}")

# set_field KEY VALUE: replace KEY's line, or add it if the base has none
# (ucore's os-release has no DEFAULT_HOSTNAME).
set_field() {
    if grep -q "^$1=" /usr/lib/os-release; then
        sed -i "s|^$1=.*|$1=$2|" /usr/lib/os-release
    else
        echo "$1=$2" >> /usr/lib/os-release
    fi
}
set_field NAME "\"${name}\""
set_field PRETTY_NAME "\"${name} ${base_version}\""
set_field DEFAULT_HOSTNAME "\"${name}\""
set_field ANSI_COLOR '"0;38;2;255;106;0"'
set_field HOME_URL '"https://github.com/ivanbalhawan/bronk"'
set_field BUG_REPORT_URL '"https://github.com/ivanbalhawan/bronk/issues"'

### Toolbox default release
# Toolbox matches the host on os-release ID alone and ignores ID_LIKE. With
# ID=fedora-remix it doesn't recognise the host, so it falls back to Fedora and
# the release built into toolbox (44 in toolbox 0.4). So plain `toolbox
# enter`/`run` looked for fedora-toolbox-44 on a Fedora 45 host. Pin the release
# to the base's VERSION_ID, read at build time so it follows rebases. Where the
# base says ID=fedora this is what toolbox would pick anyway.
# This replaces the toolbox package's all-commented example file.
toolbox_release=$(. /usr/lib/os-release; echo "$VERSION_ID")
cat > /etc/containers/toolbox.conf <<EOF
# Written by bronk's build (build_files/shared/70-os-release.sh). If the base's
# os-release ID isn't one toolbox knows (fedora-remix), it would default to the
# release built into toolbox instead of the host's.
[general]
release = "${toolbox_release}"
EOF

### Checks
set +x
fail() { echo "ERROR: os-release: $*" >&2; exit 1; }
. /usr/lib/os-release
[[ "$NAME" == "$name" ]]                || fail "NAME is '$NAME'"
[[ "$PRETTY_NAME" == "$name "* ]]       || fail "PRETTY_NAME is '$PRETTY_NAME'"
[[ "$DEFAULT_HOSTNAME" == "$name" ]]    || fail "DEFAULT_HOSTNAME is '$DEFAULT_HOSTNAME'"
[[ "$ID" == "fedora" || " ${ID_LIKE:-} " == *" fedora "* ]] \
    || fail "no longer identifies as Fedora: ID='$ID' ID_LIKE='${ID_LIKE:-}'"
[[ -n "$VERSION_ID" ]]                  || fail "VERSION_ID is missing"
[[ $(grep -c '^NAME=' /usr/lib/os-release) -eq 1 ]] || fail "NAME is set more than once"
grep -qx "release = \"${VERSION_ID}\"" /etc/containers/toolbox.conf \
    || fail "toolbox.conf doesn't set release to ${VERSION_ID}"
# Each image ships its own fastfetch config (system_files/$VARIANT/etc/xdg/fastfetch),
# both using the shared logo.
fastfetch --config /etc/xdg/fastfetch/config.jsonc --pipe true --structure OS | grep -q "$name" \
    || fail "fastfetch doesn't show ${name}"
echo "os-release checks passed"
