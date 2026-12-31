# Workspace map — one folder for all KE7 work

**Root (canonical):** `/run/media/mk/Backup/Documents/tecno_ke7_linux_port`

Everything related to the Tecno Spark 6 (KE7 / MT6768) is kept here, in one of two
layers:

- **Published (git-tracked, clean text):** docs, tools, patches, configs, DTS,
  hardware inventories, CCCI port source. Remote:
  `https://github.com/imaazkhalid/tecno_ke7_linux_port`
- **Local-only (gitignored):** firmware, ROM/GSI images, device backups, extracted
  vendor trees, build trees, separate reference repos, toolchains, venvs and
  device-unique JSON state. Never publish these; several contain personal/device
  identifiers or copyright material.

Current phone state (2026-12-31): **PixelOS 16.2** (Android 16 QSSI, SDK 36) on
**4.19.325 v113** kernel with Magisk 31.1 and two working physical SIMs (Ufone
slot 0, Zong slot 1) — checkpoint
`backup/checkpoint-pixelos16-2-v113-final-20261231/`. The older Android 14 DerpFest
checkpoint remains at `backup/checkpoint-gsi-derpfest14-smooth-20261228/`. The
mainline Arch/Phosh port is archived, not currently flashed. See `MEMORY.md`
§1-21 and `docs/checkpoint.md`.

---

## 1. Top-level directory map

### Published / tracked

| Path | Contents |
|---|---|
| `README.md`, `MEMORY.md` | Project overview + current operational state (read `MEMORY.md` first) |
| `docs/` | Curated guides; see `docs/index.md` (new: `docs/options-newer-android.md`, `docs/workspace.md`) |
| `docs/reference/` | Raw logs, legacy guides, `opencode-instructions.md` (canonical harness instruction sheet; `/home/mk/.config/opencode/instructions/tecno-ke7.md` is now a symlink to it) |
| `patches/linux/` | Complete 11-patch raw series for the mainline 6.18 fork (base `mt6768-mainline/linux` `c75a6bdd2`); validated `git apply` clean against base |
| `patches/u-boot/` | Complete 5-patch raw series for `mt6768-mainline/u-boot` base `0f587c97b`; validated vs base |
| `patches/downstream-4.19/` | Complete 9-patch series for the Android 4.19.325 kernel (LineageOS `lineage-24.0` base `9aa3fdfd82e9`); `git am` verified tree-identical to `df0021441345`; guide `docs/ke7-4.19-source.md` |
| `patches/README.md` | Base commits, apply/build commands, verification notes |
| `configs/` | `linux-6.18-ke7.config`, `ke7_defconfig`, `u-boot-ke7.config` (mainline, synced 2026-12-29); **`ke7-4.19-clang.config`** (exact live Android 4.19 v113 build config, 2026-12-31) |
| `dts/` | Stock decompiled DT (`vendor-stock.dts`, `ke7_mt6768.dts`, `ke7_dtbo.dts`), mainline board DTS synced from live tree (`mainline-mt6768-tecno-ke7.dts`), small fragments |
| `hardware/` | GPT table and clean hardware dumps |
| `cellular-port/` | CCCI/CLDMA mainline 6.18 port (source tracked; ignored build `.o/.ko` leftovers remain) |
| `tools/` | Scripts/helpers (checkpoint, GSI flash, BROM/META, hardware extraction, web/VM tooling, `magisk/` modules/zips). `tools/clang-r416183b/` and pycache are ignored local toolchain/artifacts |
| `roms/README.md`, `roms/screenshots/`, `roms/*.sha256/log` | GSI documentation and screenshots; images themselves are ignored |

### Local-only / ignored at top level

