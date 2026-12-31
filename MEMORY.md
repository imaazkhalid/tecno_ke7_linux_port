# MEMORY — read this first

One-page operational memory. Detailed narrative lives in `docs/`; this file is the
"where are we, what boots, where are the backups, what to do next" sheet.

**Update after every meaningful step, then commit immediately** —
`git add MEMORY.md && git commit -m "<what changed and why>"`.
An uncommitted note is lost work. Permanent facts (tool paths, partitions, USB IDs,
hard rules) belong in `/home/mk/AGENTS.md` §3 instead, which is loaded every session.

**Last updated:** 2026-12-31 — PixelOS 16.2 (Android 16, SDK 36) running on
4.19.325 downstream kernel v113: CPU DVFS fixed, GED KPI enabled, touch GPU
boost user-verified smooth, blur/backpressure off, cutout/SystemUI fixed at
density 272, back/front cameras stream, dual-channel OCP81375 front/rear
flashlight + KE7 Torch app fixed, **physical SIMs working** (Ufone slot 0 +
Zong slot 1, LTE + mobile data verified), s2idle + pnpmgr/Chrome/icon-shape
post-reboot fixes installed, clean v113 kernel restored (DT2W and BT boost
experiments reverted), fresh final checkpoint
`backup/checkpoint-pixelos16-2-v113-final-20261231/` verified, old checkpoint
deleted; 4.19 kernel source published as patch series + config; see
§24.14–24.17 and `docs/ke7-4.19-bringup-journal.md`.
(Earlier: workspace consolidation §22, §16-21 fixes/checkpoint.)


> **DIRECTION CHANGE (2026-10-31 19:40):** the Linux port is **parked, not abandoned**.
> Decision: Android is the target again, with the goal of **porting a newer Android**
> to this phone. All Linux artifacts stay on disk and verified
> (`backup/arch_state_20261025/`: rootfs.tar.zst 673 pkgs, esp.tar.zst, all raw
> partitions; `u-boot/` source tree; LK/U-Boot findings in §3.5-§3.6). Do not delete
> them. Do not resume the Linux boot-chain work unless the user asks.
> Android is restored from `backup/known-good-rooted-20261031-124522/`
> (boot/recovery/vbmeta×3/misc) — that state is verified working, rooted, data intact.
---

## 1. Current state

> **2026-12-31:** phone runs **PixelOS 16.2** (Android 16, SDK 36) with
> **4.19.325 v113** (`flash_images/boot-4.19-clang-v113-dualflash.img`),
> Magisk 31.1, and two working physical SIMs (Ufone slot 0, Zong slot 1);
> checkpoint `backup/checkpoint-pixelos16-2-v113-final-20261231/`; stock fallback
> remains `flash_images/boot_magisk31.img`. See §24.14–24.16.
> The table below is the 2026-10-31 retail/Linux-port snapshot.

| Item | Value |
|---|---|
| Device | Tecno Spark 6 KE7, MT6768 |
| Android | retail `KE7-H693HJKM-Q-GL-220729V478`, **rooted (Magisk 27)**, working |
| Root | `adb shell su -c id` → `uid=0` (Magisk) |
| Linux | Arch ARM on SD card (1 GB FAT16 `BOOT` + 13.6 GB ext4 `KE7ROOT`) |
| SD rootfs | PARTUUID `30d61490-6ca8-4f0c-9016-c5259867fcb3` |
| Internal ESP | p40 intact: kernel, initramfs, DTBs, systemd-boot |
| Internal rootfs | p43 is now Android `/data` — old Arch rootfs there is gone |
| LK | **stock retail 2022 `f977f6ef…`** (restored 19:40) — Android boot set |
| dtbo | **Android** `68023` (`backup/dtbo_android_20261031.bin`) — saved 19:03 |
| Android check | 19:40:21 adb OK — build `KE7-H693HJKM-Q-GL-220729V478`, `orange`, `su`→`uid=0` (Magisk), `/data` 11 GB used |
| boot | **Android kernel** (known-good-rooted) — Linux U-Boot not flashed |
| vbmeta | **stock AVB** `SHA256_RSA2048, Flags 0` — verification enabled again |
| adb | `./platform-tools/adb` (in-repo; `/tmp/opencode/platform-tools` is lost on reboot) |
| Linux status | **does not boot** — blocked at LK `fdt_op.c:855` DTB assert, see §3.5 |

## 2. Backups (all on the laptop, verified)

| Path | Contents |
|---|---|
| `backup/checkpoint-pixelos16-2-v113-final-20261231/` | **current working state**: PixelOS 16.2 Android 16 + 4.19.325 v113 + Magisk 31.1 + dual physical SIMs + s2idle/pnpmgr/Chrome/icon-shape fixes; raw small partitions, sparse super/userdata chunks, metadata, MANIFEST verified. Private/local — never publish. (Old `checkpoint-pixelos16-2-v113-20261231` deleted.) |
| `backup/checkpoint-gsi-derpfest14-smooth-20261228/` | **older rollback (9.5 GB)**: Android 14 DerpFest + stock 4.14 + Magisk 31.1 + smooth/Wi-Fi/vibration fixes. |
| `backup/arch_state_20261025/` | **the Linux port**: GPT, p1–p36/p40/p41/p42 raw, boot0/boot1, `rootfs.tar.zst` (2.4 GB → 673 packages, full Arch + Phosh + home), `esp.tar.zst` (50 MB) |
| `backup/known-good-rooted-20261031-124522/` | rooted Android: boot/recovery/vbmeta*/misc/seccfg/boot_para/proinfo/NV/protect + SHA-256 |
| `backup/android-full-20261031-132104/` | in progress: `super.img.zst`, `userdata.img.zst`, small partitions |
| `tools/save-state.sh` | snapshot before **every** write |
| `tools/backup-android-full.sh` | full Android one-flash restore set |

## 3. Boot chain facts (hard-won)

```
preloader (eMMC boot0) → LK (p27/p28) → U-Boot (p30) → systemd-boot (p40 ESP) → Linux
```

- **LK matters.** There are three different LKs:
  - current `b5e46508…` — rejects rebuilt U-Boot images
  - port-era `732445a1…` (in `arch_state/mmcblk0p27.bin`) — **the one that booted U-Boot**
  - stock `f977f6ef…`
- **AVB has two layers**: `vbmeta` partition + per-image `AVBf` footer.
  - stock vbmeta chains `boot` to vendor key `9d808b…`
  - Magisk boots because it **keeps the vendor-signed footer**; LK skips image hash
  - rebuilt images with `avbtool --algorithm NONE` were rejected anyway
- **`fastboot boot` is a no-op** on this LK (prints OKAY, never executes).
- **The `recovery` slot cannot host U-Boot** (different LK handoff).
- **gzip header must match**: `1f 8b 08 00 00 00 00 00 02 ff` (`gzip -9 -n`, OS byte patched to `ff`).
- U-Boot known-good payload: `arch_state/mmcblk0p30.bin` (gzip 329,690 B, ramdisk 796,063 B,
  decompresses to 700,576 B). Its env `bootcmd` loads `mmc 0:28`, which is **stale**
  (ESP is p40 in the current GPT).

### 3.1 The boot set is ATOMIC — never flash it partially

The Linux boot set is **six partitions that only work together**:

| # | Partition | Image | Must match |
|---|---|---|---|
| 1 | `lk` (p27) | `arch_state/mmcblk0p27.bin` | port-era `732445a1…` |
| 2 | `lk2` (p28) | `arch_state/mmcblk0p28.bin` | port-era |
| 3 | `boot` (p30) | `arch_state/mmcblk0p30.bin` | known-good U-Boot |
| 4 | `vbmeta` (p34) | `arch_state/mmcblk0p34.bin` | `Algorithm NONE, Flags 3` |
| 5 | `vbmeta_system` (p35) | `arch_state/mmcblk0p35.bin` | `Algorithm NONE, Flags 3` |
| 6 | `vbmeta_vendor` (p36) | `arch_state/mmcblk0p36.bin` | `Algorithm NONE, Flags 3` |

- **Flashing any subset = reset loop.** LK validates `boot` against `vbmeta`; a port-era
  LK/U-Boot with stock AVB vbmeta loops in preloader (`0e8d:2000`, ~2 s, repeat, black
  screen — looks dead but is alive).
- **The inverse is also true:** restoring Android must write its own
  `boot`+`recovery`+`vbmeta`+`vbmeta_system`+`vbmeta_vendor`+`misc` together, which
  *destroys the Linux boot set*. Keep a separate copy of the six port partitions so a
  round-trip never requires guessing.
- **Cross-switching is a 6-partition write, both directions.** Treat "boot Android" and
  "boot Linux" as two atomic bundles, never as individual partitions.
- **Symptom → cause table:**

| Symptom | Cause |
|---|---|
| black screen, `0e8d:2000` every ~2 s | vbmeta/LK mismatch (AVB reject) |
| orange/logo loop | LK rejected `boot` image itself |
| `0e8d:0003` stays | BROM, waiting for DA — safe to flash |
| nothing on USB at all | phone off / flat battery / bad cable |

### 3.2 Failure signatures — read this before touching anything

**If the host log shows `error -71` / `device descriptor read/64` / `unable to enumerate`
and no `idVendor=0e8d`, no tool can help.** The phone never finished USB enumeration,
so there is no `/dev/bus/usb` node for mtkclient to open. Observed 2026-10-31 17:00-17:20.

What the phases mean (measured that day):

| Preloader USB window | Cause | Result |
|---|---|---|
| ~25 s | battery low, preloader parks in charge mode | enumerates cleanly |
| ~3 s | battery charged, phone actually tries to boot | descriptor reads fail `-71`, reset loop |

So a **charged phone enumerates *worse* than a low one** — it tries to boot and dies
faster. Do not read `-71` as "listener bug" or "damaged hardware": a successful
480 Mbps chirp (`new high-speed USB device`) already proves the PHY and D+/D- work.

**Escape is the BROM strap, not a better listener:**
1. unplug, hold **Power 15 s** (force off),
2. hold **Volume Up** (or Vol Up + Vol Down),
3. plug in, hold ~3 s, release.

BROM then waits indefinitely — no window to miss. Confirmed working 2026-10-31 17:20:
`Preloader - BROM mode detected` → `DAA_SIG_VERIFY_FAILED` (normal, patched) →
`Kamakiri Run` → `DA sync` → writes.

Reading `/sys/.../idVendor` and `journalctl` **cannot** reset the phone. Only
mtkclient opening the device can. If a reset loop persists with everything killed,
it is the phone, not the tooling.

### 3.3 The USB/SoC latch — battery pull is the only clear

Confirmed 2026-10-31 17:19. After the failed flashes the phone sat in a latched state:
it pulled up USB (high-speed chirp OK) but died at the first descriptor read, every
time, with **nothing** running on the host. No button combination, no listener design,
and no cable change affected it.

**Opening the phone, disconnecting the battery, reconnecting it, then plugging the
USB cable in with NO buttons held → instant `0e8d:2000` then `0e8d:0003`, and the
flash went through on the first attempt.**

So before concluding "cable" or "hardware damage", and before burning hours on
listener redesigns: **pull the battery.** It is a two-minute fix and it was the actual
root cause both times the phone appeared unreachable. Document this before touching
any tooling.

### 3.4 U-Boot bootcmd is compiled in — there is NO env partition

The `boot` partition (p30) is an Android boot image whose `kernel` field is a gzipped
U-Boot. Its `bootcmd` is **compiled in**; the GPT has no `uboot_env`, and the payload
has no `saveenv`. So changing boot behaviour means flashing a different U-Boot image —
`setenv`/`saveenv` on the phone is not an option.

Three different U-Boot payloads exist in the repo root, all packaged as 32 MiB
`ANDROID!` images with page=2048, kaddr=0x40080000, raddr=0x47c80000, ramdisk 796063:

| Image | bootcmd target | Use |
|---|---|---|
| `arch_state/mmcblk0p30.bin` | `mmc 0:28` `/Image.mainline`, root=/dev/mmcblk0p43 | **STALE** — p28 is `lk2`, p43 is Android `/data` |
| `u-boot-boot.img` | `mmc 0:40 /EFI/BOOT/BOOTAA64.EFI` → `bootefi` | **correct** — ESP *is* p40 → systemd-boot → arch.conf → SD |
| `u-boot-sd-nofooter.img` | `mmc 1:1` `/Image` + DTB, root=PARTUUID(SD) | direct-from-SD fallback, no systemd-boot |

The stale `mmc 0:28` was never going to boot the current layout: p28 has no filesystem,
so `load` fails and the board resets in a ~25 s loop with a black screen.

### 3.5 Why Linux does not boot (as of 2026-10-31 18:15)

**Goal (do not lose this):** U-Boot as the phone's UEFI, so distros are installed by
dropping files on the ESP — no rebuilding boot images, no reflashing. systemd-boot is
optional; **U-Boot is required.** Never "simplify" the chain by dropping it.

Both the port-era U-Boot and `u-boot-boot.img` produce, in LK's own log:

```
[2076] main dtb is not packed with valid fdt format!
[2076] panic: ASSERT at (app/mt_boot/fdt_op.c:855): main_dtb_addr
[12000] lk_wdt_dump -> LEDS off -> reset
```

LK: reads the 32 MB `boot` partition, reserves DTB @ `0x4bc80000` (512 KB),
kernel @ `0x40080000`, ramdisk @ `0x47c80000`, then fails the main-DTB check and
hangs in panic until its watchdog resets the phone (~12 s; ~25 s per full cycle).

Facts established:

**2026-10-31 18:20-18:45 — two root causes found by reading LK's own expdb log:**

1. **`dtbo` partition must match the LK build.** Android's restore left a `dtbo`
   (total_size **68023**) that does not match the 2020 LK's built-in DTB. LK then hits
   `ufdt_overlay_do_fixups(): Couldn't find 'flashlights_aw36515'` →
   `ufdt_apply_overlay() failed!` → `panic at lk_builtin_dtb.c:175`.
   Flashing the port-era `dtbo` (total_size **67007**, `arch_state/mmcblk0p31.bin`)
   fixed it — LK now shows the logo and reaches the boot-image stage.
   The Android dtbo is saved as `backup/dtbo_android_20261031.bin`.
2. **The 2020 LK and the 2022 LK want *different* dtb encodings in the boot image:**
   - 2022 LK (`86459a05b`, retail `lk.img` `f977f6ef`): rejects the boot image outright
     (`main dtb is not packed with valid fdt format`, fdt_op.c:855, tick ~2076).
   - 2020 LK (`3fac97d44`, `arch_state/mmcblk0p27.bin` = `732445a1`): gets past the
     overlay, but prints `can't find v2 dtb` when the dtb field holds the **DTBO
     wrapper** (`d7b7ab1e`) — **it requires a raw FDT (`d00dfeed`) there.**
   → `flash_images/uboot_boot_rawfdt.img`: `dtb_size=119923`, raw FDT at `0x113000`,
   kernel = U-Boot with its trailing control DTB **stripped** (326,840 B gz).
- The `dtb` field of retail stock images is a 64-byte DTBO table (`d7b7ab1e`) with the
  FDT at +0x40 — the 2022 LK accepts that, the 2020 LK does not.
- U-Boot payloads end with their own control DTB (`totalsize≈12104`); stock kernels
  have **no** appended FDT, and an appended one changes which path LK takes.
- **2026-10-31 18:50 — LK boot-image check CLEARED.** With `uboot_boot_rawfdt.img`
  (raw FDT at the dtb offset) the 2020 LK logs
  `[7113] kernel real kernel_sz=0x0004fcb8` (= 326,840, our stripped U-Boot) and runs
  to tick 7320 with **no** `can't find v2 dtb` and **no** `fdt_op.c:855` panic.
  The remaining failure is at/after U-Boot, not LK.
- Current test image: `flash_images/uboot_boot_ctrldtb.img` — kernel = stripped U-Boot,
  v2 dtb = **U-Boot's own control DTB** (12,088 B raw FDT), signed with avbtool.
- `flash_images/lk_patched.img` is **cosmetic only**: 100 bytes, exactly three UI
  strings blanked (`0x67FD0`, `0x98878`, `0x98888`). Not a functional patch.
- Static disassembly of `mmcblk0p27.bin` does **not** resolve string addresses
  (mixed ARM32/AArch64, self-relocating). Don't retry objdump; the expdb log is the
  reliable source of LK behaviour.

**Next time:** kill every mtkclient, power-cycle, wait 90 s untouched, *then* dump
`expdb` and check whether the newest LK session still hits fdt_op.c:855.

## 4. Recovery / flashing rules

- **Before any write:** `./tools/save-state.sh <label>`.
- **BROM entry:** phone off, hold **Volume Up**, plug USB. (Not both volume keys.)
- **`adb reboot` lands in BROM on this device** — a pre-armed mtkclient session catches it.
- **Exactly one USB poller allowed.** `fastboot devices`/a second watcher during a DA
  upload produces `Wrong magic` + disconnect.
- **Never leave mtkclient running while testing a boot.** mtkclient grabs the preloader
  the instant it appears and crashes it into BROM (`0e8d:2000` → `0e8d:0003` within ~1 s).
  The phone then never runs LK, `expdb` never changes, and every "boot test" silently
  becomes a BROM session. Symptom: two `expdb` dumps taken minutes apart are
  **byte-identical**, and the phone sits at `0e8d:0003` afterwards. Kill every mtkclient,
  power-cycle, wait ~90 s, *then* dump.
- Restore stock/rooted Android (BROM, single session) — **this wipes the Linux boot set**:
  ```
  ./mtk-venv/bin/python mtkclient/mtk.py multi \
    "w boot <backup>/boot.img;w recovery <backup>/recovery.img;w vbmeta <backup>/vbmeta.img;w misc /tmp/zero_misc.bin;reset"
  ```
- Switch **back to Linux** afterwards (one session, all six):
  ```
  B=backup/arch_state_20261025
  ./mtk-venv/bin/python mtkclient/mtk.py multi \
    "w lk $B/mmcblk0p27.bin;w lk2 $B/mmcblk0p28.bin;w boot $B/mmcblk0p30.bin;\
w vbmeta $B/mmcblk0p34.bin;w vbmeta_system $B/mmcblk0p35.bin;w vbmeta_vendor $B/mmcblk0p36.bin;reset"
  ```
- Partition map: p27 lk, p28 lk2, p30 boot, p40 esp, p43 rootfs(/data now).

## 5. What failed today (do not repeat)

- Rebuilding U-Boot and flashing to `boot` → orange-logo loop (AVB/LK).
- U-Boot in `recovery` → reset loop.
- `fastboot boot` of U-Boot → no execution.
- `avbtool add_hash_footer --algorithm NONE` and RSA-signed footer → still rejected.
- Clean gzip header alone → still rejected.
- Conclusion: the **LK currently on the phone** is the difference. Next test is the
  port-era LK + known-good p30, not another U-Boot rebuild.

## 6. Next steps (in order)

1. ~~Finish `backup/android-full-*`~~ — done, 14 GB, `zstd -t` OK.
2. ~~BROM: write port-era LK/lk2 + known-good boot + all three vbmeta~~ — **done
   2026-10-31 17:20**, all six partitions written and log-confirmed.
3. **Unplug / replug and boot** → U-Boot → systemd-boot (ESP p40) → kernel + SD rootfs.
   Expect `0e8d:2000` → `1d6b:0104` (Linux gadget), then `ping 172.16.42.2`.
4. If Linux works: verify kernel, rootfs (673 pkgs), ssh, `dmesg` over USB.
5. If it does not boot: the boot set is no longer the suspect (all six match) — get a
   serial/UART log or check the U-Boot env `bootcmd` (`mmc 0:28` is stale, ESP is p40).
   Do **not** rebuild boot images blindly; restore Android with `tools/boot-to-android.sh`.

## 7. Documentation map

- `docs/` curated guides · `docs/reference/` raw research log
- `docs/dual-boot.md` — SD dual-boot findings (AVB, gzip, BROM)
- `docs/hardware-matrix.md` — per-component driver status
- `PROJECT_STATUS.md` → moved to `docs/reference/project-log.md`

### 3.6 LK/U-Boot source findings (2026-10-31 19:40)

Upstream MTK LK source: `github.com/svoboda18/lk`
(`app/mt_boot/fdt_op.c`, `app/mt_boot/mt_boot.c`).

- `fdt_op.c:855` is `PAL_ASSERT(main_dtb_addr)` inside `dtb_overlay()` — it fires
  only when the main DTB pointer is NULL.
- `bldr_load_dtb_from_boot()`: for `header_version >= 2` it requires
  **`dtb_size != 0`**; if 0 it prints `can't find v2 dtb` and returns -1.
  It accepts **either** a `DT_TABLE` (mkdtimg wrapper, `d7b7ab1e`) **or** a raw FDT
  (`d00dfeed`) at the dtb offset.
- `boot_linux_fdt()`: for 64-bit kernels LK **always** calls `decompress_kernel()`;
  on failure it panics `decompress kernel image fail!!!`. So the kernel must stay
  gzipped (an uncompressed Image will not work).
- Handoff: `lk_jump64((u32)entry, (u32)tags, 0, KERNEL_64BITS)` → **x0 = DTB (tags
  address, 0x4bc80000)**, x1 = 0, x2 = KERNEL_64BITS.
- Our LK log prints `kernel real kernel_sz=0x0004fcb8` and never
  `decompress kernel image fail` → **LK decompressed U-Boot successfully and
  entered `load_images()` (modem)**. LK is no longer the blocker.

U-Boot side (`u-boot/` in repo):
- `CONFIG_TEXT_BASE = 0x40080000` (matches `kernel_addr`).
- `chosen/stdout-path = "/framebuffer"` → U-Boot console is the framebuffer at
  `0x7e9f0000`, **not** the UART.
- `CONFIG_DEBUG_UART=y`, base `0x11002000`, baud `921600` — a TTL adapter on the
  phone's UART test points would show U-Boot's output verbatim.
- `CONFIG_SAVE_PREV_BL_FDT_ADDR=y` (needed for `get_prev_bl_fdt_addr()`).
- `# CONFIG_SKIP_LOWLEVEL_INIT is not set` — U-Boot runs its own low-level init.
- KE7 code in `arch/arm/mach-mediatek/mt6768/init.c` prints `[UBOOT] board_late_init
  reached` and MD-clock traces via `mt6768_trace()`.

