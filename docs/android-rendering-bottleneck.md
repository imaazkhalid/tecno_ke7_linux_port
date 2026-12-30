# Android UI rendering bottleneck — measured 2026-10-31

Measurements taken on the working rooted Android 10
(`KE7-H693HJKM-Q-GL-220729V478`) to establish *why* the UI feels sluggish, so an
Android 17 port can target the real cause instead of guessing.

## TL;DR

The bottleneck is **not** CPU, **not** GPU and **not** memory. It is the
**present/composition path**: frames reach the display at an effective **~30 Hz**
with present intervals alternating 16.7 ms / 33.4 ms, while the SoC is idle.

## Measurements

### Frame statistics (`dumpsys gfxinfo com.android.systemui`)

| Metric | Value |
|---|---|
| Janky frames | **56.6 %** (89.8 % during a shade open/close burst) |
| 50th percentile | 20 ms (46 ms during the burst) |
| 90th percentile | 57 ms |
| 99th percentile | 200 ms |

`com.android.settings` during a scroll: **98.5 % janky, 38 ms median** — so this
is the whole UI, not one app.

### Per-frame phases (`dumpsys gfxinfo … framestats`)

| Phase | Median |
|---|---|
| traversal → draw (CPU) | 1.2 ms |
| sync / upload | 0.8 ms |
| **draw → swap** | **22.8 ms** |
| total vsync → done | 66.0 ms |

CPU draw work is negligible; the time disappears between issuing draw commands
and swapping buffers, i.e. waiting on the display pipeline.

### Clock pinning experiments (both negative)

| Experiment | Result |
|---|---|
| All 8 CPUs pinned to max (`scaling_min_freq = cpuinfo_max_freq`) | 87.5 % janky, 38 ms median — **no change** |
| GPU pinned to OPP 0, verified `real clock freq = 823011` during animation | 88.1 % janky, 40 ms median — **no change** |

So neither CPU frequency nor GPU frequency is the limiter.

### Memory

- `/proc/pressure/memory`: `some avg10=0.00  full avg10=0.00` — no pressure.
- 3.8 GB RAM, ~210 MB free + 2 GB swap with only 42 MB used — not thrashing.

### SurfaceFlinger counters

```
Total missed frame count: 3993
HWC missed frame count:   3993     <- the display path misses
GPU missed frame count:    229     <- GPU is basically fine
```

Display reports `720x1640 @ 60.0 fps`, `appVsyncOffset 8.3 ms`,
`presDeadline 9.37 ms`.

### Actual present cadence (the key measurement)

`dumpsys SurfaceFlinger --latency StatusBar#0` during shade animation:

```
present intervals: 16 ms -> 17 frames
                   33 ms -> 19 frames   (plus a few 50/167 ms)
median 33.36 ms  =>  effective 30.0 Hz
```

Half the frames land perfectly on vsync, half land one vsync late. The pipeline
*can* do 60 Hz, but it delivers roughly every second frame.

## Interpretation

- The "touch pointer feels smooth" observation is consistent: pointer updates are
  input-driven and land on whichever vsync is near, so they feel continuous even
  when the cadence is 30 Hz. Animations with strict frame pacing expose the
  halving.
- App-side rendering is fast (1–2 ms), so this is not a Skia/GPU throughput
  problem.
- The alternation 16.7 / 33.4 ms is characteristic of a **display/DSI present
  path issue**, not of application jank: something is consuming or delaying
  every other frame before it reaches the panel.

## What to do in an Android 17 port

1. **Measure first, with the same commands.** If `--latency` shows 16.7/33.4
   alternation, it is the display path — do not tune governors.
2. Panel/DSI bring-up matters more than SoC performance:
   - correct video vs command mode,
   - correct porches/pixel clock so the panel really runs at 60 Hz,
   - TE (tear effect) / vsync source wired correctly,
   - `appVsyncOffset` / `presentDeadline` matching the panel.
3. Check the MTK display driver (DISP/DSI/CMDQ) configuration — the CMDQ path is
   the usual suspect for every-second-frame delivery.
