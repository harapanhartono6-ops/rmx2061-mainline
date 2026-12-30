#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
#
# Build script for Realme 6 Pro (RMX2061 / SM7125) mainline Linux 7.4.
#
# Prerequisites (host is aarch64 native):
#   apt-get install build-essential bc flex bison python3 libssl-dev \
#                   libelf-dev cpio kmod device-tree-compiler
#
# Usage:
#   ./build.sh            # configure + build Image.gz, DTB, initramfs, boot.img
#   ./build.sh clean      # remove kbuild + out directories
#
set -euo pipefail

PROJ_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="${PROJ_DIR}/src"
OUT_DIR="${OUT_DIR:-${PROJ_DIR}/kbuild}"
FRAGMENT="${PROJ_DIR}/configs/rmx2061.fragment"
DTB_NAME="sm7125-realme-rmx2061.dtb"
DTB_TARGET="qcom/${DTB_NAME}"

if [ "${1:-}" = "clean" ]; then
    rm -rf "$OUT_DIR" "${PROJ_DIR}/out"
    exit 0
fi

if [ ! -d "$SRC_DIR" ]; then
    echo "==> Cloning sm7125-mainline/linux (sm7125-7.4.0-next-20261113)"
    git clone --depth 1 --branch sm7125-7.4.0-next-20261113 \
        https://github.com/sm7125-mainline/linux.git "$SRC_DIR"
fi

# 2. Install the RMX2061 DTS + ABL compatibility stubs
cp "${PROJ_DIR}/dts/sm7125-realme-rmx2061.dts" \
   "${SRC_DIR}/arch/arm64/boot/dts/qcom/sm7125-realme-rmx2061.dts"
cp "${PROJ_DIR}/dts/abl_compat_stubs.dtsi" \
   "${SRC_DIR}/arch/arm64/boot/dts/qcom/abl_compat_stubs.dtsi"
if ! grep -q "sm7125-realme-rmx2061.dtb" \
        "${SRC_DIR}/arch/arm64/boot/dts/qcom/Makefile"; then
    echo 'dtb-$(CONFIG_ARCH_QCOM) += sm7125-realme-rmx2061.dtb' \
        >> "${SRC_DIR}/arch/arm64/boot/dts/qcom/Makefile"
fi

# 3. Apply the bring-up patch (idempotent)
echo "==> Applying RMX2061 bring-up patch"
PATCH="${PROJ_DIR}/patches/0001-rmx2061-mainline-bringup.patch"
if patch -d "$SRC_DIR" -p1 -R --dry-run < "$PATCH" >/dev/null 2>&1; then
    echo "    already applied"
else
    patch -d "$SRC_DIR" -p1 -F3 < "$PATCH"
fi

# 4. Configure
echo "==> Configuring kernel"
mkdir -p "$OUT_DIR"
if [ ! -f "${OUT_DIR}/.config" ]; then
    make -C "$SRC_DIR" O="$OUT_DIR" ARCH=arm64 defconfig
    "${SRC_DIR}/scripts/kconfig/merge_config.sh" -m -O "$OUT_DIR" \
        "${OUT_DIR}/.config" "${SRC_DIR}/arch/arm64/configs/sm7125.config"
fi
"${SRC_DIR}/scripts/kconfig/merge_config.sh" -m -O "$OUT_DIR" \
    "${OUT_DIR}/.config" "$FRAGMENT"
make -C "$SRC_DIR" O="$OUT_DIR" ARCH=arm64 olddefconfig

# 5. Build
NPROC="$(nproc)"
echo "==> Building DTB and Image.gz (-j${NPROC})"
make -C "$SRC_DIR" -j"$NPROC" O="$OUT_DIR" ARCH=arm64 DTC_FLAGS="-@" "$DTB_TARGET"
make -C "$SRC_DIR" -j"$NPROC" O="$OUT_DIR" ARCH=arm64 Image.gz

KREL="$(make -s -C "$SRC_DIR" O="$OUT_DIR" ARCH=arm64 kernelrelease)"
echo "==> Kernel release: ${KREL}"

mkdir -p "${PROJ_DIR}/out"
cp "${OUT_DIR}/arch/arm64/boot/Image.gz" "${PROJ_DIR}/out/Image.gz"
cp "${OUT_DIR}/arch/arm64/boot/dts/${DTB_TARGET}" "${PROJ_DIR}/out/${DTB_NAME}"

# 15-slot DTB (Realme ABL appends the DTB to the boot image; RMX2061 stock
# boot.img carries the per-slot DTB array like other SM7125 Realme devices)
python3 - "$PROJ_DIR/out" <<'PY'
import sys
from pathlib import Path
out = Path(sys.argv[1])
dtb = (out / "sm7125-realme-rmx2061.dtb").read_bytes()
(out / "sm7125-realme-rmx2061-15slots.dtb").write_bytes(dtb * 15)
PY

# 6. Build the rescue initramfs and the flashable boot.img
if [ -x "${PROJ_DIR}/build-initramfs.sh" ]; then
    echo "==> Building rescue initramfs"
    "${PROJ_DIR}/build-initramfs.sh" > "${PROJ_DIR}/out/initramfs.cpio.gz"
fi

BOOT_IMG_OUT="${PROJ_DIR}/out/rmx2061-mainline-boot.img"
BOOT_PART_SIZE="${BOOT_PART_SIZE:-67108864}"   # 64 MB boot partition
BOOT_CMDLINE="console=ttyMSM0,115200n8 earlycon fbcon=font:TER16x32"

echo "==> Packing Android Boot Image v2 -> ${BOOT_IMG_OUT}"
python3 "${PROJ_DIR}/build/mkbootimg.py" \
    --kernel "${PROJ_DIR}/out/Image.gz" \
    --ramdisk "${PROJ_DIR}/out/initramfs.cpio.gz" \
    --dtb "${PROJ_DIR}/out/sm7125-realme-rmx2061-15slots.dtb" \
    --cmdline "${BOOT_CMDLINE}" \
    --output "$BOOT_IMG_OUT"

KEY="${PROJ_DIR}/build/testkey_rsa2048.pem"
if [ ! -f "$KEY" ]; then
    echo "==> Generating local test-only AVB key"
    bash "${PROJ_DIR}/build/generate_testkey.sh" "$KEY"
fi

echo "==> Signing boot image with AVB (SHA256_RSA2048, size=${BOOT_PART_SIZE})"
python3 "${PROJ_DIR}/build/avbtool.py" add_hash_footer \
    --image "$BOOT_IMG_OUT" \
    --partition_name boot \
    --partition_size "$BOOT_PART_SIZE" \
    --key "$KEY" \
    --algorithm SHA256_RSA2048

echo "==> Done:"
echo "    Image.gz:                 ${PROJ_DIR}/out/Image.gz"
echo "    DTB:                      ${PROJ_DIR}/out/${DTB_NAME}"
echo "    DTB (15 slots):           ${PROJ_DIR}/out/sm7125-realme-rmx2061-15slots.dtb"
echo "    initramfs:                ${PROJ_DIR}/out/initramfs.cpio.gz"
echo "    boot.img (flash via OrangeFox): ${BOOT_IMG_OUT}"
