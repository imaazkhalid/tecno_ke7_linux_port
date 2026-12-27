#!/bin/bash
# flash-gsi-ke7.sh — flash a Pixel-style GSI onto Tecno Spark 6 (KE7 / MT6768).
#
# Based on the TrebleDroid device guide for Tecno Spark 6:
#   https://github.com/TrebleDroid/treble_experimentations/wiki/Tecno-Spark-6
#
# Prerequisites:
#   - ADB + fastboot working, bootloader unlocked (orange).
#   - Run tools/save-state.sh first; full stock backups live in backup/.
#   - GSI image (uncompressed .img) as $1, e.g. a DerpFest / PixelOS arm64_bgN build.
#
# Working path verified on KE7 (2026-12-27):
#   1. LK fastboot (`adb reboot bootloader`): disable AVB with stock vbmeta.
#   2. fastbootd (`fastboot reboot fastboot`): delete product + system from super,
#      recreate system with the large size below, flash the GSI, `-w`, reboot.
#   LK fastboot rejects some fastbootd-only logical partition commands, so the
#   two steps must not be merged.
#
# WARNING: wipes /data (userdata + cache). Never write NVRAM/calibration/preloader.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
GSI="${1:?usage: flash-gsi-ke7.sh <gsi.img>}"
VB_META="$REPO/backup/android-all-20261031-1945/vbmeta.img"
SYSTEM_SIZE="${SYSTEM_SIZE:-4658950144}"   # arm64_bgN DerpFest 14 image size (bytes)

[ -f "$GSI" ] || { echo "GSI not found: $GSI" >&2; exit 1; }
[ -f "$VB_META" ] || { echo "Stock vbmeta not found: $VB_META" >&2; exit 1; }

echo "== Device check (LK fastboot)"
fastboot devices -l
[ "$(fastboot getvar unlocked 2>&1 | awk '{print $NF}')" = "yes" ] || {
  echo "Bootloader locked" >&2; exit 1;
}

echo "== Disable AVB verification in LK fastboot (stock vbmeta with flags)"
if [ "$(fastboot getvar is-userspace 2>&1 | awk '{print $NF}')" = "yes" ]; then
  echo "In fastbootd; for vbmeta step run: adb reboot bootloader" >&2; exit 1;
fi
fastboot --disable-verity --disable-verification flash vbmeta "$VB_META"

echo "== Enter fastbootd"
fastboot reboot fastboot
fastboot wait-for-device 2>/dev/null || true
for _ in $(seq 1 30); do
  [ "$(fastboot getvar is-userspace 2>&1 | awk '{print $NF}')" = "yes" ] && break
  sleep 2
done
[ "$(fastboot getvar is-userspace 2>&1 | awk '{print $NF}')" = "yes" ] || {
  echo "Did not reach fastbootd" >&2; exit 1;
}

echo "== Free space in super by removing stock system + product"
fastboot delete-logical-partition product || true
fastboot delete-logical-partition system || true

echo "== Recreate system logical partition ($SYSTEM_SIZE bytes)"
fastboot create-logical-partition system "$SYSTEM_SIZE"

echo "== Flash GSI to system"
fastboot flash system "$GSI"

echo "== Wipe userdata / cache (factory reset)"
fastboot -w

echo "== Reboot"
fastboot reboot
echo "Done. First boot can take 5-10 minutes."
