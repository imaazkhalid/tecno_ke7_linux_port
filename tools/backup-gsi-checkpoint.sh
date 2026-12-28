#!/bin/bash
# backup-gsi-checkpoint.sh — make a verified checkpoint of the working GSI state.
#
# Captures:
#   - raw images of all small partitions (boot, dtbo, vbmeta*, recovery, lk, NV,
#     cache, esp, tranfs, ...)
#   - GPT primary/backup
#   - super and userdata via tools/ke7_sparse_tool.arm64 (skips all-zero 1 MiB
#     chunks, per-chunk CRC32) compressed with device gzip (-1)
#   - metadata (props, packages, settings, Magisk state, partition table, MAC file)
#
# Uses `adb shell -T` (raw socket, no PTY) for binary streams. Note: this adb
# build's `exec-out` unexpectedly allocates a PTY; `shell -T` does not.
#
# Usage: tools/backup-gsi-checkpoint.sh [label]
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
ADB="${ADB:-$REPO/platform-tools/adb}"
TOOL="$REPO/tools/ke7_sparse_tool.arm64"
LABEL="${1:-gsi}"
OUT="${OUT:-$REPO/backup/checkpoint-${LABEL}-$(date +%Y%m%d-%H%M%S)}"
LOG="${LOG:-/tmp/opencode/checkpoint_${LABEL}_$(date +%Y%m%d-%H%M%S).log}"
exec >>"$LOG" 2>&1
echo "=== checkpoint build start $(date -Is) -> $OUT"

if [ -e "$OUT" ]; then echo "!! output already exists: $OUT"; exit 1; fi
mkdir -p "$OUT"/{raw,chunks,gpt,meta,tools}
cp "$TOOL" "$OUT/tools/ke7_sparse_tool.arm64"
cp "$REPO/tools/ke7_sparse_tool.c" "$OUT/tools/"
cp "$REPO/tools/ke7_checkpoint_chunks.py" "$OUT/tools/"
cp "$REPO/tools/ke7-vibrate-boost.py" "$OUT/tools/" 2>/dev/null || true
cp "$REPO/docs/checkpoint.md" "$OUT/RESTORE.md" 2>/dev/null || true
chmod 755 "$OUT/tools/ke7_sparse_tool.arm64" "$OUT/tools/ke7_checkpoint_chunks.py" "$OUT/tools/ke7-vibrate-boost.py" 2>/dev/null || true

say() { echo; echo "== $* ($(date +%T))"; }

say "device / prerequisites"
"$ADB" devices | sed -n '2p'
"$ADB" shell -T 'su -c id' | grep -q uid=0
"$ADB" push "$TOOL" /data/local/tmp/ke7_sparse_tool >/dev/null
"$ADB" shell -T 'su -c "chmod 755 /data/local/tmp/ke7_sparse_tool"'

say "metadata"
"$ADB" shell -T 'su -c "getprop"' > "$OUT/meta/getprop.txt"
"$ADB" shell -T 'su -c "uname -a; cat /proc/version"' > "$OUT/meta/kernel.txt"
"$ADB" shell -T 'su -c "dumpsys isub 2>/dev/null"' > "$OUT/meta/isub.txt" || true
"$ADB" shell -T 'su -c "pm list packages -f 2>/dev/null"' > "$OUT/meta/packages.txt" || true
for ns in global secure system; do
  "$ADB" shell -T "su -c 'settings list $ns 2>/dev/null'" > "$OUT/meta/settings_$ns.txt" || true
done
"$ADB" shell -T 'su -c "ls -la /data/adb/modules /data/adb/service.d /data/adb/post-fs-data.d 2>/dev/null; echo ===; cat /data/adb/modules/ke7_smooth_fix/module.prop 2>/dev/null; echo ===; cat /data/adb/modules/ke7_smooth_fix/post-fs-data.sh 2>/dev/null; echo ===; cat /data/adb/ke7_smooth_fix.log 2>/dev/null"' > "$OUT/meta/magisk_state.txt" || true
"$ADB" shell -T 'su -c "cat /proc/partitions; echo; cat /proc/mounts"' > "$OUT/meta/partitions_mounts.txt" || true
"$ADB" shell -T 'su -c "ls -lZ /data/vendor/macwifi 2>/dev/null; cat /data/vendor/macwifi 2>/dev/null; echo; ls -la /data/adb/modules 2>/dev/null"' > "$OUT/meta/wifi_mac_and_modules.txt" || true
"$ADB" shell -T 'su -c "logcat -d -b crash -t 100 2>/dev/null"' > "$OUT/meta/crash_tail.txt" || true

