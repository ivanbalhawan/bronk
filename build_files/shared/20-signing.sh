#!/bin/bash
# Trust config: only accept bronk and bronk-server images signed with one of
# our cosign keys.
# cosign.pub signs today's images; cosign-standby.pub is the next key, trusted
# ahead of time so a rotation needs no transition period (docs/signing.md).
# keyPaths is "any of these keys". Two separate sigstoreSigned entries would
# instead require BOTH signatures. The matching registries.d/bronk.yaml comes
# from system_files/shared/ (10-files.sh).

set -ouex pipefail

if cmp -s /ctx/cosign.pub /ctx/cosign-standby.pub; then
    echo "cosign.pub and cosign-standby.pub are the same key; see docs/signing.md" >&2
    exit 1
fi
install -Dm644 /ctx/cosign.pub /etc/pki/containers/bronk.pub
install -Dm644 /ctx/cosign-standby.pub /etc/pki/containers/bronk-standby.pub
# Add our entries to the base's policy.json instead of replacing the file, so
# its rules stay. One entry per image we publish, the same in both images, so
# either one can verify (and switch to) the other. Not a namespace-wide
# ghcr.io/ivanbalhawan entry: that would also demand signatures on any other
# image published there, such as app images for the homelab repo (IVA-104).
IMAGES=(ghcr.io/ivanbalhawan/bronk ghcr.io/ivanbalhawan/bronk-server)
for image in "${IMAGES[@]}"; do
    jq --arg image "$image" '.transports.docker[$image] = [{
          "type": "sigstoreSigned",
          "keyPaths": ["/etc/pki/containers/bronk.pub", "/etc/pki/containers/bronk-standby.pub"],
          "signedIdentity": {"type": "matchRepository"}
        }]' /etc/containers/policy.json > /tmp/policy.json
    mv /tmp/policy.json /etc/containers/policy.json
done
chmod 644 /etc/containers/policy.json
# Fail the build if an entry is missing, or registries.d (system_files/shared/)
# doesn't tell podman where to find its signatures.
for image in "${IMAGES[@]}"; do
    jq -e --arg image "$image" '.transports.docker[$image][0].keyPaths | length == 2' /etc/containers/policy.json
    grep -qxF "  ${image}:" /etc/containers/registries.d/bronk.yaml
done
