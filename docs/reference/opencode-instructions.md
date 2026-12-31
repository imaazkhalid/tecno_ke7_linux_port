# Project Instructions & Persistent Memory Guidelines

## 1. Context retention & on-disk memory (READ FIRST, EVERY SESSION)
- **Session start:** read `MEMORY.md` (state, backup inventory, boot-chain facts, failures/causes), then `git log --oneline | head -20`.
- **Persist immediately on disk:** hardware discoveries, register mappings, kernel build commands, driver porting changes, DTB nodes, troubleshooting hints, milestones → `MEMORY.md`, `docs/workspace.md`, `docs/reference/project-log.md` / `hardware-research.md` (the old `HARDWARE_RESEARCH_AND_DRIVER_RE.md` / `PROJECT_STATUS.md` names are historical). Never rely on chat context/transcript (truncated/compacted); write facts, paths, driver diffs, exact commands as soon as discovered.
- **Session restore** (task start or after compaction/reset): inspect `MEMORY.md`, `docs/workspace.md`, `docs/index.md`, git log. Update docs after every major step (driver compile, kernel flash, network config, package install, bug fix).
- **COMMIT, DON'T JUST WRITE (mandatory):** after every meaningful step (flash, discovery, failure + cause, fix), before moving on: (1) update `MEMORY.md` (current state, backup inventory, what failed, next steps); (2) update this file if the fact is permanent (tool path, partition number, USB ID, hard rule); (3) `git add -A && git commit -m "<what changed and why>"` immediately. Never end a turn with uncommitted notes; never batch documentation commits "for later".

## 2. Hardware & device reference
- **Device:** Tecno Spark 6 (`KE7` / `KE7 JS1`).
- **SoC:** MediaTek Helio G70 (`MT6769V` / `MT6768`, HW Code `0x707`, arch `k68v1`).
- **OS:** current phone (2026-12-31) = **PixelOS 16.2 (Android 16, SDK 36)** on **4.19.325 downstream v113** with Magisk 31.1 and two working physical SIMs (Ufone slot 0, Zong slot 1); checkpoint `backup/checkpoint-pixelos16-2-v113-final-20261231/`. Older DerpFest 14 checkpoint `backup/checkpoint-gsi-derpfest14-smooth-20261228/`; archived mainline port = pure 64-bit (`aarch64`) Arch Linux ARM + GNOME Phosh on Linux 6.18 (`backup/arch_state_20261025`, not currently flashed). See `docs/options-newer-android.md` and `docs/checkpoint.md`.
- **Storage:** eMMC `/dev/mmcblk0`. **Rootfs on SD card** `/dev/mmcblk1`: 1 GB FAT16 `BOOT` + 13.6 GB ext4 `KE7ROOT`, PARTUUID `30d61490-6ca8-4f0c-9016-c5259867fcb3` (mainline port). ESP `/dev/mmcblk0p40` (vfat, 512 MB). Internal `p43` = **Android `/data` (f2fs)**; `p41` = legacy rootfs, unused.
- **Live kernel:** `4.19.325-cip136-st20-gf32a64add4ca-dirty #122` (v113, source commit `df0021441`; boot image `flash_images/boot-4.19-clang-v113-dualflash.img`). 4.19 sources published in `patches/downstream-4.19/` + `configs/ke7-4.19-clang.config`. Mainline `6.18.0-...` is archived/not flashed.
- **USB gadget net:** host `enp0s20f0u3` `172.16.42.1/24`; device `usb0` `172.16.42.2/24`; SSH `ssh -F /dev/null -o StrictHostKeyChecking=no root@172.16.42.2`.
- **Proxy/internet:** laptop proxy on host port 8080 (`fast_proxy.py`); device routes via `172.16.42.1` or proxy `http://172.16.42.1:8080`.

## 3. Operational quick reference — do not re-derive
Repo root: `/run/media/mk/Backup/Documents/tecno_ke7_linux_port` (external drive; all commands below run there).