4. Only after the cadence is a clean 16.7 ms should CPU/GPU governors be tuned.

## Commands used

```bash
adb shell dumpsys gfxinfo com.android.systemui
adb shell dumpsys gfxinfo com.android.systemui reset
adb shell dumpsys gfxinfo com.android.systemui framestats
adb shell dumpsys SurfaceFlinger | grep -iE 'missed|composition'
adb shell dumpsys SurfaceFlinger --latency-clear
adb shell dumpsys SurfaceFlinger --latency 'StatusBar#0'
adb shell cmd statusbar expand-notifications   # / collapse
adb shell su -c 'cat /proc/gpufreq/gpufreq_var_dump'   # real GPU clock
adb shell su -c 'echo 823000 > /proc/gpufreq/gpufreq_opp_freq'   # pin, 0 = auto
```

---

# ROOT CAUSE FOUND — `debug.sf.disable_backpressure=1` (2026-11-03)

## Evidence

An ftrace capture (`atrace -t 4 gfx view sched -a com.android.systemui`) during the
shade animation gives the definitive picture:

| Marker | Median | Implied rate |
|---|---|---|
| `DispSync: VSYNC-app` | **33.44 ms** | **29.9 Hz** |
| `Choreographer#doFrame` | **33.48 ms** | **29.9 Hz** |
| `DrawFrame` (app work) | 0.53 ms | — |
| `dequeueBuffer` | 0.63 ms | — |
| `flush commands` | 1.46 ms | — |

The app finishes each frame in well under 1 ms and then waits ~33 ms. The limit is
SurfaceFlinger's vsync dispatcher, not the app, CPU, GPU or memory.

## Cause

`/vendor/build.prop:409`:

```
debug.sf.disable_backpressure=1
```

With that prop, DispSync dispatches `VSYNC-app` to applications only every second
vsync.

## Fix

```
resetprop debug.sf.disable_backpressure 0     # before SurfaceFlinger starts
```

Result (same trace, after fix): `Choreographer#doFrame` median **16.48 ms = 60.7 Hz**,
`VSYNC-app` every 16.7 ms; SystemUI 50th percentile frame time dropped 46 ms → 17 ms.

Persisted with a Magisk module: `tools/magisk/ke7_vsync_fix/` (see its INSTALL.md).

## Verify

```bash
adb shell su -c 'atrace -t 4 -b 20000 gfx view sched -a com.android.systemui' > trace.txt
# median interval between "Choreographer#doFrame" lines should be ~16.7 ms
adb shell getprop debug.sf.disable_backpressure   # expect 0
```

## Note on `dumpsys gfxinfo` jank %

Do not trust it immediately after a reboot: Google Play Services / Vending cause a
load average of ~26 with eMMC D-state I/O for several minutes, which inflates frame
times. Measure with the trace after the system settles.

## Implication for a newer Android

This was a **vendor build.prop tweak**, not a hardware or display-driver limitation.
The panel, DSI timing and HWC are all capable of 60 Hz. A future Android port should
not inherit this prop (or must override it to 0).

## UPDATE 2026-11-03 — attempted fix REVERTED (user-verified)

The `debug.sf.disable_backpressure=0` change was applied and verified in the kernel
trace (`Choreographer#doFrame` 29.9 Hz → 60.7 Hz), but **the user reported no
perceived improvement, and that the display felt slower.** The Magisk module was
removed, the prop restored to the vendor value `1`, and the phone rebooted
(verified: `getprop debug.sf.disable_backpressure` = 1, module gone).

**Do not re-apply this change without new evidence.** The vsync cadence was real,
but it is not what the user perceives as sluggish. Treat the trace result as a
measurement artefact of *frame pacing*, not of felt responsiveness.

Remaining candidates for the felt sluggishness (not yet measured):
input→display latency, app cold-start time, SurfaceFlinger/HWC present latency,
binder round-trips, memory reclaim (only ~77 MB free), storage I/O stalls.

---

# ROOT CAUSE FOUND AND FIXED — kernel serial-console printk flood (2026-12-28)

