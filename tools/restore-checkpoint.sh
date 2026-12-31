#!/usr/bin/env bash
# restore-checkpoint.sh — restore a KE7 checkpoint created by backup-gsi-checkpoint.sh
#
# Default restores the current PixelOS 16.2 (Android 16) + 4.19.325 v113 +
# Magisk 31.1 + physical SIMs state; pass an older checkpoint dir (e.g.
# backup/checkpoint-gsi-derpfest14-smooth-20261228) to restore that instead.
# Checkpoint stores small partitions raw, and super/userdata as custom
# sparse chunk streams (skips all-zero 1 MiB chunks, per-chunk CRC32).
#
# Flashing is split across the two fastboot implementations (tested layout on KE7):
#   1. LK fastboot (`is-userspace: no`) writes physical boot-chain partitions
#      (boot, dtbo, recovery, vbmeta, vbmeta_system, vbmeta_vendor, misc,
#      metadata). Tested with raw dtbo/recovery/vbmeta*/misc/metadata.
#   2. fastbootd (`is-userspace: yes`) only exposes boot/super/userdata/metadata/
#      misc; it rejects dtbo/recovery/vbmeta* with "Could not open partition".
#      We convert the chunk streams to Android sparse .simg and flash super and
#      userdata there (fastboot splits sparse images to max-download-size).
#      fastbootd sparse boot flashing was tested; a full super/userdata restore
#      has not yet been run end-to-end — verify carefully on first use.
#
# Usage:
#   tools/restore-checkpoint.sh [CHECKPOINT_DIR] [--skip-manifest] [--keep-tmp]
#
# Requires: adb + fastboot in PATH, host python3, ~20 GB free on the drive
# holding CHECKPOINT_DIR for temporary sparse images (deleted on success unless
# --keep-tmp). If the phone is hard-bricked / cannot reach fastboot, use
# tools/brom-restore-checkpoint.py (syntax-checked only; not yet run on device).
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
ADB="${ADB:-$REPO/platform-tools/adb}"
FASTBOOT="${FASTBOOT:-fastboot}"
PY="${PYTHON:-python3}"
DEFAULT_CKPT="$REPO/backup/checkpoint-pixelos16-2-v113-final-20261231"
if [[ $# -eq 0 || "${1:-}" == -* ]]; then
  CKPT="$DEFAULT_CKPT"
else
  CKPT="$1"
  shift
fi
SKIP_MANIFEST=0
KEEP_TMP=0
for a in "$@"; do
  case "$a" in
    --skip-manifest) SKIP_MANIFEST=1 ;;
    --keep-tmp) KEEP_TMP=1 ;;
    *) echo "unknown arg: $a" >&2; exit 2 ;;
  esac
done

say() { printf "\n== %s\n" "$*"; }

[ -d "$CKPT/chunks" ] || { echo "not a checkpoint dir: $CKPT" >&2; exit 1; }
[ -f "$CKPT/MANIFEST.sha256" ] || { echo "missing MANIFEST.sha256" >&2; exit 1; }

get_userns() {
  timeout 5 "$FASTBOOT" getvar is-userspace 2>&1 | tr -d '\r' |
    awk -F': ' '/is-userspace:/ {print $2; exit}' || true
}
wait_userns() {
  local want="$1" got=""
  for _ in $(seq 1 45); do
    got="$(get_userns)"
    [ "$got" = "$want" ] && return 0
    sleep 2
  done
  echo "   (last is-userspace=$got, wanted $want)" >&2
  return 1
}
wait_fastboot() {
  for _ in $(seq 1 30); do
    if timeout 5 "$FASTBOOT" devices 2>/dev/null | grep -q .; then return 0; fi
    sleep 2
  done
  return 1
}

if [ "$SKIP_MANIFEST" = 0 ]; then
  say "Verifying checkpoint MANIFEST.sha256 (takes ~1-2 min)"
  ( cd "$CKPT" && sha256sum -c MANIFEST.sha256 >/tmp/ke7-checkpoint-verify.log )
  echo "   all files OK"
fi

