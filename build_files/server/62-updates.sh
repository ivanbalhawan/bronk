#!/bin/bash
# Updates: new images are downloaded and staged automatically, and the box
# only reboots into them when told to (IVA-103). ucore-hci already ships
# this; it's set here explicitly so a base change can't quietly switch it.
#
#   rpm-ostreed-automatic.timer  checks daily, stages (AutomaticUpdatePolicy=stage)
#   zincati                      CoreOS's own update agent: it reboots, and
#                                fights bootc/rpm-ostree over the deployment
#   bootc-fetch-apply-updates    runs `bootc upgrade --apply`, which reboots
# The last two are masked, not just disabled, so nothing can enable them by
# accident. `sudo bootc upgrade` by hand still works. Phase 6 alerts when a
# staged update is waiting for a reboot (IVA-115).
#
# rpm-ostree checks signatures with /etc/containers/policy.json, like bootc;
# the drop-in comes from system_files/server/ (IVA-123).

set -ouex pipefail

conf=/etc/rpm-ostreed.conf
if grep -q '^AutomaticUpdatePolicy=' "$conf"; then
    sed -i 's/^AutomaticUpdatePolicy=.*/AutomaticUpdatePolicy=stage/' "$conf"
else
    grep -q '^\[Daemon\]' "$conf" || echo '[Daemon]' >> "$conf"
    sed -i '/^\[Daemon\]/a AutomaticUpdatePolicy=stage' "$conf"
fi
systemctl enable rpm-ostreed-automatic.timer
systemctl mask zincati.service bootc-fetch-apply-updates.timer bootc-fetch-apply-updates.service

### Checks
set +x
fail() { echo "ERROR: updates: $*" >&2; exit 1; }
policy=$(grep '^AutomaticUpdatePolicy=' "$conf")
[[ "$policy" == "AutomaticUpdatePolicy=stage" ]] || fail "$conf sets: ${policy:-no AutomaticUpdatePolicy}"
[[ "$(systemctl is-enabled rpm-ostreed-automatic.timer)" == enabled ]] || fail "rpm-ostreed-automatic.timer isn't enabled"
for unit in zincati.service bootc-fetch-apply-updates.timer bootc-fetch-apply-updates.service; do
    [[ "$(systemctl is-enabled "$unit" 2>/dev/null)" == masked ]] || fail "$unit isn't masked"
done
# rpm-ostree checks signatures against /etc/containers/policy.json, not
# CoreOS's own policy (IVA-123). The drop-in that sets CONTAINERS_POLICY_JSON
# last, in systemd's filename order, wins.
shopt -s nullglob
dropins=(/usr/lib/systemd/system/rpm-ostreed.service.d/*.conf /etc/systemd/system/rpm-ostreed.service.d/*.conf)
last=$(grep -l CONTAINERS_POLICY_JSON "${dropins[@]}" \
    | awk -F/ '{print $NF "\t" $0}' | LC_ALL=C sort | tail -n1 | cut -f2)
[[ -n "$last" ]] || fail "no rpm-ostreed drop-in sets CONTAINERS_POLICY_JSON"
grep -qx 'Environment=CONTAINERS_POLICY_JSON=/etc/containers/policy.json' "$last" \
    || fail "rpm-ostreed's signing policy is set last by $last, not to /etc/containers/policy.json"
echo "Update policy checks passed"
