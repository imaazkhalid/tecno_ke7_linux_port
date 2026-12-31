# Working Android checkpoints — backup & restore

Two verified checkpoints are kept on the external drive (gitignored; **never
publish** — they contain device-unique telephony data, saved accounts/keys and
possibly Wi-Fi credentials):

| Checkpoint | State | Path |
|---|---|---|
| **Current** (2026-12-31) | **PixelOS 16.2 (Android 16 QSSI, SDK 36) + 4.19.325 v113 kernel + Magisk 31.1 + two physical SIMs working** | `backup/checkpoint-pixelos16-2-v113-final-20261231/` |
| Older (2026-12-28) | DerpFest 14 QPR1 GSI on stock 4.14 kernel + Magisk 31.1 + smooth/Wi-Fi/vibration fixes | `backup/checkpoint-gsi-derpfest14-smooth-20261228/` |

`tools/restore-checkpoint.sh` now defaults to the current PixelOS 16.2 v113
checkpoint; pass the older directory explicitly to restore DerpFest 14.

## What is in each checkpoint

| Path | Contents |
|---|---|
| `raw/*.img` | raw images of all small partitions: `boot`, `recovery`, `dtbo`, `vbmeta`, `vbmeta_system`, `vbmeta_vendor`, `lk`, `lk2`, `misc`, `metadata`, `cache`, `boot_para`, `para`, `proinfo`, `seccfg`, `nvram`, `nvdata`, `nvcfg`, `persist`, `protect1`, `protect2`, `md1img`, `md_udc`, `otp`, `frp`, `logo`, `expdb`, `flashinfo`, `gz1/2`, `scp1/2`, `sspm_1/2`, `spmfw`, `tee1/2`, `tkv`, `tranfs`, `esp`, `mmcblk0boot0/1` |
| `chunks/super.chunks.gz` | `super` partition (system GSI + stock vendor) as custom sparse chunks, compressed with device gzip |
| `chunks/userdata.chunks.gz` | `userdata` partition (apps, settings, Magisk modules, `/data/vendor/macwifi`) as sparse chunks |
| `gpt/gpt_primary.img`, `gpt_backup.img` | GPT header/table copies |
| `meta/` | getprop, packages, global/secure/system settings, Magisk module state, crash log tail, partition table/mounts, chunk stats (`*.chunks.info.txt`, per-chunk CRC32 verified), device partition SHA-256 |
| `MANIFEST.sha256` | SHA-256 of every file in the checkpoint |
| `RESTORE.md` | copy of this guide (from backup time) |
| `tools/` | copy of `ke7_sparse_tool.arm64`, source, `ke7_checkpoint_chunks.py`, `ke7-vibrate-boost.py` |

Chunk stream format (after gzip): repeated records
`u64 offset, u32 length, u32 crc32, data[length]`; `length=0` terminates with
`offset=total size`. All-zero 1 MiB chunks are omitted (record offsets can jump).
`ke7_checkpoint_chunks.py` converts a chunk stream into a standard Android sparse
image (`*.simg`, DONT_CARE holes) that `fastboot`/fastbootd expands.

## Current checkpoint — PixelOS 16.2 + v113 final (2026-12-31)

Path: `backup/checkpoint-pixelos16-2-v113-final-20261231/` (built 19:06:46,
from a clean v113 boot after all 2026-12-31 fixes; replaces and supersedes the
deleted morning checkpoint `checkpoint-pixelos16-2-v113-20261231/`).

Contains the working phone state used daily:

- **Post-reboot fixes included:** s2idle forced (`98-ke7-s2idle.sh`), PM debug
  (`97-ke7-pmdebug.sh`), pnpmgr watcher (`98-ke7-no-pnpmgr.sh`, optimized
  short-lived version), Chrome on Doze whitelist, icon-shape fixer
  (`96-ke7-icon-shape-fix.sh`, `sys.user.0.ce_available` check fixed), etc.
  DT2W and BT boost experiments were reverted (clean v113 image, stock
  `WMT_SOC.cfg`).
- **Android:** PixelOS 16.2 GSI, Android 16 QPR2, build `BP4A.251205.006`
  (SDK 36, security patch 2026-06-01), Google apps installed.
- **Kernel:** 4.19.325 downstream v113 (`#122`,
  `4.19.325-cip136-st20-gf32a64add4ca-dirty`, source commit `df0021441`;
  see [ke7-4.19-source.md](ke7-4.19-source.md)), boot image
  `boot-4.19-clang-v113-dualflash.img` (payload 9,947,693 B < 10 MB).
- **Root:** Magisk 31.1 (`/debug_ramdisk/su`), modules active:
  `ke7_419_conn`, `ke7_419_fg`, `ke7_camera` (with `imgsensor.ko`),
  `ke7_smooth_fix` (printk + SF backpressure/blur off + GED KPI),
  `ke7_wifi_mac`, `ke7_bootanim`, `ke7_novsim` (vSIM disabled),
  `ke7_cutout`, `ke7_sysui`, YouTube / YouTube Music Morphe modules;
  `ke7_419_logd` disabled.
