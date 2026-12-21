# Which image to build: desktop (bronk) or server (bronk-server). Declared
# before the first FROM so the FROM lines below can use it.
ARG VARIANT=desktop

# Allow build scripts to be referenced without being copied into the final image
FROM scratch AS ctx
COPY build_files /
COPY system_files /system_files
COPY cosign.pub cosign-standby.pub /

# Base images, one per variant. VARIANT (desktop or server, declared at the
# top) picks one. Both FROM lines stay literal so Renovate sees them.
FROM ghcr.io/ublue-os/silverblue-main:45 AS base-desktop
# Follows CoreOS stable; doesn't have to match bronk's Fedora release (IVA-97)
FROM ghcr.io/ublue-os/ucore-hci:stable AS base-server

FROM base-${VARIANT}

### [IM]MUTABLE /opt
## Some bootable images, like Fedora, have /opt symlinked to /var/opt, in order to
## make it mutable/writable for users. However, some packages write files to this directory,
## thus its contents might be wiped out when bootc deploys an image, making it troublesome for
## some packages. Eg, google-chrome, docker-desktop.
##
## Uncomment the following line if one desires to make /opt immutable and be able to be used
## by the package manager.

# RUN rm /opt && mkdir /opt

### MODIFICATIONS
## build.sh runs the numbered scripts in build_files/shared/ and
## build_files/${VARIANT}/ in order; add or edit those.
## VARIANT picks the image: desktop (bronk) or server (bronk-server).
ARG VARIANT

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/build.sh

### LINTING
## Verify final image and contents are correct.
RUN bootc container lint
