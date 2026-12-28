#!/system/bin/sh
# DEPRECATED (2026-12-28): superseded by tools/magisk/ke7_smooth_fix.
# The real UI stall cause was the kernel UART printk flood (see
# docs/android-rendering-bottleneck.md). Do not force GPU composition
# (mDebugDisableHWC=1) or backpressure=1: HWC overlays on performs slightly
# better on the GSI, and debug.sf.disable_backpressure is ignored by Android 14.
# Kept for history; not installed on the phone.
# Tecno KE7 (DerpFest 14 GSI) - boot-time UI smoothness / low-overhead defaults.
# Installed as /data/adb/service.d/99-ke7-ui-smooth.sh (root:root, 0755);
# Magisk's late_start service mode runs it as root on every boot.
# Log: /data/local/tmp/ke7-ui-smooth.log
LOG=/data/local/tmp/ke7-ui-smooth.log
exec >>"$LOG" 2>&1
echo "=== $(date) ke7-ui-smooth start ==="

# Non-persistent props every boot + quiet verbose radio logging
setprop debug.sf.disable_backpressure 1
setprop persist.sys.phh.mtk_ged_kpi 1
for tag in RmcNwHdlr RmcOemHandler RilClient RtcRilClientController AT ADSC PowerHalWifiMonitor MtkGsmCdmaConn GsmCdmaConn; do
  setprop persist.log.tag.$tag S
done
logcat -G 256K

# Wait for Android boot_completed (max 5 minutes)
n=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ $n -lt 150 ]; do
  sleep 2
  n=$((n+1))
done
sleep 3

# Persistent settings (global settings DB)
settings put global disable_window_blurs 1
settings put global window_animation_scale 0.5
settings put global transition_animation_scale 0.5
settings put global animator_duration_scale 0.5
settings put global secure_frp_mode 0

# Force GPU composition = disable HWC overlays (SurfaceFlinger transaction 1008).
# SurfaceFlinger can restart/reset after boot_completed on this GSI, so re-apply
# for the first 3 minutes after boot; transaction 1010 reads back the flag as
# the last int32 of the parcel (1 = HWC overlays disabled).
i=0
while [ $i -lt 36 ]; do
  out=$(service call SurfaceFlinger 1008 i32 1 2>&1)
  st=$(service call SurfaceFlinger 1010 2>&1 | tr '\n' ' ')
  echo "$(date +%H:%M:%S) try=$i out=$out state=$st"
  sleep 5
  i=$((i+1))
done
echo "=== $(date) ke7-ui-smooth done ==="