- **Display:** density **272**, left-only cutout/SystemUI RRO, animation scales
  as set in the saved settings DB (0.5×); smoothness/touch GPU boost active.
- **Flashlight/camera:** dual-channel OCP81375 driver (rear/front independent
  + both); KE7 Torch app (`org.ke7.torch`) installed; cameras Aperture + Google
  apps; `imgsensor.ko` loaded.
- **Cellular:** physical Ufone SIM in slot 0 and Zong SIM in slot 1, both
  `IN_SERVICE` LTE; vendor China Unicom vSIM disabled (`ke7_novsim`, 3-modem
  `tsts` layout); stale inactive subscription id=1 remains harmless.
  `mobile_data=0` (data toggle left off as found); default data/SMS sub = 3.
- **Local-only / private:** SIM subscription DB (ICCID/IMSI), accounts, saved
  Wi-Fi networks/keys, app data, device-specific calibration/NV partitions.
  **Never commit or upload any checkpoint file.**

Measured size and chunk statistics (2026-12-31 evening):

```
Total directory: 23 GB (raw/ 1.8 GiB, chunks/ 21 GiB)
- chunks/super.chunks.gz: 2,761,063,653 bytes compressed (18:21)
  total=5242880000 chunks=4871 nonzero_bytes=5107613696 nonzero_MiB=4871.0 crc_ok=True
- chunks/userdata.chunks.gz: 19,286,944,070 bytes compressed (18:58)
  total=55395188736 chunks=20864 nonzero_bytes=21877489664 nonzero_MiB=20864.0 crc_ok=True
- MANIFEST.sha256: 68 entries (69 files including MANIFEST), `sha256sum -c` OK
```

Note: userdata has 20864 non-zero 1 MiB chunks (20.4 GiB raw) because F2FS
free blocks contain non-zero stale data; `ke7_sparse_tool` skips only all-zero
chunks.

## Older checkpoint — DerpFest 14 GSI (2026-12-28)

Path: `backup/checkpoint-gsi-derpfest14-smooth-20261228/` (9.5 GiB).

Known-good Android 14 QPR1 GSI (`UQ1A.240205.004`) on stock 4.14.141+ kernel
with Magisk 31.1, `ke7_smooth_fix` (printk), `ke7_wifi_mac`, stronger vibration
DTBO, opaque QS shade, DT2W, and China Unicom vSIM present on slot 2 (before
`ke7_novsim` existed). Useful rollback for stock-kernel/GSI experiments.

Measured statistics (2026-12-28):

```
Total directory: 9.5 GiB (raw/ 1.8 GiB, chunks/ 7.7 GiB)
- chunks/super.chunks.gz: 2,676,958,505 bytes compressed
  total=5242880000 chunks=4917 nonzero_bytes=5155848192 nonzero_MiB=4917.0 crc_ok=True
- chunks/userdata.chunks.gz: 5,517,520,577 bytes compressed
  total=55395188736 chunks=7684 nonzero_bytes=8057257984 nonzero_MiB=7684.0 crc_ok=True
- MANIFEST.sha256: 68 files, `sha256sum -c` OK
```

## Restore the exact state

Prerequisites: Linux host with `adb`, `fastboot`, `python3`, the external drive
mounted at the same path, and ~20 GB free on the drive holding the checkpoint
(`super.simg` ≈ 5.2 GB, `userdata.simg` ≈ 8 GB). Phone can be booted into Android,
in LK fastboot, or in fastbootd — the script navigates between them. If the phone
cannot reach fastboot at all, see the BROM/DA fallback below.

```bash
cd /run/media/mk/Backup/Documents/tecno_ke7_linux_port
./tools/restore-checkpoint.sh
# current checkpoint = backup/checkpoint-pixelos16-2-v113-final-20261231
# older DerpFest 14:
./tools/restore-checkpoint.sh backup/checkpoint-gsi-derpfest14-smooth-20261228
```

The script:

1. Verifies `MANIFEST.sha256`.
2. Builds `restore-tmp/super.simg` and `restore-tmp/userdata.simg` from the
   chunk streams (streaming gzip + per-chunk CRC check).
3. Puts the phone in **LK fastboot** (`is-userspace: no`) and flashes the small
   boot-chain partitions there: `boot`, `dtbo`, `recovery`, `vbmeta`,
   `vbmeta_system`, `vbmeta_vendor`, `misc`, `metadata`.
4. Reboots to **fastbootd** (`fastboot reboot fastboot`, `is-userspace: yes`) and
   flashes `super.simg` then `userdata.simg` (fastboot splits sparse images to the
   256 MB `max-download-size`).
5. Reboots, waits for `sys.boot_completed=1`, and prints build/kernel, density,
   `printk`, `macwifi`/`wlan0` MAC, SIM state/operators, phone type, DT2W, QS
   transparency, PMIC vibrator voltage, SystemUI running, active modem count.

### Restore validation status (2026-12-31)

Tested previously on device:

- Chunk-stream dump/restore roundtrip of `ke7_sparse_tool` on `dtbo`/`boot`
  matched CRC32 and SHA-256; `ke7_checkpoint_chunks.py` roundtrip matched
  `boot_magisk31.img`.