**Status:** LK passes, decompresses U-Boot, jumps with x0=DTB — but U-Boot produces
no visible output and never reaches `bootcmd` (debug image's watchdog-disable never
runs, loop continues). Blocker is now inside U-Boot's early init.

## 8. Android rendering bottleneck (measured 2026-10-31)

Full write-up: `docs/android-rendering-bottleneck.md`.

**Not CPU, not GPU, not memory.** All-CPU pinning and GPU pinning (verified
823 MHz) changed jank by <2 %. `/proc/pressure/memory` is 0.00.

The present path delivers an **effective 30 Hz**: `dumpsys SurfaceFlinger
--latency StatusBar#0` shows intervals alternating 16.7 ms / 33.4 ms.
`HWC missed frame count == total missed` (3993 vs 229 GPU). App-side draw is
1.2 ms, sync 0.8 ms, but draw→swap is 22.8 ms.

**For the Android 17 port:** fix the DSI/panel present path (video vs command
mode, porches/pixel clock, TE/vsync source, appVsyncOffset/presentDeadline,
CMDQ), then re-measure. Do not tune governors before the cadence is a clean
16.7 ms.


### 8.1 FIXED 2026-11-03 — UI was 30 Hz because of a vendor prop

`/vendor/build.prop:409` sets `debug.sf.disable_backpressure=1`. With it, SF's DispSync
delivers `VSYNC-app` every second frame:

- `VSYNC-app` median **33.44 ms (29.9 Hz)**; `Choreographer#doFrame` 33.48 ms
- while app work is `DrawFrame 0.53 ms`, `dequeueBuffer 0.63 ms`

Fix: `resetprop debug.sf.disable_backpressure 0` before SurfaceFlinger starts →
`Choreographer#doFrame` **16.48 ms = 60.7 Hz**, SystemUI median frame 46 ms → 17 ms.

**REVERTED 2026-11-03**: applied as a Magisk module, trace confirmed 60.7 Hz, but the
user reported no improvement and *worse* feel. Module removed, prop restored to 1,
rebooted and verified. Do not re-apply without new evidence — frame-pacing numbers
are not the same as felt responsiveness.

Verify with `atrace ... gfx view sched -a com.android.systemui` and measure
`Choreographer#doFrame` intervals. Ignore `gfxinfo` jank % right after boot: Play
Services pushes load average to ~26 (eMMC D-state) for several minutes.

## 9. Backups — complete Android reference

`backup/android-all-20261031-1945/` — **every readable partition** (47 files,
1.8 GB) with `MANIFEST.sha256` and `README.md`: boot chain, calibration, NV,
vendor, display, boot0/boot1, primary+backup GPT. `super`/`userdata` are in
`backup/android-full-20261031-132104/` (unchanged since). Do not write `rpmb`.

Method note: `adb exec-out` through `su` is **not** binary-safe (CR before LF);
use `dd` on device + `adb pull`, then verify SHA-256 against the device.

## 10. Device handed over for daily use (2026-11-03 21:50)

Final configuration of the phone as a normal daily device:

| Item | Value |
|---|---|
| Build | `KE7-H693HJKM-Q-GL-220729V478`, Android 10, security patch **2022-07-05** |
| Boot state | `orange` (bootloader unlocked) |
| Magisk | **31.1** core + app (`31100`) |
| Root access | **only `com.android.shell` (uid 2000, policy=2)**; `app.morphe.manager` denied (policy=1) — verified in the Magisk Superuser UI (Shell ON, Morphe OFF) |
| Play Protect | `package_verifier_enable=1`, `verifier_verify_adb_installs=1` |
| Internal storage | 42 GB free |
| SD card | **reformatted portable**, 14.6 GB, UUID `8968-1D0A` |
| SIM | loaded (carrier) |
| Google accounts | none signed in (user will add) |

Cleanup performed:
- `/data/local/tmp` cleared (332 MB of port files)
- `/sdcard` port dumps removed (`dtbo.img`, `fdt.dtb`, `libcam*.so`, `sensors.mt6768.so`,
  `swfingerprint.default.so`, `mddb.*`, `ta.tar`, `vendor_fw.tar`) and `Download/` APKs (610 MB)
- Internal ESP `p40` cleared (Linux boot files, 100 MB → 4 KB)
- SD card repartitioned: old `BOOT`(FAT16)+`KE7ROOT`(ext4) replaced by one portable volume
- Kept: the one `DCIM` photo

**Magisk update note:** the `boot` partition is **write-protected from Android**
(`dd: Operation not permitted`). Magisk 27.0 → 31.1 was applied by patching the boot image
with the 31.1 assets (`boot_patch.sh` + `magiskboot`/`magiskinit`/`magisk`/`init-ld` from the
APK) and flashing via **BROM** (`sector 1157120`). Rollback images:
`backup/boot_current_magisk27.img` (sha `7b6242ab…`) and `flash_images/boot_magisk31.img`.
Any future Magisk update must go through BROM too.

## 11. Debloat hides apps — nothing was deleted (2026-11-04)

**Symptom:** contacts/calendar would not sync after signing in to Google.

**Cause:** the ROM's debloat used `pm uninstall --user 0`, which hides a package for the
user but leaves the APK in `/system` or `/product`. 58 packages are hidden this way,
including the two sync adapters:

```
com.google.android.syncadapters.contacts   (/product/app/GoogleContactsSyncAdapter)
com.google.android.syncadapters.calendar
com.google.android.gm                      (/product/app/Gmail2)
```

**Fix (no root needed):**

```bash
adb shell pm install-existing com.google.android.syncadapters.contacts
adb shell pm install-existing com.google.android.syncadapters.calendar
adb shell pm install-existing com.google.android.gm
```

After that, sync engine reports `com.android.contacts` and `com.android.calendar`
under the `com.google` account as `SUCCESS`.

**How to find any "missing" app on this phone:**

```bash
adb shell pm list packages -u        # includes packages hidden per-user
adb shell pm install-existing <pkg>  # restore without reflashing
```

Other notably hidden packages: `com.android.chrome`, `com.google.android.apps.maps`,
`com.google.android.apps.messaging`, `com.google.android.googlequicksearchbox`,
`com.google.android.tts`, `com.google.android.apps.wellbeing`, `com.google.android.youtube`.
The user chose to restore only Gmail + the two sync adapters (TTS restored, then removed again).

**Second account trap:** microG (`app.revanced.android.gms`) registers a second account
with the same Gmail address (`type=app.revanced`). Its contacts sync is disabled; the real
`com.google` account is the one that syncs.

## 12. microG keepalive for Morphe YouTube (2026-11-04)

**Symptom:** after swiping microG from Recents, patched YouTube opens a browser help page
instead of the feed. microG only matters while it is running.

**Cause:** standard Android behaviour — "Clear all" in Recents calls
`killAllBackgroundProcesses()`, which kills any process **without a foreground service**.
ReVanced microG (`app.revanced.android.gms`) has no foreground service, so it dies.
It was already: Doze-whitelisted (`user,app.revanced.android.gms,10152`) and in standby
bucket 5 (EXEMPTED) — neither protects against task-removal kill.

**Fix:** Magisk module `tools/magisk/ke7_microg_keepalive/` (`service.sh`) that re-applies
the Doze whitelist at boot and, every 15 s, respawns microG if its process is gone by
sending the exported action
`app.revanced.android.gms.fitness.GoogleFitnessService.START` (a running service also
lifts the process out of the "background" adj class, so it survives `am kill-all`).

Verified: `am force-stop app.revanced.android.gms` → process gone → back as a new pid
within 25 s; YouTube Morphe then opens the normal feed.

Notes:
- `tran_freeze_cloud_support` was temporarily set to 0 while testing and restored to 1;
  the watchdog does not depend on it.
- microG must stay installed — it provides the Google APIs that Morphe YouTube calls.

## 13. Custom ROM direction: Pixel-like UI (2026-12-27)

**Goal:** Pixel Experience-style UI/experience on KE7 (Pixel Experience project itself was
discontinued 2024-04; PixelOS / DerpFest / Evolution X are the maintained equivalents).
User explicitly accepts LineageOS as a near-stock stepping stone, and wants a custom
kernel if needed. User does NOT need any userdata preserved (wants personal data gone);
top priority is **no hardbrick and a guaranteed restore to the current rooted Android 10
state without userdata**.

### Key facts established
- Device: Android 10 `KE7-H693HJKM-Q-GL-220729V478`, kernel **4.14.141+**, Treble
  enabled, VNDK 29, A-only with dynamic partitions (`super` 5.24 GB), bootloader
  unlocked (`orange`), Magisk 31.1 root (`su -c id` = uid=0).
- `adb reboot bootloader` → **LK fastboot** works (`is-userspace: no`, `unlocked: yes`);
  `fastboot reboot fastboot` → **fastbootd** works (`is-userspace: yes`,
  `max-download-size: 0x10000000` = 256 MB). Unlike `fastboot boot`, fastbootd
  partition flashing is available.
- `super` logical layout: `system` 0x5E3F1000 (1.58 GB), `product` 0xB24FC000
  (2.99 GB), `vendor` 0x1F717000 (0.52 GB). Deleting `system` + `product` frees
  ~4.57 GB — enough for a ~4.1 GB `arm64_bgN` GSI.
- **TrebleDroid wiki for this exact phone** (tested, all hardware working incl. camera,
  Wi-Fi, SIM/VoLTE, fingerprint, BT): `github.com/TrebleDroid/treble_experimentations/wiki/Tecno-Spark-6`.
  Method: disable vbmeta verification, delete `system`+`product` logical partitions,
  flash GSI to `system`, `fastboot -w`, reboot. Recommended: **DerpFest 14 QPR1 Feb
  patch** (`KoysX/treble_DerpFest_GSI` `v2024.02.12`, `arm64_bgN`).
  VoLTE fix: Phh Treble Settings → Misc → Install IMS APK for MediaTek Q Vendor.
  Warning on wiki: after Android 14 GSI, going back to older Android/stock may need
  a full partition restore — our BROM backups cover that.
- PixelOS 14 QPR2 release notes warn "Kernel 4.14 is particularly problematic";
  DerpFest 14 QPR1 Feb is the build actually verified on KE7.
- `transsion-mt6768-devs` GitHub org has `android_device_tecno_ke7` (lineage-20,
  README only), `android_vendor_tecno_ke7` (empty), and `tecno_tecno-ke7_dump`
  (813 MB stock system/vendor dump + `proprietary-files.txt` + `all_files.txt` +
  `board-info.txt`) — useful for Stage 2 device/vendor tree generation.
- `downstream-src/` is a **git sparse-checkout** of the 4.19.325 MTK kernel
  (83,093 tracked files; `build.config.mtk.aarch64.tiramisu` = Android 13,
  `arch/arm64/configs/vendor/mt6768_defconfig`, `CONFIG_ARCH_MTK_PROJECT="ke7_h693"`).
  `git sparse-checkout disable` in that repo materializes the full kernel for a
  custom kernel build (Stage 3). **Completed 2026-12-27 12:53:** full 1.8 GB tree
  (83,093 files) materialized from promisor remote
  `github.com/LineageOS/android_kernel_xiaomi_mt6768`; verified
  `arch/arm64/configs/vendor/mt6768_defconfig` present, worktree no longer sparse.
- Pre-GSI snapshot: `backup/pre-gsi-20261227-20261227-111410/` (17 partitions,
  SHA-256 manifest). All `backup/android-all-20261031-1945/MANIFEST.sha256` and
  `backup/android-full-20261031-132104/MANIFEST.sha256` verified OK.
- All ROM downloads go on the external drive in `roms/` (never /tmp or system disk).

### Scripts added
- `tools/watch-download.sh <url> <dest> <expected-size> [sha256]` — resilient
  downloader watcher for unreliable internet: `curl -C -` resume, stall detection
  (`--speed-time 45 --speed-limit 2000`, 900 s per-attempt timeout), single-watcher
  `flock`, logs attempts to `<dest>.log`, notifies on success, and **only** exits 0
  after size + `xz -t` CRC64 (and SHA-256 if supplied) pass; corrupt/oversized
  downloads are deleted and restarted from scratch.
- `tools/watch-kernel-fetch.sh` — retries `git sparse-checkout disable` on
  `downstream-src` (partial clone / promisor remote; full checkout fetches
  missing blobs and fails with `early EOF` on flaky links). Sets
  `http.lowSpeedLimit=2000`, `http.lowSpeedTime=30`, logs to `roms/kernel-fetch.log`,
  verifies `arch/arm64/configs/vendor/mt6768_defconfig` + empty sparse list.
- `tools/flash-gsi-ke7.sh <gsi.img>` — fastbootd GSI flash + vbmeta flags + `-w`.
- `tools/restore-android-after-gsi.sh` — fastbootd restore of `super` (from
  `super.img.zst` decompressed on external drive) + boot/recovery/dtbo/vbmeta×3
  + `-w`. Never touches NVRAM/calibration/preloader/LK.

### Stage plan
1. **Stage 1 (in progress):** flash DerpFest 14 QPR1 `arm64_bgN` GSI, verify hardware,
   restore Magisk + microG keepalive if desired.
2. **Stage 2:** build device-specific LineageOS 20 / DerpFest 14 / PixelOS ROM for KE7
   from source using stock dumps + generated device/vendor trees, with Pixel UI
   (launcher, wallpapers, fonts, bootanimation, GApps).
3. **Stage 3:** custom kernel from `downstream-src` (4.19.325), replacing stock 4.14.141.

## 14. Stage 1 — DerpFest 14 GSI running on KE7 (2026-12-27)

**Flashed and booting:** DerpFest 14 QPR1 `arm64_bgN` (`google/treble_arm64_bgN/tdgsi_arm64_ab:14/UQ1A.240205.004/1707755156:userdebug/release-keys`)
on top of stock Android 10 vendor (kernel 4.14.141+). GSI source file and checksums in
`roms/`; screenshots in `roms/screenshots/`. Setup wizard bypassed via
`device_provisioned=1` + `user_setup_complete=1`; DerpLauncher (Pixel-style) active.

**Root:** Magisk 31.1 app installed (`roms/Magisk-v31.1.apk`), patched boot
(`flash_images/boot_magisk31.img`) still on `boot`. Magisk 31.1 removed reactive su
prompts — pre-grant Shell in Magisk app (Superuser → `+` → Shell). Then
`adb shell /debug_ramdisk/su -c id` → `uid=0(root)` (context `u:r:magisk:s0`).

**Hardware verified:** Wi-Fi, camera, fingerprint HAL, sensors, audio thread, RIL/modem,
GPS providers. Still to verify physically: audio playback, fingerprint enrollment, GPS
fix, Bluetooth scan, SIM calls/data. Bluetooth crash fixed by `persist.sys.bt.unsupported.commands
182,183` + bt force-stop/restart (reboot persistence not yet tested).

**Lockscreen swipe-up FIXED:** After the GSI data wipe, `settings get global secure_frp_mode`
was `1`, so `DeviceProvisionedControllerImpl.isFrpActive()` returned true, which set
`mTouchDisabled=true` on the notification panel (`updateNotificationPanelTouchState()`).
Upward swipes were rejected by FalsingManager and the panel ignored touches. Fix:
`settings put global secure_frp_mode 0` (Setting from the FRP partition state on fresh
data; persistent settings-db write, reboot re-verification pending). After setting it to
0, `Factory Reset Protection active: false` and both user swipe-up unlock and `input
swipe` unlock work. FalsingManager was a red herring (it logs normal classifier detail
at DEBUG).

**Performance:** Animation scales set to 0.5 (window/transition/animator). 15 Google bloat
packages disabled via `pm disable-user` (reversible): wellbeing, turbo, as, as.oss,
settings.intelligence, setupwizard, restore, gearhead, pixel.support, gcs, feedback,
internal.betterbug, cbrsnetworkmonitor, work.clouddpc, gms.location.history. AppOps
background-ignore on `com.android.vending` and `com.google.android.googlequicksearchbox`.
Root cause of lag was memory pressure (4 GB RAM, ~40 Google processes) + Play Store
update storm, not CPU (idle ~90%, 44 °C) and not kernel D-state loadavg. Remaining:
Google app QSB respawn, Messages RCS/MDD churn, vsync prop
`debug.sf.disable_backpressure=1` in `/vendor/build.prop:409` (causes 30 fps UI;
existing `tools/magisk/ke7_vsync_fix` module not yet installed on GSI — note prior stock
ROM test was reverted as user felt worse; do not assume same result on GSI).

**Wi-Fi NVRAM warning (`NVRAM WARNING: Err = 0x10`):** scan shows bogus BSSID
`ff:ff:ff:ff:ff:ff`; `/data/nvram` absent, `/mnt/vendor/nvdata/APCFG/APRDEB/WIFI` (2050 B)
has zeros at offset 0x04 (candidate MAC). `/data/vendor/macwifi` and
`/data/vendor/nvramwifi` absent after data wipe; `wlan_assistant` looks there.
See `/tmp/opencode/wlan_assistant.asm` scratch notes.
**2026-12-27/28 (antigravity):** quick fix patched `/mnt/vendor/nvdata/APCFG/APRDEB/WIFI`
bytes 0x04..0x09 → `02 4b 65 37 00 01` and `BT_Addr` → `02 4b 65 37 00 02`; wlan0 MAC
changed and warning disappeared. **But both edits reverted after reboot** (files mtime
2026-12-27 21:59 UTC; bytes back to zeros/default, wlan0 default `00:08:22:xx:xx:xx`,
`NVRAM WARNING` is back) — MTK's nvram/nvdata sync regenerates them from the untouched
nvram partition. Needs a persistent approach (patch nvram record correctly or use
vendor nvram tool); direct file edit only lasts until reboot.

**Restore path:** `tools/restore-android-after-gsi.sh` (fastbootd `super` from
`backup/android-full-20261031-132104/super.img.zst`, boot/recovery/dtbo/vbmeta×3, `-w`).
BROM backup sets remain intact and verified.

## 15. Stage 3 — Linux 4.19.325 kernel build (2026-12-27)

**Why:** On DerpFest 14 GSI with stock kernel `4.14.141+`, `dumpsys cpuinfo` showed
`android.hardware.graphics.composer@2.1-service` burning 33% CPU (32% kernel) while
the Mali-G52 GPU sat idle at 4% load / 299 MHz. SystemUI shade frame times were
500/900/1350 ms (p50/p90/p95). Disabling HW overlays (`service call SurfaceFlinger
1008 i32 1`) dropped frame times to 133/200/200 ms (2× frames). Also, Android 16
targets kernel `4.19+`.

**Fixes applied on DerpFest 14 GSI (2026-12-27):**
- Wi-Fi `NVRAM WARNING: Err = 0x10` fixed by patching `/mnt/vendor/nvdata/APCFG/APRDEB/WIFI`
  offset `0x04..0x09` to `02:xx:xx:xx:xx:01` (backup: `/data/local/tmp/WIFI.bak`).
- BT address patched in `/mnt/vendor/nvdata/APCFG/APRDEB/BT_Addr` offset `0x00..0x05`
  to `02:xx:xx:xx:xx:02` (backup: `/data/local/tmp/BT_Addr.bak`).
- Silenced verbose RIL/radio log tags (`persist.log.tag.* = S`), shrunk logd buffer
  (`logcat -G 256K`), disabled window blurs (`disable_window_blurs=1`), ran ART
  `cmd package bg-dexopt-job`.

**Kernel build (`downstream-src`, Linux 4.19.325, `aarch64-linux-gnu-gcc 16.2.0`):**
- Config: `vendor/mt6768_defconfig` → `out-4.19/.config` with
  `CONFIG_SYSTEM_TRUSTED_KEYRING` disabled, `CONFIG_CUSTOM_KERNEL_LCM="nt36525b_hdp_dsi_vdo_txd_boe_ke7"`,
  `CONFIG_LCM_WIDTH="720"`, `CONFIG_LCM_HEIGHT="1640"`.
- Source fixes applied to `downstream-src/` for GCC 16 / OpenSSL 3.5:
  1. `scripts/extract-cert.c`: guard PKCS#11 engine block with `|| defined(OPENSSL_NO_ENGINE)`.
  2. `include/linux/keyslot-manager.h`: drop `inline` from `ksm_flock` declaration.
  3. `include/linux/blk-crypto.h`: drop `inline` from `blk_crypto_flock` declaration.
  4. `drivers/misc/mediatek/connectivity/common/Kbuild` & `wlan/core/gen4m/Makefile`: remove `-Werror`.
  5. `drivers/misc/mediatek/flashlight/Makefile`: guard empty `MTK_PLATFORM`/`MTK_PROJECT` `-D`.
  6. `drivers/misc/mediatek/video/mt6768/videox/disp_recovery.c`: add weak stub `int __weak nvt_update_firmware(char *firmware_name) { return 0; }`.
- LCM driver created: `drivers/misc/mediatek/lcm/nt36525b_hdp_dsi_vdo_txd_boe_ke7/`
  (cloned from `nt36672ah_hdp_dsi_vdo_tcl_csot`, registered in `mt65xx_lcm_list.{c,h}`).
  Applied verified KE7 values from `dts/panel-nt36525b-ke7.dtsi`: `720×1640`,
  HFP/HBP/HSA `16/20/4`, VFP/VBP/VSA `20/10/2`, `GPIO_LCM_RST=45`,
  `GPIO_LCD_BIAS_ENP_PIN=153`, `GPIO_LCD_BIAS_ENN_PIN=152`, `PLL_CLOCK=228`.
  **Note:** DCS init sequence is still from `nt36672ah`; exact `nt36525b_hdp_dsi_vdo_txd_boe_ke7`
  table is not public on GitHub and lives inside `flash_images/lk.img` (offset `0x93214`)
  and `kernel_uncompressed` (offset `0x113ffb1`).
- Build command:
  ```bash
  make -C downstream-src O=../out-4.19 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    HOSTCFLAGS="-DOPENSSL_NO_ENGINE" KCFLAGS="-Wno-error" -j4 Image.gz-dtb
  ```
- Output: `out-4.19/arch/arm64/boot/{Image (31M), Image.gz (12M), Image.gz-dtb (12M)}`.
- Test boot image packed with `mkbootimg` (header v2, stock ramdisk/recovery_dtbo,
  4.19 `Image.gz` + `mt6768.dtb`): `flash_images/boot-4.19-test.img` (28M).
- **First `fastboot boot` test result (2026-12-27):** sent cleanly (`OKAY`, 0.83s),
  phone did not enumerate on ADB/fastboot. After holding Power to reboot into Android,
  `ro.boot.bootreason` was **`lk_crash`** and `/sys/fs/pstore/console-ramoops` still
  only contained the clean `4.14.141+` shutdown — confirming LK crashed **before**
  entering Linux.
