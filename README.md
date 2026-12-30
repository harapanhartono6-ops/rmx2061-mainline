# Mainline Linux 7.4 untuk Realme 6 Pro (RMX2061 / SM7125)

Port **Linux mainline 7.4** (`sm7125-mainline/linux`, branch
`sm7125-7.4.0-next-20261113`, commit `b609c8409`) untuk **Realme 6 Pro
(RMX2061, kode proyek OPPO `19721`)**.

Basis: [adinetech/realme-8-pro-mainline](https://github.com/adinetech/realme-8-pro-mainline)
(RMX3081 / project `206B1`) — SoC SM7125 sama, tapi **hardware RMX2061
berbeda cukup jauh** (lihat tabel di bawah), jadi DTS, panel, touch, audio,
dan charger ditulis ulang / di-porting ulang.

## Struktur proyek

```
rmx2061-mainline/
├── build.sh                          # build reproduktif sampai boot.img
├── build-initramfs.sh                # initramfs rescue (busybox + RNDIS/telnetd)
├── build-anykernel3.sh               # buat zip AnyKernel3 flashable
├── anykernel3/                       # skeleton AnyKernel3 + anykernel.sh RMX2061
├── TESTING.md                        # panduan flash OrangeFox + ambil log
├── initramfs/init                    # init rescue shell
├── configs/rmx2061.fragment          # kernel config fragment RMX2061
├── dts/
│   ├── sm7125-realme-rmx2061.dts     # DTS kanonik RMX2061
│   └── abl_compat_stubs.dtsi         # stub phandle untuk overlay ABL dtbo[17]
├── drivers/
│   ├── panel/panel-novatek-nt36672c.c   # driver panel NT36672C (C-PHY, 3 lane)
│   ├── touch/nt36xxx_{core,spi}.c       # driver touch Novatek NT36XXX SPI
│   └── power/qcom_smb5_charger.c        # driver charger PM6150 SMB5
├── patches/0001-rmx2061-mainline-bringup.patch
└── src/                              # kernel tree (sudah ter-patch)
```

## Perbedaan hardware RMX2061 (19721) vs RMX3081 (206B1)

Diverifikasi dari `arch/arm64/boot/dts/19721/` (Muse, kernel 4.14):

| Subsystem | RMX3081 (206B1, acuan) | RMX2061 (19721, target) |
|---|---|---|
| Display | Samsung AMS643XY01 AMOLED 60 Hz, D-PHY 4 lane | **Novatek NT36672C** 1080x2400 LCD, **C-PHY 3 lane** (JDI/BOE) |
| Panel supply | vddio + vci (internal) | vddio + **LAB/IBB dari PM6150L LCDB** + WLED backlight |
| Touch | FocalTech FT5426 (i2c7) | **Novatek NT36672C** in-cell **SPI** (spi10, GPIO 8/9, CS gpio89) |
| Audio amp | Awinic AW88261 @ i2c0 (0x35) | **NXP TFA9874** @ i2c5 (0x34), reset TLMM 51, IRQ 68 |
| Fuel gauge | PM6150 QG saja | PM6150 QG + **TI BQ27541** @ i2c9 (0x55) |
| Fast charge | Southchip SC8541 (i2c5 0x65) | **OPPO STM8S VOOC MCU** @ i2c9 (0x26) |
| Kamera utama | HI846 (ultrawide) | **S5KGW1** + IMX471 + S5K3M5SX + HI846 + GC8054 + GC2375H |
| Modem region | `0x93c00000` | **`0x86000000`** |
| Baterai | 4.505 Ah, 4.45 V | **4.21 Ah, 4.35 V** (`qcom,batt_capacity_mah`) |
| RAM/NPU/ADSP | sama | sama |

## Status

### Sudah dikerjakan dan terkompilasi ✅
- **DTS RMX2061** (`sm7125-realme-rmx2061.dts`) — compile bersih via `dtc`
- **Driver panel** `panel-novatek-nt36672c.c` (init sequence C-PHY dari
  downstream, regulator vddio/lab/ibb, backlight, reset sequence)
- **Driver touch** `nt36xxx_spi.c` + `nt36xxx_core.c` (backport dari branch
  `next` 6.11 → API 7.4, sudah compile)
- **Driver charger** `qcom_smb5_charger.c` + binding `qcom,pm6150-charger.yaml`
- **qcom_qg** dengan OCV table, coulomb counting, SDAM persistence, IRQ
- **Patch ABL** (`0007`/`0018`: blacklist `qcom,atoll-ab` untuk TZMem + UBWC)
- **patch wifi PMF** (`0015`), **PM8008 regulator-only** (`0002`)
- **Config fragment** RMX2061
- **Build penuh berhasil**: `Image.gz` 18 MB, DTB 114 KB
- **LCDB** (`pm6150l_lcdb`) ditambahkan ke `pm6150l.dtsi`

### Baru: C-PHY 10nm + boot.img siap flash ✅
- **C-PHY support untuk `dsi_phy_10nm.c`** sudah diimplementasikan:
  - `dsi_phy_10nm.c`: C-PHY enable path (`GLBL_CTRL` bit 6, `VREG_CTRL` 0x59,
    layout register timing C-PHY, `LANE_CTRL0 = 0x07` untuk 3 trio, lane
    settings C-PHY), `PLL_CMODE = 0x00`, byte clock /7,
    `post_vco_div3_5` (`*2/7`) dengan `pclk_src` mux = 3
  - `dsi_phy.c`: `msm_dsi_cphy_timing_calc_v3()` (timing C-PHY PHY v3.0/10nm)
  - **Belum diuji di hardware** — kode terkompilasi bersih, siap uji.
- **Debug console** di `uart8` (`0xa88000`, GPIO 44/45, `ttyMSM0`,
  `stdout-path = "serial0:115200n8"`), `earlycon` aktif.
- **initramfs rescue**: busybox + shell serial + **USB RNDIS** (`172.16.42.1`)
  + **telnetd** (port 23) + **httpd** (port 80, `/www/dmesg.txt`).
- **boot.img siap flash**: `out/rmx2061-mainline-boot.img` (header v2,
  64 MB, AVB-signed) + `out/vbmeta-disabled.img`.
- **Zip AnyKernel3 flashable**: `out/rmx2061-mainline-7.4-<timestamp>.zip`
  — flash langsung dari OrangeFox (Install → pilih zip), isi: Image.gz (zImage),
  DTB 15-slot (dtb.img), initramfs rescue (ramdisk-new.cpio.gz).
- Panduan uji: **`TESTING.md`**.

### Blocker & belum selesai ⚠️
1. **C-PHY 10nm belum diuji di hardware** — kode sudah ada, perlu verifikasi
   log serial saat flash pertama. Jika layar tetap gelap, periksa dmesg
   (register PHY, PLL lock, panel probe).
2. **TFA9874 belum ada driver di mainline** — hanya TFA989x/TFA9865/9879.
   TFA9874 butuh firmware `tfa98xx.cnt` dan driver downstream `tfa98xx`
   (~10k baris dengan DSP). Sementara: speaker belum bunyi (headphone via
   WCD9375 sudah siap).
3. **STM8S VOOC fast-charge** — driver downstream OPPO proprietary; belum
   di-port. Charger dasar PM6150 SMB5 sudah jalan.
4. **Kamera** — hanya HI846 yang ada driver mainline; S5KGW1, S5K3M5SX,
   IMX471, GC8054, GC2375H perlu driver baru. PM8008 sudah siap.
5. **Fingerprint, NFC, sensor** — belum (belum ada driver mainline untuk
   Goodix optical & oplus sensor).
6. **Belum di-flash ke perangkat nyata** — belum ada verifikasi hardware.
   Urutan verifikasi: boot → UART console (uart8) → DTB → display (C-PHY) →
   touch → audio → charger.
7. **Touch** butuh firmware `FW_NT36672C_NF_JDI.img` di `/lib/firmware`
   (ambil dari vendor blobs lewat `proprietary-files.txt`).

## Build

Host aarch64 native (no cross-compile needed):

```bash
sudo apt-get install build-essential bc flex bison python3 libssl-dev \
                     libelf-dev cpio kmod device-tree-compiler
./build.sh
```

Output di `out/`:
- `Image.gz`
- `sm7125-realme-rmx2061.dtb`
- `sm7125-realme-rmx2061-15slots.dtb` (15-slot array untuk boot.img)
- `initramfs.cpio.gz` (rescue shell + RNDIS/telnetd/httpd)
- `rmx2061-mainline-boot.img` (siap di-flash via OrangeFox)
- `rmx2061-mainline-7.4-<timestamp>.zip` (AnyKernel3, flash via recovery)
- `vbmeta-disabled.img`
- `SHA256SUMS.txt`

## Catatan teknis penting

- **ABL `dtbo[17]`**: seperti RMX3081, bootloader Realme menerapkan overlay
  yang mengganti root `/compatible` menjadi `qcom,atoll-ab-idp`, sehingga
  `qcom,sm7125` tidak cocok. Patch `0007` + `0018` menangani ini.
- **15-slot DTB**: ABL Realme memilih DTB berdasarkan slot; array DTB
  diulang 15 kali (sama seperti RMX3081).
- **Project ID**: RMX2061 = `19721`. Di downstream tertulis
  `oppo,dtsi_no = <19721>` (`0x4d09`).
- **Panel**: JDI dan BOE sama-sama NT36672C; timing identik 1080x2400 60 Hz,
  berbeda sedikit di init sequence (0x28 0x0A vs 0xFD).
- **Bahasa downstream**: semua data hardware diambil dari
  `arch/arm64/boot/dts/19721/` di repo Muse (kernel 4.14.357).