say "Building restore sparse images from chunk streams"
TMP="${CKPT}/restore-tmp"
mkdir -p "$TMP"
[ -f "$TMP/super.simg" ] || "$PY" "$REPO/tools/ke7_checkpoint_chunks.py" to-simg "$CKPT/chunks/super.chunks.gz" "$TMP/super.simg"
[ -f "$TMP/userdata.simg" ] || "$PY" "$REPO/tools/ke7_checkpoint_chunks.py" to-simg "$CKPT/chunks/userdata.chunks.gz" "$TMP/userdata.simg"

say "Getting phone into LK fastboot (needed for dtbo/recovery/vbmeta*)"
userns="$(get_userns)"
if [ "$userns" = "yes" ]; then
  echo "   phone is in fastbootd -> reboot bootloader"
  timeout 15 "$FASTBOOT" reboot bootloader || true
  sleep 3
elif [ "$userns" = "no" ]; then
  echo "   phone is already in LK fastboot"
else
  if "$ADB" get-state >/dev/null 2>&1; then
    echo "   adb device found -> reboot bootloader"
    "$ADB" reboot bootloader
    sleep 3
  else
    echo "!! Phone not visible via adb or fastboot." >&2
    echo "   Put it into LK fastboot (or use tools/brom-restore-checkpoint.py); see $CKPT/RESTORE.md." >&2
    exit 1
  fi
fi
wait_fastboot || { echo "!! fastboot device did not appear" >&2; exit 1; }
wait_userns no || { echo "!! Could not reach LK fastboot" >&2; exit 1; }
"$FASTBOOT" devices -l

say "Flashing boot-chain partitions in LK fastboot"
for p in boot dtbo recovery vbmeta vbmeta_system vbmeta_vendor misc metadata; do
  echo "   flash $p"
  timeout 120 "$FASTBOOT" flash "$p" "$CKPT/raw/$p.img"
done

say "Rebooting into fastbootd"
timeout 15 "$FASTBOOT" reboot fastboot
sleep 4
wait_fastboot || { echo "!! fastbootd device did not appear" >&2; exit 1; }
wait_userns yes || { echo "!! Could not reach fastbootd (is-userspace=$(get_userns))" >&2; exit 1; }
"$FASTBOOT" getvar is-userspace 2>&1 | head -2

say "Flashing super (sparse image; skips holes)"
timeout 1800 "$FASTBOOT" flash super "$TMP/super.simg"

say "Flashing userdata (sparse image; skips holes) — this is the big one"
timeout 3600 "$FASTBOOT" flash userdata "$TMP/userdata.simg"

say "Rebooting"
timeout 15 "$FASTBOOT" reboot

say "Waiting for Android"
st=""
for _ in $(seq 1 180); do
  st="$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
  [ "$st" = "1" ] && break
  sleep 2
done
if [ "$st" != "1" ]; then
  echo "!! Android did not reach boot_completed; check phone screen / adb" >&2
  exit 1
fi
sleep 8
"$ADB" shell 'su -c "echo build=\$(getprop ro.build.display.id) android=\$(getprop ro.build.version.release) kernel=\$(uname -r); echo density=\$(wm density | grep -i Override); echo printk=\$(cat /proc/sys/kernel/printk); echo macwifi=\$(cat /data/vendor/macwifi); ip link show wlan0 2>/dev/null | grep ether; echo sim=\$(getprop gsm.sim.state) op=\$(getprop gsm.operator.alpha); echo phone=\$(getprop gsm.current.phone-type); echo dt2w=\$(getprop persist.sys.phh.transsion.dt2w); echo qs_transparency=\$(settings get system qs_transparency); echo pmic_vibr=\$(cat /sys/kernel/debug/mtk_pmic/dump_pmic_reg 2>/dev/null | grep -o \"Reg\\[0x1e44\\]=0x[0-9a-f]*\"); ps -A | grep -q com.android.systemui && echo systemui=running; dumpsys isub 2>/dev/null | grep -m1 \"Active modem count\" || true"'

if [ "$KEEP_TMP" = 0 ]; then
  rm -rf "$TMP"
fi
echo
echo "Restore done. Verify both SIMs register/signal, Settings scrolling feels smooth, flashlight front/rear works, and logcat has no SystemUI crashes."
