#!/bin/bash
# flash-gsi-ke7.sh — flash a Pixel-style GSI onto Tecno Spark 6 (KE7 / MT6768).
#
# Based on the TrebleDroid device guide for Tecno Spark 6:
#   https://github.com/TrebleDroid/treble_experimentations/wiki/Tecno-Spark-6
#
# Prerequisites:
#   - ADB + fastboot working, bootloader unlocked (orange), `fastboot reboot fastboot`
#     reaches fastbootd (`is-userspace: yes`).
#   - Run tools/save-state.sh first; full stock backups live in backup/.
#   - GSI image (uncompressed .img) as $1, e.g. a DerpFest / PixelOS arm64_bgN build.
#
# WARNING: wipes /data (userdata + cache). Never write NVRAM/calibration/preloader.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
GSI="${1:?usage: flash-gsi-ke7.sh <gsi.img>}"
VB_META="$REPO/backup/android-all-20261031-1945/vbmeta.img"

[ -f "$GSI" ] || { echo "GSI not found: $GSI" >&2; exit 1; }
[ -f "$VB_META" ] || { echo "Stock vbmeta not found: $VB_META" >&2; exit 1; }

echo "== Device check"
fastboot devices -l
[ "$(fastboot getvar is-userspace 2>&1 | awk '{print $NF}')" = "yes" ] || {
  echo "Need fastbootd: adb reboot bootloader && fastboot reboot fastboot" >&2; exit 1;
}
[ "$(fastboot getvar unlocked 2>&1 | awk '{print $NF}')" = "yes" ] || {
  echo "Bootloader locked" >&2; exit 1;
}

echo "== Disable AVB verification (stock vbmeta with flags)"
fastboot --disable-verity --disable-verification flash vbmeta "$VB_META"

echo "== Free space in super by removing stock system + product"
fastboot delete-logical-partition product || true
fastboot delete-logical-partition system || true

echo "== Flash GSI to system"
fastboot flash system "$GSI"

echo "== Wipe userdata / cache (factory reset)"
fastboot -w

echo "== Reboot"
fastboot reboot
echo "Done. First boot can take 5-10 minutes."