- LK fastboot flashing of raw `dtbo`, `recovery`, `vbmeta`, `vbmeta_system`,
  `vbmeta_vendor`, `misc`, `metadata` succeeded (phone rebooted normally).
- fastbootd sparse `boot` flash succeeded and booted; **fastbootd cannot open
  `dtbo`, `recovery`, `vbmeta*`, `lk*`, `cache`** (`Could not open partition`).
  That is why small boot-chain partitions are flashed in LK fastboot instead.
- fastbootd reports `partition-size` for `boot`, `super`, `userdata`, `metadata`,
  `misc`; `fastboot flash boot` with an Android sparse image was verified.
- New checkpoint (PixelOS 16.2 v113): raw partitions dumped, `super` and
  `userdata` chunk streams verified with per-chunk CRC32, `MANIFEST.sha256`
  verified. A full `restore-checkpoint.sh` end-to-end flash of `super` +
  `userdata` has **not** been executed yet on this new checkpoint; the same
  restore path was only partially tested before (see above). Verify carefully
  before relying on it; the old DerpFest checkpoint remains a tested fallback.
- `tools/brom-restore-checkpoint.py` is only `py_compile`-checked, **not** run
  on a device.

Notes:
- `userdata.img` is ~55 GB raw, but only non-zero chunks are stored/flashed.
  Holes in the restored filesystem/partition are left untouched (free blocks
  contain old bytes; filesystem metadata marks them free). To be extra clean,
  erase `userdata`/`super` in fastbootd before flashing, or run `fastboot -w`
  only if you do not need the saved data.
- The `userdata` snapshot was taken live on the running phone (`sync` first;
  apps were not force-stopped), so it is crash-consistent for F2FS.
- The restore set does not write `lk`/`lk2`/`preloader`/NV partitions by default
  (their raw copies exist in `raw/` for emergency use). Restoring the current
  checkpoint does not overwrite `lk`/`lk2`; it assumes the already-patched
  LK (orange-warning strings blanked, `tools/patch-lk-orange.py`) is on the
  phone. The checkpoint's `raw/lk.img` / `raw/lk2.img` contain that patched LK
  if you need to reapply it manually.
- If the phone cannot boot far enough to reach fastbootd, use LK fastboot or the
  BROM/DA fallback below.

### BROM/DA fallback (Phone shows `0e8d:0003` / cannot boot fastbootd)

Use mtkclient's venv and our sparse-aware offline restore:

```bash
./mtk-venv/bin/python tools/brom-restore-checkpoint.py \
  backup/checkpoint-pixelos16-2-v113-final-20261231
./tools/brom-reboot-normal.sh
```

This connects in BROM/DA, writes the default small boot-chain partitions
(`boot`, `dtbo`, `recovery`, `vbmeta`, `vbmeta_system`, `vbmeta_vendor`, `misc`,
`metadata`, `cache`), then streams `super` and `userdata` chunks directly over DA
(skips zero chunks). `--skip-userdata` is available; `--all-raw` also writes every
`raw/*.img` (including NV/persist/lk — only for an emergency on the same device).
**Status: script is `py_compile`-checked only; not yet executed on a device.**
If the phone is powered off/hung and the BROM listener must catch it, follow the
usual workflow in MEMORY.md §3.5: arm a polling BROM listener first, then press
Power briefly.

## Boot-chain sanity values (current v113 checkpoint)

- Android: PixelOS 16.2 QSSI, Android 16 QPR2, `BP4A.251205.006`, SDK 36,
  security patch 2026-06-01.
- Kernel: `4.19.325-cip136-st20-gf32a64add4ca-dirty #122`, source commit
  `df0021441`, boot payload 9,947,693 B (< 10,000,000 B LK limit).
- Root: Magisk `31.1`, modules list as above; `ke7_419_logd` disabled.
- Density: 272; cutout/SystemUI RRO left-only.
- SIMs: `LOADED,LOADED,ABSENT`; operators UFONE (slot 0) + Zong (slot 1);
  both `IN_SERVICE` LTE; `persist.radio.multisim.config=tsts`;
  `ro.vendor.mtk_external_sim_support=0` / `only_slots=0` /
  `persist_vsim_disabled=1` via `ke7_novsim`.
- `printk`: `1 4 1 7`; `debug.sf.enable_gl_backpressure=0` /
  `debug.sf.enable_hwc_backpressure=0`; `persist.sys.phh.mtk_ged_kpi=1`;
  `persist.sysui.disableBlur=1`; `persist.sys.phh.enable_sf_*_backpressure=0`.
- Flashlight: OCP81375 dual-channel, logical devices rear(ch0)/front(ch1),
  registered `flashlights-ocp81375 0 0 0` and `1 0 0`.
- Post-boot sanity: `mem_sleep=[s2idle]`, `console_suspend=N`, pnpmgr stopped,
  Chrome Doze-whitelisted (`user,com.android.chrome,10187`), `/sys/touchpanel/double_tap=0`,
  `WMT_SOC.cfg` stock (`bt_tssi_target=3776`).
- Checkpoint archive size: see measured stats above (23 GB).