Supersedes the 2026-11-03 interpretation. The earlier `disable_backpressure`
measurement was real **on stock Android 10 only**; DerpFest 14's SurfaceFlinger
(Android 14) does not contain the string `debug.sf.disable_backpressure` at all
(`strings /system/bin/surfaceflinger` has only `enable_gl_backpressure` /
`kBackpressureGpuComposition`), and its `VSYNC-app`/`vsyncCallback` already run at
16.7 ms (60 Hz). The vendor prop is a no-op on the GSI.

## Cause

The stock kernel cmdline is `console=tty0 console=ttyS0,921600n1 ... printk.disable_uart=0`,
and the console loglevel is 7 (`/proc/sys/kernel/printk = 7 4 1 7`). MediaTek's
scheduler debug prints a burst on every HWC (SCHED_FIFO prio 97 `HwBinder:919_1`)
wakeup:

```
.(5)[993:HwBinder:919_1][name:rt&]sched: initial rt_time 0, start at ...
-(5)[993:HwBinder:919_1][name:rt&]sched: cpu=5 rt_time 3436384 <-> runtime[0 -> 0]
-(5)[993:HwBinder:919_1]exec_task[993: HwBinder:919_1] prio:97 exec_delta[...] ...
```

~300 lines/s (~4300 lines in a 13 s test) are printed to the 921600-baud UART.
printk callers block when the serial console cannot drain fast enough.

## Measured effect on DerpFest 14 GSI (before fix)

| Metric | Before (`printk=7 4 1 7`) | After (`printk=1 4 1 7`) |
|---|---|---|
| SystemUI shade frames / 12 s | 103 | 337-348 |
| Shade 50th / 90th / 99th percentile | 81 / 650 / 2500 ms | 57-65 / 77-81 / 89-93 ms |
| HWC fps ring during animation | 3-14 fps | ~30 fps in shade, 59-60 fps in Settings |
| HWC max frame duration | 500-3500 ms | 37-40 ms |
| `DISP_IOCTL_PREPARE_INPUT_BUFFER` SW_WDT | 660-827 ms timeouts | no multi-hundred-ms stalls |
| composer@2.1-service CPU | 67% (mostly kernel) | 14-19% |
| Settings scroll (5 up/down swipes) | stock doc: 98.5% janky, 38 ms median | **393 frames, 1.27% janky, p50 21 / p90 24 / p99 36 ms, 0 missed vsync, HWC 58.8-59.9 fps** |

`top` before the fix had `logd` burning 81% kernel handling the kernel-log stream.
HWC calls `ION ion_mm_heap_phys` (`warning. Buffer not configured.`) during the
storm, but that is a red herring; the ioctl waiter was starved/blocked by printk.

## Fix

`tools/magisk/ke7_smooth_fix` (installed at `/data/adb/modules/ke7_smooth_fix`)
runs in Magisk post-fs-data (before zygote/SurfaceFlinger):

```sh
echo 1 4 1 7 > /proc/sys/kernel/printk
```

Messages still go to the kernel ring buffer (dmesg / logcat kernel), only console
output is suppressed. Verify: `cat /proc/sys/kernel/printk` → `1 4 1 7`;
`/data/adb/ke7_smooth_fix.log`.

## Things checked and ruled out

- **HAL swap / decompile:** not needed. Stock KE7 vendor display blobs differ
  V060→V398 (hwcomposer.mt6768.so, gralloc, composer impl, libGLES_mali, fpsgo.ko),
  but the stall was the UART printk blockage. HWC overlays on vs forced GPU
  composition (SF 1008=1): Settings scroll 5.54% vs 6.28% janky → keep HWC on.
- **`/proc/mtprintk`:** writes return 0 but `printk uart enable` stays 1;
  `persist.vendor.uartconsole.enable=0` is written by vendor init at boot_completed
  yet ineffective. Only `/proc/sys/kernel/printk` works.
