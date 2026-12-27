#!/usr/bin/env bash
# restore-android-after-gsi.sh — return KE7 to the rooted Android 10 state
# (Magisk 31.1, stock super, stock AVB) after a GSI experiment.
#
# Uses fastbootd (is-userspace: yes) so no BROM/battery-pull is needed.
# Never touches NVRAM/NVDATA/PERSIST/PROTECT/OTP/preloader/LK — the
# IMEI and calibration data stay intact. /data is wiped (fresh state).
#
# Backups used (all SHA-256 verified in their MANIFEST.sha256):
#   backup/android-all-20261031-1945/{boot,recovery,vbmeta,vbmeta_system,vbmeta_vendor,dtbo}.img
#   backup/android-full-20261031-132104/super.img.zst
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
A="$REPO/backup/android-all-20261031-1945"
F="$REPO/backup/android-full-20261031-132104"
SUPER_RAW="$F/super.img"

echo "== Device check (fastbootd)"
fastboot devices -l
[ "$(fastboot getvar is-userspace 2>&1 | awk '{print $NF}')" = "yes" ] || {
  echo "Need fastbootd: adb reboot bootloader && fastboot reboot fastboot" >&2; exit 1;
}

if [ ! -f "$SUPER_RAW" ]; then
  echo "== Decompressing super.img.zst onto the external drive"
  zstd -d -f "$F/super.img.zst" -o "$SUPER_RAW"
fi

echo "== Restoring stock super + boot chain"
fastboot flash super "$SUPER_RAW"
fastboot flash boot "$A/boot.img"
fastboot flash recovery "$A/recovery.img"
fastboot flash dtbo "$A/dtbo.img"
fastboot flash vbmeta "$A/vbmeta.img"
fastboot flash vbmeta_system "$A/vbmeta_system.img"
fastboot flash vbmeta_vendor "$A/vbmeta_vendor.img"

echo "== Wiping userdata / cache"
fastboot -w

echo "== Rebooting to rooted Android"
fastboot reboot
echo "Done. Verify with: adb shell su -c id"
