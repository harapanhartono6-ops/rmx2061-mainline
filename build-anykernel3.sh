#!/usr/bin/env bash
# Build a flashable AnyKernel3 zip for Realme 6 Pro (RMX2061) mainline.
set -euo pipefail
PROJ="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${OUT:-${PROJ}/out}"
AK="${PROJ}/anykernel3"
STAGE="${OUT}/anykernel3-stage"

rm -rf "$STAGE"
mkdir -p "$STAGE"

# Copy AnyKernel3 skeleton
cp -r "$AK"/META-INF "$STAGE"/
cp -r "$AK"/tools "$STAGE"/
cp -r "$AK"/patch "$STAGE"/ 2>/dev/null || true
cp -r "$AK"/ramdisk "$STAGE"/ 2>/dev/null || true
cp -r "$AK"/modules "$STAGE"/ 2>/dev/null || true
cp "$AK/anykernel.sh" "$STAGE"/
cp "$AK/banner" "$STAGE"/ 2>/dev/null || true
cp "$AK/version" "$STAGE"/ 2>/dev/null || true
chmod +x "$STAGE/tools/ak3-core.sh" "$STAGE/tools/busybox" 2>/dev/null || true

# Kernel image (flash_boot picks zImage first, then Image.gz)
cp "$OUT/Image.gz" "$STAGE/zImage"
# 15-slot DTB array -> dtb.img (boot header v2 "dtb" field)
cp "$OUT/sm7125-realme-rmx2061-15slots.dtb" "$STAGE/dtb.img"
# Rescue initramfs -> ramdisk-new.cpio.gz (flash_boot prefers this)
cp "$OUT/initramfs.cpio.gz" "$STAGE/ramdisk-new.cpio.gz"

# Build zip
cd "$STAGE"
ZIPNAME="rmx2061-mainline-7.4-$(date +%Y%m%d-%H%M).zip"
zip -r9 "$OUT/$ZIPNAME" . -x '*.git*' > /dev/null
echo "==> Flashable zip: $OUT/$ZIPNAME"
ls -lh "$OUT/$ZIPNAME"
cd - > /dev/null
