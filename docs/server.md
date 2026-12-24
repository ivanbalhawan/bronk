# Putting a machine on bronk-server

Two ways onto `ghcr.io/ivanbalhawan/bronk-server`:

- **[Fresh install](#fresh-install):** a new machine, or a reinstall. Gets LUKS
  with TPM2 unlock.
- **[Rebase](#rebase-an-existing-coreos-machine):** an existing Fedora CoreOS
  or ucore machine whose disk and data stay. Can't add LUKS.

Nothing machine-specific goes in the image. The hostname comes from the Butane
config. The Tailscale login, passwords and secrets are set up on the machine.
Which apps run is chosen in the homelab repo (`hosts/<hostname>`).

## Before either: host checklist

Run on the current OS (rebase) or from the Fedora CoreOS live ISO (fresh
install). It only reads.

```bash
sudo bash -c '
row() { printf "%-14s %s\n" "$1" "$2"; }
systemd-analyze has-tpm2 >/dev/null && row TPM2 ok || row TPM2 MISSING
grep -qE "vmx|svm" /proc/cpuinfo && row virt ok || row virt MISSING
[ -n "$(ls -A /sys/kernel/iommu_groups 2>/dev/null)" ] && row IOMMU ok || row IOMMU OFF
row "Secure Boot" "$(mokutil --sb-state 2>&1 | head -1)"
row firmware "$(cat /sys/class/dmi/id/bios_version) ($(cat /sys/class/dmi/id/bios_date))"
for d in $(lsblk -dnpo NAME,TYPE | awk "\$2==\"disk\" && \$1!~/zram/{print \$1}"); do row "$d" "$(smartctl -H $d | grep -oE "PASSED|FAILED")"; done
lsblk -nro FSTYPE | grep -q crypto_LUKS && row LUKS present || row LUKS none
'
```

| Check | Why |
| --- | --- |
| TPM2 | LUKS unlocks at boot with nobody at the box |
| virt, IOMMU | KVM for libvirt VMs; device passthrough later |
| Secure Boot | TPM2 unlock only means something with it on. Locally built kernel modules (akmods) then need a signing key enrolled; see [Layered packages](#layered-packages) |
| Firmware | Check the vendor's site too: LVFS doesn't carry every vendor (MSI isn't on it) |
| Disk | Don't build on a dying disk |

## Fresh install

1. Render the Butane config with the machine's hostname:

   ```bash
   just butane myhost        # -> output/myhost.ign
   ```

   It holds the SSH key and the first-boot units, nothing secret. Read the
   header of [`disk_config/bronk-server.bu`](../disk_config/bronk-server.bu)
   for what it does.

2. Boot the Fedora CoreOS live ISO, get the `.ign` onto it (a USB stick, or
   `curl` from another machine), and install:

   ```bash
   sudo coreos-installer install /dev/nvme0n1 --ignition-file myhost.ign
   ```

   It needs a network on first boot. If there's only Wi-Fi, configure it in the
   live ISO first and pass `--copy-network`.

3. Reboot and wait. The machine encrypts its disk, rebases to unverified
   bronk-server, then to signed bronk-server, rebooting after each step. When `ssh core@myhost` works and `rpm-ostree status` shows
   `● ostree-image-signed:docker://ghcr.io/ivanbalhawan/bronk-server:latest`,
   it's done.

4. Continue with [After either path](#after-either-path).

## Rebase an existing CoreOS machine

Rehearsed on a VM built like the MSI (ucore-hci with a layered akmod, rootless
quadlets, a Secure Boot + vTPM libvirt guest on a snapshot overlay). Nothing
needs a keyboard or monitor: each new image boots once, and cutting the power
falls back to the last working deployment.

> [!WARNING]
> If the machine has layered packages (`LayeredPackages:` in
> `rpm-ostree status`), **never use `bootc switch`, `bootc upgrade` or
> `bootc rollback`**. `bootc upgrade` refuses, but `bootc switch` succeeds
> and silently drops the layered packages. Use `rpm-ostree` for everything.
> The automatic updates already do.

### Before you start

- The machine's data is backed up.
- Throw away any staged update, so the booted deployment is index 0:
  `sudo rpm-ostree cleanup -p`
- `sudo grub2-editenv /boot/grub2/grubenv list` prints nothing.
- You're on SSH, ideally over Tailscale, with the LAN as a fallback.

### 1. Pin the current deployment

```bash
sudo ostree admin pin 0
```

### 2. Hop 1: verify by hand, then rebase by digest

The current OS doesn't have bronk-server's key yet, so this hop can't be
checked by rpm-ostree. Check the signature with cosign instead, then rebase to
exactly that digest:

```bash
curl -fsSLo /tmp/cosign.pub https://raw.githubusercontent.com/ivanbalhawan/bronk/main/cosign.pub
DIGEST=$(skopeo inspect --format '{{.Digest}}' docker://ghcr.io/ivanbalhawan/bronk-server:latest)
podman run --rm -v /tmp/cosign.pub:/cosign.pub:ro,Z ghcr.io/sigstore/cosign/cosign:latest \
  verify --key /cosign.pub "ghcr.io/ivanbalhawan/bronk-server@${DIGEST}" >/dev/null \
  && echo "signature OK"
sudo rpm-ostree rebase "ostree-unverified-registry:ghcr.io/ivanbalhawan/bronk-server@${DIGEST}"
```

Compare `cosign.pub` against [docs/signing.md](./signing.md) or a copy you
trust if GitHub itself is in doubt.

### 3. Boot the new deployment once

CoreOS's GRUB config has no one-time boot, but it loads every `grubenv`
variable and sources `console.cfg`, so two lines add one. `/boot` is read-only.

```bash
sudo mount -o remount,rw /boot
sudo cp -a /boot/grub2/console.cfg /boot/grub2/console.cfg.bak
sudo tee -a /boot/grub2/console.cfg >/dev/null <<'EOF'
# bronk: boot ${next_entry} once, then fall back to ${default}
if [ -n "${next_entry}" ]; then set default="${next_entry}"; set next_entry=; save_env next_entry; fi
EOF
sudo grub2-editenv /boot/grub2/grubenv set default=1 next_entry=0
sudo mount -o remount,ro /boot
sudo systemctl reboot
```

Entry 0 is bronk-server, entry 1 the old OS (the default). **If it doesn't come
back within about 5 minutes, cut the power and power it on again**: it boots
the old OS.

Check: `grep PRETTY_NAME /etc/os-release` says bronk-server, the machine's
services run, and `rpm-ostree status -b` still lists any layered packages.

### 4. Hop 2: the signed image, booted once

```bash
sudo rpm-ostree rebase ostree-image-signed:docker://ghcr.io/ivanbalhawan/bronk-server:latest
sudo mount -o remount,rw /boot
sudo grub2-editenv /boot/grub2/grubenv set next_entry=0
sudo mount -o remount,ro /boot
sudo systemctl reboot
```

Now rpm-ostree checks the signature against bronk-server's own policy. Entries:
0 signed, 1 unverified (the default, just proven), 2 the old OS (pinned).

### 5. Make it permanent

```bash
sudo mount -o remount,rw /boot
sudo grub2-editenv /boot/grub2/grubenv unset default next_entry
sudo mv /boot/grub2/console.cfg.bak /boot/grub2/console.cfg
sudo mount -o remount,ro /boot
sudo systemctl reboot
```

`rpm-ostree status -b` shows
`● ostree-image-signed:docker://ghcr.io/ivanbalhawan/bronk-server:latest`.

## After either path

```bash
sudo passwd core                                         # Cockpit logs in with it
sudo tailscale up                                        # approve the login in the browser
sudo tailscale serve --bg https+insecure://127.0.0.1:9090
```

Cockpit listens on localhost only. It's then at
`https://myhost.<tailnet>.ts.net/` (the full name: the certificate doesn't
cover the short one). Other web UIs follow the same pattern, one HTTPS port
each, with their serve lines in homelab.

Then the apps: clone the homelab repo, add `hosts/myhost`, copy the env
templates it needs, and run `./install.sh`.

## Updates and going back

- New images are downloaded and staged daily (`rpm-ostreed-automatic.timer`).
  They only run after a reboot you start. Nothing reboots on its own.
- **Previous image:** `sudo rpm-ostree rollback`, then reboot.
- **A pinned deployment, once, with no console:** the step 3 setup with
  `next_entry=<its index in rpm-ostree status>`.
- **Back to ucore for good:**
  `sudo rpm-ostree rebase ostree-image-signed:docker://ghcr.io/ublue-os/ucore-hci:stable`.
  Its key stays trusted.

rpm-ostree and bootc both check signatures against
`/etc/containers/policy.json`. CoreOS normally points rpm-ostree at its own
policy, which checks nothing but Fedora's images; bronk-server overrides that
(`rpm-ostreed.service.d/zz-bronk-containers-policy.conf`).

## Layered packages

Machine-specific packages (the MSI's `akmod-msi-ec` for its fan control) are
layered on the machine with `rpm-ostree install`, usually by a homelab
`setup.sh`, not added to the image. rpm-ostree re-applies them on every update,
so updates take a few minutes longer and need the package's repo to be up.

With Secure Boot on, a locally built akmod won't load ("Key was rejected by
service") unless it's signed with a key enrolled in the firmware (MOK).
Enrolling one needs a screen and keyboard at the next boot.