| Path | Size | What it is / rules |
|---|---:|---|
| `backup/` | ~51 GB after 2026-12-31 final checkpoint | All restore sets (hardlink-deduped 2026-12-29). **Do not move hard-coded directory names** (see §3); restore scripts now default to `checkpoint-pixelos16-2-v113-final-20261231` |
| `roms/` (images) | ~10.3 GB | Local GSI images: DerpFest 14 `.img.xz`, PixelOS 17.0 A17 QPR2 (+GApps), PixelOS 16.2 A16 QPR2 fallback — all SHA-256 verified, with decompressed PixelOS `.img` present for offline flashing; Magisk `v31.1` APK, logs/screenshots |
| `firmware/` | ~14 GB | `stock/` = unpacked V060 package + helpers; `stock_retail/` = full verified V478 factory set including factory zip, sparse `super.img` and `super.raw` (MD5 `70d553eb...`), `bin/` 15/15 manifest checked; `ota/` = V472→V478 OTA; `device_gpt_before_retail.txt` |
| `flash_images/` | ~1.1 GB | Boot images: `boot_magisk31.img` (matching current phone), stock pieces, 4.19 v1-v46 iterations (referenced by docs/MEMORY), U-Boot test images |
| `hardware-dump/` | ~1.0 GB | Hardware collection, `vendor-v060-extracted-20261228/` (moved from `/run/media/mk/Backup/tmp-old-vendor`: V060 `vendor.img`, root tree, HWC/gralloc libs) |
| `ke7_dump/` | ~2.7 GB | Transsion MT6768 device dump repo — **fixed 2026-12-29:** full HEAD checkout (6,196 files), clean status; local LFS smudge filters disabled because `git-lfs` is not installed |
| `vendor/` | ~278 MB | `TK_MD_BASIC_MOLY...` modem source (own git repo) |
| `firmware_parts/`, `KE7-H693HJKM-Q-GL/`, `unpacked_twrp/` | ~46/25/25 MB | Hovatek pieces, TWRP/vbmeta archive, unpacked TWRP |
| `linux/` | ~2.9 GB | Mainline 6.18 fork working tree (`6.18`, ahead of `origin/6.18` by 10 commits + working changes captured in `patches/linux/0011`) |
| `out-4.19/`, `out-4.19-clang/` | ~3.3 + 2.6 GB | 4.19.325 build outputs and logs; `out-4.19-clang/.config` copied to `configs/ke7-4.19-clang.config` |
| `downstream-src/` | ~1.8 GB | LineageOS `lineage-24.0` MT6768 kernel source, `ahead 9`, clean; backing tree for the currently flashed 4.19 kernel; changes published in `patches/downstream-4.19/` |
| `u-boot/` | ~463 MB | U-Boot fork working tree (`master`, ahead 4 commits + working changes captured in `patches/u-boot/0005`) |
| `wifi-port/` | ~140 MB | Out-of-tree MT6631/CONNSYS gen4m port, not published (unstable) |
| `mtkclient/` | ~99 MB | Local mtkclient clone with KE7 patches (`tools/mtkclient-patches/`), dirty working tree; own `.git` |
| `mt6768-mainline-notes/` | ~1.2 MB | Reference repo `hataketsu/mt6768-mainline-notes` (Redmi 9 mainline notes); own `.git` |
| `arch_config/`, `platform-tools/`, `platform-tools-latest-linux.zip` | | Arch/SSH configs, ADB/fastboot tools |
| `mtk-venv/`, `venv/` | 727/51 MB | Python tool envs; shebangs/pth/config fixed for the external-drive path on 2026-12-29 |
| `tools/clang-r416183b/` | ~1.4 GB | Local clang toolchain (ignored) |
| Root loose files | | `ArchLinuxARM-aarch64-latest.tar.gz` (Arch rootfs tarball, referenced by docs/reproduce), 10 × 32 MB U-Boot `*.img` variants (referenced by docs/scripts; exact duplicates `u-boot-raw-dtb`/`u-boot-sd-short` are hardlinks now), `kernel_uncompressed`, `kallsyms.txt`, `kernel_config.*`, `hwparam.json` + `.state` (**device-unique, never publish**), `__pycache__/` |

---

## 2. Sub-repositories (all nested inside the project folder)

