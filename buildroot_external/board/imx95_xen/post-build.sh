#!/bin/sh
# Buildroot post-build script. $1 is the target directory.

set -e

TARGET_DIR="$1"

# Mount point of the /data partition (see /etc/fstab)
mkdir -p "${TARGET_DIR}/data"