- **GPU frequency:** GPU sat at 299 MHz during shade (GED/fpsgo load 39%), but
  pinning it to 823 MHz (`echo 823000 > /proc/gpufreq/gpufreq_opp_freq`) changed
  nothing (329 vs 342 frames, p50 61 vs 65 ms) → not the limiter.
- **`debug.sf.disable_backpressure`:** ignored by Android 14 SF; leave vendor 1.
- **Remaining:** SystemUI NotificationShade synthetic shade test is still heavy
  (~337 frames/11.6 s, p50 65 ms, 80% janky, ~30 fps HWC; trace: RenderThread
  dequeueBuffer waits ~22 ms for HWC release + Drawing 16 ms, SF present ~13 ms).
  dmesg still formats ~270 sched-rt lines/s into the ring buffer. Normal app
  scrolling is now 60 fps with 0 missed vsync.

---

# 2026-12-30 — PixelOS 16.2 / 4.19.325 v110 measurements

The 4.14 DerpFest findings above still explain the printk/UART floor. On the
4.19 PixelOS 16.2 setup the remaining costs were measured separately:

- **CPU DVFS:** v107 fixed PLL hopping/voltage tracking and made schedutil use
  the normal cpufreq target path. CPU now scales 500/850 MHz idle →
  1.7/2.0 GHz in UI.
- **GED KPI:** `persist.sys.phh.mtk_ged_kpi=1` makes libgui feed frame/fence
  timing to GED (`/sys/kernel/ged/hal/ged_kpi` non-zero). GED FB DVFS still
  picks 299 MHz for Settings/launcher frames (`gpu_time` ~1.4–3.9 ms);
  `dvfs_margin_value` 10/50/70/80/90/99 did not raise OPP on a clean drawer
  swipe. Pinning GPU to 823 MHz improved Settings p50 20.6→14.8 ms
  (`GpuCompleted-Swap` 9.9→4.5 ms) but did not remove launcher jank.
  A v109 diagnostic forcing GED's main-renderer fallback + margin 90 worsened
  results and was reverted in v110.
- **Touch GPU boost (v108/v110):** `nt36xxx.c` boosts GPU to the highest OPP
  (`mtk_custom_boost_gpu_freq(0)`) on touch and releases after 800 ms
  (`boost_gpu_enable=1` in GED). Real physical swipes accumulated ~3.1 s at
  823 MHz in `opp_logs` and the user confirmed v110 app-drawer swipes feel
  smooth. Synthetic `input swipe` bypasses the kernel touch driver and does not
  boost, which explains why headless gfxinfo can still show 25% drawer jank
  while real touch use feels smooth.
- **SurfaceFlinger props:** GL/HWC backpressure disabled
  (`debug.sf.*` + `persist.sys.phh.*`), `persist.sysui.disableBlur=1`.
- **HWC wallpaper CLIENT composition remains:** every HWC validation dump logs
  wallpaper as `CLI(INV,CLI0,DEV,572)` while launcher/taskbar/statusbar are
  `DEV(UI,DEV1,DEV,236)`. Wallpaper buffer is 1632x2244 RGBX with crop
  895x2040 -> display 720x1640; SF RenderEngine redraws `Wallpaper BBQ wrapper`
  each frame (draw ~3–4 ms + flushGL ~1.9 ms, SF composite ~10 ms/frame).
  HWC prop sweeps did not change it; `is_skip_validate=1` and a test
  `isUILayerValid` return-true patch both crashed HWC and were fully reverted.
  Exact validation condition (`PlatformCommon::isUILayerValid` / vendor binary
  offset 0x749f8) is still open; possible fix paths are a display-native
  unscaled wallpaper surface or isolating the specific HWC rejection branch.
- **v110 headless sample** (synthetic, no touch boost, load avg ~10):
  home 2.99% janky p50 28 ms; drawer 25.81% janky p50 26 ms/p90 46 ms; shade
  10.20% p50 32 ms; Settings 5.19% janky p50 28 ms/p90 30 ms, 0 missed vsync.
  Detailed journal: `docs/ke7-4.19-bringup-journal.md` §3.15–3.18.