| Path | Remote | Branch / status | Notes |
|---|---|---|---|
| `linux/` | `github.com/mt6768-mainline/linux` | `6.18`, ahead 10, dirty (panel/touch/poweroff) | Base `c75a6bdd2`; local head `ffb1c4fa8`; full diff is `patches/linux/0011` |
| `u-boot/` | `github.com/mt6768-mainline/u-boot` | `master`, ahead 4, dirty (board config/bootcmd) | Base `0f587c97b`; local head `35c51953b`; diff is `patches/u-boot/0005` |
| `downstream-src/` | `github.com/LineageOS/android_kernel_xiaomi_mt6768` | `lineage-24.0`, ahead 9, clean | Active 4.19.325 Android kernel; published as `patches/downstream-4.19/`; build products in `out-4.19*` |
| `mtkclient/` | `github.com/bkerler/mtkclient` | `main`, dirty (KE7 BROM handshake patch etc.) | Changes summarized in `tools/mtkclient-patches/ke7-mtkclient-local.patch` |
| `mt6768-mainline-notes/` | `github.com/hataketsu/mt6768-mainline-notes` | `master`, dirty (script tweak) | Reference only; upstream notes for same-family Redmi 9 |
| `ke7_dump/` | `github.com/transsion-mt6768-devs/tecno_tecno-ke7_dump` | `main` (shallow), **clean** (fixed 2026-12-29) | Full checkout restored (6,196 files); `filter.lfs.*` disabled locally because git-lfs is unavailable |
| `vendor/TK_MD_BASIC_MOLY.../` | `github.com/junkyard-2327/TK_MD_BASIC_MOLY...` | `master`, clean | Modem source reference |
| `wifi-port/`, `cellular-port/`, `out-4.19*/`, `tools/clang-r416183b/` | n/a | no own `.git` | `cellular-port` source tracked by main repo; others local-only |

---

## 3. Backup inventory (`backup/`, ~51 GB)

| Backup | Size | What it is / restore path |
|---|---:|---|
| `checkpoint-pixelos16-2-v113-final-20261231/` | 23 GB | **Canonical current working state** (PixelOS 16.2 Android 16 + 4.19.325 v113 + Magisk 31.1 + dual physical SIMs + all modules/apps/settings + s2idle/pnpmgr/Chrome/icon-shape fixes, clean v113). `MANIFEST.sha256` (68 entries / 69 files incl. manifest) verified; super 4871 chunks / userdata 20864 chunks CRC-verified; default for `tools/restore-checkpoint.sh` and `tools/brom-restore-checkpoint.py` (BROM script not device-tested). Replaced and deleted the morning `checkpoint-pixelos16-2-v113-20261231/`. **Private: contains personal/SIM data — never publish** |
| `checkpoint-gsi-derpfest14-smooth-20261228/` | 9.5 GB | Previous working state (Android 14 DerpFest 14 GSI on stock 4.14 + Magisk + smooth/Wi-Fi/vibration/opaque-shade fixes). `MANIFEST.sha256` (68 files) verified; restore explicitly via `tools/restore-checkpoint.sh backup/checkpoint-gsi-derpfest14-smooth-20261228`; `RESTORE.md` |
| `android-all-20261031-1945/` | 1.8 GB | Full readable partition dump from 2026-10-31 (includes cache/esp, NV/calibration, vendor, boot0/1, GPT); README + manifest inside |
| `android-full-20261031-132104/` | 14 GB | `super.img.zst` and `userdata.img.zst` stock Android 10 reference (decompressed super md5 `3ae24dec…` ≠ factory V478 `70d553eb…`; verify before using as factory stock) |
| `arch_state_20261025/` | 3.6 GB | Mainline Linux/Arch port snapshot: raw partitions p1-p36/p40/p41/p42, boot0/1, GPT, `rootfs.tar.zst` (2.4 GB, Arch+Phosh), `esp.tar.zst`; restore helper `tools/restore_arch.sh` |
| `pre-gsi-20261227-.../` | 356 MB | Pre-GSI snapshot before flashing DerpFest |
| `known-good-rooted-20261031-124522/` | 356 MB | Stock rooted boot set (boot/recovery/vbmeta×3/misc/seccfg/boot_para/proinfo/NV) |
| `backup/*.bin` loose files | | Old small-partition dumps; duplicates across snapshots hardlinked (contents/manifests unchanged) |
| `backup/legacy/` | small | Archived stale `.ai` rules and dead META desktop shortcuts (moved here 2026-12-29) |

Restore scripts default to `checkpoint-pixelos16-2-v113-final-20261231`; the older
`checkpoint-gsi-derpfest14-smooth-20261228` and `arch_state_20261025` names must
be kept (checkpoints are hard-coded fallbacks/references). Do not commit
`backup/` to git.

---

## 4. Consolidation performed on 2026-12-29

