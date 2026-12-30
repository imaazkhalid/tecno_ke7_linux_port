# ROM images (external drive)

Downloads for the KE7 Pixel-like custom ROM work. Stored here so the system disk
is never filled.

## Stage 1 — verified Pixel-style GSI

- **DerpFest 14 QPR1 (Feb 2024), `arm64_bgN`** — Google apps included, no root,
  system-as-root (A/B style) GSI.
  - Source: https://github.com/KoysX/treble_DerpFest_GSI/releases/tag/v2024.02.12
  - File: `DerpFest-arm64_bgN-14.0-unofficial-20240212.img.xz`
  - Why: TrebleDroid's device guide for Tecno Spark 6 / KE7 specifically recommends
    the DerpFest QPR1 Feb patch build; camera, Wi-Fi, SIM/VoLTE, fingerprint, BT
    all reported working on this exact model.
  - Canonical stored copy is the `.xz` above (SHA-256 verified against
    `.img.xz.sha256`). Decompress on demand with `xz -dk` before flashing; derived
    `.img` / `.sparse.img` copies were removed on 2026-12-29 to save space.
  - Flash: `../tools/flash-gsi-ke7.sh <decompressed .img>` from fastbootd.
  - Restore: `../tools/restore-android-after-gsi.sh` from fastbootd.
  - Status (2026-12-27): **booted and verified** — Wi-Fi, camera, fingerprint HAL,
    sensors, audio thread, RIL/modem, GPS providers present; Magisk 31.1 root working
    (`/debug_ramdisk/su`); lockscreen swipe-up fixed (`secure_frp_mode=0`); BT crash
    worked around (`persist.sys.bt.unsupported.commands=182,183`); 15 Google bloat
    packages disabled + AppOps restricted; animation scales 0.5×. Open: NVRAM Wi-Fi
    warning, vsync prop, SIM/VoLTE, Bluetooth scan, audio/fingerprint/GPS physical
    tests. Details in `../MEMORY.md` §14.

## Stage 2 — PixelOS GSI candidates (downloaded + verified 2026-12-30)

Both downloaded from the Doze-off `PixelOS_GSI_treble` GitHub releases on the
external drive; `.xz` SHA-256 verified and decompressed `.img` present locally
for immediate flashing/offline rebuilds.

### Primary — PixelOS 17.0, Android 17 QPR2, arm64 A/B + GApps

- Release: `Doze-off/PixelOS_GSI_treble` tag **`2026-12-07`**
- File: `PixelOS-17.0-GSI_treble_arm64-ab-GAPPS-20261207.img.xz`
  - 1,609,315,520 bytes compressed; **4,022,288,384 bytes uncompressed** (ext4)
  - SHA-256: `0cc780160506b009350428ea2d252e7e0001c282ce8ec9b249fd5918d8450bbc`
- Decompressed: `PixelOS-17.0-GSI_treble_arm64-ab-GAPPS-20261207.img`
- Contains Android 17 SDK 37, VNDK 28–34 APEXes (vendor is VNDK 29), GApps,
  Pixel setup wizard/themes/wallpapers/launcher components.
- Release notes: disable Private Compute Services; if internet/Wi-Fi is broken
  disable Treble app → Misc → Universal legacy-kernel BPF fallback; APN IPv4-only
  for hotspot/DNS; may need removing unused VNDK APEXes on small partitions.
- Status (2026-12-30): **downloaded, verified, flashed via fastbootd
  (`system` recreated 4,658,950,144 B, `fastboot -w`), but first boot hangs
  before ADB presents**; watchdog resets every ~6–10 min. Not usable yet;
  PixelOS 16.2 fallback used instead. `misc` BCB `boot-fastboot` via DA +
  WDT reset successfully re-enters fastbootd from the hung state.

### Fallback — PixelOS 16.2, Android 16 QPR2, arm64 A/B

- Release: `Doze-off/PixelOS_GSI_treble` tag **`2026-06-28`**
- File: `PixelOS-16.2-GSI_treble_arm64-ab-20260628.img.xz`
  - 1,443,102,408 bytes compressed; **3,577,262,080 bytes uncompressed** (ext4)
  - SHA-256: `d159c206695722765de147ec59de10c1c2d130e218aa034fb40f4f6fd3727752`
- Decompressed: `PixelOS-16.2-GSI_treble_arm64-ab-20260628.img`
- Contains Android 16 QPR2 SDK 36.1, VNDK 28–34, GMS/SetupWizard/Pixel apps.
- Status (2026-12-30): **flashed and booted to home screen** on v95 4.19
  kernel; Android 16 / SDK 36 / `BP4A.251205.006`; display 720x1640 density 320.
  Magisk 31.1 additional setup completed; root works; saved modules restored
  from `backup/v93-4.19-modules/adb-tree.tar` (removed `ke7_wifi_mac/disable`),
  all connectivity/fuel-gauge/perf modules active. Wi-Fi scan works (MAC
  `02:4b:65:37:00:01`), real battery %/charging (`IC_STAT=fast-charge`), GApps
  and Pixel launcher/setup wizard packages present. Boot animation centering
  fixed by Magisk module `ke7_bootanim`.

### Old fallback still local

- DerpFest 14 QPR1 (working checkpoint, Android 14) remains at
  `DerpFest-arm64_bgN-14.0-unofficial-20240212.img.xz` + the full 9.5 GB
  checkpoint under `backup/checkpoint-gsi-derpfest14-smooth-20261228/`.

### Flash note

`tools/flash-gsi-ke7.sh` recreates `system` at 4,658,950,144 B; PixelOS 17's
4.02 GB image fits. Boot image **v95**
(`flash_images/boot-4.19-clang-v95-chargefix.img`) is flashed and verified on
normal boot: includes v94 charger-mode real fuel gauge and the RT9471
power-path fix (real charging, `IC_STAT=fast-charge`, ~0.45 A from a 500 mA
laptop SDP port). `/data` is wiped by the GSI flash; the existing DerpFest
checkpoint + `backup/v93-4.19-modules/` cover rollback and Magisk module
restore.

**Current installed configuration (2026-12-30):** v95 boot + PixelOS 16.2 GSI
+ `ke7_bootanim` module. From booted Android, `adb reboot fastboot` enters
fastbootd directly (`is-userspace: yes`); from a hung boot, write
`/tmp/opencode/misc_fastboot.bin` (6,152,192 zero bytes with `boot-fastboot\0`
at offset 0) to `misc` via mtkclient DA and arm WDT reset with
`tools/brom-reboot-normal.sh`.
