# Panduan Uji & Flash — Realme 6 Pro (RMX2061) mainline 7.4

> **Peringatan**: ini build **eksperimental**. Selalu backup partisi `boot`
> dulu. Semua data di perangkat bisa hilang jika salah langkah.

## Artefak yang siap di-flash

| File | Keterangan |
|---|---|
| `out/rmx2061-mainline-7.4-<timestamp>.zip` | **AnyKernel3 zip** — flash langsung dari OrangeFox (Install → pilih zip). Isi: Image.gz (zImage), DTB 15-slot (dtb.img), initramfs rescue (ramdisk-new.cpio.gz) |
| `out/rmx2061-mainline-boot.img` | **boot.img** (header v2, Image.gz + DTB 15-slot + initramfs rescue, AVB-signed 64 MB) — alternatif flash via Install Image → Boot |
| `out/vbmeta-disabled.img` | vbmeta kosong (flags=2, disabled) jika perlu untuk melewati verifikasi AVB |
| `out/Image.gz` | kernel saja (18 MB) |
| `out/sm7125-realme-rmx2061.dtb` | DTB tunggal |
| `out/sm7125-realme-rmx2061-15slots.dtb` | DTB 15-slot (dipakai di boot.img) |
| `out/initramfs.cpio.gz` | initramfs rescue (busybox + telnetd + httpd) |
| `out/SHA256SUMS.txt` | checksum semua artefak |

Verifikasi checksum sebelum flash:

```sh
cd out && sha256sum -c SHA256SUMS.txt
```

## 0. Backup partisi boot stock (WAJIB)

Di OrangeFox (Recovery → Terminal) atau dari adb/fastboot:

```sh
# Dari shell Android/TWRP dengan root, atau OrangeFox Terminal:
dd if=/dev/block/bootdevice/by-name/boot of=/sdcard/stock-boot.img
# lalu tarik ke PC:
adb pull /sdcard/stock-boot.img
```

Simpan `stock-boot.img` baik-baik. Untuk kembali ke Android:
`fastboot flash boot stock-boot.img` (atau restore dari OrangeFox).

## 1. Flash via OrangeFox Recovery

1. Salin `out/rmx2061-mainline-7.4-<timestamp>.zip` (atau `rmx2061-mainline-boot.img`) ke microSD / memory internal.
2. Boot ke OrangeFox (Volume Up + Power → Recovery).
3. Menu **Install** → pilih file `.zip` (recommended, otomatis target partisi boot).
   Atau **Install** → **Install Image** → pilih `rmx2061-mainline-boot.img` → partisi **Boot**.
4. Swipe untuk konfirmasi.
6. (Opsional) Jika device menolak boot karena AVB, reboot ke OrangeFox lagi,
   **Install Image** → `vbmeta-disabled.img` → partisi **VBMeta**
   (atau ungkap "AVB/Verity" di menu).
7. Reboot → **ke System**.

## 2. Apa yang diharapkan setelah reboot

Boot image ini **bukan Android** — isinya kernel mainline 7.4 + initramfs
rescue minimal (busybox). Tidak ada Android/system yang bisa di-boot.
Yang terjadi saat boot:

- Serial console aktif di **uart8** (`0xa88000`, GPIO 44/45, 115200 8N1).
  Pasang kabel UART USB (3.3 V) ke TX/RX/GND untuk melihat log.
- Jika **panel tidak menyala** (C-PHY / driver display belum sempurna),
  ini normal untuk bring-up awal. Fokus ke log serial.
- Jika **USB RNDIS** up: phone muncul sebagai interface USB Ethernet
  `usb0`, host butuh IP `172.16.42.2/24`, lalu:
  - `telnet 172.16.42.1` → shell
  - `http://172.16.42.1/` → `dmesg.txt`, `compatible.txt`, `version.txt`
- Jika display hidup, terminal framebuffer (fbcon) menampilkan log boot.

## 3. Yang perlu diambil dari sesi uji

Jangan lupa capture:

```sh
# via serial console atau telnet 172.16.42.1:
dmesg > /tmp/dmesg.txt
cat /proc/device-tree/compatible
cat /proc/cpuinfo
ls /sys/class/udc/*/state
cat /proc/interrupts
cat /sys/kernel/debug/device_component/* 2>/dev/null
ls /sys/bus/platform/drivers/ | grep -E "dsi|panel|msm"
```

Kirimkan `dmesg.txt` lengkap dan hasil `cat /proc/device-tree/compatible`.

## 4. Mengembalikan ke Android

Dari OrangeFox (Restore boot dari backup) atau fastboot:

```sh
fastboot flash boot stock-boot.img
fastboot reboot
```

Jika sudah mem-flash vbmeta-disabled, flash balik vbmeta stock bila ada
backup, atau biarkan (disabled vbmeta biasanya aman).

## 5. Yang sudah terbukti terkompilasi

- `Image.gz` 18 MB — build penuh sukses, tanpa error
- `sm7125-realme-rmx2061.dtb` — compile, console di serial0 (uart8)
- Driver terpasang built-in: `DRM_MSM`, `DSI_10NM_PHY`, `PANEL_NOVATEK_NT36672C`,
  `TOUCHSCREEN_NT36XXX_SPI`, `BATTERY_QCOM_QG`, `CHARGER_QCOM_SMB5`,
  `ATH10K_SNOC`, `QRTR`, `USB_DWC3_QCOM`, `USB_CONFIGFS_RNDIS`
- C-PHY path baru untuk PHY 10nm (`dsi_phy_10nm.c`) — belum untested di HW

## 6. Batasan / belum selesai

- **C-PHY display**: kode enable sudah ditulis (GLBL_CTRL bit6, timing C-PHY,
  PLL CMODE, byteclk /7, pclk_src=3), tetapi **belum pernah diuji hardware**.
  Jika layar tetap gelap, log serial akan menunjukkan register/write mana yang
  gagal.
- **TFA9874 speaker amp**: driver mainline hanya TFA989x/TFA9865/9879; TFA9874
  butuh firmware `tfa98xx.cnt` + driver downstream (~10k baris). Belum ada.
- **STM8S VOOC fast-charge**: driver OPPO proprietary; belum di-port.
- **Kamera**: hanya HI846 yang ada driver mainline; S5KGW1/IMX471/S5K3M5SX/
  GC8054/GC2375H belum ada.
- **Fingerprint, NFC, sensor**: belum.
- **Touch**: driver `nt36xxx` sudah di-backport dan terkompilasi, tapi butuh
  firmware `FW_NT36672C_NF_JDI.img` (dari vendor blobs) di `/lib/firmware`.