1. **Moved in from outside the project folder (single location now):**
   - `/run/media/mk/Backup/stock_fw/V472-to-V478_OTA.zip` → `firmware/ota/V472-to-V478_OTA.zip` (sha256 `29bbbafa…`; only copy; MEMORY updated)
   - `/run/media/mk/Backup/tmp-old-vendor/` → `hardware-dump/vendor-v060-extracted-20261228/` (V060 vendor.img/root/HWC libs; local-only note inside)
   - `/home/mk/.config/opencode/instructions/tecno-ke7.md` → canonical `docs/reference/opencode-instructions.md`; original path is now a symlink to it
   - `/home/mk/hwparam.json` (byte-identical duplicate of `backup/hwparam.json` / `mtkclient/hwparam.json`) removed; the unique root `hwparam.json` (with `otp`) stays here
   - dead `~/Desktop/Modem META …` shortcuts → `backup/legacy/desktop-shortcuts/` (referenced deleted `.wine-meta`)
   - stale `.ai/AGENTS.md`/`GEMINI.md` (old rules with removed `/home/mk/Documents/...` paths) → `backup/legacy/ai-20261031/`
2. **Synced source-of-truth copies into the repo:**
   - `dts/mainline-mt6768-tecno-ke7.dts` now matches `linux/arch/.../mt6768-tecno-ke7.dts` (`2e459881…`)
   - `configs/linux-6.18-ke7.config` matches `linux/.config` (`09b9d881…`); `configs/u-boot-ke7.config` matches `u-boot/.config` (`9f337f5c…`); added `configs/ke7_defconfig` from `linux/defconfig` (`e6103607…`)
   - Replaced incomplete `patches/linux/0001-…patch` with complete series `patches/linux/0001..0011`; added complete `patches/u-boot/0001..0005`; migrated/removed ignored `kernel-patches/ke7-mainline/` and removed `kernel-patches/` from `.gitignore`
   - `.gitignore`: anchored `/linux/` and `/u-boot/` (they previously also ignored `patches/linux`/`patches/u-boot`!), so patch files are now tracked
3. **Repaired move fallout:**
   - all broken `firmware/stock/bin/*` symlinks replaced with working relative links; `logo.img` points at `logo.bin`; `super.raw` is no longer a broken symlink — `tools/flash_stock.sh` now converts the sparse V060 `super.img` to `firmware/stock/super.raw` on first use via `tools/simg2raw.py`
   - `tools/brom_listen.sh`, `tools/brom_recover.sh`, `tools/fastboot_recover.sh`: removed hard-coded `/home/mk/Documents/...` repo paths (derive repo from script location); fixed misc-backup path in embedded Python; `fastboot_recover.sh` uses in-repo `platform-tools/fastboot`; scripts now fail clearly if the missing V478 retail `recovery.img` is not supplied
   - `venv/` and `mtk-venv/` embedded paths (shebangs, `pyvenv.cfg`, `.pth`) rewritten to the new external-drive path; `venv/bin/avbtool` works; scripts use `mtk-venv/bin/python mtkclient/mtk.py` directly
   - Moved unrelated loose `shell_none` log → `logs/shell_none-20261028.txt`
4. **Known-gaps cleanup (2026-12-29, second pass):**
   - **V478 factory components restored:** extracted all non-`super.img` entries
     from the MobiFirmware V478 zip (recovered via Chrome-solved MediaFire link;
     selective range download) into `firmware/stock_retail/KE7-H693HJKM-Q-GL-220729V478(MobiFirmware.com)/`
     with `cache.raw`/`tranfs.raw` converted from sparse and `zero4m.bin`
     generated. `tools/verify_firmware.sh` passes **15/15** manifest files.
     Factory `super.img` (2.93 GB sparse, mirror ~0.32 MiB/s) was not downloaded;
     `flash_retail.sh` now checks `firmware/stock_retail/super.raw` explicitly
     and documents the limitation (see `firmware/stock_retail/README.md`).
   - **`ke7_dump/` fixed:** ran `git reset --hard HEAD` (with LFS filters disabled
     temporarily because `git-lfs` is not installed) and persisted
     `filter.lfs.{process,smudge,clean}=""`, `required=false` in
     `ke7_dump/.git/config`; full 6,196-file checkout materialized, status clean
     (`git status --porcelain` = 0 lines).
   - **Duplicates reduced:** removed derived `roms/…img` + `roms/…sparse.img`
     (~9.3 GB) and zero lock file; hardlinked exact duplicate U-Boot images
     (`u-boot-raw-dtb.img`→`u-boot-raw.img`, `u-boot-sd-short.img`→`u-boot-sd-nofooter.img`,
     64 MiB); hardlink-deduped `backup/` outside the checkpoint (36 groups,
     **1,267.6 MiB** reclaimed) while re-verifying manifests: checkpoint 68/68 OK,
     android-all OK.