### 3.1 Tools
| Tool | Path | Notes |
|---|---|---|
| adb | `./platform-tools/adb` | **in-repo.** `/tmp/opencode/platform-tools` is wiped on reboot — never rely on it |
| mtkclient | `./mtk-venv/bin/python mtkclient/mtk.py` | BROM/preloader flashing, partition read/write. Local clone has required MT6768 BROM handshake fix + `da poke/peek --registers` + `reboot`; patch saved in `tools/mtkclient-patches/` — apply it after re-cloning or BROM (0e8d:0003) will fail with `Echo mismatch: got [160], expected 5f` |
| avbtool | `./venv/bin/avbtool` | `verify_image`, `info_image`, `add_hash_footer` |
| kernel build | `linux/` | `make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-` |

### 3.2 Paths
| What | Path |
|---|---|
| **Current state / read first** | `MEMORY.md` |
| Linux port backup (full) | `backup/arch_state_20261025/` — `rootfs.tar.zst` (673 pkgs), `esp.tar.zst`, `mmcblk0p1..p36/p40/p41/p42.bin`, `gpt_primary.bin`, `mmcblk0boot0/1.bin` |
| Rooted Android boot set | `backup/known-good-rooted-20261031-124522/` — boot, recovery, vbmeta×3, misc, seccfg, boot_para, proinfo, NV |
| Android full image | `backup/android-full-20261031-132104/` — `super.img.zst`, `userdata.img.zst` |
| Firmware (local) | V478 factory component set `firmware/stock_retail/KE7-H693HJKM-Q-GL-220729V478(MobiFirmware.com)/` + `firmware/stock_retail/bin/` (15/15 manifest images verified via `tools/verify_firmware.sh`; factory `super.img`/`super.raw` not downloaded — `flash_retail.sh` needs it); V060 full `firmware/stock/...` + helpers (auto raw super); V472→V478 OTA `firmware/ota/...`. Details: `firmware/stock_retail/README.md`, `docs/firmware.md`, `docs/workspace.md` §5 |
| U-Boot images | repo root `u-boot*.img`, `boot-uboot*.img` (already 32 MiB `ANDROID!` images) |
| Flash helpers | `tools/` — `brom-flash-one.sh`, `boot-to-linux.sh`, `boot-to-android.sh`, `boot-watch.sh`, `usb-watch.sh` |
| Kernel source / DTS | Active Android kernel: `downstream-src/` (changes in `patches/downstream-4.19/`, exact config `configs/ke7-4.19-clang.config`, guide `docs/ke7-4.19-source.md`). Archived mainline: `linux/`, DTS `linux/arch/arm64/boot/dts/mediatek/mt6768-tecno-ke7.dts`. |
| Current checkpoint | `backup/checkpoint-pixelos16-2-v113-final-20261231/` (PixelOS 16.2 + v113 + SIMs; private, never publish) |

### 3.3 Partition map (eMMC, GPT `gpt_primary.bin`)
```
p1 boot_para   p2 proinfo    p3 para      p15 misc     p16 seccfg
p27 lk (1132544)  p28 lk2 (1136640)  p29 logo  p30 boot (1157120)  p31 dtbo
p34 vbmeta (1259520)  p35 vbmeta_system (1275904)  p36 vbmeta_vendor (1292288)
p40 esp (512 MB vfat)   p43 data/rootfs (52.8 GB)
```

### 3.4 USB IDs / modes
| ID | Meaning |
|---|---|
| `0e8d:0003` | **BROM/DA** — waits indefinitely; `crash` or DA left running also shows this. MT6768 BROM echoes handshake bytes back unchanged (needs fixed mtkclient, see §3.1). |
| `0e8d:2000` | Preloader (`MT65xx Preloader`), ~3 s window each boot |
| `0e8d:201c` | **Android booted** (`TrebleDroid with GApps` on the GSI) |
| `0e8d:20ff` | **Android charger mode** (off-mode charging screen; HID interface, product string still `TrebleDroid with GApps`) — stuck until Power press |
| `1d6b:0104` | Linux USB gadget up |

Linux gadget: host `enp0s20f0u3` = `172.16.42.1`; phone `usb0` = `172.16.42.2`.

