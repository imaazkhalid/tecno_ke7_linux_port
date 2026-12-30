# Tecno Spark 6 (KE7) — UI smoothness fix

**Applies to:** Tecno Spark 6 (`KE7`, MediaTek MT6768 / Helio G70) running the stock
MediaTek `4.14.141` kernel, including the stock Android 10 vendor and Android 14
GSIs/custom ROMs that keep the stock kernel (tested on DerpFest 14 QPR1 GSI).

**Status:** verified 2026-12-28. Huge improvement; no HWC HAL replacement needed.

---

## Symptom

- The whole UI feels laggy/janky despite idle CPU and GPU.
- `composer@2.1-service` burns CPU in kernel time.
- Settings scrolling is ~98% janky, animations hitch, and notification-shade
  animations can stall for hundreds of milliseconds.
- No amount of CPU/GPU frequency pinning fixes it.

## Root cause: serial-console printk flood

The stock kernel command line contains:

```
console=tty0 console=ttyS0,921600n1 ... printk.disable_uart=0
```

and the kernel console loglevel is **7** (`/proc/sys/kernel/printk` = `7 4 1 7`).

MediaTek's scheduler debug patch prints a burst on every real-time HWC thread
wakeup (`[name:rt&]sched:`, `exec_task[...]`, `exec_delta[...]`). That is roughly
**300 lines/second** written to the `ttyS0` serial console at 921600 baud.
`printk` callers block when the UART cannot drain fast enough, which stalls
display ioctls and starves the UI.

Measured consequences before the fix (DerpFest 14 GSI):

| Metric | Before (`printk=7 4 1 7`) | After (`printk=1 4 1 7`) |
|---|---|---|
| `composer@2.1-service` CPU | 67% (mostly kernel) | 14% |
| HWC ioctl `DISP_IOCTL_PREPARE_INPUT_BUFFER` | 660–827 ms SW watchdog timeouts | normal |
| HWC frame rate | 3–14 fps | ~60 fps (Settings scroll) |
| HWC max frame duration | 0.5–3.5 s | ~17–40 ms |
| Settings scroll (5 up/down swipes) | ~98% janky (stock baseline) | **393 frames, 1.27% janky, p50 21 ms / p90 24 ms / p99 36 ms, 0 missed vsync** |
| SystemUI shade synthetic test | 103 frames / 12 s | 337 frames / 12 s (~30 fps; still heavier) |

`logd` also burned 81% kernel CPU consuming the kernel log stream.

The vendor `hwcomposer.mt6768.so` / `composer@2.1` HAL was **not** the problem.
Swapping HALs from another stock ROM is unnecessary.

## Fix

Raise the quietness of the kernel console before Android's UI starts:

```sh
echo 1 4 1 7 > /proc/sys/kernel/printk
```

This sets the console loglevel to `1` (only emergencies print to the console).
Kernel messages are still recorded in the ring buffer (`dmesg` / kernel logcat),
so debugging isn't lost.

### Option A — Magisk / KernelSU / APatch module (recommended)

Use the ready module in this repo:

- `tools/magisk/ke7_smooth_fix.zip` (install from the Magisk/KernelSU/APatch app)
- or `tools/magisk/ke7_smooth_fix/` directory

It contains only `module.prop` + `post-fs-data.sh` (no binaries) and runs before
zygote/SurfaceFlinger start.

Manual install:

```bash
adb push tools/magisk/ke7_smooth_fix /data/local/tmp/
adb shell su -c 'rm -rf /data/adb/modules/ke7_smooth_fix; cp -r /data/local/tmp/ke7_smooth_fix /data/adb/modules/; chmod 755 /data/adb/modules/ke7_smooth_fix/post-fs-data.sh; chown -R root:root /data/adb/modules/ke7_smooth_fix'
adb reboot
adb shell su -c 'cat /proc/sys/kernel/printk; cat /data/adb/ke7_smooth_fix.log'
# expect: 1 4 1 7
```

This works on **stock Android 10 too** and on any GSI/custom ROM using the stock
MTK 4.14 kernel (the module is just a kernel sysctl write; it does not depend on
ROM properties or HALs).

### Option B — one-line temporary test

```bash
adb shell su -c 'echo 1 4 1 7 > /proc/sys/kernel/printk'
adb shell cat /proc/sys/kernel/printk   # 1 4 1 7
```

Takes effect immediately, but resets on reboot. A reboot is needed to see the
full benefit from boot start.

### Option C — built into a custom ROM (no root app)

Add to an early `init.rc` action (e.g. `on post-fs-data` or earlier):

```
write /proc/sys/kernel/printk 1 4 1 7
```

If the ROM sets the printk level again later, move this write after that point or
use the Magisk module.

## Verify

```bash
adb shell su -c 'cat /proc/sys/kernel/printk'      # 1 4 1 7
adb shell su -c 'dumpsys gfxinfo com.android.settings reset'
# scroll Settings (e.g. 5 up/down swipes)
adb shell su -c 'dumpsys gfxinfo com.android.settings'
adb shell su -c 'logcat -d -b all | grep "hwcomposer.*fps:" | tail'
```

