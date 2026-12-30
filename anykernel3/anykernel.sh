### AnyKernel3 Ramdisk Mod Script
## Realme 6 Pro (RMX2061 / SM7125) — Mainline Linux 7.4
## Based on osm0sis @ xda-developers

### AnyKernel setup
# global properties
properties() { '
kernel.string=RMX2061 Mainline 7.4
do.devicecheck=1
do.modules=0
do.systemless=1
do.cleanup=1
do.cleanuponabort=0

# Supported devices
device.name1=RMX2061
device.name2=rmx2061
device.name3=realme6pro
device.name4=atoll
device.name5=reatoll

# Supported Android versions
supported.versions=12-17
supported.patchlevels=
supported.vendorpatchlevels=
'; } # end properties


### AnyKernel install
## boot files attributes
boot_attributes() {
  set_perm_recursive 0 0 755 644 $RAMDISK/*;
  set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;
} # end attributes


# boot shell variables
# Realme 6 Pro (RMX2061, atoll) — A-only device
BLOCK=/dev/block/bootdevice/by-name/boot;
IS_SLOT_DEVICE=0;   # A-only
RAMDISK_COMPRESSION=auto;
PATCH_VBMETA_FLAG=auto;


# import functions/variables and setup patching - see for reference (DO NOT REMOVE)
. tools/ak3-core.sh;

# boot install
# split_boot: unpack the existing boot partition so flash_boot can
# repack it with our kernel, 15-slot DTB, and rescue initramfs.
#
# NOTE: we call flash_boot() directly (NOT write_boot()) because
# write_boot() first runs repack_ramdisk(), which would rebuild the
# ramdisk from the *stock* boot image instead of our rescue initramfs.
split_boot;

ui_print " " "  >> Installing RMX2061 Mainline Linux 7.4..." " ";

# The mainline kernel is shipped as Image.gz under the conventional
# zImage name; flash_boot() picks it up from $AKHOME.
if [ -f "$AKHOME/zImage" ]; then
  ui_print "     kernel: Image.gz";
fi

# 15-slot DTB array for Realme ABL (slot-selected DT).
if [ -f "$AKHOME/dtb.img" ]; then
  ui_print "     dtb: sm7125-realme-rmx2061-15slots.dtb";
fi

# Rescue initramfs (cpio.gz) - flash_boot() prefers ramdisk-new.cpio*
if [ -f "$AKHOME/ramdisk-new.cpio.gz" ]; then
  ui_print "     ramdisk: rescue initramfs";
fi

flash_boot;
ui_print " " "  >> Done. RMX2061 Mainline 7.4 installed." " ";
## end boot install


## init_boot files attributes
#init_boot_attributes() {
#  set_perm_recursive 0 0 755 644 $RAMDISK/*;
#  set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;
#} # end attributes