### 3.5 Hard rules (learned the hard way)
1. **Back up before any write:** `tools/save-state.sh <label>`; never reflash stock to "fix" something.
2. **Boot set is atomic:** `lk`, `lk2`, `boot`, `vbmeta`, `vbmeta_system`, `vbmeta_vendor` only work together; writing a subset causes a preloader reset loop.
3. **Never leave mtkclient running while testing a boot:** it grabs preloader instantly and crashes it into BROM; phone never runs LK and `expdb` never changes. Symptom: two byte-identical `expdb` dumps + phone at `0e8d:0003`.
4. **One USB poller at a time:** a second poller during DA upload ⇒ `Wrong magic` / disconnect.
5. **Latched USB / "dead phone" ⇒ pull the battery** (open back, disconnect/reconnect). Real root cause twice — do before blaming cable, tooling, or hardware.
6. **`error -71` / `unable to enumerate` with no `idVendor`** = USB enumeration never finished; no tool can open it (not a listener bug). "new high-speed USB device" already proves PHY and cable work.
7. **BROM/reboot capture workflow (user-confirmed 2026-12-28):** the user **never unplugs USB and never presses volume buttons**. The phone does **not** power off on a long Power press (even 15 s); do not ask for long-press power-off, unplug/replug, or battery pull. With the BROM listener already armed, the user just **presses Power for a few seconds**; the phone resets and the listener must catch the preloader/BROM on that reset. The listener must actively poll with mtkclient (not just watch sysfs for `0e8d:0003`).
8. **Don't compare against stock firmware or rebuild boot images blindly.** Backup dumps are the reference; verify by dumping phone and comparing hashes to `backup/arch_state_20261025/`.
9. **`boot` partition is an Android boot image** (page 2048, kaddr `0x40080000`, raddr `0x47c80000`, tags `0x4bc80000`). LK requires a valid main DTB (`app/mt_boot/fdt_op.c:855`); a `d7b7ab1e` DTBO table wrapper sits at the dtb offset in every image, stock included.
10. **Public repo stays free of personal data** (IMEI, serial, MACs, NV dumps). `/home/mk/AGENTS.md` is local; this instruction file is canonical at `docs/reference/opencode-instructions.md` (symlinked from `~/.config/opencode/instructions/tecno-ke7.md`); old `.ai/` rules are archived in `backup/legacy/ai-20261031/`. Never publish device-unique `hwparam.json` / `.state` or backups.
11. **No desktop notifications from project scripts (user request 2026-12-28):** never call `notify-send` in scripts; it spams the user's notifications. Log to files/stdout only.
12. **Exiting BROM/DA without touching the phone (verified 2026-12-28):** `mtk.py reset` = DA `shutdown(bootmode=0)` = **powers the phone off** (needs USB replug + Power); `mtk.py reboot` (bootmode=1) also left it off. Instead run `./tools/brom-reboot-normal.sh` (while device is in BROM/DA `0e8d:0003`): it arms the TOPRGU watchdog via `da poke --registers` (`WDT_LENGTH=0x808`, `WDT_MODE=0x22000015` = KEY|EN|EXTEN|AUTO_RESTART). ~20–25 s later the WDT resets the SoC with reset reason `BR_WDT_BY_PASS_PWK`, LK takes **Normal Boot**, and Android comes up automatically (`0e8d:201c`, adb). Arming `WDT_MODE=0x22000001` (no AUTO_RESTART) gives plain `BR_WDT` → LK `KERNEL_POWER_OFF_CHARGING_BOOT` → `0e8d:20ff` charger screen (stuck). Run this from the repo; boot partition must hold a working boot image.

### 3.6 GOAL: U-Boot as the phone's UEFI
**Objective:** x86-like experience — install/switch distros by dropping files on the ESP, no rebuilding boot images/reflashing. U-Boot provides this (EFI + systemd-boot/extlinux, arbitrary kernels/DTBs). systemd-boot optional; **U-Boot required** — don't remove it to "simplify" the chain.

