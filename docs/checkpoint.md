# Working Android/GSI checkpoint — backup & restore

A full snapshot of the known-good DerpFest 14 GSI state (Magisk 31.1 + UI
smoothness fix + Wi-Fi NVRAM fix + stronger vibration DTBO + opaque notification/QS
shade + current user settings/apps) is kept on the external drive:

```
backup/checkpoint-gsi-derpfest14-smooth-20261228/
```

This directory is **not** in git (ignored); only the tools and this guide are.

## What is in the checkpoint

| Path | Contents |
|---|---|
| `raw/*.img` | raw images of all small partitions: `boot`, `recovery`, `dtbo`, `vbmeta`, `vbmeta_system`, `vbmeta_vendor`, `lk`, `lk2`, `misc`, `metadata`, `cache`, `boot_para`, `para`, `proinfo`, `seccfg`, `nvram`, `nvdata`, `nvcfg`, `persist`, `protect1`, `protect2`, `md1img`, `md_udc`, `otp`, `frp`, `logo`, `expdb`, `flashinfo`, `gz1/2`, `scp1/2`, `sspm_1/2`, `spmfw`, `tee1/2`, `tkv`, `tranfs`, `esp`, `mmcblk0boot0/1` |
| `chunks/super.chunks.gz` | `super` partition (system GSI + stock vendor) as custom sparse chunks, compressed with device gzip |
| `chunks/userdata.chunks.gz` | `userdata` partition (apps, settings, Magisk modules, `/data/vendor/macwifi`) as sparse chunks |
| `gpt/gpt_primary.img`, `gpt_backup.img` | GPT header/table copies |
| `meta/` | getprop, packages, global/secure/system settings, Magisk module state, crash log tail, partition table/mounts, chunk stats (`*.chunks.info.txt`, per-chunk CRC32 verified), device partition SHA-256 |
| `MANIFEST.sha256` | SHA-256 of every file in the checkpoint |
| `RESTORE.md` | copy of this guide |
| `tools/` | copy of `ke7_sparse_tool.arm64`, source, `ke7_checkpoint_chunks.py`, `ke7-vibrate-boost.py` |

Measured size and chunk statistics (2026-12-28):

```
Total directory: 9.5 GiB (raw/ 1.8 GiB, chunks/ 7.7 GiB)
- chunks/super.chunks.gz: 2,676,958,505 bytes compressed
  total=5242880000 chunks=4917 nonzero_bytes=5155848192 nonzero_MiB=4917.0 crc_ok=True
- chunks/userdata.chunks.gz: 5,517,520,577 bytes compressed (refreshed 13:44:36)
  total=55395188736 chunks=7684 nonzero_bytes=8057257984 nonzero_MiB=7684.0 crc_ok=True
- MANIFEST.sha256: regenerated after the final userdata/dtbo/metadata updates; `sha256sum -c` OK
```

Chunk stream format (after gzip): repeated records
`u64 offset, u32 length, u32 crc32, data[length]`; `length=0` terminates with
`offset=total size`. All-zero 1 MiB chunks are omitted (record offsets can jump).
`ke7_checkpoint_chunks.py` converts a chunk stream into a standard Android sparse
image (`*.simg`, DONT_CARE holes) that `fastboot`/fastbootd expands.

## Restore the exact state

Prerequisites: Linux host with `adb`, `fastboot`, `python3`, the external drive
mounted at the same path, and ~20 GB free on the drive holding the checkpoint
(`super.simg` ≈ 5.2 GB, `userdata.simg` ≈ 8 GB). Phone can be booted into Android,
in LK fastboot, or in fastbootd — the script navigates between them. If the phone
cannot reach fastboot at all, see the BROM/DA fallback below.

```bash
cd /run/media/mk/Backup/Documents/tecno_ke7_linux_port
./tools/restore-checkpoint.sh
# or: ./tools/restore-checkpoint.sh backup/checkpoint-gsi-derpfest14-smooth-20261228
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
5. Reboots, waits for `sys.boot_completed=1`, and checks build, `printk=1 4 1 7`,
   `macwifi`/`wlan0` MAC, `gsm.sim.state`, DT2W, `qs_transparency`, PMIC vibrator
   voltage (`Reg[0x1e44]=0xd00`), SystemUI running, active modem count = 3.

### Restore validation status (2026-12-28)

Tested on device:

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
- `restore-checkpoint.sh` syntax checked; the end-to-end `super` + `userdata`
  fastbootd flash has **not** been executed yet (fastboot 37 splits sparse images
  automatically and the same path was used by the earlier stock-super restore
  plan). `tools/brom-restore-checkpoint.py` is only `py_compile`-checked, **not**
  run on a device.

Notes:
- `userdata.img` is ~55 GB raw, but only non-zero chunks are stored/flashed.
  Holes in the restored filesystem/partition are left untouched (free blocks
  contain old bytes; filesystem metadata marks them free). To be extra clean,
  erase `userdata`/`super` in fastbootd before flashing, or run `fastboot -w`
  only if you do not need the saved data.
- The `userdata` snapshot was taken live on the running phone (`sync` first;
  apps were not force-stopped), so it is crash-consistent for F2FS. It was
  refreshed after the vibration/opaque-shade changes.
- The restore set does not write `lk`/`lk2`/`preloader`/NV partitions by default
  (their raw copies exist in `raw/` for emergency use).
- If the phone cannot boot far enough to reach fastbootd, use LK fastboot or the
  BROM/DA fallback below.

### BROM/DA fallback (Phone shows `0e8d:0003` / cannot boot fastbootd)

Use mtkclient's venv and our sparse-aware offline restore:

```bash
./mtk-venv/bin/python tools/brom-restore-checkpoint.py \
  backup/checkpoint-gsi-derpfest14-smooth-20261228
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

## Boot-chain sanity values (current state)

- Android: DerpFest 14 QPR1 GSI (`UQ1A.240205.004`, Android 14), stock vendor
  `TECNO/KE7-GL/TECNO-KE7:10/QP1A.190711.020/220729V398`, kernel `4.14.141+`.
- Root: Magisk `31.1:MAGISK:R`.
- Modules: `ke7_smooth_fix` (`/proc/sys/kernel/printk` → `1 4 1 7`),
  `ke7_wifi_mac` + `/data/vendor/macwifi` → `02:4b:65:37:00:01`.
- DT2W: `persist.sys.phh.transsion.dt2w=2`.
- Vibration boost: patched `dtbo` in `raw/dtbo.img`
  (`sha256 89a3c1c3...`; stock `3e84168c...`): `vib_timer=45 ms`, `vib_vol=3.3 V`;
  PMIC `Reg[0x1e44]=0xd00`. Details: `docs/ke7-vibration-strength.md`.
- Notification/QS shade: `settings get system qs_transparency` = `100` (opaque).
- Modems: 3 logical slots (2 physical absent, slot 2 = China Unicom vSIM).
- `boot` = Magisk-patched stock 4.14 kernel (sha256
  `57d9aae6...`, in `meta/device_partition_sha256.txt` and MANIFEST).
- Checkpoint archive size ≈ 9.5 GiB on the external drive.
