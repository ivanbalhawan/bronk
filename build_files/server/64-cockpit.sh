#!/bin/bash
# Cockpit: ucore-hci's web server container (quay.io/cockpit/ws, pinned by
# digest in the base image, so it changes when the image does), listening on
# localhost only (system_files/server/.../cockpit-ws.container.d/), reached
# through tailscale serve (IVA-102). ucore ships the bridge and pages as RPMs.

set -ouex pipefail

# Starts the ws container; ucore ships it disabled
systemctl enable cockpit.service

### Checks
set +x
fail() { echo "ERROR: cockpit: $*" >&2; exit 1; }
[[ -f /usr/share/containers/systemd/cockpit-ws.container ]] || fail "ucore's cockpit-ws container is gone"
[[ "$(systemctl is-enabled cockpit.service)" == enabled ]] || fail "cockpit.service isn't enabled"
# What quadlet generates, after drop-ins: the container's command must bind localhost
unit=$(/usr/libexec/podman/quadlet -dryrun 2>/dev/null \
    | awk '/^---cockpit-ws.service---$/{f=1; next} /^---/{f=0} f')
[[ -n "$unit" ]] || fail "quadlet generated no cockpit-ws.service"
exec_line=$(grep '^ExecStart=' <<<"$unit")
[[ "$exec_line" == *" /container/label-run --address 127.0.0.1" ]] \
    || fail "the container doesn't bind localhost: $exec_line"
echo "Cockpit checks passed"