Current blocker: LK panics before handing off to U-Boot:
```
[2076] main dtb is not packed with valid fdt format!
       panic: ASSERT at (app/mt_boot/fdt_op.c:855): main_dtb_addr
[12000] lk_wdt_dump -> reset
```
Findings (do not re-derive):
- `dtb` field of **every** boot image (ours + stock) = 64-byte DTBO table header (`d7b7ab1e`) with FDT at +0x40, not raw FDT.
- U-Boot payloads end with their own control DTB (`totalsize≈12104`, ending exactly at payload end). Stock Android kernels have **no** appended FDT.
- `flash_images/lk_patched.img` is **cosmetic only** — blanks exactly 3 UI strings ("Your device will boot in 5 seconds", "Orange State", "Your device has been unlocked and can't be trusted" at offsets 0x67FD0, 0x98878, 0x98888). No functional patch; won't fix the DTB check.
- Static disassembly of `mmcblk0p27.bin` couldn't resolve string addresses (`adrp` to string pages not found, 64-bit literal pointers not found); file-offset → virtual-address mapping for this LK is **not yet known**. LK image header: magic `0x58881688` at 0, size field `0x0F6F8C`, preloader loads from partition+`0x200`, reported payload size `0xF1C70` (986,612 / 990,320 B mismatch). Next: parse the MTK header properly (or use REA), don't guess.
- `dtb_size=0` (header offset 1648) experiment was flashed but **never validly tested** — mtkclient hijacked every boot (see §3.5 rule 3).

### 3.7 Standard commands
```bash
# Flash one partition from BROM (retries until it lands, desktop notification)
./tools/brom-flash-one.sh boot <image> 33554432

# Restore rooted Android (boot set only; super/userdata untouched)
KG=backup/known-good-rooted-20261031-124522
FW="firmware/stock_retail/KE7-H693HJKM-Q-GL-220729V478(MobiFirmware.com)"
./mtk-venv/bin/python mtkclient/mtk.py multi \
  "w lk $FW/lk.img;w lk2 $FW/lk.img;w boot $KG/boot.img;w recovery $KG/recovery.img;\
w vbmeta $KG/vbmeta.img;w vbmeta_system $KG/vbmeta_system.img;\
w vbmeta_vendor $KG/vbmeta_vendor.img;w misc $KG/misc.img;reset"

# Dump partition and verify against backup
./mtk-venv/bin/python mtkclient/mtk.py r boot /tmp/boot_now.bin
sha256sum /tmp/boot_now.bin backup/arch_state_20261025/mmcblk0p30.bin

# Read LK/preloader boot log (MTK "expdb")
./mtk-venv/bin/python mtkclient/mtk.py r expdb /tmp/expdb.bin
# LK lines carry "[tick]" prefix; a panic is followed ~10 s later by lk_wdt_dump

# Reboot phone from BROM/DA to normal Android automatically (no unplug/Power press)
./tools/brom-reboot-normal.sh

# Read/write TOPRGU WDT registers through DA (MMIO, requires local mtkclient patch)
./mtk-venv/bin/python mtkclient/mtk.py da peek 0x10007000 12 --registers
```

### 3.8 Current smoothness fix + virtual SIM (2026-12-28)
- **UI smoothness:** the stock 4.14 kernel floods the 921600-baud serial console
  with ~300 MTK sched-rt debug lines/s (console loglevel 7, `printk.disable_uart=0`),
  stalling HWC ioctls 0.5-3.5 s. Fixed by Magisk module
  `tools/magisk/ke7_smooth_fix` (`tools/magisk/ke7_smooth_fix.zip` installable;
  `echo 1 4 1 7 > /proc/sys/kernel/printk` in post-fs-data). Works on stock
  Android 10 and any custom ROM/GSI; ROM init.rc can use
  `write /proc/sys/kernel/printk 1 4 1 7`. Do **not** swap HWC HALs or override
  `debug.sf.disable_backpressure` on the Android 14 GSI (SF ignores it); keep HWC
  overlays on. Details: `docs/android-rendering-bottleneck.md`, `MEMORY.md` §16.
  User confirmed 2026-12-28: display feels incredibly smooth.
