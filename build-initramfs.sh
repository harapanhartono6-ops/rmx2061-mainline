#!/usr/bin/env bash
# Build the minimal rescue initramfs for RMX2061 mainline bring-up.
set -euo pipefail
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${PROJ}/out"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

mkdir -p "$STAGE"/{bin,sbin,proc,sys,dev,www}
cp /usr/bin/busybox "$STAGE/bin/busybox"
cp "$PROJ/initramfs/init" "$STAGE/init"
chmod +x "$STAGE/init" "$STAGE/bin/busybox"
# Create applet symlinks (busybox --install needs the target at runtime too,
# but having the symlinks is harmless and useful for the shell)
for cmd in sh ash ls cat cp mv rm mkdir mount umount ip ifconfig sleep dmesg ps kill grep sed awk chmod chown ln mknod mountpoint echo tr head tail uname switch_root find telnetd httpd; do
    ln -sf busybox "$STAGE/bin/$cmd"
done
(cd "$STAGE" && find . -print0 | cpio --null -o --format=newc 2>/dev/null | gzip -9)