5. **Audited everything:** `docs/workspace.md` (this file) + `docs/options-newer-android.md` + `MEMORY.md` §22-23 record the layout and findings.

---

## 5. Known gaps / do-not-forget

- **V478 factory set complete (2026-12-30):** `firmware/stock_retail/` has the
  factory zip, sparse `super.img`, and `super.raw` (MD5
  `70d553ebbcd53bc2507bc0e9fa1dbb07`, factory match), plus 15/15 manifest files.
  Do not confuse with the older `backup/android-full/.../super.img.zst` (different
  md5); use the canonical checkpoint for current restore, or
  `tools/flash_retail.sh` / `tools/flash_stock.sh` for stock flashes.
- **Do not publish** `hwparam.json` (root, includes `otp`/`meid`/`socid`/`cid`),
  `.state`, `mtkclient/hwparam.json`, `backup/` contents, firmware/GSI images, vendor
  blobs, or filled-in IMEI logs. Login/SSH config is in `~/Downloads/config`, not
  part of this project.
- **Historical artifacts kept intentionally:** `flash_images/` still holds the
  4.19 v2–v46 debug boot iterations (referenced by MEMORY/project log; not
  duplicates); root keeps the 10 named U-Boot variants (exact duplicates are
  hardlinked). `backup/` snapshots overlap but are deduped by hardlinks; do not
  delete paths hard-coded by restore scripts.
- **`docs/reference/upstream-porting-guide.md`** is an older alternate guide (now
  marked historical; paths updated). Authoritative state is `MEMORY.md`,
  `docs/linux-bringup.md`, `docs/options-newer-android.md`.
- **`docs/linux-bringup.md`** now notes the archived/not-flashed state; the phone
  currently boots Android 16 (PixelOS 16.2 on 4.19.325 v113), not Arch.
- **Full restore test still pending:** `restore-checkpoint.sh` partial tests only
  (the new PixelOS v113 checkpoint's chunk streams/manifest are verified; an
  end-to-end `super` + `userdata` restore has not been run); BROM fallback
  `py_compile` only (see `docs/checkpoint.md`).
- **Desktop shortcuts** for the old `~/.wine-meta` META tool are dead and archived;
  `/etc/udev/rules.d/52-mtk.rules` is a reproducible system rule (from
  `tools/setup_rules.sh`), intentionally left in `/etc`.

---

## 6. Quick commands

```bash
cd /run/media/mk/Backup/Documents/tecno_ke7_linux_port

git status -sb                              # should be clean main...origin/main
git -C linux status --short                 # local mainline working tree (dirty by design)
git -C u-boot status --short
git -C ke7_dump status --short              # clean after 2026-12-29 fix

# firmware verification (V478 component set; 15/15 on 2026-12-29)
./tools/verify_firmware.sh

# checkpoint integrity
(cd backup/checkpoint-pixelos16-2-v113-final-20261231 && sha256sum -c MANIFEST.sha256 | tail)
(cd backup/checkpoint-gsi-derpfest14-smooth-20261228 && sha256sum -c MANIFEST.sha256 | tail)

# phone (currently PixelOS 16.2 on 4.19.325 v113) sanity
./platform-tools/adb devices
./platform-tools/adb shell 'su -c "cat /proc/sys/kernel/printk; cat /data/vendor/macwifi; getprop gsm.sim.state; getprop gsm.operator.alpha; uname -r"'

# mainline patch series verification (fresh tree)
# see patches/README.md; base commits are listed there
```

When adding new work: put text/scripts/docs in their tracked subdirectories and
commit; put images/firmware/backups/dumps in `roms/`, `firmware/`, `backup/`,
`flash_images/` or `hardware-dump/` (all ignored) — not in the repo root.