- **Virtual SIM:** no physical SIM; modem exposes a MediaTek/Transsion vSIM on
  logical slot 2 (China Unicom test profile, `isEmbedded=0`, `Euicc enabled=false`),
  not an eUICC. Cannot load Pakistani eSIM profiles into it; use a physical SIM or
  a physical eSIM adapter card. **Do not reduce modem/phone count from 3 to 2**
  (`ro.vendor.radio.max.multisim=dsds` / `persist.radio.multisim.config=dsds`):
  SystemUI then crash-loops ~3 min after boot in `CarrierTextManager.updateCarrierText`
  (`ArrayIndexOutOfBoundsException: length=2; index=2`) because a stale
  `simSlotIndex=2` subscription remains. That attempt was reverted; phone is back
  to 3 modems / stock vSIM. Details: `MEMORY.md` §17, `docs/ke7-vsim.md`.
- **DT2W:** PHH Transsion "Enable DT2W" only writes `cc<1|2>` to the Novatek touch
  `/proc/gesture_function` node via `persist.sys.phh.transsion.dt2w`; it does not
  touch display/HWC/SF and did not cause the SystemUI crash. Details: `docs/ke7-dt2w.md`.
- **Wi-Fi NVRAM warning:** fake scan SSID `NVRAM WARNING: Err = 0x10`
  (BSSID ff:ff:ff:ff:ff:ff) comes from zero MAC bytes at
  `/mnt/vendor/nvdata/APCFG/APRDEB/WIFI` offset 4..9. Direct edits revert; the
  permanent fix is `/data/vendor/macwifi` (17 bytes, no newline, MAC
  `02:4b:65:37:00:01`, root:system 644, `u:object_r:vendor_data_file:s0`), which
  `wlan_assistant` uses to override the MAC sent to `/dev/wmtWifi`. Magisk
  module `tools/magisk/ke7_wifi_mac` / `.zip` recreates it if missing; helper
  `tools/ke7-set-wifi-mac.sh`. Details: `docs/ke7-wifi-nvram-fix.md`.
- **Vibration strength (2026-12-28):** Android vibration-intensity sliders do
  nothing physically (HIDL 1.0 `vibrator.default.so` has no amplitude control).
  Current `dtbo` (`raw/dtbo.img` sha256 `89a3c1c3...`, stock `3e84168c...`) is
  patched via `tools/ke7-vibrate-boost.py`: `vib_timer` 25→45 ms, `vib_vol`
  11→13 (3.0→3.3 V, MT6358 RG_VIBR_VOSEL). Verified `Reg[0x1e44]=0xd00` and
  `dmesg` `cust:45ms`. Flash dtbo only in LK fastboot (fastbootd cannot open
  dtbo). Details: `docs/ke7-vibration-strength.md`, MEMORY.md §21.
- **Notification/QS transparency:** `settings put system qs_transparency 100`
  makes shade opaque (scrim alpha 100%); persisted in userdata/meta.
- **Checkpoint/restore:** working DerpFest 14 GSI snapshot lives at
  `backup/checkpoint-gsi-derpfest14-smooth-20261228/` (raw small partitions +
  sparse `super`/`userdata` chunks, verified manifest, includes smooth/Wi-Fi/
  vibration fixes and `qs_transparency=100`). Restore with
  `tools/restore-checkpoint.sh`: LK fastboot flashes boot/dtbo/recovery/vbmeta*/
  misc/metadata (fastbootd rejects those), then fastbootd flashes sparse
  super/userdata. BROM/DA fallback `tools/brom-restore-checkpoint.py` is
  `py_compile`-only (not device-tested). Docs: `docs/checkpoint.md`, MEMORY.md §19-21.
- **Public repo/guides:** https://github.com/imaazkhalid/tecno_ke7_linux_port has
  `docs/ke7-smoothness-fix.md`, `docs/ke7-vsim.md`, `docs/ke7-dt2w.md`,
  `docs/ke7-wifi-nvram-fix.md`, `docs/ke7-vibration-strength.md`,
  `docs/checkpoint.md`, and ready Magisk zips `tools/magisk/ke7_smooth_fix.zip`,
  `tools/magisk/ke7_wifi_mac.zip`.

