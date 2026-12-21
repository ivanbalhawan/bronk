#!/bin/bash
# bronk's logo wherever the desktop shows it: icons, login screen, wallpapers,
# boot splash (IVA-65). The name in os-release is set in shared/70-os-release.sh.
# Runs after system_files/desktop/ is copied in. Source artwork lives in branding/.

set -ouex pipefail

### os-release LOGO: the bronk icon below. The name and the other os-release
# fields are set for both images in shared/70-os-release.sh; LOGO is set here
# because only the desktop ships the icon.
sed -i 's/^LOGO=.*/LOGO=bronk/' /usr/lib/os-release

### Icons (the LOGO= name above) and the login-screen logo override
gtk-update-icon-cache -f /usr/share/icons/hicolor
glib-compile-schemas --strict /usr/share/glib-2.0/schemas

### Boot splash: keep Fedora's "bgrt" theme (laptop maker's logo + spinner) and
# swap only its watermark, the Fedora wordmark at the bottom of the screen.
# The file belongs to fedora-logos; every build re-applies this on top of the base.
install -m644 /usr/share/bronk/plymouth-watermark.png /usr/share/plymouth/themes/spinner/watermark.png

# Plymouth runs from the initramfs, so rebuild it to pick up the new watermark.
# dracut reads the base's config (/usr/lib/dracut/dracut.conf.d: no hostonly,
# ostree and bootc modules), so it builds the same initramfs as the base.
kver=$(ls /usr/lib/modules)
[[ $(wc -w <<<"$kver") -eq 1 ]] || { echo "ERROR: expected one kernel, found: $kver" >&2; exit 1; }
dracut --force --kver "$kver" "/usr/lib/modules/${kver}/initramfs.img"
chmod 0600 "/usr/lib/modules/${kver}/initramfs.img"

### Checks
set +x
fail() { echo "ERROR: branding: $*" >&2; exit 1; }
. /usr/lib/os-release
[[ "$LOGO" == "bronk" ]]                || fail "os-release LOGO is '$LOGO'"
[[ -f /usr/share/icons/hicolor/scalable/apps/bronk.svg ]] || fail "bronk icon missing"
logo=$(GSETTINGS_BACKEND=memory gsettings get org.gnome.login-screen logo)
[[ "$logo" == "'/usr/share/pixmaps/bronk-gdm-logo.png'" ]] || fail "login-screen logo is $logo"
for key in "background picture-uri" "background picture-uri-dark" "screensaver picture-uri"; do
    uri=$(GSETTINGS_BACKEND=memory gsettings get org.gnome.desktop.${key})
    file=${uri#\'file://}; file=${file%\'}
    [[ "$file" == /usr/share/backgrounds/bronk/* && -f "$file" ]] || fail "org.gnome.desktop.${key} is ${uri}"
done
xmllint --noout /usr/share/gnome-background-properties/bronk.xml || fail "bronk.xml doesn't parse"
for f in $(grep -o '/usr/share/backgrounds/bronk/[^<]*' /usr/share/gnome-background-properties/bronk.xml); do
    [[ -f "$f" ]] || fail "bronk.xml lists missing wallpaper $f"
done
cmp -s /usr/share/bronk/plymouth-watermark.png <(lsinitrd -f usr/share/plymouth/themes/spinner/watermark.png "/usr/lib/modules/${kver}/initramfs.img") \
    || fail "initramfs doesn't have the bronk Plymouth watermark"
echo "Branding checks passed"
