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