## 8. Workspace + next options (2026-12-29)

- **Everything KE7 lives under** `/run/media/mk/Backup/Documents/tecno_ke7_linux_port` (repo root). See `docs/workspace.md` for the complete map: tracked vs local-only trees, backups, subrepos, moves done 2026-12-29, missing V478 firmware, and safety rules (do not publish firmware/backups/device-unique JSON).
- **Current phone:** 4.19.325 **v77** kernel (`flash_images/boot-4.19-clang-v77-touch.img`) running Android 14 DerpFest GSI with SurfaceFlinger/USB/ADB, working Novatek SPI touch, fixed backlight scaling, battery fallback 50% and WDT keepalive; stock 4.14 fallback is `flash_images/boot_magisk31.img` (checkpoint-backed `/data`). Mainline Linux 6.18 Arch port is archived in `backup/arch_state_20261025/`; 4.19 port artifacts are `downstream-src/`, `out-4.19*/`.
- **Options / mainline-for-Android analysis:** `docs/options-newer-android.md`. Key point: mainline 6.18 cannot replace the stock 4.14 vendor kernel for Android GSIs — it lacks binder/SELinux/DMABUF-heaps/dm-verity/F2FS config and common MTK HAL-driver interfaces; stock vendor HALs need the vendor kernel. Best next newer-Android experiment is an Android 16 QPR2 EXT4 TrebleDroid GSI on stock 4.14; 4.19 port is the longer-term kernel path; mainline stays Linux (Waydroid only after DRM/GPU/binder/Wi-Fi work).
- **Mainline artifacts synced to repo:** `patches/linux/0001..0011`, `patches/u-boot/0001..0005` (verified apply clean vs fork bases, see `patches/README.md`), `dts/mainline-mt6768-tecno-ke7.dts`, `configs/linux-6.18-ke7.config`, `configs/ke7_defconfig`, `configs/u-boot-ke7.config`.

## 4. 4.19.325 bring-up state (2026-12-29) — read MEMORY.md §24 first
- v68 fixed FBE (`init_user0` works); v70 fixed v69 `mt_usb_get_property`
  NULL-tcpc crash; v72 fixed F2FS `i_extra_isize=36->24` for stock 4.14
  compatibility; v73 fixed GED `GE_ALLOC_STRUCT_NUM 18->10`; v74 added battery
  capacity/status fallback (fixed 50%, real fuelgauged FG ABI still mismatched)
  and boots Android 14 UI; **v75** adds WDT keepalive once `system_server` is
  stable; **v76/v77** enable Novatek SPI touch (`CONFIG_TOUCHSCREEN_NT36xxx_HOSTDL_SPI=y`,
  DTS `spi2/touch@0`, reset GPIO0, irq GPIO1, firmware `novatek_ts_fw.bin`,
  input `NVTCapacitiveTouchScreen`) and set `CONFIG_LIGHTNESS_MAPPING_VALUE=1023`
  so 0..255 brightness maps to full PWM 0..1023 (previous 255 made dim/min
  backlight nearly black). Touch probe/firmware/IRQ verified, power off/on
  returns to full brightness. See MEMORY.md §24.8-24.9. Flashing from 4.19:
  `adb reboot bootloader` does NOT enter LK fastboot; use preloader/DA
  (`adb reboot`, catch `0e8d:2000`, `mtk.py w boot`/`w misc`, `brom-reboot-normal.sh`).
- Capture must use the preloader-first mtkclient flow; direct initial BROM catch
  lost the session during DA upload. `Preloader.init()` deletes `.state` in repo
  root, which breaks reattaching to DA for `brom-reboot-normal.sh`/`da` commands.
  Do not commit `.state`/`hwparam.json`; one USB poller only.
- Kernel logbuf physical address varies with build size: compute
  `0x40080000 + (__log_buf - _text)` from `out-4.19-clang/System.map`; do not
  reuse old 0x41958654. Scratch is always 0x6e000000. Build/rollback commands and
  full FBE details are in MEMORY.md §24.