- **Root cause found:** `stock_boot_unpack/dtb` starts with magic `d7 b7 ab 1e`
  (Android `dt_table_header` format), NOT a raw FDT (`d0 0d fe ed`). We passed raw
  `mt6768.dtb` to `mkbootimg --dtb`. Fix: wrap the DTB in a `dt_table_header` image
  (using `mkdtimg` or matching header) and also compare `stock_boot_unpack/dtb` vs
  generic `mt6768.dtb` before the next test boot.
- **Important LK reminder (see line 67):** `fastboot boot` is a **no-op** on this LK
  (prints `OKAY`, never executes, then falls back with `ro.boot.bootreason=lk_crash`).
  Both `boot-4.19-test.img` and `boot-4.19-v2.img` were tested via `fastboot boot`,
  so neither actually executed Linux 4.19.325. To genuinely test 4.19, we must:
  1. Ensure `Image.gz` uses the required gzip header (`1f 8b 08 00 00 00 00 00 02 ff`:
     `gzip -9 -n`, OS byte patched to `0xff`).
  2. Keep the valid `d7 b7 ab 1e` (`dt_table_header`) DTB section.
  3. Flash via `fastboot flash boot` (rollback: `flash_images/boot_magisk31.img`).
- **`boot-4.19-v2.img` (28M):** packed with header v2, stock ramdisk/recovery_dtbo,
  stock `d7 b7 ab 1e` DT table (`111,907 B`), and 4.19 `Image.gz` (`12,022,153 B`).
  Verified with `unpack_bootimg` against `boot_signed.img`.
- **`boot-4.19-v3.img` (28M):** recompressed with exact LK gzip header
  (`1f 8b 08 00 00 00 00 00 02 ff`), stock `d7 b7 ab 1e` DT table (`111,907 B`),
  header v2. Flashed cleanly via `fastboot flash boot` (`1.086s`). On reboot, phone
  dropped to `0e8d:2000 MT65xx Preloader` (no ADB/fastboot).
- **Restored cleanly via `mtkclient`:** wrote `flash_images/boot_magisk31.img` back to
  `boot` (sector 1157120, 65536 sectors, 100%) and sent reset.
- **Root cause hypothesis for next attempt:** stock `4.14` DT table (`d7 b7 ab 1e`)
  may be incompatible with `4.19.325`, or `4.19.325` needs `4.19` DTBs wrapped in
  `dt_table_header` (plus exact `nt36525b` DCS init table).
- **DT table analysis (2026-12-27):** `stock_boot_unpack/dtb` is a 64-byte header
  (32 B `dt_table_header` + 32 B `dt_table_entry`, `count=1`, `id=0`, `rev=0`,
  `page_size=2048`) followed by 1 raw FDT (`111,843 B`, `d00dfeed`).
  Wrapped `out-4.19/arch/arm64/boot/dts/mediatek/mt6768.dtb` (`118,867 B`) in the
  identical 64-byte header → `out-4.19/mt6768-4.19.dtimg` (`118,931 B`, magic
  `d7 b7 ab 1e`).
- **Exact `nt36525b` DCS init table extracted & cross-verified (2026-12-27):**
  `struct LCM_setting_table` uses 128-byte stride (`u32 cmd; u8 count; u8 para_list[123]`).
  Located at `lk.img @ 0xa967c` and `kernel_uncompressed @ 0x1799888` — **186/186 entries
  match byte-for-byte** (pages `0x20`, `0x23`, `0x24`, `0x25`, `0x26`, `0x27`, `0xD0`, `0x10`,
  ending with `0x29` Display On, `0x11` Sleep Out). Saved to
  `out-4.19/nt36525b_init_verified.h` and spliced directly into
  `downstream-src/drivers/misc/mediatek/lcm/nt36525b_hdp_dsi_vdo_txd_boe_ke7/nt36525b_hdp_dsi_vdo_txd_boe_ke7.c`.
- **`boot-4.19-v5.img` (28M):** rebuilt `4.19.325` with the exact 186-entry
  `nt36525b` DCS init table, verified GPIOs (RST=45, ENP=153, ENN=152), `PLL_CLOCK=228`,
  `720×1640` porches, LK gzip header (`1f 8b 08 00 00 00 00 00 02 ff`, `12,021,352 B`),
  and wrapped `4.19` DTB (`mt6768-4.19.dtimg`, `118,931 B`, magic `d7 b7 ab 1e`).
  Flashed via `fastboot flash boot` (`1.119s`). Did not come up on ADB or fastboot
  within 90s; restored cleanly via `mtkclient` (`boot_magisk31.img` written to sector
  1157120, 65536 sectors, 100%, reset sent).
- **`boot-4.19-v4.img` (28M):** packed with header v2, `Image.lk.gz`
  (`1f 8b 08 00 00 00 00 00 02 ff`), `mt6768-4.19.dtimg` (`d7 b7 ab 1e`), stock
  ramdisk/recovery_dtbo. Verified with `unpack_bootimg`. Ready to test-flash once
  approved (rollback via `mtkclient` + `flash_images/boot_magisk31.img`).

### Post-v5 Diagnosis, Persistent UI Fixes & `boot-4.19-v6.img` (2026-12-27)
- **Phone restored & verified:** `4.14.141+`, `ro.boot.bootreason=PowerKey`.
- **Persistent UI smoothness fixes installed:** `/data/adb/service.d/99-ke7-ui-smooth.sh` (`755`, waits for `sys.boot_completed=1` + 5s) runs `service call SurfaceFlinger 1008 i32 1` (disable HW overlays), `logcat -G 256K`, and `setprop debug.sf.disable_backpressure 1`. Also verified persistent props intact (`disable_window_blurs=1`, `persist.sys.phh.mtk_ged_kpi=1`, `persist.log.tag.RmcNwHdlr=S`).
- **`pstore` check:** `/sys/fs/pstore/console-ramoops` only contained the previous `4.14.141+` clean shutdown (`mtk_wdt_shutdown` at `585.77s`). `boot-4.19-v5.img` never wrote to `ramoops` (failed in LK or very early boot).
- **Offline diff (`boot_magisk31.img` vs `boot-4.19-v5.img`):**
  - `v5` had been packed with stock `boot_signed.img` ramdisk (`16,273,052 B`), `rec_dtbo_sz=67007`, `os_ver=0x14000146`, and gzip OS byte `0xff`.
  - Working `boot_magisk31.img` uses `ramdisk=817,668 B`, `rec_dtbo_sz=0`, `os_version=10.0.0`, `os_patch_level=2022-07` (`0x14000167`), and standard gzip OS byte `0x03` (`1f 8b 08 00 00 00 00 00 02 03`).
  - DTB basics (`model`, `compatible`, `chosen.bootargs`, `memory`) in `out-4.19/arch/arm64/boot/dts/mediatek/mt6768.dtb` match `out-4.19/stock_fdt_0.dtb`.
  - Config basics (`ARM64_VA_BITS=39`, `4K_PAGES`, `RANDOMIZE_BASE`, `CMDLINE`, `PSTORE*`, `ANDROID_BINDER_IPC`, `DM_VERITY`, `LCM 720x1640`) match; `CONFIG_MTK_RAM_CONSOLE` / `CONFIG_MTK_AEE_FEATURE` / `CONFIG_MTK_AEE_IPANIC` are unset and `CONFIG_MTK_UART_USB_SWITCH=n` in 4.19.
- **Built `flash_images/boot-4.19-v6.img` (13 MB, verified offline, NOT flashed yet):** `out-4.19/Image.v6.gz` (gzip OS byte `0x03`, exact 186-entry `nt36525b` DCS init) + `out-4.19/magisk31_unpack/ramdisk` (`817,668 B`) + `out-4.19/mt6768-4.19.dtimg` (`118,931 B`), `os_version=10.0.0`, `os_patch_level=2022-07`, `rec_dtbo_sz=0`.

### Root Cause Found: Missing Appended FDT in `kernel` (`Image.gz-dtb`) & `boot-4.19-v7.img` (2026-12-27)
- **Test of `boot-4.19-v6.img`:** flashed cleanly (`OKAY`, 0.565s), cycled into `0e8d:2000 MT65xx Preloader` (at ~24s and ~30s), rolled back cleanly via `mtkclient` to `flash_images/boot_magisk31.img` (100%, sector `1157120`, 65536 sectors). Confirmed back online on `4.14.141+`.
- **Exact root cause identified offline (`zlib.decompressobj` on `boot_magisk31.img` vs `Image.v6.gz`):**
  - Working `boot_magisk31.img` `kernel` (`9,235,729 B`) is `Image.gz-dtb`: `9,115,806 B` gzipped `Image` (`text_offset=0x80000`, `image_size=30.06 MB`, `flags=0xa`) **plus `119,923 B` raw FDT (`d0 0d fe ed`) appended immediately after the gzip stream** (matching `dt_table` entry 0 size `119,923 B`).
  - `Image.v6.gz` (`12,021,352 B`) had **0 trailing bytes** (no appended FDT!).
  - Both `dt_table_header` structures (`magic=0xd7b7ab1e`, `hdr_sz=32`, `entry_sz=32`, `cnt=1`, `off=32`, `page=2048`, `ver=0`, `dt_off=64`) are otherwise 100% identical.
- **Built `flash_images/boot-4.19-v7.img` (verified offline, NOT flashed yet):** `out-4.19/Image.v7.gz-dtb` (`12,021,352 B` gzipped `Image` + `118,867 B` appended `mt6768.dtb` `d0 0d fe ed`) + `boot_magisk31.img` ramdisk (`817,668 B`) + `mt6768-4.19.dtimg` (`118,931 B`).

### `boot-4.19-v7.img` Test & `boot-4.19-v8.img` (2026-12-27 / 2026-12-28)
- **Test of `boot-4.19-v7.img`:** flashed cleanly (`12776 KB`, `OKAY`, 0.560s), cycled into `0e8d:2000 MT65xx Preloader` (at ~24s and ~30s), rolled back cleanly via `mtkclient` to `flash_images/boot_magisk31.img` (100%, sector `1157120`, 65536 sectors). Confirmed back online on `4.14.141+`, `ro.boot.bootreason=PowerKey`.
- **`pstore` check:** `/sys/fs/pstore/console-ramoops` still only contained the previous `4.14.141+` clean shutdown (`mtk_wdt_shutdown` at `671.37s`). `4.19.325` is failing **before `pstore` initializes** (either in LK or very early kernel init).
- **UI fixes:** `/data/adb/service.d/99-ke7-ui-smooth.sh` is intact (`755`); re-applied immediately (`Result: Parcel(NULL)`).
- **All boot-container details now match `boot_magisk31.img`:** v2 header, `os_version=10.0.0`, `os_patch_level=2022-07`, `rec_dtbo_sz=0`, working ramdisk (`817,668 B`), gzip OS byte `0x03`, appended raw FDT (`d0 0d fe ed`), `dt_table_header` magic `0xd7b7ab1e`.
- **Built `flash_images/boot-4.19-v8.img` (verified offline, NOT flashed yet):** isolates DTB vs kernel by pairing `out-4.19/Image.v6.gz` (`4.19.325`) with **`boot_magisk31.img`'s exact working raw FDT (`119,923 B`, appended)** and **`boot_magisk31.img`'s exact `dtb` (`119,987 B`)**.

### Rebuilt `4.19.325` without `ARM64_VHE` / `SHADOW_CALL_STACK` -> `boot-4.19-v9.img` (2026-12-28)
- **Disabled in `out-4.19/.config`:** `CONFIG_ARM64_VHE=n`, `CONFIG_SHADOW_CALL_STACK=n` (note: `CONFIG_ARM64_LSE_ATOMICS` remained `y` after `olddefconfig`).
- **Build:** `Image.gz-dtb` rebuilt cleanly (exit 0, 11m14s).
- **Packed `flash_images/boot-4.19-v9.img` (verified offline, NOT flashed yet):** `out-4.19/arch/arm64/boot/Image.gz-dtb` + `boot_magisk31.img` ramdisk (`817,668 B`) + `mt6768-4.19.dtimg` (`118,931 B`) + patched `second_addr=0x40f00000`.

### `boot-4.19-v9.img` Test Result (2026-12-28)
- **Flashed cleanly** (`12694 KB`, `OKAY`, 0.541s), cycled into `0e8d:2000 MT65xx Preloader` (~27s and ~33s), rolled back cleanly via `mtkclient` to `flash_images/boot_magisk31.img` (100%, sector `1157120`, 65536 sectors).
- **Verified back online:** `4.14.141+`, `ro.boot.bootreason=PowerKey`.
- **`pstore`:** still only held the previous `4.14.141+` clean shutdown (`1317.28s`). `v3`, `v5`, `v6`, `v7`, and `v9` have ALL silently reset before `pstore` initializes.
- **UI fixes:** re-applied immediately (`Result: Parcel(NULL)`).
- **Next strategic step:** stop blind `gcc 16.2.0` `4.19` reflashes; either switch to an Android/LLVM **Clang** toolchain matching `4.19`, or test a **different known-good `mt6768` kernel** / `boot-4.19-v8.img` (stock DTB isolation) first to break the silent Preloader loop.

### Offline Investigation: Compiler Gap & AOSP `clang-r416183b` (2026-12-28)
- **Stock `4.14.141+` banner (`kernel_uncompressed`):** `Android (5484270 based on r353983c) clang version 9.0.3 (LLVM 9.0.3svn)`.
- **Our `4.19.325` (`lineage-24.0`) was built with:** `gcc version 16.2.0 (GCC), GNU ld (GNU Binutils) 2.47` — a **7-year compiler gap**.
- **Downloaded portable AOSP `clang-r416183b` (Clang 12.0.5 / LLD)** directly into `tools/clang-r416183b/` (no system packages installed, no flashing).
- Started clean build in `out-4.19-clang/` using `CC=clang`, `LD=ld.lld`, `AR/NM/OBJCOPY/OBJDUMP/STRIP=llvm-*`, `vendor/mt6768_defconfig`, `nt36525b_hdp_dsi_vdo_txd_boe_ke7` (`720x1640`).

### Clean `4.19.325` Build with AOSP `clang-r416183b` (2026-12-28)
- **Result:** Clean exit 0 in **9m47s** on the first try — **zero `-Wno-error` hacks**, **zero `modpost` section mismatches**, full **`LTO vmlinux.o`** with `ld.lld` + `llvm-*` binutils.
- **Output:** `out-4.19-clang/arch/arm64/boot/Image.gz-dtb` (`13,434,108 B` total = `13,315,241 B` gzipped `Image` + `118,867 B` appended FDT `d00dfeed`; uncompressed `31,672,336 B`, `text_off=0x80000`, `image_size=36.30 MB`, `flags=0xa`, `magic=ARMd`).
- **Not flashed** (awaiting user decision).

### `boot-4.19-clang-v10.img` Test Result (2026-12-28)
- **Packed:** `out-4.19-clang/arch/arm64/boot/Image.gz-dtb` (`13,434,108 B`) + `boot_magisk31.img` ramdisk (`817,668 B`) + `mt6768-4.19.dtimg` (`118,931 B`), `second_addr=0x40f00000`, `os_version=10.0.0`, `os_patch_level=2022-07`, `rec_dtbo_sz=0`.
- **Flashed cleanly** (`14040 KB`, `OKAY`, 0.577s).
- **Result:** Bootlooped — Tecno logo + Orange State text appear, blank screen, resets to `0e8d:2000 MT65xx Preloader` (~30s and ~36s).
- **Eliminated so far:** boot header v2 fields, `second_addr`, `os_ver`, `rec_dtbo_sz`, ramdisk, gzip OS byte (`0x03` vs `0xff`), appended FDT (`Image.gz-dtb`), `dt_table_header`, `ARM64_VHE`, `SHADOW_CALL_STACK`, and GCC 16 vs AOSP `clang-r416183b` (Clang 12 / LLD).
- **Rolling back** via `mtkclient` to `flash_images/boot_magisk31.img`.

### Offline DTB & MTK Config Diff (2026-12-28) — MAJOR FINDING
Comparing `out-4.19/stock_fdt_0.dtb` (210 top-level nodes) vs `out-4.19-clang/arch/arm64/boot/dts/mediatek/mt6768.dtb` (212 top-level nodes):
- **ONLY in stock 4.14 (MISSING in 4.19 `mt6768.dtb`):**
  - `apxgpt@10008000` (APXGPT hardware timer)
  - `sys_timer@10017000` (MTK system timer)
  - `gpufreq`
  - `usb0@11200000`
  - `wifi@18000000`
- **ONLY in 4.19 `mt6768.dtb` (Xiaomi `lancelot`/`merlin` leftovers):**
  - `xiaomi_touch`, `simtray`, `rt-pd-manager`, `ssmr`, `tee_sanity`, `cmdq-bdg-test`, `ktf-cmdq-test`
- **Key MTK config differences (`kernel_config.txt` vs `out-4.19-clang/.config`):**
  - `CONFIG_ARCH_MTK_PROJECT`: `"ke7_h693"` vs `""`
  - `CONFIG_MTK_WATCHDOG`: `y` vs `<unset>`
  - `CONFIG_MTK_WD_KICKER`: `y` vs `<unset>`
  - `CONFIG_MTK_RAM_CONSOLE` / `CONFIG_MTK_AEE_FEATURE` / `CONFIG_MTK_AEE_IPANIC`: `y` vs `<unset>`
  - `CONFIG_MTK_GZ_MAIN`: unset vs `y`
  - `CONFIG_EXTCON_MTK_USB`: `n` vs `y`
  - `CONFIG_PHY_MTK_TPHY`: unset vs `y`
  - `CONFIG_MTK_CM_MGR`: `y` vs `n`

- **Correction to above DTB/config diff:**
  - `systimer@10017000`, `usb0@11200000`, `gpufreq`, and `wifi@18000000` ARE present in `mt6768.dts` (they had DT labels, so the unlabelled regex missed them). Only `apxgpt@10008000` is absent from `mt6768.dts`.
  - `CONFIG_MEDIATEK_WATCHDOG=y` and `CONFIG_MEDIATEK_WATCHDOG_PM=y` ARE enabled in `4.19` (renamed from `CONFIG_MTK_WATCHDOG`).

### Early-Boot DT Verification & 32 MB Uncompressed Image Hypothesis (2026-12-28)
- **Early-boot DT nodes match address-for-address** between `stock_fdt_0.dtb` and `out-4.19-clang/.../mt6768.dtb`: `arm,psci`, `arm,gic`, `arm,armv8-timer`, `mediatek,mt6768-pinctrl`, `mediatek,sys_timer` (`0x10017000`), `mediatek,toprgu` (`0x10007000`).
- **New concrete hypothesis — uncompressed ARM64 `Image` size > 32 MB:**
  - Working stock `4.14.141+`: `image_size = 0x1e0f000` (**30.06 MB**, under 32 MB)
  - Failing GCC 16 `4.19.325`: `image_size = 0x2442000` (**36.26 MB**, over 32 MB)
  - Failing Clang 12 `4.19.325`: `image_size = 0x244c000` (**36.30 MB**, over 32 MB)
  - If KE7's LK or reserved decompression buffer caps uncompressed kernel `Image` at **32 MB** (`0x2000000`), every `4.19` build so far would fail silently before entering the kernel.

### `boot-4.19-clang-small-v11.img` (`-Os`, `CONFIG_DEBUG_INFO=n`) (2026-12-28)
- Clean rebuild with `clang-r416183b` (exit 0, 8m12s).
- `Image.gz-dtb`: `12,695,041 B` (`12,576,174 B` gz + `118,867 B` appended FDT).
- Uncompressed `Image`: **`29,530,128 B` (28.16 MiB)**, `image_size` (incl. BSS): **`0x2242000` (34.26 MB)** (down from `36.30 MB`).
- Packed & verified offline: `flash_images/boot-4.19-clang-small-v11.img` (14 MB, NOT flashed yet).

- **Offline verification of `boot-4.19-clang-small-v11.img`:**
  - 2048-byte header diff vs `boot_magisk31.img`: only 2 expected diffs (`kernel_size` @ `0x008`, `dtb_size` @ `0x670`).
  - Gzip stream valid (`eof=True`, `12,576,174 B` → `29,530,128 B` uncompressed).
  - Appended FDT valid (`118,867 B`, `magic=d00dfeed`, `totalsize=118867`, `dtc` exit 0).
  - `vmlinux` `llvm-size`: `text=19,856,558` (`.text` 17.6 MB, `.rodata` 6.8 MB), `data=9,549,955`, `bss=6,356,872` (6.1 MB), total `35,763,385` (`0x221b4b9`).

### `boot-4.19-clang-u32m-v12.img` (Trimmed: no `MEDIA`/`RC_CORE`/`NFC`/`P73`/`SOUND`/`DEBUG_LIST`/`MAGIC_SYSRQ`) (2026-12-28)
- Clean rebuild with `clang-r416183b` (exit 0, 1m57s final link).
- `Image.gz-dtb`: `12,370,741 B` (`12,251,874 B` gz + `118,867 B` appended FDT).
- Uncompressed `Image`: **`28,731,408 B` (27.40 MiB)**; `image_size` (incl. BSS): **`0x217c000` (33.48 MB)** (down from `36.30 MB`; only `1.48 MB` above `0x2000000`).
- Packed & verified offline: `flash_images/boot-4.19-clang-u32m-v12.img` (13 MB, NOT flashed yet).

### `boot-4.19-clang-u32m-v14.img` — Under 32 MB Including BSS! (2026-12-28)
- Disabled `CONFIG_CFG80211`, `CONFIG_MTK_COMBO`, `CONFIG_WLAN_DRV_BUILD_IN` (on top of `MEDIA_SUPPORT`/`RC_CORE`/`NFC`/`P73`/`SOUND`/`BT`/`WLAN`/`DEBUG_LIST`/`MAGIC_SYSRQ`/`DEBUG_INFO` + `-Os`).
- Clean rebuild with `clang-r416183b` (exit 0, 1m45s).
- `Image.gz-dtb`: `11,168,401 B` (`11,049,534 B` gz + `118,867 B` appended FDT).
- Uncompressed `Image`: **`25,960,464 B` (24.76 MiB)** (vs stock `4.14`: `25,573,388 B` / 24.39 MiB).
- **`image_size` (incl. BSS): `0x1e35000` (30.21 MB) — UNDER 32 MB!** (vs stock `4.14`: `0x1e0f000` / 30.06 MB).
- Packed & verified offline: `flash_images/boot-4.19-clang-u32m-v14.img` (12 MB, NOT flashed yet).

