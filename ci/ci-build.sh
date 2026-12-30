#!/usr/bin/env bash
# CI build script: patches the sm7125-mainline/linux tree and builds
# Image.gz, DTB, initramfs, and boot.img for Realme 6 Pro (RMX2061).
set -euo pipefail

SRC_DIR="${SRC_DIR:-/workspace/src}"
PROJ_DIR="${PROJ_DIR:-/workspace}"
PATCH="${PROJ_DIR}/patches/0001-rmx2061-mainline-bringup.patch"

echo "==> Checking out sm7125-mainline/linux @ sm7125-7.4.0-next-20261113"
rm -rf "$SRC_DIR"
git clone --depth 1 --branch sm7125-7.4.0-next-20261113 \
    https://github.com/sm7125-mainline/linux.git "$SRC_DIR"

echo "==> Installing RMX2061 DTS + ABL stubs"
cp "${PROJ_DIR}/dts/sm7125-realme-rmx2061.dts" \
   "${SRC_DIR}/arch/arm64/boot/dts/qcom/sm7125-realme-rmx2061.dts"
cp "${PROJ_DIR}/dts/abl_compat_stubs.dtsi" \
   "${SRC_DIR}/arch/arm64/boot/dts/qcom/abl_compat_stubs.dtsi"
if ! grep -q "sm7125-realme-rmx2061.dtb" \
        "${SRC_DIR}/arch/arm64/boot/dts/qcom/Makefile"; then
    echo 'dtb-$(CONFIG_ARCH_QCOM) += sm7125-realme-rmx2061.dtb' \
        >> "${SRC_DIR}/arch/arm64/boot/dts/qcom/Makefile"
fi

echo "==> Applying bring-up patch"
if patch -d "$SRC_DIR" -p1 -R --dry-run < "$PATCH" >/dev/null 2>&1; then
    echo "    already applied"
else
    patch -d "$SRC_DIR" -p1 -F3 < "$PATCH"
fi

echo "==> Configuring kernel"
mkdir -p "${PROJ_DIR}/kbuild"
"${SRC_DIR}/scripts/kconfig/merge_config.sh" -m -O "${PROJ_DIR}/kbuild" \
    <(echo "CONFIG_ARCH_QCOM=y") 2>/dev/null || true
make -C "$SRC_DIR" O="${PROJ_DIR}/kbuild" ARCH=arm64 defconfig
"${SRC_DIR}/scripts/kconfig/merge_config.sh" -m -O "${PROJ_DIR}/kbuild" \
    "${PROJ_DIR}/kbuild/.config" "${SRC_DIR}/arch/arm64/configs/sm7125.config"
"${SRC_DIR}/scripts/kconfig/merge_config.sh" -m -O "${PROJ_DIR}/kbuild" \
    "${PROJ_DIR}/kbuild/.config" "${PROJ_DIR}/configs/rmx2061.fragment"
make -C "$SRC_DIR" O="${PROJ_DIR}/kbuild" ARCH=arm64 olddefconfig

echo "==> Building Image.gz + DTB"
NPROC="$(nproc)"
make -C "$SRC_DIR" -j"$NPROC" O="${PROJ_DIR}/kbuild" ARCH=arm64 \
    DTC_FLAGS="-" qcom/sm7125-realme-rmx2061.dtb
make -C "$SRC_DIR" -j"$NPROC" O="${PROJ_DIR}/kbuild" ARCH=arm64 Image.gz

mkdir -p "${PROJ_DIR}/out"
cp "${PROJ_DIR}/kbuild/arch/arm64/boot/Image.gz" "${PROJ_DIR}/out/Image.gz"
cp "${PROJ_DIR}/kbuild/arch/arm64/boot/dts/qcom/sm7125-realme-rmx2061.dtb" \
   "${PROJ_DIR}/out/sm7125-realme-rmx2061.dtb"

python3 - "${PROJ_DIR}/out" <<'PY'
import sys
from pathlib import Path
out = Path(sys.argv[1])
dtb = (out / "sm7125-realme-rmx2061.dtb").read_bytes()
(out / "sm7125-realme-rmx2061-15slots.dtb").write_bytes(dtb * 15)
PY

echo "==> Building initramfs"
bash "${PROJ_DIR}/build-initramfs.sh" > "${PROJ_DIR}/out/initramfs.cpio.gz"

echo "==> Packing boot.img"
BOOT_CMDLINE="console=ttyMSM0,115200n8 earlycon fbcon=font:TER16x32"
python3 "${PROJ_DIR}/build/mkbootimg.py" \
    --kernel "${PROJ_DIR}/out/Image.gz" \
    --ramdisk "${PROJ_DIR}/out/initramfs.cpio.gz" \
    --dtb "${PROJ_DIR}/out/sm7125-realme-rmx2061-15slots.dtb" \
    --cmdline "${BOOT_CMDLINE}" \
    --output "${PROJ_DIR}/out/rmx2061-mainline-boot.img"

echo "==> Done"
ls -lh "${PROJ_DIR}/out/"
