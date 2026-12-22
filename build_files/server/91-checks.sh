#!/bin/bash
# Smoke checks for what bronk-server is meant to have on top of the shared
# steps (IVA-104). ucore-hci provides most of it; these catch the base
# dropping something. Podman and Tailscale are checked in shared/90-checks.sh.

set -ouex pipefail

fail() { set +x; echo "ERROR: server: $*" >&2; exit 1; }

# VMs: libvirt with KVM, socket-activated modular daemon (cockpit-machines uses it)
rpm -q libvirt-daemon libvirt-daemon-kvm qemu-kvm
systemctl is-enabled virtqemud.socket
# Cockpit's bridge and pages; the web server (cockpit-ws) comes with 3b
rpm -q cockpit-bridge cockpit-system cockpit-podman cockpit-machines
# Headless: no desktop pulled in by a shared package or the base
for pkg in gnome-shell gdm mutter; do
    if rpm -q "$pkg" >/dev/null; then fail "$pkg is installed"; fi
done
[[ "$(systemctl get-default)" == multi-user.target ]] || fail "default target is $(systemctl get-default)"
echo "Server checks passed"