### `boot-4.19-clang-u32m-v14.img` Test Result (2026-12-28)
- **Flashed cleanly** (`11828 KB`, `OKAY`, 0.513s).
- **Result:** Still cycled into `0e8d:2000 MT65xx Preloader` (~33s and ~39s), timed out after 45s.
- **Confirmed ruled out:** 32 MB uncompressed / BSS `image_size` limit (`24.76 MiB` uncompressed, `30.21 MB` incl. BSS — matching stock `4.14.141+`'s `30.06 MB`).
- **Rolling back** via `mtkclient` to `flash_images/boot_magisk31.img`.

### ROOT CAUSE of every failed 4.19 boot up to v14: LK panic at bootargs.c:96 (2026-12-28)

**All test images v3–v14 never entered Linux.** `expdb` (dumped with `mtkclient r expdb`
while the phone was looping in Preloader) shows the truth:

```
ERROR: ufdt_overlay_do_fixups():Couldn't find 'otg_iddig' symbol in main dtb
ERROR: ufdt_overlay_apply():failed to perform fixups in overlay
[2053] ufdt_apply_overlay() failed!
[2054] boot image dtb_overlay fail
[7084] panic (caller 0x4c4253f7): ASSERT at (app/mt_boot/bootargs.c:96): fdt_bootargs
```

- This LK is built with `LK_MAIN_DTB_BUILT_IN`; `prepare_kernel_dtb()`
  (`svoboda18/lk` `app/mt_boot/fdt_op.c:792`) overlays the stock `dtbo` partition
  (67959-byte overlay) onto the boot image's DTB. The stock dtbo's `__fixups__`
  requires 32 symbols in the main DTB.
- Our LineageOS 4.19 `mt6768.dtb` had 29/32: missing `otg_iddig`,
  `flashlights_aw36515`, `flashlights_ocp81375` (working Android 10 boot DTB
  `out-4.19/magisk31_unpack/dtb` has all 32).
- On failure LK never copies the merged DTB to `get_kernel_fdt()`; `bootargs_init()`
  asserts because `/chosen/bootargs` is absent → LK panic → LK watchdog dump (~17 s) →
  reset → Preloader loop. No kernel ever ran.
- **Caution:** `out-4.19/stock_fdt_0.dtb` came from `flash_images/boot_signed.img`
  (111843-B FDT, lacks aw36515); it is *not* the working Android 10 boot DTB
  (119923-B FDT). Comparing against it produced misleading DTB diffs earlier.

**Fix (v15):** added the 3 missing nodes/labels to
`downstream-src/arch/arm64/boot/dts/mediatek/mt6768.dts`:
`otg_iddig: otg_iddig { compatible = "mediatek,usb_iddig_bi_eint"; }` (4.19
`usb20/mt6768/usb20_host.c` binds this), `flashlights_aw36515` and
`flashlights_ocp81375` compat nodes (`flashlights-ocp81375.c` exists in 4.19).
Rebuilt `mt6768.dtb` (119270 B, 266 symbols; all 32 dtbo fixups resolve) and packed
with the new `tools/pack-boot-4.19.py`.

### `boot-4.19-clang-v15.img`: first real Linux 4.19 boot (2026-12-28)

- Flashed OK (`12,111,872 B`; header diff vs `boot_magisk31.img` = only kernel_size +
  dtb_size). LK no longer panics: log shows `decompress_kernel takes 576 ms`, modem
  loaded, jump.
- `mtkclient r expdb /tmp/opencode/expdb_v15.bin` now contains a **real 4.19 kernel
  log** (512 KB, `LOG_BUF_SHIFT=19`): `Booting Linux on physical CPU 0x0…`,
  `Linux version 4.19.325-cip136-st20-g9aa3fdfd82e9-dirty … clang 12.0.5 … #7 SMP
  PREEMPT`, `Machine model: MT6769V/WB`, memory map 3.39 GB, PSCI v1.1, 8 CPUs,
  GICv3, arch timer 13 MHz, pinctrl, PMIC MT6358 pwrap + regulators, RTC, Mali GPU
  DDK r32p1 probed, GPU DVFS 823 MHz, cpufreq/PPM, thermal, accdet, CCCI/modem init
  (modem RPC works: `ccci0/rpc get_md_dtsi_val …`).
- Still resets after ~14–16 s cycle. The 512 KB log ends mid-line during ccci init;
  no panic/oops and **no "Watchdog enabled"** (`mtk_wdt_probe()` never runs).
  LK kdump reads `wdt_status 0x800` / `kedump: last is full pmic reset!`.
- Restored via `mtkclient w boot flash_images/boot_magisk31.img` + `reset`; note
  `mtkclient reset` leaves the phone **powered off** (manual Power press needed).
- `out-4.19-clang/.config` is the trimmed v14 config (`-Os`, no MEDIA/NFC/RC_CORE/
  SOUND/BT/WLAN/CFG80211/MTK_COMBO/DEBUG_INFO), `image_size=30.21 MiB`.

### `boot-4.19-clang-v16-wdt.img`: early-disable LK watchdog hypothesis (2026-12-28)

- LK leaves TOPRGU WDT enabled (`MTK_WDT_MODE 0x5d`, ~10 s timeout) and does not
  disable it before `boot_linux`; the slow verbose 4.19 initcall sequence has not
  reached `mtk_wdt_probe()` when the hardware reset fires (no panic output; log stops
  ~6–8 s after jump at ccci probe; cycle 14–16 s).
- Patch: added `early_initcall(ke7_boot_wdt_disable)` in
  `downstream-src/drivers/watchdog/mtk_wdt.c` — ioremaps `0x10007000`, clears
  `WDT_MODE_EN` with key `0x22000000`; driver still probes/registers later.
- Rebuilt `Image.gz-dtb` (`gz=11,050,016 B`, `image_size=30.21 MiB`, string
  `disabled bootloader WDT early` present in Image) and packed
  `flash_images/boot-4.19-clang-v16-wdt.img` (12,111,872 B; header diff vs
  `boot_magisk31.img` = only kernel_size + dtb_size).
- **NOT flashed yet** — phone was left powered off after the mtkclient restore; a
  manual Power press is needed to boot 4.14, then flash v16 and watch/rollback.

### Debug tooling notes (2026-12-28)
- `mtkclient r expdb <file>` works while the phone loops in Preloader and captures
  LK/ATF/kernel logs (records in the last 2 MiB). Do it before restoring boot.
- `tools/pack-boot-4.19.py <Image.gz-dtb> <ramdisk> <fdt.dtb> <out.img>` wraps the raw
  FDT in `dt_table_header`, packs boot header v2, patches `second_addr=0x40f00000`,
  and verifies header diffs vs `flash_images/boot_magisk31.img`.
- Extracted 4.19 kernel console text: `/tmp/opencode/v15_s0_kernel.txt`; raw expdb:
  `/tmp/opencode/expdb_v15.bin`.

### UI smoothness fixes persistence verified (2026-12-28 05:28)

- Previous `/data/adb/service.d/99-ke7-ui-smooth.sh` did launch (Magisk log
  `service.d: exec [99-ke7-ui-smooth.sh]`) but its `service call SurfaceFlinger 1008 i32 1`
  was NOT in effect at the next check: `service call SurfaceFlinger 1010` returned
  `mDebugDisableHWC=0`. On this GSI SurfaceFlinger can be absent/restarted around boot
  (observed `Service SurfaceFlinger does not exist` during a reboot), so a single early
  call is unreliable.
- New robust script (`tools/ke7-ui-smooth.service.sh`, installed as
  `/data/adb/service.d/99-ke7-ui-smooth.sh`, root:root 0755, logs to
  `/data/local/tmp/ke7-ui-smooth.log`): waits for `sys.boot_completed`, re-applies
  global settings (disable_window_blurs=1, animation scales 0.5, secure_frp_mode=0),
  props (`debug.sf.disable_backpressure=1`, `persist.sys.phh.mtk_ged_kpi=1`, RIL log
  tags S), `logcat -G 256K`, and calls SF transaction `1008 i32 1` (force GPU
  composition = disable HW overlays) every 5 s for the first 3 minutes, logging
  readback via transaction `1010` (last int32 of parcel = mDebugDisableHWC).
- **Verified across a full reboot** (safe path: `adb reboot bootloader` →
  `fastboot reboot`, ADB back in 72 s): Magisk executed the script at 05:28:22; after
  `boot_completed` try=0 succeeded (`Parcel(NULL)`), readback 1010 = 1. Settings still
  blurs=1, animations 0.5, frp=0; props bp=1, ged=1, rmc=S.
- Roadmap confirmed by user: after 4.19 boots → try even newer kernels (as new as
  possible for this device) → fix the HWComposer bottleneck from source → bring up
  newer Android (16/17).

### v16–v18 WDT / charger-mode findings (2026-12-28 05:30–06:00)

- **`boot-4.19-clang-v16-wdt.img`** (early `WDT_MODE` clear of bit0 only, 0x5d→0x5c):
  the 4.19 kernel got **into Android userspace** (on a charger-mode boot):
  `Freeing unused kernel memory: 4352K` → `magiskinit: First Stage Init` → init mounts
  vendor(dm-0)/system(dm-1), loads SELinux, parses all rc files, starts ueventd/logd/
  lmkd/servicemanager/hwservicemanager/surfaceflinger/audioserver… However normal-mode
  boots still reset every ~15 s with preloader `[pmic_check_rst] AP Watchdog` /
  `RAM_CONSOLE wdt_status 0x2` (RE_BOOT_BY_WDT_SW).
- **LK charging-mode boot discovered:** `ke7_dt` debug print (v17) + LK log show
  `lk boot mode = 8, boot reason = 3` → `/firmware/android/mode = "charger"` (init does
  `on charger` → `class_start charger`, never `late-init`), while normal boot is
  `lk boot mode = 0, boot reason = 4` → mode `normal`. Verified working 4.14 Android:
  `getprop ro.bootmode = normal`, DT `/proc/device-tree/firmware/android/mode = normal`,
  no userspace charger process. (Charger-mode boots also exist on 4.14; charger app
  handles them. Not itself the bug.)
- **`boot-4.19-clang-v17-nowdt.img`** (wrote WDT_MODE=0x0 fully + mtk_wdt_probe returns
  -ENODEV + ke7_dt print): no `Freeing unused`, no init/magiskinit in expdb; both logs
  stop around ccci init and reset still happens every ~15 s. **Clearing WDT_MODE does not
  stop the hardware resets** (likely ATF/secure side re-arms or ignores it).
- **`boot-4.19-clang-v18-wdtkick.img`** (current, flashed via mtkclient BROM because
  phone was in BROM after expdb dump): instead of disabling, `early_initcall
  ke7_boot_wdt_kicker` sets WDT_LENGTH to 30 s and starts a 1 s timer writing
  `WDT_RST=0x1971`; `mtk_wdt_probe` still returns -ENODEV for bring-up. Also logs
  `/firmware/android` mode. Built `gz=11,047,869 B`, `image_size=30.21 MiB`.
  **Awaiting power-on test.**
- Investigated `/firmware/android`/`ro.bootmode`: `ro.bootmode` comes from
  `ro.boot.mode` = DT file `/proc/device-tree/firmware/android/mode` (LK sets it from
  `g_boot_mode` in `platform/mt6768/atags.c:target_fdt_firmware`).
- **HwComposer is now the user's top priority:** the vendor `composer@2.1-service`
  burning CPU is the main thing blocking fluid 60 fps; the custom 4.19 kernel is the
  path to fix it (evaluate HWC CPU/frame times with the 4.19 display driver once it
  boots; then fix HWC source-side; then newer kernels → Android 16/17).

### v18 test + BROM auto-exit experiments (2026-12-28 06:00–06:25)

- **v18 (`boot-4.19-clang-v18-wdtkick.img`) still resets every ~16 s.** expdb shows
  `ke7_wdt: early kicker started (WDT_MODE=0x5d LENGTH=0xf000) firmware/android mode=normal`
  on both logged boots, wdt_status 0x2 (`AP Watchdog`), no `Freeing unused`, no init:
  the 1 s `WDT_RST` kicker did NOT prevent the resets. Built **v19**
  (`boot-4.19-clang-v19-wdtdbg.img`) with `ke7_wdt: kick N mode/len/status` prints on
  the first 8 kicks to see if the timer runs at all.
- **mtkclient reset/reboot semantics:**
  - `mtk.py reset` → DA `shutdown(bootmode=0)` = **power off** (phone stays off until
    USB replug / power press).
  - Added `mtk.py reboot` (DA `shutdown(bootmode=1)`, "home screen") — also left the
    phone off on this DA (no USB afterwards).
  - Added `--registers` to `mtk.py da peek` / `da poke` (XFlash `CUSTOM_READ/WRITEREGISTER`).
  - `da poke 0x10007014 0x1209 --registers` (WDT_SWRST) reported success but did NOT reset.
  - `da poke 0x10007004 0x808 --registers` (WDT_LENGTH ~1 s) + `da poke 0x10007000
    0x22000001 --registers` (WDT_EN, no AUTO_RESTART) DID cause a reset out of BROM,
    but LK treated it as plain `BR_WDT` (boot reason 3) → **KERNEL_POWER_OFF_CHARGING_BOOT
    (mode 8)** → Android charger screen (USB 0e8d:20ff "TrebleDroid with GApps", HID
    interface), which stays there until a Power press. Phone is NOT off in that state.
  - **Next time:** arm WDT with `AUTO_RESTART` (0x10) + `EXTEN` (0x04) set —
    `da poke 0x10007004 0x808 --registers`, then `da poke 0x10007000 0x22000015 --registers`
    — so the reset reason becomes `BR_WDT_BY_PASS_PWK` (4) and LK `is_force_boot` forces
    **Normal Boot** instead of charger mode. Then the phone reboots itself straight into
    Android from BROM (no unplug/power press needed).
- `/sys/bus/usb/devices/3-4` reveals state: 0e8d:2000 = Preloader, 0e8d:0003 = BROM/DA,
  0e8d:201c = normal Android gadget w/ adb, 0e8d:20ff = Android charger mode (HID).
- LK boot reason enum (`platform/mt6768/include/platform/boot_mode.h`):
  0 power key, 1 USB, 2 RTC, 3 WDT, 4 WDT_BY_PASS_PWK, 8? kernel panic…; boot mode 0
  NORMAL, 8 KERNEL_POWER_OFF_CHARGING.

### VERIFIED: automatic BROM/DA → normal Android reboot (2026-12-28 06:46)

- Problem solved: after BROM/DA operations the phone used to end up powered off or
  in Android charger mode, needing USB unplug / Power press.
- Root cause of stuck mtkclient after `crash`: our mtkclient checkout lacked the
  upstream MT6768 BROM handshake fix (commit `88baea65c3`, "Fix MT6768 BROM USB
  handshake and interface selection"): accept same-byte echo in `Port.run_handshake`
  (MT6768 BROM USB command mode echoes `a0 0a 50 05` instead of complementing it)
  and select interface 1 (bulk endpoints) for PID `0e8d:0003`. Applied locally +
  saved patch in `tools/mtkclient-patches/ke7-mtkclient-local.patch` (also contains
  `da poke/peek --registers`, `reboot` command, local debug bits).
  Also `0e8d:0003` after `crash` was real BROM: `mtk.py gettargetconfig` showed
  target config 0xe5 (DAA/SBC enabled); `printgpt` then ran kamakiri/payload bypass
  automatically and worked.
- **Verified procedure to exit BROM/DA and boot normal Android without touching the
  phone** (`tools/brom-reboot-normal.sh`, run while device is in BROM/DA 0e8d:0003):
  ```
  ./mtk-venv/bin/python mtkclient/mtk.py multi \
    "da poke 0x10007004 0x808 --registers;da peek 0x10007004 4 --registers;da poke 0x10007000 0x22000015 --registers"
  ```
  - `WDT_LENGTH` (0x10007004) = `0x808` (verified readback `0x800` = 1 s; key 0x8).
  - `WDT_MODE` (0x10007000) = `0x22000015` = KEY | EN | EXTEN | AUTO_RESTART
    ("bypass power key").
  - Result: ~20-25 s later WDT resets the SoC; `0e8d:2000` preloader flashes briefly,
    LK takes **Normal Boot** (not charger mode), Android 4.14 boots; ADB back as
    `0e8d:201c`. Verified: `ro.bootmode=normal`, `ro.boot.bootreason=HW_reboot`,
    `sys.boot_completed=1`, root uid=0. Boot partition was `boot_magisk31.img`.
  - Counter-example: arming WDT with EN only (`0x22000001`) → reset reason
    `BR_WDT` (3) → LK `KERNEL_POWER_OFF_CHARGING_BOOT` (mode 8) → Android charger
    screen (`0e8d:20ff`, HID, product "TrebleDroid with GApps"), stuck until a Power
    press. So AUTO_RESTART bit matters!
  - Do NOT use `mtk.py reset` / `reboot` for this: reset = DA shutdown(bootmode=0) =
    power off; reboot (bootmode=1) also left the phone off on this DA.
- `mtk.py crash` was a detour: it crashed preloader into BROM (fine), but old
  mtkclient couldn't handshake with BROM afterwards; with the handshake patch
  everything works. `0e8d:0003` during DA session vs raw BROM look identical on USB.

### Operational workflow corrections (user feedback, 2026-12-28 08:4x)

- **BROM/reboot capture workflow (user-confirmed):** user never unplugs USB, never
  presses volume buttons, and the phone does **not** power off on long-press Power
  (even 15 s). With a BROM listener already armed, the user just presses **Power for
  a few seconds**; the phone resets and the listener must catch the
  preloader/BROM on that reset. A listener that only watches sysfs for `0e8d:0003`
  misses it — the listener must actively poll with mtkclient so it can complete the
  preloader handshake and crash the phone into DA/BROM (`0e8d:0003`). Do not instruct
  the user to unplug/replug, hold Power 15 s, or pull the battery.
- **No desktop notifications from project scripts:** user asked to stop `notify-send`
  calls (spam); removed from `tools/brom_capture_v22.sh`. Log to files/stdout only.
- `tools/brom_capture_v22.sh` (untracked until this commit) — mtkclient polling
  listener that dumps `expdb` and summarizes `ke7_wdt` lines.
- v22 test (panic_timeout=0 + 200ms heartbeat) booted then hung with no USB; v22's
  kernel log was lost when the phone was powered off. v23 (#16, 100ms heartbeat,
  default panic_timeout=1) was flashed and loops with the same ~16 s cycle; during a
  failed mtkclient preloader grab the phone's USB fell into the known descriptor-read
  `-110` latch; the user then pressed Power and it rebooted to bootloader (fastboot).

### 4.19 panic root causes found via persistent scratch (2026-12-28 09:4x)

- **Diagnostic method:** expdb rarely has the current panic text (kernel log is
  only saved there by log_store_to_emmc/kpd or LK paths). Added to `mtk_wdt.c`:
  - DTS reserved 4K page `ke7_scratch_memory@6e000000` in `mt6768.dts`
    (`reserved-memory`), accessed with `phys_to_virt(0x6e000000)` (linear map)
    + `__flush_dcache_area`. **Do not use `ioremap()` on RAM**: arm64
    `__ioremap_caller` WARNs (`pfn_valid`) and returns NULL.
  - `panic_notifier` writes `KE7PANIC1` struct (comm/cpu/pid/msg, 1000 B) at
    offset 0; `die_notifier` (DIE_OOPS) writes `KE7DIEREG1` (str + pc/lr relative
    to `_text`, sp/fp/x0..x3) at offset +1024.
  - Read back in DA: `mtk.py da peek 0x6e000000 0x1000 --filename out`.
  - Avoid 0x7ffc0000 log_store region (preloader clears it each boot) and
    0x40000000-0x41f00000 (mtkclient DA load area overwrites log_buf).
  - **mtkclient caution:** never send non-4-byte data with `da poke ... --registers`
    (desyncs DA protocol and wedges the session); use plain hex bytes without
    `--registers` for byte writes.
- **Panic 1 (fixed in v28 #21):** `Attempted to kill init! exitcode=0x0000000b`
  (PID 1 SIGSEGV). Fault: `port_smem_init` (`port_smem.c:890`, DEBUG_FOR_CCB)
  NULL-deref `ccb_ctl->base_ap_view_vir`. Root: `ccci_md_config()` returned early
  because LK passes `smem_amms_pos_size=0x790000` and weak `amms_cma_allocate()`
  returns 0 ≠ LK smem 0x78000000; that skipped smem layout init, leaving
  `md_bank4_noncacheable` NULL. Fix: log mismatch and continue using the
  LK-provided address (`ccci_modem.c`); NULL-guard `ccb_ctl` in `port_smem_init`.
- **Panic 2 (found in v28, fixed in v29):** `led191_probe` calls
  `pinctrl_lookup_state(ERR_PTR)` → NULL/bad deref because
  `led191_pinctrl_init()` does not return after `IS_ERR(devm_pinctrl_get(...))`
  (returns -ENODEV when DT lacks led191 pinctrl states). Fix: return `ret`
  immediately after IS_ERR in `flashlights-led191.c`.
- Builds: v26 #19 (panic notifier, 0x6e000000 works), v27 #20 (die notifier),
  v28 #21 (ccci fix; heartbeat now reaches hb12 ~1.39 s), v29 (#22 building,
  led191 fix).

### v31-v34: cpufreq late_initcall hang (2026-12-28 10:2x)

- v31 added auto-WDT loop: kernel re-arms TOPRGU WDT (LENGTH 8s, MODE
  0x22000015 = KEY|EN|EXTEN|AUTO_RESTART bypass-pwk); heartbeat kicks it for
  first 20 s then stops (or hang stops heartbeat), giving an automatic
  reset→preloader loop for capture (kernel scratch: alive/initcall/late trace).
- v31 trace: heartbeat stops at ~2.04 s, last initcall frame =
  `_mt_cpufreq_pdrv_init` (`cpufreq_v1/src/v2/mtk_cpufreq_main.c`), late_initcall
  marker never set, no panic/oops → hard hang inside cpufreq init.
- Important: expdb kernel logs are copied by LK on the NEXT boot after a crash;
  intercepting preloader with mtkclient before LK runs means the newest boot log
  is NOT in expdb yet. For fresh logs, let one reset+preloader+LK cycle complete
  before catching a later preloader.
- v33 mistake: moved scratch to pstore 0x4d0e0000; that region is `no-map`, so
  `phys_to_virt` access faulted at boot (`Unable to handle ... ffffffc70d0e0a08`,
  = scratch+2568); reverted scratch to mapped 0x6e000000. Scratch page has also
  been observed reading as repeat 32B pattern 30×FF+2×FB via DA peek; trust
  `ke7_mark` pr_info logs in expdb for progress now.
- v34 (#29) added `KE7_MARK(n)` = ke7_trace_mark + pr_info("ke7_mark: %lu") in
  cpufreq_v1/src/v2/mtk_cpufreq_main.c: last printed mark was `ke7_mark: 105`,
  right before `platform_driver_register(&_mt_cpufreq_pdrv)` → hang is inside
  platform_driver_register / probe (probe's first stmt is
  `_mt_cpufreq_get_cpu_level()`). v35 split that call and added marks 199/200
  around it to see if probe starts. Builds: v34 #29, v35 #30.

## 16. UI smoothness root cause + fix (2026-12-28 12:xx)

**Actual root cause: stock kernel serial-console printk flood, not the vendor HWC
HAL.** Details also in `docs/android-rendering-bottleneck.md`.

- Stock cmdline: `console=ttyS0,921600n1 ... printk.disable_uart=0`; kernel
  console loglevel 7 (`/proc/sys/kernel/printk = 7 4 1 7`). MTK sched-rt debug
  prints ~300 lines/s on every HWC (SCHED_FIFO prio 97) wakeup to the 921600-baud
  UART (`[name:rt&]sched:` / `exec_task[...]`). UART back-pressure blocks printk
  callers, stalling HWC ioctls and pegging composer/logd.
- Before fix on DerpFest 14 GSI: composer@2.1-service 67% CPU (mostly kernel);
  `DISP_IOCTL_PREPARE_INPUT_BUFFER` SW_WDT timeouts 660-827 ms; HWC fps ring
  3-14 fps, max frame duration 500-3500 ms; SystemUI shade 103 frames/12 s, p50
  81 ms, p90 650 ms, 99th 2500 ms; Settings scroll (earlier stock doc) 98.5% janky.
- **Fix installed on phone:** Magisk module `tools/magisk/ke7_smooth_fix`
  (`/data/adb/modules/ke7_smooth_fix/post-fs-data.sh`) writes
  `echo 1 4 1 7 > /proc/sys/kernel/printk` before zygote/SF starts. Log:
  `/data/adb/ke7_smooth_fix.log`. Ring buffer/dmesg unchanged; only console output
  is suppressed.
- **Verified after clean reboot (12:09):** printk=`1 4 1 7`; Settings scroll test
  (5 up/down swipes): 393 frames, **1.27% janky (5 frames)**, p50 21 ms / p90 24 ms
  / p99 36 ms, **0 missed vsync**, HWC fps 58.8-59.9, GPU p50 6 ms. (Console 7
  baseline: 272-342 frames, p50 65 ms, ~81% janky, HWC 3-17 fps with 0.5-1.8 s max.)
  **User confirmed 2026-12-28: display feels incredibly smooth.**
- **Reuse on stock or other custom ROMs:** module
  `tools/magisk/ke7_smooth_fix.zip` (or dir `tools/magisk/ke7_smooth_fix/`) works
  on stock Android 10 and any GSI/custom ROM rooted with Magisk/KernelSU/APatch
  because it only sets kernel console loglevel early via post-fs-data. One-line test:
  `echo 1 4 1 7 > /proc/sys/kernel/printk`. ROM builders can add
  `write /proc/sys/kernel/printk 1 4 1 7` to an early init.rc action. On stock A10
  optionally test `ke7_vsync_fix` **after** this fix (never on A14 GSI).
- HWC overlays on vs forced GPU comp (SF 1008=1): Settings 5.54% vs 6.28% janky →
  keep HWC on (default). Old `/data/adb/service.d/99-ke7-ui-smooth.sh` removed from
  phone (its global settings/animation scales persist in DB; `persist.*` props
  persist). `tools/ke7-ui-smooth.service.sh` in repo is obsolete/deprecated.
- `debug.sf.disable_backpressure=1` in vendor build.prop:409 is **ignored by
  Android 14 SF** (no such string in `/system/bin/surfaceflinger`; VSYNC-app is
  16.7 ms on GSI). It only mattered on stock Android 10. Leave vendor value 1;
  `ke7_vsync_fix` is stock-A10-only and user disliked it. `system.prop` /
  vendor build.prop overlay experiments were removed.
- `/proc/mtprintk` writes return rc=0 but `printk uart enable` stays 1; vendor init
  `persist.vendor.uartconsole.enable=0` → `/proc/mtprintk 0` at boot_completed also
  ineffective on this kernel. `/proc/sys/kernel/printk` works.
- GPU pinned to 823 MHz (`echo 823000 > /proc/gpufreq/gpufreq_opp_freq`): no change
  (329 vs 342 shade frames, p50 61 vs 65 ms) → GPU freq not the bottleneck.
- Remaining: synthetic SystemUI NotificationShade shade test still ~30 fps / 80%
  janky (337 frames/11.6 s, p50 65 ms; trace: RenderThread dequeueBuffer waits
  ~21 ms for HWC release, Drawing 16 ms, SF present ~13 ms; dmesg still formats
  ~270 sched-rt lines/s into ring buffer). Normal app scrolling is 60 fps now.
- Other stock ROMs: vnrom.net lists KE7 V060/V074/V438/V444/V450/V472/V478;
  V472→V478 incremental OTA saved at
  `firmware/ota/V472-to-V478_OTA.zip` (moved into repo 2026-12-29; formerly `/run/media/mk/Backup/stock_fw/`; Google Drive V478 links
  quota-blocked, MediaFire Cloudflare-blocked). V060 vs V398 display blobs differ
  (hwcomposer, gralloc, composer impl, libGLES_mali, fpsgo.ko) but HAL swap not
  needed for the stall fix.

## 17. Virtual SIM ("China Unicom" with no physical SIM) (2026-12-28)

- No physical SIM in either tray. `dumpsys isub`: Active modem count=3 logical
  slots; slots 0/1 ABSENT, slot 2 (subId=1) LOADED, carrierName China Unicom,
  MCC/MNC 460/01, country cn, ICCID `89886...` + IMSI `46001...` (not recorded
  here), `isEmbedded=0`, `isRemovableEmbedded=0`, type LOCAL_SIM. `Euicc
  enabled=false`; no eUICC/LPA package/service. It never registers in Pakistan
  (OUT_OF_SERVICE; LU reject cause 11).
- This is a MediaTek/Transsion **virtual SIM (vSIM / soft SIM)** presented by the
  modem as a third logical slot, not a removable SIM and not a GSMA eUICC eSIM.
  Evidence: `gsm.slot3.type=10`, `gsm.sim.state=ABSENT,ABSENT,LOADED`,
  `gsm.sim.operator.alpha=,,China Unicom`; `librilfusion.so` exports
  `dispatchVsimEvent`, `onVsimEventIndication`, `sendVsimOperation`,
  `onVirtualSimStatusChanged`; `libmtk-ril.so` contains `+ESIM*` AT commands.
- Cannot add Pakistani eSIM profiles this way (no eUICC hardware/LPA; vSIM is
  vendor/modem-provisioned, not carrier SM-DP+ standard). Practical path: physical
  Pakistani nano-SIM in slot 0/1, or a physical eSIM adapter card (5ber/9eSIM).
  Disabling vSIM would only stop useless RIL search CPU.
- **Attempted disable 2026-12-28 (reverted; do not repeat as-is):** Magisk
  post-fs-data watcher overrode `persist.radio.multisim.config=dsds`,
  `persist.vendor.radio.external.sim=0`, `ro.vendor.radio.max.multisim=dsds`,
  `ro.vendor.mtk_external_sim_support=0`, `ro.vendor.mtk_external_sim_only_slots=0`
  before RIL started (~36 s). After reboot `Active modem count=2`,
  `gsm.sim.state=ABSENT,ABSENT`, `gsm.current.phone-type=1,1`; vSIM gone. **But
  ~3 min after boot SystemUI crash-looped:** `CarrierTextManager.updateCarrierText`
  `ArrayIndexOutOfBoundsException: length=2; index=2` (stale subscription with
  `simSlotIndex=2` / phone count now 2). Reverted: removed module
  `/data/adb/modules/ke7_disable_vsim`, restored `persist.radio.multisim.config=tsts`,
  `ro.vendor.radio.max.multisim=tsts`, `ro.vendor.mtk_external_sim_support=1`,
  `ro.vendor.mtk_external_sim_only_slots=4`, rebooted. Verified: Active modem count=3,
  slot2 LOADED China Unicom again, SystemUI running, crash count 0. Safe disable
  unresolved: either keep 3 slots and disable only vSIM/test-SIM load on slot 2, or
  if using dsds also clear telephony subscription DB (`com.android.phone` /
  telephony provider) so no `simSlotIndex=2` record survives; verify after reboot
  for >3 min. Public write-up: `docs/ke7-vsim.md`.
- **DT2W note (2026-12-28):** PHH Treble Settings → Transsion features → Enable
  DT2W sets `persist.sys.phh.transsion.dt2w` (1/2); GSI `vndk.rc` runs
  `phh-prop-handler.sh`, which writes `cc<value>` to `/proc/gesture_function`
  (Novatek touch gesture node, `/proc/gesture_state` lists bits). It does not touch
  display/HWC/SF/GPU, so no display-smoothness mechanism; the UI crash loop was the
  vSIM-disable experiment, not DT2W. Write-up: `docs/ke7-dt2w.md`.
- Public guides added in repo: `docs/ke7-smoothness-fix.md`, `docs/ke7-vsim.md`,
  `docs/ke7-dt2w.md`; ready module `tools/magisk/ke7_smooth_fix.zip`; remote
  https://github.com/imaazkhalid/tecno_ke7_linux_port (public).

## 18. 4.19 kernel status (parked 2026-12-28)

- Paused to fix smoothness on the DerpFest 14 GSI. v45/v46 fixes (cpufreq SSPM
  hang via CSRAM cluster on/off + skipped IPI_DVFS_INIT; CCCI smem; led191) still
  don't reach userspace: v46 boot mark stops at 107 (end of cpufreq init), no init
  marks 993-999, no `Freeing unused kernel memory`. Boot partition was restored to
  `flash_images/boot_magisk31.img`; GSI + Magisk 31.1 is the working state.
  Resume only if Android 16/17-from-source is back on the table.

## 19. Permanent Wi-Fi NVRAM warning fix (2026-12-28)

- Symptom: Wi-Fi scan shows fake network `NVRAM WARNING: Err = 0x10` with BSSID
  `ff:ff:ff:ff:ff:ff`; `wlan0` MAC was random `00:08:22:xx:xx:xx` each boot.
  Cause: `/mnt/vendor/nvdata/APCFG/APRDEB/WIFI` (2050 B) has zeros at offset
  `0x04..0x09` (MAC); patching that file directly is reverted/ignored.
- **Permanent fix:** vendor `wlan_assistant` reads `/data/vendor/macwifi`
  (17-char `aa:bb:cc:dd:ee:ff`, no newline) and overwrites WIFI NVRAM MAC bytes
  before sending `WR-BUF:NVRAM` to `/dev/wmtWifi`. Created
  `/data/vendor/macwifi` = `02:4b:65:37:00:01`, `root:system 644`,
  `u:object_r:vendor_data_file:s0`. Survives reboots (in userdata). Module
  `tools/magisk/ke7_wifi_mac` (+ `.zip`) recreates it if missing; helper
  `tools/ke7-set-wifi-mac.sh`; docs `docs/ke7-wifi-nvram-fix.md`.
- Verified after reboot (12:55): `wlan0` link/ether `02:4b:65:37:00:01`, Wi-Fi
  connected, `cmd wifi list-scan-results | grep -iE "NVRAM|Err = 0x10"` empty
  (fake SSID gone; earlier present). Direct `/mnt/vendor/nvdata/APCFG/APRDEB/WIFI`
  still zeros is fine.
- Other audit: BT MAC `00:00:46:00:00:01` from `BT_Addr` (valid format, BT works,
  no warning; left). Keybox TA `-14` errors in dmesg normal for unlocked/GSI.
  Camera/fingerprint/sensors/audio/GPS/RIL services running; battery 71%/23 C;
  `/data` 5.8G used / 46G free. vSIM still active (3 modem slots, see §17).

## 20. Working GSI checkpoint (2026-12-28)

- **Path:** `backup/checkpoint-gsi-derpfest14-smooth-20261228/` (external drive;
  gitignored), 9.5 GiB total (`raw/` 1.8 GiB, `chunks/` 7.7 GiB). Contains all
  small partitions raw (`raw/*.img`; `raw/dtbo.img` = vibration-boosted image
  sha256 `89a3c1c3...`), GPT copies, metadata refreshed after the vibration change
  (getprop, packages, settings incl. `qs_transparency=100`, Magisk state,
  partition table/mounts, crash tail, device partition SHA-256), `MANIFEST.sha256`,
  `RESTORE.md`, `tools/` (sparse tool + chunks/vibrate helpers), and sparse chunk
  streams (custom `tools/ke7_sparse_tool.arm64`: 1 MiB nonzero chunks + CRC32,
  device gzip):
  - `chunks/super.chunks.gz`: 2,676,958,505 B compressed; total=5242880000,
    chunks=4917, nonzero_bytes=5155848192 (4917 MiB), all CRC32 verified.
  - `chunks/userdata.chunks.gz`: 5,517,520,577 B compressed; total=55395188736,
    chunks=7684, nonzero_bytes=8057257984 (7684 MiB), CRC32 verified; final
    refresh completed 13:44:36 after vibration/opaque-shade changes. Captures
    DerpFest 14 + Magisk 31.1 + `ke7_smooth_fix`/`ke7_wifi_mac`, `/data/vendor/macwifi`,
    apps and all user settings.
- **Restore:** `tools/restore-checkpoint.sh [checkpoint]` verifies manifest,
  converts chunks→Android sparse `.simg` (`tools/ke7_checkpoint_chunks.py`),
  puts phone in **LK fastboot** (`is-userspace: no`) and flashes raw
  boot/dtbo/recovery/vbmeta/vbmeta_system/vbmeta_vendor/misc/metadata (fastbootd
  rejects dtbo/recovery/vbmeta* with `Could not open partition` — only
  boot/super/userdata/metadata/misc are exposed there), then `fastboot reboot
  fastboot` and flashes sparse `super.simg` + `userdata.simg`, reboots and
  verifies printk/macwifi/sim/dt2w/qs_transparency/PMIC vibrator/SystemUI.
  Tested on 2026-12-28: raw dtbo/recovery/vbmeta*/misc/metadata in LK fastboot
  all OK; sparse boot in fastbootd OK; full super/userdata restore has **not**
  been run end-to-end yet. Offline fallback: `tools/brom-restore-checkpoint.py`
  (mtkclient DA, writes raw default partitions + sparse super/userdata chunks;
  `py_compile` only, not device-tested) then `tools/brom-reboot-normal.sh`.
  Docs: `docs/checkpoint.md` (copied into checkpoint as `RESTORE.md`).
- Notes: `adb exec-out` on this adb build allocates a PTY (`/dev/pts`) and
  stalled a 512MB raw read; **use `adb shell -T`** for binary streams (raw
  socket, verified). Backup script `tools/backup-gsi-checkpoint.sh` uses it and
  verifies chunk CRCs; live userdata snapshot (`sync` first, Android kept
  running, crash-consistent for F2FS). Docs/tools committed/pushed.

## 21. Vibration boost + opaque shade (2026-12-28, after checkpoint start)

- **Request:** user asked to disable transparency in notification/Quick Settings
  panels and make device vibration stronger, then back up and stop.
- **Transparency:** DerpFest/A14 `Settings.System.QS_TRANSPARENCY` controls the
  shade opacity (framework `ScrimController.setCustomScrimAlpha(value/100)`).
  It was unset (`null`, default translucency). Set `settings put system
  qs_transparency 100`; persisted (`100` verified after reboot, captured in
  `meta/settings_system.txt` and final userdata refresh).
- **Why intensity sliders don't work:** vendor vibrator HAL is HIDL 1.0
  (`/vendor/bin/hw/android.hardware.vibrator@1.0-service` -> stock AOSP
  `vibrator.default.so`) writing only `/sys/class/leds/vibrator/{duration,activate}`;
  `dumpsys vibrator_manager` shows no amplitude capabilities
  (`mHapticChannelMaxVibrationAmplitude=0.0`), so framework `VibrationScaler`
  cannot raise amplitude. `/sys/class/regulator/regulator.12/microvolts` is 0444
  (vibr 3000 mV, range 1200-3300 mV).
- **Applied DTBO patch:** stock dtbo node `/fragment@2/__overlay__/vibrator@0`
  had `vib_timer=25`, `vib_limit=9`, `vib_vol=11` (MT6358 RG_VIBR_VOSEL 11=3.0V).
  Patched via new `tools/ke7-vibrate-boost.py` to `vib_timer=45 ms` (`0x2d`) and
  `vib_vol=13` (`0x0d`, 3.3 V); only 2 bytes changed in raw dtbo at offsets
  `0x627` and `0x647`. `raw/dtbo.img` now sha256 `89a3c1c3...` (stock
  `3e84168c...` = `backup/dtbo_android_20261031.bin`). Flashed in LK fastboot
  `fastboot flash dtbo`; rebooted fine (~70 s to boot_completed).
- **Verified:** `/proc/device-tree/odm/vibrator@0` big-endian values 0x2d / 0x0d;
  PMIC debugfs `Reg[0x1e44]=0xd00` (was `0xb00`); `dmesg` on test vibration with
  `duration=20, activate=1` logs `cust:45ms, value:20`; measured active ~45 ms
  (63 ms including shell polling overhead). Docs: `docs/ke7-vibration-strength.md`.
- **Caution:** DTBO patch only; kernel/4.19 kernel has no MTK vibrator driver.
  Revert by flashing stock dtbo (`3e84168c...`) in LK fastboot (fastbootd cannot
  open `dtbo` — "Could not open partition").
- **Checkpoint impact:** `raw/dtbo.img` replaced with patched image; metadata
  (`getprop`, settings, packages, isub, Magisk state, partition hashes) refreshed
  at 13:34; final `userdata.chunks.gz` refresh now includes `qs_transparency=100`.


## 22. Workspace consolidation + next-options analysis (2026-12-29)

- **Full workspace map:** `docs/workspace.md` (tracked vs local-only trees, backups,
  subrepos, safety rules, known gaps). **Options analysis:** `docs/options-newer-android.md`.
- **Mainline-for-Android answer:** mainline 6.18 is a desktop Linux kernel for KE7,
  not an Android kernel. Checked `linux/.config`: no `ANDROID_BINDER_IPC`, no SELinux,
  no dm-verity/device-mapper, no F2FS, no DMA-BUF heaps; `DRM_MEDIATEK` off (SimpleFB
  only), Panfrost DT/config present but hardware GL unverified; Wi-Fi/BT/modem/audio/
  sensors/camera/fingerprint incomplete. GSI replaces only `/system`; stock Android 10
  vendor HALs require MTK vendor 4.14 kernel interfaces. Mainline+GSI needs a new open
  vendor on other devices (no MT6768 precedent); Waydroid is a container on mainline
  (needs DRM/GPU/binder) and not a phone OS. Halium keeps vendor kernel.
- **Newer-Android options ranked:** (1) keep Android 14 checkpoint; (2) try Android 16
  QPR2 EXT4 TrebleDroid/Doze-off/MisterZtr GSI on stock 4.14 first (AOSP netbpfload
  gates: A15 4.19, A16 5.4/5.10, A17 5.10/5.15; community builds patch BPF gate; need
  EXT4/VNDK 28-29; no KE7 A15+ report yet; `ro.vndk.version=29`, `ro.treble.enabled=true`
  verified); (3) Android 17 Doze-off first builds experimental; (4) resume 4.19.325
  port for longer-term A16/A17/LineageOS (Redmi 9/Note 9 have LOS 23.2/24 on 4.19);
  (5) custom ROM from source (high effort; transsion-mt6768-devs tree only older LOS20);
  (6) mainline Linux/Waydroid; (7) mainline open-vendor Android (extreme).
- **Repo organization fixes:** synced `dts/mainline-mt6768-tecno-ke7.dts` and
  `configs/{linux-6.18-ke7.config,u-boot-ke7.config}` from live trees; added
  `configs/ke7_defconfig`; generated complete `patches/linux/0001..0011` and
  `patches/u-boot/0001..0005`, verified apply clean against fork bases
  (`linux` origin/6.18 `c75a6bdd2`, `u-boot` origin/master `0f587c97b`) and byte-identical
  to working trees; removed ignored `kernel-patches/`; fixed `.gitignore` so
  `/linux/` and `/u-boot/` don't hide `patches/linux`/`patches/u-boot`.
- **Moved into project folder:** V472→V478 OTA zip to `firmware/ota/`; old vendor
  extraction to `hardware-dump/vendor-v060-extracted-20261228/`; canonical agent
  instructions moved to `docs/reference/opencode-instructions.md` with symlink from
  `/home/mk/.config/opencode/instructions/tecno-ke7.md`; removed duplicate
  `~/hwparam.json`; archived dead desktop META shortcuts + stale `.ai` rules under
  `backup/legacy/`; moved loose `shell_none` to `logs/shell_none-20261028.txt`.
- **Fixed move fallout:** all `firmware/stock/bin/*` symlinks now relative and valid;
  `logo.img`→`logo.bin`; `flash_stock.sh` auto-converts sparse V060 `super.img` to
  `firmware/stock/super.raw` on demand; `tools/{brom_listen,brom_recover,fastboot_recover}.sh`
  no longer hard-code `/home/mk/Documents/...`, fixed misc path/fastboot path and
  missing recovery guard; venv shebangs/pyvenv/pth rewritten to external-drive path.
- **Gaps status:** fixed 2026-12-29 in §23 (V478 component set restored 15/15
  verified; `ke7_dump` full clean checkout; duplicates deduped/removed). Remaining
  caveats: factory V478 `super.img` itself not downloaded; full checkpoint restore
  test still pending; historical 4.19 `flash_images` iterations kept.
- **Phone untouched today:** still on Android 14 DerpFest checkpoint; no flashes/reboots.

## 23. Known-gaps cleanup (2026-12-29, second pass)

- **V478 components restored:** recovered the MobiFirmware V478 package link via
  headless-Xvfb Chrome CDP (server 302/Cloudflare check solved; direct
  `download1584.mediafire.com` URL), fetched the two non-`super` zip ranges
  (97.5 MiB of 3,031,671,724 B zip) and extracted all non-`super.img` entries into
  `firmware/stock_retail/KE7-H693HJKM-Q-GL-220729V478(MobiFirmware.com)/`.
  `cache.img`/`tranfs.img` expanded via `tools/simg2raw.py` to
  `firmware/stock_retail/{cache,tranfs}.raw`; `zero4m.bin` created; `bin/` symlink
  farm rebuilt. `./tools/verify_firmware.sh` → **15/15 ok, exit 0** (boot, recovery,
  dtbo, lk, md1img, scp, sspm, spmfw, tee, vbmeta×3, logo, cache.raw, tranfs.raw).
  Extracted folder also has APDB/MDDB/scatter/PGPT/super_empty/preloaders/tkv/
  userdata/boot-adb. Factory `super.img` sparse container (2,929,453,356 B in zip;
  mirror ~0.32 MiB/s ≈ 2.5 h) not downloaded; `firmware/stock_retail/super.raw`
  absent and `tools/flash_retail.sh` now checks it explicitly (removed dangling
  bin/super.raw + super.img.zst symlink). `firmware/stock_retail/README.md`
  records provenance/caveat. Note `backup/android-full-.../super.img.zst`
  decompresses to md5 `3ae24dec...`, NOT factory V478 raw md5 `70d553eb...`; do not
  treat it as factory V478 super without investigation.
- **ke7_dump fixed:** `GIT_LFS_SKIP_SMUDGE=1 git -C ke7_dump -c filter.lfs... reset
  --hard HEAD` materialized full 6,196-file/2.7G checkout; persisted local
  `filter.lfs.process=''`, `smudge=''`, `clean=''`, `required=false` in
  `ke7_dump/.git/config` (git-lfs not installed) so `git status --porcelain` = 0.
- **Duplicates cleaned:** `roms/` derived `.img` (4.6G) + `.sparse.img` (4.6G) +
  zero `.img.xz.lock` deleted (canonical `.xz` hash verified; 11G→1.8G); root
  `u-boot-raw-dtb.img`↔`u-boot-raw.img` and `u-boot-sd-short.img`↔
  `u-boot-sd-nofooter.img` hardlinked (64 MiB saved); `backup/` hardlink-deduped
  excluding checkpoint: 36 groups, **1,267.6 MiB reclaimed**; re-verified
  `android-all` manifest OK and checkpoint manifest **68/68 OK**. Historical 4.19
  iterations in `flash_images/` left intact (referenced by logs).
- **Docs/tools synced:** `docs/firmware.md`, `docs/workspace.md` (this file pointer),
  `docs/reference/opencode-instructions.md`, `docs/options-newer-android.md`,
  `roms/README.md`, `tools/flash_retail.sh` updated; commit pushed to origin/main.
- **Phone untouched:** still Android 14 DerpFest checkpoint; no flashing/reboots.


## 24. 4.19.325 downstream bring-up, FBE fix, USB/charger work (2026-12-29)

> **Do not rely on chat history/compaction for this section.**  This is the durable
> state after v47-v70.  The Android 14 DerpFest checkpoint and `boot_magisk31.img`
> remain the restore path; user data/super/vbmeta were not modified by these tests.

### 24.1 Kernel path and build

- Working tree: `downstream-src/` = LineageOS `android_kernel_xiaomi_mt6768` 4.19.325
  (`lineage-24.0`), build dir `out-4.19-clang/`.
- Build (PATH needs clang-r416183b/bin):
  ```
  export PATH="$PWD/tools/clang-r416183b/bin:$PATH"
  make -C downstream-src O="$PWD/out-4.19-clang" ARCH=arm64 \
    CROSS_COMPILE=aarch64-linux-gnu- CC=clang LD=ld.lld AR=llvm-ar \
    NM=llvm-nm OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip \
    HOSTCC=gcc HOSTLD=ld HOSTAR=ar -j$(nproc) Image.gz-dtb
  python3 tools/pack-boot-4.19.py \
    out-4.19-clang/arch/arm64/boot/Image.gz-dtb \
    out-4.19/magisk31_unpack/ramdisk \
    out-4.19-clang/arch/arm64/boot/dts/mediatek/mt6768.dtb \
    flash_images/boot-4.19-clang-vNN-name.img
  ```
- Boot partition sector `1157120` (65536 sectors); misc sector `610576`
  (`/tmp/opencode/zero_misc.bin`, 6,152,192 bytes) is zeroed before test boot.
- Stock fallback: `flash_images/boot_magisk31.img` (verified boot Android 14 GSI,
  ADB + `/data`).
- **Kernel log buf address changes with kernel image size.** Old hard-coded
  `0x41958654` worked for v68 only. For v69/v70 use
  `0x40080000 + (__log_buf - _text)` from `out-4.19-clang/System.map`
  (`__log_buf=0xffffff801165aaac`, `_text=0xffffff8010080000` -> physical
  `0x4165aaac`). Peek length 2 MiB (`CONFIG_LOG_BUF_SHIFT=21`). Never blindly reuse
  an old build's log address. Scratch page remains `0x6e000000` (4 KiB).

### 24.2 v47-v67 progress (FBE/TEEI)

- v47-v61: fixed EEM (force `det->real_vboot = det->VBOOT` after bounded polling
  because `cpuhvfs_get_cur_volt` returns invalid `0x68db6c` when SSPM skipped),
  LED NULL guards, F2FS `tran_gc` mount option ignore, quiet console, F2FS `/data`
  mount, late-fs/post-fs-data reached.
- TEEI: stock KE7 is TEEI 300/uTos 2.8.0 (`CONFIG_MICROTRUST_TEE_VERSION="300"`).
  Ported TEEI 300 from begonia10 to `drivers/tee/teei/300/`; skip generic
  `drivers/tee/tee.o` when Microtrust enabled (duplicate `tee_*` symbols).
  Vendor `teei_daemon` ABI requires `MAX_DRV_UUIDS=20`
  (`TEEI_CONFIG_IOCTL_INIT_TEEI == 0xc29c5403`, 668-byte `struct init_param`).
  TEEI buffers must be `GFP_DMA32` (GFP_DMA maps ZONE_NORMAL because CONFIG_ZONE_DMA
  off); top-level 300/Makefile adds `-D UT_DMA_ZONE`. DEVAPC violations disappeared.
  v64: TEEI loads all driver TAs, Keymaster km4 TA loads, `vdc cryptfs
  enablefilecrypto` exits 0.
- **FBE/HIE root cause:** stock 4.14 used MediaTek HIE for F2FS with
  `FSCRYPT_POLICY_FLAG_IV_INO_LBLK_32`: files normally use raw master key directly
  (not per-file software `derive_key_aes`), HIE IV is per **512-byte eMMC sector**
  with DUN = low32(((ino << 32) | sector_index) + ci_hashed_info) (if 0 -> ~x),
  stored low64 with high32=0, increments per sector. Stock `CONFIG_MTK_EMMC_HW_CQ=y`,
  QCHI data unit size 512B.
- Attempt v65 forcing legacy session-keyring path (`FS_IOC_ADD_ENCRYPTION_KEY` ->
  `-ENOTTY`) NULL-deref panicked in `init_crypt_info_for_hie`; reverted.
- v66/v67 added raw-master-key path in `fs/crypto/keysetup_v1.c` and HIE IV formula
  in `fs/crypto/crypto.c`; v67 decrypted `version` but `secdiscardable` (16 KB) was
  still wrong, causing `Keymaster ParseKeyBlob: appid compare failed` and
  `vdc: cryptfs init_user0 Failed`.
- **v68 fix (`boot-4.19-clang-v68-hie512.img`):** in `fs/crypto/crypto.c`
  `fscrypt_crypt_block()` splits regular F2FS v1 IV_INO_LBLK_32 data into
  512-byte (`1 << bz_bits`, usually 512) XTS requests, computing the HIE sector IV
  per chunk. Result: **`init_user0` succeeds, userdata decrypts, Android 14 boots
  to zygote/Android userland**.

### 24.3 v68 new blocker: SurfaceFlinger crash loop

- Kernel log v68 (`/tmp/opencode/v68_logbuf.bin`): Android services start,
  `surfaceflinger` starts, then repeated:
  - `servicemanager: Could not find android.hardware.graphics.composer3.IComposer/default`
  - `servicemanager: Could not find android.hardware.graphics.allocator.IAllocator/default`
  - `binder: 995:995 got transaction with invalid fd, -1` (twice per attempt)
  - `binder: 995:995 transaction failed 29201/-9 size 172-32` (BR_FAILED_REPLY)
  - `init: Service 'surfaceflinger' ... received signal 6`; zygote restart loop.
- PID 995 = `vendor.gralloc-2-0`; it returns a binder reply with fd -1 (likely ION
  allocation/dmabuf failure or gralloc bug). Need logcat/tombstone to see gralloc
  error. This is not yet fixed. Stock 4.14+same GSI/HAL works.
- Stock fallback was flashed during this test and verified; later v69/v70 were
  flashed again.

### 24.4 v69/v70 USB/charger changes and regression

- Goal: make USB/ADB work under 4.19 so logcat/tombstones can be pulled.
- Found: `init.mt6768.usb.rc` / USB HAL (`android.hardware.usb@1.1-service-mediatek`)
  scans `/sys/class/dual_role_usb/`. 4.19 tree lacks legacy `class-dual-role`
  interface; stock KE7 (4.14) also did **not** use MT6370/Type-C/TCPC (stock config
  has `CONFIG_MTK_USB_TYPEC` off, `CONFIG_TCPC_CLASS` off, `CONFIG_CHARGER_RT9470D=y`;
  KE7 DTS has `rt-swchg@53` on **i2c5** with intr GPIO 9, not lancelot's i2c7/GPIO42).
- v69 changes:
  - Added `include/linux/usb/class-dual-role.h`, `drivers/usb/phy/class-dual-role.c`,
    Kconfig `DUAL_ROLE_USB_INTF`, build in `drivers/usb/phy/Makefile`;
    added `mtk_dual_role.o` to `drivers/misc/mediatek/usb20/Makefile` and
    `struct dual_role_phy_instance *dr_usb` to `struct musb` in `musb_core.h`.
  - Config: `CONFIG_DUAL_ROLE_USB_INTF=y`, `CONFIG_CHARGER_RT9471=y`,
    `CONFIG_MTK_USB_TYPEC=n`, `CONFIG_TCPC_CLASS=n`, `CONFIG_TCPC_WUSB3801=n`.
  - DTS: removed `#include "mediatek/rt9471.dtsi"` (lancelot i2c7 node), added
    KE7 `rt-swchg@53` child to i2c5 (`rt,intr_gpio=<&pio 9 0>`,
    `rt,intr_gpio_num=<9>`, `led_ctl_gpio=<&pio 165 0>`, child `rt9471` with
    `chg_name="primary_chg"`, `ichg=1500000`, etc.);
    `extcon_usb` `charger = <&mt_charger>`.
  - `extcon-mtk-usb.c`: for non-TCPC get `charger` supply with
    `power_supply_get_by_name("charger")`; notifier uses
    `POWER_SUPPLY_PROP_USB_TYPE` + SDP/CDP instead of `TYPE`.
  - `mtk_chg_type_det.c`: unconditionally `power_supply_changed(mtk_chg->chg_psy)`.
  - `rt9471.c`: include `<mt-plat/v1/charger_class.h>` / `charger_type.h` to build.
  - WDT: `ke7_wdt_thread` now reloads WDT indefinitely (removed 120 s cutoff) and
    only prints heartbeat for n<10 or n%600==0.
- v69 crash: die scratch `KE7DIEREG1` at `mt_usb_get_property+0xe8`; x0=-EINVAL;
  cause: `tcpc = tcpc_dev_get_by_name("type_c_port0")` NULL when TCPC_CLASS off,
  then `POWER_SUPPLY_PROP_TYPEC_MODE` dereferenced `tcpc->ops` during power-supply
  uevent. Fixed in v70 (`if (tcpc && tcpc->ops && tcpc->ops->get_mode)` and
  `typec_mode = 0` typo fix).
- **v70 (`boot-4.19-clang-v70-tcpcnull.img`)** flashed; booted to black screen, no
  USB/ADB, and subsequent warm Power resets produced **zero USB enumeration** on
  the laptop (journalctl last 0e8d event 16:45:52). A **cold power cycle** later
  produced BROM `0e8d:0003` at 17:23:25 again. Suspicion: RT9471 BC1.2 detection
  left USB PHY `RG_USB20_BC11_SW_EN` (via `Charger_Detect_Init/Release` in
  `mu3phy/mt6768/mtk-phy-asic.c`) or charger mux latched across warm resets; do
  not assume v70's charger/USB change is correct. If reverting to stock config for
  4.19 USB bring-up, revisit this carefully and log v70 kernel log first.
- **mtkclient local patch/source state:** during debugging we modified
  `mtkclient/mtkclient/Library/Port.py` `run_handshake` (several experiments,
  including a filter to ignore initial BROM) and restored the known-good
  handshake (`retries=5`, preliminary `0xa0` for non-BROM pids, flush input,
  accept complement or same-byte echo, timeout=500). Working tree also has prior
  local patches: `mtk.py` (`reboot`, da peek/poke `--registers`), `mtk_da_handler`,
  `xflash`, `usblib` etc; saved reference is
  `tools/mtkclient-patches/ke7-mtkclient-local.patch` (patch may need syncing to
  working tree before trusting).
- **Capture/DA gotcha:** after a successful DA upload mtkclient writes `.state`
  in repo root; a later `mtk.py` with `.state` present skips BROM handshake and
  reattaches to DA (`DaHandler.connect` -> `daloader.reinit()`), which is how
  `tools/brom-reboot-normal.sh` works. **`Preloader.init()` deletes `.state` at
  start**; running normal `mtk.py da peek` while device is in DA mode can delete
  the reattach state and leave the device stuck at `0e8d:0003` with no echo.
  We manually recreated a synthetic `.state` to test reattaching to stuck device;
  remove/validate before relying on it. Never commit `.state`/`hwparam.json`.

### 24.5 Capture/boot workflow verified vs failed (2026-12-29)

- Phone cold start sequence on USB: **BROM `0e8d:0003` (~1 s) -> preloader
  `0e8d:2000` (~2-3 s) -> LK/kernel**. User never unplugs USB, never uses volume
  keys; with a polling mtkclient listener armed, just reset/press Power.
- Successful v68/v69 captures (`brom_capture_v68.log`, `flash_v69.log`) connected
  to **preloader first** (target config 0x5), crashed preloader into BROM with
  `mtk.py`'s `DAA_SIG_VERIFY_FAILED` / `Crashing da` flow, then reconnected to
  BROM 0xe5 and ran Kamakiri/payload/DA. All successful logs show that path.
- **Direct initial BROM catch (v70 at 17:23:25) failed:** listener polling caught
  raw BROM 0x0003 first, did payload, then DA stage1 upload hit
  `Device disconnected` / re-enumerated 0003; session lost. This is suspected to
  be due to our experimental Port.py handshake patch racing the post-Kamakiri
  reset, or an mtkclient BROM-direct path issue. Do not assume direct BROM path
  is safe without testing. If needed, ignore initial raw BROM and wait for
  preloader (`0e8d:2000`) as the known-good path (but do not leave a global filter
  that breaks `brom-reboot-normal.sh` / direct DA/BROM flashing).
- **Do not run extra USB pollers** (`fastboot devices`, sysfs watchers) while
  mtkclient/DA is active; docs record `Wrong magic`/disconnect. Use one mtkclient
  session. `tools/brom_capture_v22.sh` / `brom-reboot-normal.sh` / `brom-flash-one.sh`
  are the existing helpers; no `notify-send` calls.
- `mtk.py da peek 0x6e000000 0x1000` reads persistent scratch. `KE7DIEREG1` layout:
  magic 16 + str[120] + pc_rel/lr_rel/sp/fp/pstate/x0..x3/pc_raw/lr_raw (u64 each).
  For v69 `pc_rel=0xa15f60` mapped to `mt_usb_get_property+0xe8`; `KE7ALIVE1` etc
  at 0x800/0x880/0x900/0x980/0xa00 offsets. `KE7PANIC1` at offset 0 if panic.
- `tools/brom-reboot-normal.sh` (run with device reachable in DA/BROM 0e8d:0003)
  arms WDT `0x10007004=0x808`, `0x10007000=0x22000015` (AUTO_RESTART bypass pwk);
  ~20-25 s later preloader flashes, LK normal boots. It requires mtkclient DA
  access (`.state` if already in DA, or BROM handshake); `mtk.py reset` shuts down,
  `mtk.py reboot` left off. WDT in v69/v70 kernel is now heartbeating forever;
  don't rely on auto-reset loop unless you intentionally arm/stop it.
- Current v70 black-screen test and device state need recovery; restore point is
  stock `boot_magisk31.img`, checkpoint path above. Remember raw `log_buf` physical
  address must be recomputed from current `System.map`.

### 24.6 v71 (forced USB role, external BC1.2 off) and capture timing (17:45-18:00)

- Built/flashed `flash_images/boot-4.19-clang-v71-forcedusb-wdt150.img`
  (v71 changes from v70: `CONFIG_MTK_EXTERNAL_CHARGER_TYPE_DETECT=n`; in
  `extcon-mtk-usb.c` probe force `DUAL_PROP_DR_DEVICE` when `role_sw` exists so
  USB peripheral enumerates without charger-type detection; `ke7_wdt_thread`
  reloads only for first 150 s, then 8 s WDT resets; `CONFIG_CHARGER_RT9471=y`,
  `CONFIG_DUAL_ROLE_USB_INTF=y`, `CONFIG_TCPC_CLASS=n`, `CONFIG_MTK_USB_TYPEC=n`).
- Flashed **via LK fastboot** (phone was in stock Android Recovery after v70
  boot failures; selected Reboot to bootloader -> `18d1:d001` LK fastboot
  `is-userspace:no`; `fastboot flash boot` required a **32 MiB raw padded**
  boot image; flash boot + misc zero + `fastboot reboot` all OK).
- v71 first boot enumerated USB as `0e8d:201c` (Android gadget) ~4 s after
  preloader and ~8 s after boot; so USB enumeration does work on a cold boot.
  It reset at 17:53:29 (user Power press) and preloader enumerated at
  17:53:31 for 3 s. The capture listener had been started at 17:54:30, so it
  missed that preloader by ~1 minute. Lesson: arm/verify the listener BEFORE
  asking for any reset; capture script status was ARMED but no reset occurred
  during its window.
- On v71 second boot no `0e8d:201c` appeared; a later short Power press showed
  the Tecno logo on screen but the host USB journal logged **zero** events
  (`0e8d:0003`/`0e8d:2000`), including after the 150 s watchdog auto-reset
  (~17:58). A **full cold power-cycle** is needed to clear the USB PHY latch;
  short Power presses are warm resets and don't. The v71 watchdog auto-reset
  also does not clear the PHY latch, so it can't be used for USB log capture
  if the phone is latched; the capture listener for preloader must run on a
  cold reset.
- Current v71 capture listener (PID spawned 18:00, /tmp/opencode/v71_capture_status.txt)
  waits for preloader `0e8d:2000` and runs `mtk.py da peek 0x4165aaac ...` on
  capture; `0x4165aaac` is the computed physical `__log_buf` for v70/v71
  (`0x40080000 + (__log_buf - _text)`, no KASLR physical slide; virtual slide
  observed e.g. 0xffffff9bd6e95f60 pc_raw). It has not captured yet when this
  note was written; user asked to do a full physical cold reset (same as the
  one that worked at 17:37), not a short Power press.
- tmp logs to inspect after capture:
  `/tmp/opencode/v71_capture_status.txt`, `/tmp/opencode/v71_capture.log`,
  `/tmp/opencode/v71_logbuf.bin`, `/tmp/opencode/v71_scratch.bin`,
  `/tmp/opencode/v71_run_status.txt`.
- `hwparam.json` (untracked, ignored) exists; `.state` is gitignored and must
  be deleted before fresh preloader capture (else `DaHandler.connect` tries
  DA reinit on a preloader port). `.state` from the successful 17:37 DA capture
  was used for the reset via `tools/brom-reboot-normal.sh`.


### 24.7 F2FS backward-compat corruption found: stock 4.14 boot stuck (2026-12-29 18:30)

- Listener armed 18:11:12 caught preloader at 18:15:40; mtkclient DA wrote
  `flash_images/boot_magisk31.img` + zeroed `misc`, WDT reset booted stock
  Android 14 (DerpFest boot animation) but no USB/ADB for >6 min.
- Dumped `expdb` at 18:30 (from LK fastboot: arm `mtk.py r expdb`, `fastboot
  reboot`; 20,971,520 B saved `/tmp/opencode/expdb_stock_stuck.bin`). Stock
  4.14 kernel log shows repeated:
  `F2FS-fs (mmcblk0p43): sanity_check_inode: inode (ino=10990/10991/109a6/...)
  has corrupted i_extra_isize: 36, max: 24` (tombstoned/netd/binder), plus
  `init: Service 'zygote' ... received signal 6` crash-loop.
- Root cause: 4.19 downstream F2FS creates new inodes with
  `i_extra_isize = F2FS_TOTAL_EXTRA_ATTR_SIZE` = 36 bytes (4.19
  `struct f2fs_inode` has extra fields; `namei.c:83`), while stock 4.14 F2FS
  max is 24. Stock 4.14 rejects every 4.19-created inode as corrupt.
  Existing 4.14-created inodes (extra_isize 24) are accepted by 4.19 (its check
  only rejects >36), which is why v68/v71 4.19 could boot /data. Every 4.19
  boot damages stock compatibility -> restore /data from checkpoint before
  stock boot; future 4.19 builds must write extra_isize=24 to stay compatible.
- Correction: the `0e8d:201c` seen at 17:52:41 was LK fastboot (`fastboot
  devices` active), not v71 Android USB. v71 did not enumerate USB as Android.
  Both LK fastboot and normal Android gadget can appear as 0e8d:201c; check
  `fastboot devices` / adb and product string.
- At 18:30:38 phone remains in DA/BROM `0e8d:0003` with `.state` present after
  the expdb dump; checkpoint `userdata`/`super` chunks verified earlier.

### 24.8 v72-v75: restore, F2FS compat, GED fix, battery fallback, WDT keepalive — full Android boot (2026-12-29 18:57-20:56)

- **Restore tool fixed + userdata restored (18:57):** `tools/brom-restore-checkpoint.py`
  failed earlier because `config.gpt_settings` was `None`; now sets
  `config.gpt_settings = GptSettings(0, 0, 0)` and supports `--skip-raw` /
  `--skip-super`. Restored `/data` only from
  `backup/checkpoint-gsi-derpfest14-smooth-20261228` via DA (7684 chunks,
  7.7 GiB, rc=0). Stock `boot_magisk31.img` then booted: `sys.boot_completed=1`,
  ADB + `/debug_ramdisk/su` root, 14.2 GB working. Minor post-restore F2FS
  `inconsistent node block` warnings for nid 28/95 and a transient
  `runtime-permissions.xml` crash self-healed by Android.
- **F2FS 4.19 -> stock 4.14 compatibility (v72):** stock 4.14 rejects inodes
  with `i_extra_isize=36` (max 24). Added `F2FS_COMPAT_EXTRA_ATTR_SIZE 24` in
  `downstream-src/fs/f2fs/f2fs.h` and use it for new inodes in
  `fs/f2fs/namei.c`. Image `flash_images/boot-4.19-clang-v72-f2fs24.img`;
  verified stock 4.14 reads files created by v72/v73 (no more corruption).
- **Log capture module (`tools/magisk/ke7_419_logd/`):** Magisk module installed
  at `/data/adb/modules/ke7_419_logd` (system_file SELinux context), running
  `dump.sh` from late_start. Per-boot dirs
  `/data/local/traces/ke7_419_debug/<boot_id>/` (bootinfo, dmesg, logcat,
  crash, tombstones; 24 x 10 s iterations; stale-lock recovery). Pull over ADB
  after a good boot, or temporarily flash `boot_magisk31.img` via
  preloader/DA and tar it over ADB. BROM/DA can't read encrypted `/data`;
  `expdb` has no 4.19 kernel logs (only LK/charger/DFD).
- **v72 SurfaceFlinger crash loop -> GED fix (v73):** v72 logs showed
  `mali_gralloc_ion_allocate: ion_alloc failed`, `ion_alloc_fd ... ret:-19,
  heap_type:11` (falls back to MM heap) plus
  `GED: Failed to execute ioctl 3223873380, BridgeID(100)` and kernel
  `[GPU/GED][ERROR]Failed to region_num, it must be 18`. Vendor
  `libgralloc_extra.so` `ge_alloc()` calls `ged_ge_alloc(10, ...)`, so set
  `GE_ALLOC_STRUCT_NUM 10` in
  `downstream-src/drivers/gpu/mediatek/ged/src/ged_ge.h`. Image
  `flash_images/boot-4.19-clang-v73-ged10.img` (10,809,344 B); v73 reached the
  DerpFest boot animation and SF stopped crash-looping.
- **v73 "reset" was low-battery shutdown, not panic:** logs in
  `/tmp/opencode/ke7_v73final/ke7_419_debug/f9a4d3f7b1f1/` show
  `Vbat=...,Soc=-1:-1`, `healthd: battery l=-1`,
  `MTK_FG: GM3[fgauge_version_check]FG Version not match => cmds:88 86
  table:764 664 kcmds:16 13 get:12 7,set:1016 1015`, then
  `init: Received sys.powerctl='shutdown,battery' from pid:1598
  (system_server)` at kernel t=99.55 s -> orderly shutdown into LK charger
  mode `0e8d:20ff`. Vendor `fuelgauged` is incompatible with this kernel's FG
  daemon ABI, so `gm.ui_soc` stays -1 and Android BatteryService shuts down.
- **Battery fallback (v74):** in
  `downstream-src/drivers/power/supply/mediatek/battery/mtk_battery.c`:
  `bms_get_property` CAPACITY clamps invalid `gm.ui_soc` to 50;
  `battery_get_property` CAPACITY clamps invalid `BAT_CAPACITY` to 50; STATUS
  reports CHARGING when `upmu_get_rgs_chrdet()` is set and status was
  DISCHARGING; CHARGE_COUNTER uses 50 when `ui_soc < 0`. **This is a fallback,
  not a real gauge fix:** Android shows fixed level 50, status Charging while
  plugged, health Good; voltage/temp still real (~3780 mV, ~38 C). Real SoC
  needs aligning vendor `fuelgauged` with the 4.19 FG kernel ABI.
- **v74 boot verified (20:45-20:48):** `flash_images/boot-4.19-clang-v74-battfix.img`
  (10,809,344 B) flashed via LK fastboot (`/tmp/opencode/boot_v74_32m.img`,
  32 MiB padded, + zero misc), rebooted 20:45:32. ADB online 20:47:35
  (~110 s boot), `sys.boot_completed=1`, SurfaceFlinger `running`
  (`SurfaceFlinger: Boot is finished`), zygote/zygote64/system_server running,
  `sys.usb.state=adb`, `dumpsys battery` level 50, lock screen rendered on
  display (720x1640 screenshot). Logs:
  `/data/local/traces/ke7_419_debug/1cc638fd1e62/`; only two vendor Bluetooth
  stack SIGABRTs, no kernel oops/panic/WARNING.
- **600 s watchdog cutoff fixed (v75):** v74 `ke7_wdt_thread` fed the 8 s
  TOPRGU WDT only for `ke7_hb_start + 600 s`, then reset even a healthy boot.
  v75 `downstream-src/drivers/watchdog/mtk_wdt.c` scans tasks for
  `system_server`; same PID seen for 15 s -> sets `boot_ok` and feeds WDT
  forever (`ke7_wdt: system_server stable pid=... t=... -> keepalive
  forever`). First 600 s still fed unconditionally so a hung early boot still
  resets via the 8 s WDT. Image `flash_images/boot-4.19-clang-v75-wdtkeep.img`
  (10,811,392 B; kernel version string `#74 ... 20:49:56`).
- **Flashing from 4.19:** `adb reboot bootloader` under v74 did NOT enter LK
  fastboot (normal reboot, `androidboot.bootreason=SSPM_reboot`, misc left
  `bootonce-bootloader`; fastboot waited/timed out). Working path from 4.19:
  `rm -f .state`; `adb reboot`; poll sysfs for preloader `0e8d:2000` (seen 6 s
  later); `mtkclient/mtk.py w boot /tmp/opencode/boot_v75_32m.img`;
  `w misc /tmp/opencode/zero_misc.bin`; `tools/brom-reboot-normal.sh`
  (bypass-pwk WDT reset); ADB returns in ~2 min. Working script:
  `/tmp/opencode/flash_v75_preloader.sh`. v75 flashed 20:53:21, booted 20:55:49.
- **v75 verified (20:55-...):** `sys.boot_completed=1`, battery capacity 50 /
  Charging / Good, log dir `/data/local/traces/ke7_419_debug/0073af671278/`;
  dmesg at t=101.8 s: `ke7_wdt: system_server stable pid=1551 t=101808ms ->
  keepalive forever`. Phone left running on v75; stock fallback is
  `flash_images/boot_magisk31.img` (DA/preloader flash path above).
- **Keepalive confirmed past 600 s (21:05):** same boot_id `0073af67-...`,
  uptime 668.97 s, `ke7_wdt: hb 6000 t=648744ms mode=0x15`; no reset.

### 24.9 v76-v77: Novatek touch enabled + backlight scaling fixed; power off/on verified (2026-12-29 21:05-21:24)

- **Reported after v75:** screen rendered lock screen but touch did nothing;
  pressing power off then on showed a black screen and it went dark again.
- **Root causes:**
  - **Touch:** no touch driver built (`# CONFIG_TOUCHSCREEN_NT36xxx_HOSTDL_SPI
    is not set`) and downstream `mt6768.dts` had no SPI2 touch node
    (`spi2.0` did not exist); `/proc/bus/input/devices` had only ACCDET and
    mtk-kpd. Vendor DTB `dts/vendor-stock.dts` has
    `spi2@11012000/touch@0` compatible `"novatek,NVT-ts-spi"`; known-good
    firmware already on device: `/vendor/firmware/novatek_ts_fw.bin` md5
    `f3b27aef49ac43ec70407a8d8586cf97`.
  - **Black screen:** vendor lights HAL writes 0..255 to
    `/sys/class/leds/lcd-backlight/brightness`, but `mt_mt65xx_led_set` scaled
    by `CONFIG_LIGHTNESS_MAPPING_VALUE` (was 255 = no-op), so PWM
    `level_1024` was 8 at auto-dim (0.8% = invisible) and 102 at default 40%
    (10%). With `CONFIG_LIGHTNESS_MAPPING_VALUE=1023`, 0..255 maps to full
    0..1023 range (verified value 102 -> PWM 409, 255 -> 1023). LIGHT sensor
    also reports 0 lux constantly from the vendor HAL; auto-brightness drives
    to minimum, so phone was switched to manual `screen_brightness_mode=0`,
    `screen_brightness=255`.
- **v76 (`boot-4.19-clang-v76-touch-bright.img`, 10,852,352 B, kernel #75
  21:14:29):** enabled `CONFIG_TOUCHSCREEN_NT36xxx_HOSTDL_SPI=y` and
  `CONFIG_LIGHTNESS_MAPPING_VALUE=1023` in `out-4.19-clang/.config` and
  `arch/arm64/configs/vendor/mt6768_defconfig`; added `spi2_pins` pinctrl and
  `touch@0` child in `downstream-src/arch/arm64/boot/dts/mediatek/mt6768.dts`
  (`spi2` status okay, `#address-cells=1/#size-cells=0`, SPI2 GPIO25-28;
  touch `spi-max-frequency=13600000`, `novatek,reset-gpio=<&pio 0 0>`,
  `novatek,irq-gpio=<&pio 1 0x2001>`, swrst `0x03F0FE`, rd-fast `0x03F310`).
  First v76 attempt also put `pinctrl-0 = <&touch_int_pins &touch_rst_pins>`
  on `touch@0`: driver bind failed with `Error applying setting, reverse
  things back`, probe `-22`, `spi2.0` unbound. Removed touch-node pinctrl;
  driver's `gpio_request_one` configures GPIO0/1 (as stock DTB does).
- **v77 (`boot-4.19-clang-v77-touch.img`, 10,852,352 B, kernel #76
  21:19:46):** flashed via preloader/DA 21:20:24 (`/tmp/opencode/flash_v77_preloader.sh`),
  ADB + `sys.boot_completed=1` at 21:22:47. Per-boot logs
  `/data/local/traces/ke7_419_debug/03054f62d7c8/`:
  - `[NVT-ts] nvt_ts_check_chip_ver_trim ... This is NVT touch IC`
    (SPI chip ID read OK), `input: NVTCapacitiveTouchScreen as
    /devices/virtual/input/input2`, `request irq 135 succeed`.
  - Firmware boot update: `filename is novatek_ts_fw.bin`, `Update firmware
    success! <65603 us>`, `fw_ver=0xA7`, `PID=6232`; `/proc/nvt_fw_version` =
    `fw_ver=167, x_num=18, y_num=32, button_num=0`.
  - Android `dumpsys input`: `Device 4: NVTCapacitiveTouchScreen`, sources
    `KEYBOARD | TOUCHSCREEN`, direct mapper 720x1640; `/proc/interrupts` NVT-ts
    IRQ 135 has non-zero counts (touch events arriving).
  - Brightness: `value=102 -> level_1024=409`, `value=255 -> level_1024=1023`;
    power-button off/on test via adb: OFF `mWakefulness=Dozing`, screen OFF,
    brightness 0 -> ON `mWakefulness=Awake`, screen ON, brightness 255/PWM
    1023, `[NVT-ts] nvt_ts_resume` runs.
- **Current state:** phone left on v77, `/data` intact (F2FS compat fix kept),
  battery fallback 50% Charging/Good, screen manual brightness 255; stock
  fallback remains `flash_images/boot_magisk31.img` via preloader/DA. Still
  open: LIGHT sensor reads 0 lux under vendor HAL; real fuel-gauge SoC needs
  vendor `fuelgauged` ABI alignment (currently fallback 50%).

### 24.10 v78–v93: connectivity modules, real battery, audio amp, Wi-Fi, Sunwave fingerprint (2026-12-30)

Full details, register/pin maps, stock camera pinctrl matrix, root causes and
upstream-porting notes: **`docs/ke7-4.19-bringup-journal.md`**.

- **LK boot-image limit:** boot-image kernel payload (`Image.gz-dtb`) must be
  **under ~10 MiB** (working ceiling <10,000,000 B). v84 (~11.25 MB) and
  v86/v87/v88 (~10.84 MB) hang at the Tecno logo with no USB/watchdog reset;
  v83/v89/v90/v91/v92/v93 (9.907–9.956 MB) boot. Keep optional connectivity
  built as modules (`wmt_drv`, `wlan_drv_gen4m`, `bt_drv`, `gps_drv`,
  `fmradio_drv_mt6631`) overlaid via Magisk `ke7_419_conn`.
- **Connectivity:** fixed `wmt_plat_init()` in `wmt_plat_alps.c` to call
  `mtk_wcn_consys_hw_init()` for `WMT_CHIP_TYPE_SOC` (4.19 omitted it; NULL
  `g_pdev` crashed `mtk_wmtd`). Consys/WMT calibration now works; Wi-Fi
  auto-connects WPA2 and pings. BT kernel side works; Android 14 stack still
  crashes at HCI opcode `0xc5a` (READ_DEFAULT_ERRONEOUS_DATA_REPORTING).
  GPS HAL/MNLD/agpsd running (lock test pending); FM `/dev/fm` loaded.
- **Battery:** replaced fallback with real fuel gauge via Infinix X663
  `libfgauge_gm30.so` + `fuelgauged` (ABI 88/764/16/12/1016) in Magisk
  `ke7_419_fg`; KE7 `bat_gm30` profile added as `ke7_battery_prop.dtsi`.
  Real percentage/voltage/temp verified.
- **Audio:** added stock `tran_audio` DTS node; `mt6768-mt6358.c` controls
  external amp on GPIO39 via `Ext_Speaker_Amp_Switch`; vendor HAL path and
  440 Hz tone verified (audible/user confirmation + mic/earpiece/headset/in-call
  still pending).
- **Fingerprint (v93):** imported Sunwave TEE driver `sunwave_fp_tee` (DT SPI0
  + GPIO6 reset/GPIO7 EINT). Two fixes found by logs/disassembly:
  1. vendor 2.1 wrapper needs `/proc/rlkdevinfo` containing `FINGERPRINT
     sunwave` to load `swfingerprint.default.so` instead of missing
     `fingerprint` HAL (added in `sf_ctl.c`; SELinux label `proc_rlkdevinfo`);
  2. `sf_spi_clock_enable()` was a no-op for `SF_REE_MTK`, leaving SPI0 clock
     gated so TEE SPI read zeros; enabled `mt_spi_enable_master_clk()` path
     (v93).
  Result: HAL detects Sunwave IC 0x8273 (SW9008c, 64x64), calibration and
  enrolled template load, `fingerprint_open: read id ok`, framework
  `FingerprintDetectClient` active. Physical touch/unlock + enrollment test
  still pending.
- **Other:** real cell info/AT channels work but physical SIM still absent
  (only virtual slot 3); accel/proximity real; LIGHT 0 lux; PPM cpufreq log
  spam floods dmesg; camera sensors not built yet (stock sensor list, I2C
  buses, supplies and 52 camera pinctrl states recorded in journal).
- **Current image:** `flash_images/boot-4.19-clang-v93-fpclk.img`.
- **Open:** confirm fingerprint touch, physical SIM/cellular, audio routes,
  GPS lock, FM, BT `0xc5a`, camera + DTS, LIGHT, PPM log spam, defconfig sync.

### 24.11 v94–v95: charger power-path fix / real charging on normal boot (2026-12-30)

Full details: `docs/ke7-4.19-bringup-journal.md` §3.12.

- **Problem found:** phone on v93 at 2% / 3507 mV, plugged into laptop USB
  (480 Mbps, 500 mA SDP). Android showed `status=Charging` and AICR 500 mA but
  battery was discharging: `battery/current_now` +~100 mA (positive = discharge
  in this driver), `bms/current_now` +~95 mA, capacity stuck at 2%. RT9471
  dump repeated every 10 s: `CHG_EN=1, IC_STAT=hz/sleep, STAT0..3=0x00,
  HIDDEN_2=0xE2`; `/proc/mtk_battery_cmd/en_power_path=0`.
- **Root cause:** `mtk_charger_probe()` in
  `drivers/power/supply/mediatek/charger/mtk_charger.c` calls
  `charger_manager_force_disable_power_path(info->chg1_consumer,
  MAIN_CHARGER, true)` on every normal boot (only charger boot modes skip it).
  `rt9471_enable_powerpath(false)` → `rt9471_enable_hz(true, HZU_PP)`; the
  driver ANDs `hz_users[PP,BC12,OTG,VBUS_GD]`, all become true, setting RT9471
  `FUNCTION` HZ. Chip enters HZ/sleep and ignores `CHG_EN=1`. Nothing ever
  clears `force_disable_pp`. That is why charger-mode (powered-off) could charge
  while Android could not.
- **Live workaround verified on v93:** `echo 1 >
  /proc/mtk_battery_cmd/en_power_path` cleared HZ immediately. RT9471 became
  `IC_STAT=fast-charge`, `STAT0=0xC0` (VBUSGD=1, CHGRDY=1), `STAT1=0x40`;
  battery voltage 3507→3844 mV, `battery/current_now` +100 mA → **-430..-473
  mA**, `bms/current_now` +430..+473 mA, temp ~34 °C, capacity 2→3%,
  `CHARGE_COUNTER` 100,400→150,600 µAh in ~5 min. ~450 mA net is the max a
  500 mA laptop SDP port allows with screen off (~50 mA system load); faster
  charging needs a wall DCP/AC charger (DTS AC limit 2.05 A).
- **v95 built and flashed/verified (2026-12-30 11:48):**
  `flash_images/boot-4.19-clang-v95-chargefix.img`, payload 9,956,132 B,
  kernel #99, second_addr 0x40f00000, `/tmp/opencode/boot_v95_32m.img`.
  1. `mtk_charger.c`: removed the probe-time force-disable power-path block.
  2. `mtk_battery.c`: removed the fake `STATUS=CHARGING` override; `battery_update()`
     now derives `BAT_STATUS` from VBUS + RT9471 powerpath enabled + `CHG_EN`
     (DISCHARGING when no VBUS, NOT_CHARGING when VBUS present but charging
     off, CHARGING when actually charging). Includes v94 charger-mode recovery
     FG fix (`is_recovery_mode()` includes charger boot modes).
  Flashed via preloader/DA (`/tmp/opencode/flash_v95_preloader.sh`, misc zeroed),
  booted to `sys.boot_completed=1`, uname `4.19.325-cip136-st20-g8a5999b3b138-dirty`.
  Without any manual proc write: `/proc/mtk_battery_cmd/en_power_path=1`,
  `battery/status=Charging`, `battery/current_now` -296 mA and rising
  (AICR/ICHG 500 mA), temp 34 C, `dumpsys battery` status 2; dmesg RT9471
  `CHG_EN=1, IC_STAT=fast-charge, STAT0=0xC0, STAT1=0x40`. Charger-mode real
  percentage still needs a charger-mode boot test.
- **Next:** flash PixelOS 17.0 GSI via fastbootd once battery charge is
  sufficient; `/data` wipe requires restoring Magisk APK + `v93-4.19-modules`.

### 24.12 PAUSED STATE — PixelOS 17 flash attempt (2026-12-30 12:09)

User paused work to turn off laptop and travel. Resume from this state.

- **Phone now:** boot partition = v95 (`boot-4.19-clang-v95-chargefix.img`, verified
  charging), `system` logical partition = PixelOS 17.0 GSI
  (`roms/PixelOS-17.0-GSI_treble_arm64-ab-GAPPS-20261207.img`) recreated at
  4,658,950,144 B; `product` deleted; `userdata`/`metadata` erased by
  `fastboot -w` (note: fastbootd returned "File system type raw not supported",
  no on-device format). v95 kernel #99 booted; charging fix already verified
  before the wipe.
- **What happened:** flashed PixelOS 17 via fastbootd (`adb reboot fastboot`
  worked from v95 Android: `is-userspace: yes`; flash 310 s, OK). After
  `fastboot reboot` at 11:55:01, phone showed preloader `0e8d:2000` briefly then
  no USB/ADB. Kernel stayed alive but userspace never started adbd; watchdog
  reset at 12:05:26 (600 s + WDT), then again booted PixelOS 17 and hung.
- **Capture armed but killed for pause:** a background script
  `/tmp/opencode/capture_pixelos17.sh` was waiting for the next preloader
  (`0e8d:2000`, would be around 12:15:30) to run
  `mtkclient/mtk.py da peek 0x41679aac 0x100000 --filename
  /tmp/opencode/pixelos17_logbuf.bin` and read the failed boot's `__log_buf`
  (v95 `_text=0xffffff8010080000`, `__log_buf=0xffffff8011679aac` → phys
  `0x41679aac`, 1 MiB). Killed before capture; `/tmp/opencode` files may vanish
  on laptop shutdown.
- **Helper files (may need recreating in /tmp/opencode):**
  - `/tmp/opencode/flash-gsi-fastbootd.sh <gsi.img>` (used fastbootd steps:
    delete product/system, create system 4658950144, flash system, `-w`, reboot)
  - `/tmp/opencode/misc_fastboot.bin` = 6,152,192 zero bytes with
    `boot-fastboot\0` at offset 0 (for LK BCB to enter fastbootd if Android no
    adb); `/tmp/opencode/misc_bootonce.bin` = same with
    `bootonce-bootloader\0`.
  - `/tmp/opencode/flash_v95_preloader.sh` (verified preloader/DA boot+misc
    write path; flash took 6 s preloader wait, boot written 11 s, WDT reset, ADB
    back ~2m20s). v95 boot: `flash_images/boot-4.19-clang-v95-chargefix.img`,
    `/tmp/opencode/boot_v95_32m.img` (32 MiB padded), zero_misc.bin.
  - `/tmp/opencode/pixelos17_capture_status.txt` / `pixelos17_capture.log` may
    still exist.
- **Flash/restore references:** `roms/PixelOS-16.2-GSI_treble_arm64-ab-20260628.img`
  (uncompressed 3,577,262,080 B) is the fallback; `roms/DerpFest-...img.xz`
  plus `backup/checkpoint-gsi-derpfest14-smooth-20261228/` is the known-good
  rollback; `backup/v93-4.19-modules/adb-tree.tar` has Magisk modules +
  service.d; `roms/Magisk-v31.1.apk`; stock `firmware/stock_retail/super.raw`,
  `super_empty.img`, `lpmake`/`lpunpack` host tools available if DA super build
  is needed.
- **On resume:** reconnect phone USB; it is likely powered off/unplugged after
  traveling. Options: (1) catch preloader `0e8d:2000` on a watchdog reset (every
  ~10 min while hanging on battery) and peek `0x41679aac` 0x100000 to see why
  PixelOS 17 userspace hung (mount/data/apex/init); (2) write misc BCB
  `boot-fastboot` via DA + WDT reset to reach fastbootd without Android; (3)
  flash PixelOS 16.2 fallback via fastbootd (`/tmp/opencode/flash-gsi-fastbootd.sh`)
  or restore DerpFest checkpoint; (4) consider formatting `userdata` (fastbootd
  only erased it) or the old ramdisk/Magisk vs Android 17 init compatibility.
- **Laptop state:** capture process killed; no adb/fastboot/mtkclient running;
  `.state` removed. Phone left charging/boot-looping until laptop shuts down.


### 24.13 RESUME STATE — PixelOS 16.2 running, boot animation fixed (2026-12-30 ~13:30)

- **Currently installed:** v95 4.19 kernel boot image + PixelOS 16.2 Android 16
  GSI (SDK 36, `BP4A.251205.006`) on system 4,658,950,144 B + Magisk 31.1 +
  all saved modules (`ke7_419_conn`, `ke7_419_fg`, `ke7_smooth_fix`,
  `ke7_wifi_mac`, `ke7_bootanim`, `ke7_novsim`; `ke7_419_logd` disabled). Root works via
  `/debug_ramdisk/su`. USB debugging enabled; ADB comes up after reboot.
- **PixelOS 17.0:** flashed successfully via fastbootd on 2026-12-30, but boot
  hangs before ADB (brief `0e8d:20ff` TrebleDroid gadget with invalid
  wMaxPacketSize; watchdog resets every ~6–10 min). DA peek of log_buf
  `0x41679aac` returned non-text; cause not proven. Fallback PixelOS 16.2 used.
  Do not claim A17 verified; revisit later with log capture/debug boot.
- **Fastbootd entry:** from booted Android `adb reboot fastboot` works directly
  (`is-userspace: yes`). From hung boot, use DA `.state` + `mtk.py w misc` with
  `/tmp/opencode/misc_fastboot.bin` (`boot-fastboot\0` at offset 0, 6152192 B)
  + `tools/brom-reboot-normal.sh`; verified enters fastbootd in ~30 s.
- **Magisk notes:** after data wipe, install `roms/Magisk-v31.1.apk`, launch
  app, complete "Requires additional setup" (OK → reboot; populates
  `/data/adb/magisk`), then grant Shell via Superuser tab → Grant Superuser →
  Shell (otherwise `su` returns Permission denied). Restore modules from
  `backup/v93-4.19-modules/adb-tree.tar` to `/data/adb` as root, remove
  `ke7_wifi_mac/disable`, keep `ke7_419_logd/disable`, chown root, restorecon,
  reboot.
- **Verified:** display 720x1640 density 320; Wi-Fi scan works (`wlan0` MAC
  02:4b:65:37:00:01) after module restore and APs listed; real battery % and
  RT9471 fast-charge/Charging status; printk 1 4 1 7; pnpmgr stopped by
  service.d; WDT hold log; fingerprint HAL running + `/dev/sunwave_fp` +
  `/proc/rlkdevinfo`; GApps/Pixel packages present; speaker device present.
  Open/unverified: internet connection (needs selecting Wi-Fi network; creds
  wiped), BT stack on A16, SIM/cellular (no physical SIM), audio routes,
  fingerprint enrollment/unlock UI test, camera (sensor drivers not built),
  GPS/FM, charger-mode real % (v94) boot test, PixelOS 17 debugging.
- **Display cutout fixed (2026-12-30):** PixelOS GSI had empty cutout config,
  so status bar/QS clock sat under the top-left punch-hole. Stock product RRO
  values: `config_mainBuiltInDisplayCutout = "M -180,0 L -180,40 L -140,40
  L -140,0 Z @dp"`, `config_fillMainBuiltInDisplayCutout = false` (coordinates
  relative to top-center; 40dp x 40dp = 80x80px top-left at density 2.0).
  Fix = static RRO `org.ke7.cutout` (`Ke7CutoutOverlay.apk`) via module
  `ke7_cutout` at `/vendor/overlay/Ke7CutoutOverlay.apk` (source
  `tools/magisk/ke7_cutout/`, backup `backup/v95-modules/ke7_cutout/`, key
  `ke7-overlay.jks`, build-tools r34 in `/tmp/opencode/bt34/android-14`).
  Verified overlay enabled, `mDisplayCutout` top inset 80 px/bounds
  `Rect(0,0-80,80)`, screenshots show clock starts ~80 px from left, QS date
  "2:02 Wed, Dec 30" clear of hole.
- **Bluetooth combo chip id fixed (runtime verified 2026-12-30, reboot test
  pending):** `persist.vendor.connsys.chipid` was `0x0000` after /data wipe
  (vendor build.prop placeholder `-1`; boot wmt_loader raced ahead of consys
  hardware chip-id detection and logged `wmt_detect_unlocked_ioctl chipid(0)`
  at 14:02:11.042 while kernel got chip_id=6768 at 14:02:11.378). `setprop
  persist.vendor.connsys.chipid 0x6768` then `cmd bluetooth_manager enable`
  -> Bluetooth state ON, com.android.bluetooth running, HAL pid unchanged,
  0 crashes, LE scanner registered. Need verify property persists across
  reboot and make it robust (Magisk resetprop/service if wmt_loader overwrites).
- **vSIM removed (2026-12-30):** module `ke7_novsim` disables MTK external/vSIM
  support at post-fs-data (`ro.vendor.mtk_external_sim_support=0`,
  `ro.vendor.mtk_external_sim_only_slots=0`,
  `ro.vendor.mtk_persist_vsim_disabled=1`). Verified: props 0/0/1,
  `gsm.sim.state=ABSENT,ABSENT,ABSENT` (China Unicom slot-3 vSIM gone), RIL/
  CCCI/gsm0710muxd running, `vendor.mtk.md1.status=ready`. Real SIM still needs
  physical card; Onic eSIM needs removable eSIM (no native eUICC on KE7).
  Sources `tools/magisk/ke7_novsim/`, backup `backup/v95-modules/ke7_novsim/`.
- **Boot animation fix:** GSI libbootanimation "Making animation smaller" only
  handles full-canvas frames, misplacing PixelOS trimmed 1080x2424 frames on
  720x1640. Fixed with module `ke7_bootanim` overlaying
  `/system/product/media/bootanimation.zip` = desc `720 1616 60` + trim
  coords/sizes ×2/3 (PNG payloads unchanged, zip stored). Generator:
  `tools/ke7-bootanim-scale.py`; module source `tools/magisk/ke7_bootanim/`;
  backup module copy `backup/v95-modules/ke7_bootanim/`. Verified logo centered
  and confirmed by user. Note: `/tmp` helpers recreate as needed (misc_fastboot,
  boot_v95_32m, zero_misc).

### 24.14 v96–v110: camera, CPU/GPU DVFS, touch boost, density-272 cutout (2026-12-30)

- **Currently flashed:** `flash_images/boot-4.19-clang-v110-touchboost-hold800.img`
  (boot image 10,917,888 B; `Image.gz-dtb` payload **9,947,451 B** < 10 MB,
  kernel `#119` `4.19.325-cip136-st20-g3a9c9f8b9274-dirty`, build
  `Wed Dec 30 20:04:55 PKT 2026`). PixelOS 16.2 Android 16 QSSI, density **272**
  (do not change), animations 1.0/1.0/1.0, GPU auto, CPU schedutil.
- **Persistent props / modules:** `ke7_smooth_fix` now sets printk 1 4 1 7,
  SF GL/HWC backpressure 0 (both `debug.sf.*` and `persist.sys.phh.*`),
  `persist.sys.phh.mtk_ged_kpi=1`, `persist.sysui.disableBlur=1`; zip rebuilt.
  Also active: `ke7_419_conn`, `ke7_419_fg`, `ke7_camera`, `ke7_cutout`,
  `ke7_sysui`, `ke7_bootanim`, `ke7_novsim`, `ke7_wifi_mac`; `ke7_419_logd`
  disabled. `persist.vendor.debug.hwc.log=I`, all `vendor.debug.hwc.*=-1`.
  Camera debug prop deleted. Temporary HWC test module removed.
- **Camera (v96–v103):** `imgsensor.ko` (module, loaded by `ke7_camera` from
  `/vendor/lib/modules/imgsensor.ko`) with sensors s5k3p9sx, gc8034, gc02m1b,
  ov02b1b, gc02m1, gc6153; DTS supplies/52 pinctrl states/I2C sensor nodes;
  CMDQ/MDP/JPEG legacy ioctl ABI + CCU exports; cam_cal entries/EEPROM bus fix.
  Verified v110: `dumpsys media.camera` 2 devices (Back/Front); Aperture live
  back preview; front opens/streams/saves 2448x3264 JPEG, but test frame was
  dark (unlit ceiling) so lit-scene quality/orientation still needs checking;
  no camera HAL crash. `imgsensor.ko` is gitignored (`*.ko`); module source/
  scripts are tracked, rebuild from `out-4.19-clang/.../imgsensor.ko`.
  `gc8034ext2`/`ov02b10` drivers still pending. Forced `wm user-rotation lock 1`
  did not rotate (display stayed 720x1640, no crash); physical auto-rotate test
  still open (auto-rotate is off, user_rotation 0).
- **CPU DVFS fixed (v104–v107):** corrected swapped PLL hopping IDs in
  cpufreq platform tables, removed uninitialized `freqs.policy->cpu` deref,
  enabled software VSRAM/VPROC tracking + AP-side freq hopping, and
  `#undef CONFIG_MTK_TINYSYS_SSPM_SUPPORT` in
  `kernel/sched/cpufreq_schedutil.c` so schedutil uses normal target path.
  Verified CPU scales idle 500/850 MHz -> 1.7/2.0 GHz under UI.
- **GED / GPU DVFS:** `persist.sys.phh.mtk_ged_kpi=1` enables libgui GED KPI
  reporting (`/sys/kernel/ged/hal/ged_kpi` active).
  GED FB DVFS still under-clocks (299 MHz in UI); margin 10/50/70/80/90/99 did
  not change OPP; v109 diagnostic (`ged_kpi.c` forced main renderer + margin 90)
  was worse (Settings p50 21 ms/16.2% jank, drawer 23.6% jank) and was reverted
  in v110. Do not retry without a new GED policy hypothesis.
- **Touch GPU boost (v108 -> v110):** `nt36xxx.c` calls
  `mtk_custom_boost_gpu_freq(0)` on touch (`finger_cnt > 0`) and releases to
  `level_count-1` after `KE7_TOUCH_GPU_BOOST_HOLD_MS` (800 ms since v110;
  v108 was 250 ms); `ged_dvfs.c` `boost_gpu_enable=1`. Verified with real
  physical swipes: `opp_logs` accumulated ~3.12 s at 823 MHz, idle returns to
  299 MHz (`current_freqency` = `24 299000`, `custom_boost_gpu_freq` = 24).
  Synthetic `input swipe` does **not** trigger the kernel touch driver.
  **User confirmed v110 physical app-drawer swipes feel "Smooth now".**
- **Headless v110 stats (synthetic, no touch boost, load avg ~10):** home
  2.99% janky p50 28 ms; drawer 25.81% janky p50 26 ms/p90 46 ms; shade 10.20%
  p50 32 ms; Settings 5.19% janky p50 28 ms/p90 30 ms. Earlier Settings GPU
  pin 823 vs auto: p50 14 vs 20 ms (GPU auto still 299 MHz).
- **Open HWC wallpaper issue:** wallpaper stays CLIENT
  (`CLI(INV,CLI0,DEV,572)`; buffer 1632x2244 RGBX, crop 895x2040 -> 720x1640;
  wallpaper surface 1190x1640; measurement zoom 0/0.33). SF redraws
  `Wallpaper BBQ wrapper` every frame; launcher frame stats remain bimodal.
  HWC prop experiments failed; `is_skip_validate=1` and a temporary
  `isUILayerValid` return-true overlay both crashed HWC and were fully reverted
  (HWC md5 restored `7412f847c220f6129fc54fa0b62f91fa`). Remaining root-cause
  work is isolating the HWC validation condition or feeding a display-native
  wallpaper buffer. Details in journal §3.17; do not reintroduce debug props.
- **Cutout at density 272:** `ke7_cutout` updated to fixed pixel path
  `M 0,0 L 0,80 L 96,80 L 96,0 Z @left` (96x80 px) + `config_fill...=false`;
  new `ke7_sysui` RRO sets SystemUI `large_screen_shade_header_left_padding`
  and `clock_padding_start` to 104px for left-only clearance. User confirmed
  cutout OK at density 272. Source tracked in `tools/magisk/ke7_cutout/` and
  `tools/magisk/ke7_sysui/`.
- **LK warning:** `tools/patch-lk-orange.py` blanks the 3 orange-state warning
  strings; patched LK flashed to both `lk` and `lk2`, normal boot verified,
  warning gone.
- **Still open:** lit-scene front camera quality/orientation, extra camera
  sensors, rotation physical test, optional HWC wallpaper CLIENT fix / residual
  synthetic launcher jank, GCam port, sync camera options into
  `arch/arm64/configs/vendor/mt6768_defconfig`, update hardware-matrix/
  firmware/workspace docs, commit downstream-src and repo. Do not change density
  272, animation scales, keep backups/checkpoints, and keep payload <10 MB.

### 24.15 v111–v113: dual-channel OCP81375 front/rear flashlight fixed (2026-12-30)

- **Hardware:** KE7 has both rear (quad-LED) and front (dual-LED) flash arrays
  driven by a single **OCP81375-compatible dual-channel** flash controller on
  **i2c6 0x63** (`strobe_main@63` from stock dtbo), **DEVICE_ID 0x0C = 0x3a**,
  HWEN **GPIO169** (pinmux 0xa900; live DT states `ocp81375hwen_high/low`).
  Stock 4.14 only builds `flashlights-ocp81375.c`.
- **Mapping:** channel 0 = **rear/LED2** (regs 0x04/0x06, enable 0x0A torch /
  0x0E flash, 30 levels 32–1917 mA, max torch duty 8); channel 1 = **front/LED1**
  (regs 0x03/0x05, enable 0x09 torch / 0x0D flash, 2 levels 200/550 mA, max
  torch duty 1). Shared mode bits; enable/disable preserves the other LED bit.
- **v111–v112 interim:** temporary single-channel AW36515 driver mapped
  channel 0 via LED1, so Quick Settings (camera 0) lit the **front** flash.
  **Superseded in v113.**
- **v113 (current):** `flash_images/boot-4.19-clang-v113-dualflash.img`
  (boot 10,917,888 B; `Image.gz-dtb` payload **9,947,693 B** <10 MB; kernel
  `#122` `4.19.325-cip136-st20-gf32a64add4ca-dirty`; expected — built from
  commit f32a64add + uncommitted v113 changes before commit df0021441).
  Replaced AW36515 driver
  with Transsion dual-channel `flashlights-ocp81375.c` (ID check 0x3a, GPIO169
  pinctrl, workers/timers, two current tables, sysfs
  `/sys/class/torch/torch/torch_level` and
  `/sys/class/sub_torch/sub_torch/sub_torch_level`). `flashlight-device.c`
  mt6768 table: type 0 → channel 0 rear, type 1 → channel 1 front;
  `.config`/`mt6768_defconfig`: OCP81375=y, LED191/AW36515 off. `imgsensor.ko`
  rebuilt/reinstalled for same release.
- **Verified v113:** clean dmesg (`ocp81375 DEVICE_ID=0x3a`, registered
  `flashlights-ocp81375 0 0 0` and `1 0 0`, capability two rows). User
  physically confirmed: sysfs both on = both LEDs on; CameraManager camera 0 =
  rear only; camera 1 = front only; both cameras on together = both lit;
  built-in Quick Settings tile = rear only.
- **User app:** installed `org.ke7.torch` ("KE7 Torch"), CAMERA granted, buttons
  Rear flash / Front flash / Turn BOTH ON / Turn ALL OFF using
  `CameraManager.setTorchMode` (no root); callback syncs with QS tile. Source
  `tools/ke7_torch/`, prebuilt `backup/ke7-torch/Ke7Torch.apk`.
- Note: future clean kernel build changes release string; rebuild/reinstall
  `imgsensor.ko` with boot image. Earlier v110 smoothness/cutout/LK state
  remains as in §24.14.

### 24.16 Physical SIMs working (Ufone slot 0, Zong slot 1) + PixelOS 16.2 v113 checkpoint (2026-12-31)

- **Physical SIMs inserted:** slot 0 Ufone, slot 1 Zong. `ke7_novsim` keeps
  slot 2 disabled; `gsm.sim.state=LOADED,LOADED,ABSENT`,
  `gsm.operator.alpha=UFONE,Zong,`, `gsm.network.type=LTE,LTE,Unknown`.
  Active subscriptions: id=3 Ufone (slot 0), id=2 Zong (slot 1); stale inactive
  vSIM id=1 (`simSlotIndex=-1`) remains but is harmless. Default data/SMS sub 3,
  default voice sub -1.
- **Verified:** both `Phone0`/`Phone1` `IN_SERVICE` LTE (RAT 14, CS HOME,
  VOICE/SMS/VIDEO; RSRP -74/-92 dBm, level 4). Stable across 3 consecutive
  clean reboots and an airplane-mode on/off toggle. `svc data enable` brought up `ccmni0`
  (10.124.x.x/8) + default route + `Ufone.internet` + CELLULAR CONNECTED; then
  restored `mobile_data=0`. Airplane toggle does not break registration.
- **First hot-insert boot quirk:** immediately after inserting both SIMs while
  running, phones stayed `POWER_OFF`, modem `AT+CFUN?=4`, RIL "all radio is
  off", `SET_RADIO_CAPABILITY` looped (`RtcCapa ... radioLock: 1`); AT+CFUN=1
  gave +CME ERROR:0. First reboot left Phone1 briefly up then POWER_OFF;
  second clean reboot brought both up and stable since. No kernel/prop fix
  needed; if swapping SIMs, normal reboot and verify both phones. Temporary
  atcid prop/file/scripts cleaned (`persist.vendor.service.atci.autostart=0`).
- **Still untested:** real calls, SMS send/receive, VoLTE/IMS (no IMS
  registration, `is_vonr_enabled_*=false`); default voice SIM unset.
  `CONFIG_MTK_MD1_SUPPORT=12` vs stock 9 still differs.
- **Checkpoint created:** `backup/checkpoint-pixelos16-2-v113-20261231/`
  (full raw boot-chain/NV partitions + sparse super/userdata + metadata +
  MANIFEST; restore with `tools/restore-checkpoint.sh <dir>`; private/local,
  never publish). PixelOS 16.2 Android 16 QSSI (`BP4A.251205.006`, SDK 36),
  kernel v113 (#122), Magisk 31.1, density 272, all modules/apps/settings.
  Details in `docs/checkpoint.md`; workspace inventory updated.
- **Sources published in repo:** 4.19 kernel changes as verified 9-patch series
  `patches/downstream-4.19/` (base LineageOS `lineage-24.0` commit
  `9aa3fdfd82e9`, tree identical to `df0021441345` after `git am`), exact config
  `configs/ke7-4.19-clang.config` (`sha256 eb526cb6…`), guide
  `docs/ke7-4.19-source.md`, tools `tools/pack-boot-4.19.py`. Patches for
  mainline 6.18 + U-Boot already in `patches/linux/`/`patches/u-boot/`.
- **Docs updated:** journal §3.20 + §5 checklist, `docs/ke7-vsim.md` (resolved
  via `ke7_novsim`, don't use `dsds`), `docs/sources.md`, `docs/index.md`,
  `patches/README.md`, `docs/checkpoint.md`, `docs/workspace.md`.

## 24.17 Final cleanup + fresh checkpoint (2026-12-31 evening)

- **Spontaneous reboot fix verified:** s2idle forced via
  `/data/adb/service.d/98-ke7-s2idle.sh` (stays stable; deep-suspend rt9471
  MIVR IRQ storm root cause documented in `docs/ke7-spontaneous-reboots.md`).
- **Post-reboot fixes installed & verified on clean v113 boot:**
  `98-ke7-no-pnpmgr.sh` (optimized: wait boot_completed+3s, stop pnpmgr,
  confirm ~10s, exit — no permanent 5 s poll), Chrome on Doze whitelist,
  `96-ke7-icon-shape-fix.sh` (fixed `sys.user.0.ce_available` check: value is
  `"1"`, not `"true"`; toggles Pixel Launcher shape via its
  `grid_control` provider; verified 18:14:10 `circle -> square -> circle`,
  screenshot circular icons).
- **Tap-to-wake (DT2W) dropped:** real active driver is
  `NT36xxx_HOSTDL_SPI/nt36xxx.c` (not `NT36672`). v114–v116 tests: host cmd
  0x13 reaches chip (ack 0x00) but no touch IRQ/gesture packet on double-tap;
  chip stops answering SPI while in gesture mode; stock 4.14 NVT driver had
  no gesture symbols. All changes reverted; clean v113 boot image flashed
  (`boot-4.19-clang-v113-dualflash.img`), no `95-ke7-dt2w.sh`.
- **Bluetooth boost dropped:** WMT_SOC.cfg `bt_tssi_target` 3776→4200 test
  showed no change (btmgmt TX power still 8/8, RSSI -10/-11 dBm); module
  removed, stock WMT_SOC.cfg restored (`3776`). RF calibration missing
  (nvram/nvdata zeroed) remains the likely limit.
- **Fresh checkpoint:** `backup/checkpoint-pixelos16-2-v113-final-20261231/`
  created from clean v113 boot with all fixes; old
  `backup/checkpoint-pixelos16-2-v113-20261231/` deleted after verification.
  Restore scripts default to the new path; docs updated.