say "GPT"
GBS=$( "$ADB" shell -T 'su -c "cat /sys/class/block/mmcblk0/size"' | tr -d '\r' )
echo "mmcblk0 sectors=$GBS"
"$ADB" shell -T 'su -c "dd if=/dev/block/mmcblk0 bs=512 count=34 2>/dev/null"' > "$OUT/gpt/gpt_primary.img"
"$ADB" shell -T "su -c 'dd if=/dev/block/mmcblk0 bs=512 skip=$((GBS - 33)) count=33 2>/dev/null'" > "$OUT/gpt/gpt_backup.img"

say "raw partitions"
RAW_PARTS="boot boot_para cache dtbo esp expdb flashinfo frp gz1 gz2 lk lk2 logo md1img md_udc metadata misc nvcfg nvdata nvram otp para persist proinfo protect1 protect2 recovery scp1 scp2 sec1 seccfg spmfw sspm_1 sspm_2 tee1 tee2 tkv tranfs vbmeta vbmeta_system vbmeta_vendor"
for p in $RAW_PARTS; do
  printf "  %-16s " "$p"
  ok=0
  for attempt in 1 2; do
    rm -f "$OUT/raw/$p.img"
    if timeout 240 "$ADB" shell -T "su -c 'dd if=/dev/block/by-name/$p bs=4M 2>/dev/null'" > "$OUT/raw/$p.img"; then
      sz=$(stat -c %s "$OUT/raw/$p.img")
      if [ "$sz" -gt 0 ]; then ok=1; break; fi
    fi
    echo "(attempt $attempt failed/timeout; retrying) "
    sleep 2
  done
  if [ "$ok" != 1 ]; then echo "!! failed raw dump $p"; exit 1; fi
  echo "$sz bytes"
done
for dev in mmcblk0boot0 mmcblk0boot1; do
  printf "  %-16s " "$dev"
  if timeout 60 "$ADB" shell -T "su -c 'dd if=/dev/block/$dev bs=1M 2>/dev/null'" > "$OUT/raw/$dev.img"; then
    echo "$(stat -c %s "$OUT/raw/$dev.img") bytes"
  else
    rm -f "$OUT/raw/$dev.img"; echo "skipped"
  fi
done

say "sparse chunk dumps (super, userdata)"
for p in super userdata; do
  tmo=1200; [ "$p" = "userdata" ] && tmo=3600
  echo "dumping $p -> chunks/$p.chunks.gz ($(date +%T))"
  "$ADB" shell -T 'su -c "sync; sync; sync"' || true
  rm -f "$OUT/chunks/$p.chunks.gz" 2>/dev/null || true
  if ! timeout "$tmo" "$ADB" shell -T "su -c '/data/local/tmp/ke7_sparse_tool dump /dev/block/by-name/$p 2>/data/local/tmp/ke7_$p.dump.err | gzip -1'" > "$OUT/chunks/$p.chunks.gz"; then
    echo "!! dump failed/timeout for $p"
    "$ADB" shell -T "su -c 'cat /data/local/tmp/ke7_$p.dump.err 2>/dev/null'" > "$OUT/meta/$p.dump.err" || true
    exit 1
  fi
  "$ADB" shell -T "su -c 'cat /data/local/tmp/ke7_$p.dump.err 2>/dev/null'" > "$OUT/meta/$p.dump.err" || true
  "$ADB" shell -T "su -c 'rm -f /data/local/tmp/ke7_$p.dump.err'" || true
  ls -lh "$OUT/chunks/$p.chunks.gz"
  cat "$OUT/meta/$p.dump.err"
  echo "verifying $p chunk stream (gzip + per-chunk CRC32)..."
  python3 "$REPO/tools/ke7_checkpoint_chunks.py" info "$OUT/chunks/$p.chunks.gz" --verify | tee "$OUT/meta/$p.chunks.info.txt"
done

say "manifest"
"$ADB" shell -T 'su -c "sha256sum /dev/block/by-name/boot /dev/block/by-name/dtbo /dev/block/by-name/vbmeta /dev/block/by-name/vbmeta_system /dev/block/by-name/vbmeta_vendor /dev/block/by-name/recovery /dev/block/by-name/lk /dev/block/by-name/lk2 2>/dev/null"' > "$OUT/meta/device_partition_sha256.txt" || true
(
  cd "$OUT"
  find . -type f ! -name MANIFEST.sha256 -print0 | sort -z | xargs -0 sha256sum > MANIFEST.sha256
)
du -sh "$OUT" "$OUT/raw" "$OUT/chunks"
echo "=== checkpoint build done $(date -Is)"
echo "saved: $OUT"
