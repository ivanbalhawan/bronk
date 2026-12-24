# bronk

Personal Fedora Silverblue image built on
[`ghcr.io/ublue-os/silverblue-main:45`](https://github.com/ublue-os/main).
GitHub Actions builds it daily, signs it with cosign and publishes it
publicly to `ghcr.io/ivanbalhawan/bronk`. Pulling needs no login; machines
trust it through the cosign signature. Never put secrets in this repo or the
image: machine-specific secrets are set up on the machine after install.

The same repo also builds `ghcr.io/ivanbalhawan/bronk-server`, a headless
home server image on [`ghcr.io/ublue-os/ucore-hci:stable`](https://github.com/ublue-os/ucore),
signed with the same key. It gets the shared build steps (`build_files/shared/`)
and is still being set up; this README covers bronk. To put a machine on
bronk-server, see [docs/server.md](./docs/server.md).

## What's different from silverblue-main

- Extra packages: `bat`, `btop`, `eza`, `fastfetch`, `fd-find`, `fzf`, `gh`,
  `glab`, `neovim`, `pipx`, `ripgrep`, `tailscale`, `tldr`, `uv`, `zoxide`
- Removed: the Firefox RPM (Flathub Firefox instead), `htop`, `nvtop`, GNOME
  Tour, Parental Controls (`malcontent-control`) and System Monitor (Resources
  instead)
- `podman.socket` and `tailscaled.service` enabled
- Anything under [`system_files/shared/`](./system_files/shared) and
  [`system_files/desktop/`](./system_files/desktop) is copied onto `/`

## Using it

From stock Silverblue, switch in two steps. The first is unverified because
stock Silverblue doesn't know this image's signing key yet. It uses
`rpm-ostree rebase` because a stock install may be booted from an OSTree
commit rather than a container image, and `rpm-ostree` handles both. The
second step runs on bronk, which ships the key, and enforces signatures from
then on:

```bash
sudo rpm-ostree rebase ostree-unverified-registry:ghcr.io/ivanbalhawan/bronk:latest
systemctl reboot

sudo bootc switch --enforce-container-sigpolicy ghcr.io/ivanbalhawan/bronk:latest
systemctl reboot
```

Check with `rpm-ostree status`: the origin should read
`ostree-image-signed:docker://ghcr.io/ivanbalhawan/bronk:latest`.

### Tailscale

The image ships Tailscale but no login. Join each machine to the tailnet once
after install:

```bash
sudo tailscale up
sudo tailscale set --operator=$USER   # optional: run tailscale without sudo
```

The login lives in `/var/lib/tailscale`, so image updates and rollbacks keep it.

## Verifying the signature

```bash
cosign verify --key cosign.pub ghcr.io/ivanbalhawan/bronk:latest
```

Keys, backups and rotation: [`docs/signing.md`](./docs/signing.md).

## Rollback

```bash
sudo bootc rollback && systemctl reboot   # or pick the previous entry in the boot menu
```

## Developing

| What | Where |
| --- | --- |
| Image names, descriptions, tags, BIB image | [`image-template.env`](./image-template.env) |
| Base images (one per variant) | [`Containerfile`](./Containerfile) |
| Packages, services, other changes | numbered scripts in [`build_files/`](./build_files): `shared/` for both images, `desktop/` or `server/` for one. [`build.sh`](./build_files/build.sh) runs them in order by number |
| Files to drop onto `/` | [`system_files/`](./system_files): `shared/` for both images, `desktop/` or `server/` for one |
| CI build, sign and push | [`.github/workflows/build.yml`](./.github/workflows/build.yml) |
| bronk-server fresh install (Butane) | [`disk_config/bronk-server.bu`](./disk_config/bronk-server.bu) |
| Installer ISO settings | [`disk_config/iso.toml`](./disk_config/iso.toml) |
| VM disk settings | [`disk_config/disk.toml`](./disk_config/disk.toml) |

Local loop:

```bash
just build            # -> localhost/bronk:latest
just build-server     # -> localhost/bronk-server:latest (VARIANT=server)
just butane myhost    # -> output/myhost.ign, to install bronk-server on a new machine
just build-qcow2      # disk image from the LOCAL build
just run-vm-qcow2     # boot it
just --list           # everything else
```

Installer ISO, built locally from the published image (only needed for new installs):

```bash
just build-iso ghcr.io/ivanbalhawan/bronk latest   # -> output/bootiso/install.iso
```

It pulls the current image into root's storage first, asks for the sudo
password once, and prints the image ID it built from.

Tags published by CI: `latest`, `45`, `YYYYMMDD`, `latest-YYYYMMDD`, plus
git-SHA variants.

The build tooling (Justfile, `disk_config/`, CI) follows ublue's
[`image-template`](https://github.com/ublue-os/image-template); its README
covers the Justfile recipes and disk builds.
