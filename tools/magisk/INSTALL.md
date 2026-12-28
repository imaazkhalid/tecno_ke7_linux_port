# Magisk modules for the Tecno KE7

## ke7_smooth_fix — stops serial-console printk flood (CURRENT FIX)

**Symptom:** every app feels janky; composer@2.1-service burns CPU in kernel;
HWC `DISP_IOCTL_PREPARE_INPUT_BUFFER` stalls 0.5-3.5 s; Settings scroll 80%+ janky.

**Cause:** stock kernel cmdline has `console=ttyS0,921600n1 printk.disable_uart=0`
and console loglevel 7. MTK sched-rt debug prints ~300 lines/s from the RT HWC
thread to the 921600-baud UART, blocking printk callers and starving HWC/UI.

**Fix:** Magisk post-fs-data writes `echo 1 4 1 7 > /proc/sys/kernel/printk`
(messages stay in dmesg/ring buffer; only console output is suppressed).
No HAL replacement needed.

**Install:**

```bash
adb push tools/magisk/ke7_smooth_fix /data/local/tmp/
adb shell su -c 'rm -rf /data/adb/modules/ke7_smooth_fix; cp -r /data/local/tmp/ke7_smooth_fix /data/adb/modules/; chmod 755 /data/adb/modules/ke7_smooth_fix/post-fs-data.sh; chown -R root:root /data/adb/modules/ke7_smooth_fix'
adb reboot
adb shell su -c 'cat /proc/sys/kernel/printk; cat /data/adb/ke7_smooth_fix.log'
# expect: 1 4 1 7
```

Or install `tools/magisk/ke7_smooth_fix.zip` directly with the Magisk/KernelSU/APatch
app. The module contains only `module.prop` + `post-fs-data.sh` (no binaries).

**Reuse on stock Android 10 or any other custom ROM/GSI (KE7 stock 4.14 kernel):**

- One-line temporary test (root, until reboot):
  `adb shell su -c 'echo 1 4 1 7 > /proc/sys/kernel/printk'`
- The Magisk/KernelSU/APatch module is ROM-agnostic: it only lowers the kernel
  console loglevel before zygote/SF starts, so **use it on stock Android 10 too**.
  On stock Android 10 the old vendor prop `debug.sf.disable_backpressure=1` may
  additionally cap app vsync at 30 Hz; only after checking the console fix, optionally
  test `ke7_vsync_fix` there (never on the Android 14 GSI).
- Built into a ROM's init scripts (no root app needed): add to an early `init.rc`
  action, e.g. under `on post-fs-data` (or earlier):
  `write /proc/sys/kernel/printk 1 4 1 7`
- After boot verify `getprop`/`cat /proc/sys/kernel/printk` shows `1 4 1 7`.

**Verify:** Settings scroll (`dumpsys gfxinfo com.android.settings`) should be
~1-5% janky, p50 ~21-27 ms, HWC fps ~55-60 (measured 2026-12-28: 1.27% janky,
393 frames, 0 missed vsync). User confirmed 2026-12-28 the display feels
"incredibly smooth" after this fix.

**Remove:** `adb shell su -c 'rm -rf /data/adb/modules/ke7_smooth_fix'` then reboot.

## ke7_wifi_mac — permanent fix for "NVRAM WARNING: Err = 0x10"

Creates `/data/vendor/macwifi` with `02:4b:65:37:00:01` (17 bytes, no newline)
if missing. MediaTek `wlan_assistant` uses this file to override the zero MAC in
`/mnt/vendor/nvdata/APCFG/APRDEB/WIFI` before sending the buffer to
`/dev/wmtWifi`, removing the fake `NVRAM WARNING: Err = 0x10` scan result and
giving a stable MAC across reboots. Ready zip: `tools/magisk/ke7_wifi_mac.zip`;
manual helper: `tools/ke7-set-wifi-mac.sh`. See `docs/ke7-wifi-nvram-fix.md`.

## ke7_vsync_fix — stock Android 10 only (DEPRECATED on DerpFest 14 GSI)

Overrides `/vendor/build.prop:409` `debug.sf.disable_backpressure=1` to 0.
Android 14 SurfaceFlinger does not reference that property (string absent from
`/system/bin/surfaceflinger`); VSYNC-app is already 16.7 ms on the GSI. Do not
install on the GSI.

**Symptom:** UI animations (notification shade, transitions) run at ~30 fps while CPU
and GPU are idle; touch pointer and video feel fine.

**Cause:** `/vendor/build.prop:409` sets `debug.sf.disable_backpressure=1`.
With it, SurfaceFlinger's DispSync delivers `VSYNC-app` only every second frame:

```
DispSync: VSYNC-app  median 33.44 ms  -> 29.9 Hz
Choreographer#doFrame median 33.48 ms  -> 29.9 Hz
while DrawFrame work = 0.53 ms, dequeueBuffer = 0.63 ms
```

Setting the prop to `0` gives `VSYNC-app` every 16.7 ms and `Choreographer#doFrame`
at 60.5–60.7 Hz.

**Install** (rooted, Magisk):

```bash
adb push ke7_vsync_fix /data/local/tmp/
adb shell su -c 'cp -r /data/local/tmp/ke7_vsync_fix /data/adb/modules/ && chmod 755 /data/adb/modules/ke7_vsync_fix/post-fs-data.sh'
adb reboot
adb shell getprop debug.sf.disable_backpressure   # expect 0
```

**Verify:**

```bash
adb shell su -c 'atrace -t 4 -b 20000 gfx view sched -a com.android.systemui' > trace.txt
# then: median interval of "Choreographer#doFrame" should be ~16.7 ms
```

**Remove:** `adb shell su -c 'rm -rf /data/adb/modules/ke7_vsync_fix'` then reboot.