Good result: Settings scroll ~1–5% janky, p50 ~21–27 ms, HWC fps ~55–60, and
`composer@2.1-service` no longer appears at the top of `top`.

## What does **not** help / stock Android caveats

- **`debug.sf.disable_backpressure=1`** (stock `/vendor/build.prop:409`) matters
  on **stock Android 10 only** (it caps app vsync at 30 Hz). Android 14 GSI's
  SurfaceFlinger does not reference that property at all (no such string in
  `/system/bin/surfaceflinger`); `VSYNC-app` is already 16.7 ms on the GSI. Leave
  the vendor value alone on the GSI. On stock Android 10, if you still see 30 fps
  after this printk fix, then optionally test overriding it to `0`
  (`tools/magisk/ke7_vsync_fix`, stock-A10 only).
- **`/proc/mtprintk`**: writing `0` returns success on this kernel, but the status
  remains `printk uart enable: 1`; `persist.vendor.uartconsole.enable=0` is also
  ineffective. Use `/proc/sys/kernel/printk`.
- **GPU frequency**: GPU sat at 299 MHz during animations, but pinning it to
  823 MHz changed nothing (329 vs 342 shade frames, p50 61 vs 65 ms).
- **Forcing GPU composition**: disabling HWC overlays (SurfaceFlinger transaction
  `1008 i32 1`) was slightly worse for Settings scroll (6.28% vs 5.54% janky).
  Keep HWC overlays on.

## Notes on remaining SystemUI shade cost

Normal app scrolling is 60 fps after the fix. The synthetic SystemUI notification
shade animation still measures ~30 fps / ~80% janky on this old SoC + Android 14
GSI (trace: RenderThread waits ~22 ms in `dequeueBuffer` for HWC release + ~16 ms
drawing; SF present ~13 ms). That is a different, smaller cost than the printk
stall; see `docs/android-rendering-bottleneck.md` for the full lab notebook.

---

## 2026-12-30 update — PixelOS 16.2 (Android 16) on 4.19.325 v110

The printk fix remains required on the 4.19 downstream kernel too, but the
remaining lag was a combination of SurfaceFlinger configuration, disabled GED
frame reporting, and unboosted GPU DVFS during touch:

- **`ke7_smooth_fix` module now sets:**
  - `echo 1 4 1 7 > /proc/sys/kernel/printk`
  - `debug.sf.enable_gl_backpressure=0`, `debug.sf.enable_hwc_backpressure=0`
    and persisted `persist.sys.phh.enable_sf_gl_backpressure=0` /
    `persist.sys.phh.enable_sf_hwc_backpressure=0`
  - `persist.sys.phh.mtk_ged_kpi=1` — PHH's libgui gate for MediaTek GED KPI
    frame reporting; without it `libgui` never feeds frame/fence timing to GED.
  - `persist.sysui.disableBlur=1`
- **CPU DVFS fixed in kernel v107:** swapped PLL hopping IDs, uninitialized
  `freqs.policy->cpu` dereference, software VSRAM/VPROC tracking, and
  `#undef CONFIG_MTK_TINYSYS_SSPM_SUPPORT` in `cpufreq_schedutil.c`. CPU now
  scales from idle 500/850 MHz to 1.7/2.0 GHz under UI; no governors pinned.
- **Touch GPU boost in kernel v108/v110:** the Novatek touch IRQ calls
  `mtk_custom_boost_gpu_freq(0)` (823 MHz) on each touch with `finger_cnt > 0`;
  a delayed work releases to the lowest level after 800 ms. `ged_dvfs.c`
  defaults `boost_gpu_enable=1`. Real physical swipes raised the GPU and
  accumulated ~3.1 s in the 823 MHz OPP; idle returns to 299 MHz. Synthetic
  `input swipe` bypasses the kernel touch driver and does **not** trigger it.
- **GED FB DVFS caveat:** GED still keeps the GPU at 299 MHz by its own
  frame-based policy during UI; `dvfs_margin_value` sweeps and a forced
  main-renderer fallback experiment (v109) did not fix it and v109 was
  reverted. Touch boost is what covers physical interaction latency.
- **Verified on v110:** user confirmed three physical app-drawer swipes feel
  **"Smooth now"** (no noticeable finger lag). Headless gfxinfo synthetics
  without touch boost (load avg ~10): Settings scroll 5.2% janky p50 28 ms /
  p90 30 ms, home swipe 3.0% janky, shade 10.2% janky, app drawer 25.8% janky
  p50 26 ms. The residual drawer cost is HWC rejecting the scaled wallpaper
  layer as CLIENT (`CLI(INV,CLI0,DEV,572)`), forcing SF RenderEngine to redraw
  the wallpaper each frame — see `docs/ke7-4.19-bringup-journal.md` §3.17 for
  the full diagnostics and reverted unsafe HWC experiments. Do **not** set
  `vendor.debug.hwc.is_skip_validate=1` or blanket-force `isUILayerValid`; both
  crashed HWC.
- **Keep in mind:** density stays 272, animation scales stay 1.0/1.0/1.0, and
  the LK boot payload (`Image.gz-dtb`) must remain under 10,000,000 B (v110
  payload is 9,947,451 B).
