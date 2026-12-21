#!/bin/bash
# Copy system_files/shared/ and then system_files/$VARIANT/ of the git repo
# to /. Runs first, because the later scripts use these files. A file in the
# variant's folder replaces one at the same path in shared/.

set -ouex pipefail

cp -avf /ctx/system_files/shared/. /
cp -avf "/ctx/system_files/${VARIANT}"/. /
# The empty folders are kept in git with a .gitkeep; don't ship it.
rm -f /.gitkeep
