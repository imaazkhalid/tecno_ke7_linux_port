# Tecno Spark 6 (KE7) — Mainline Linux Port

> **Operators: read [`MEMORY.md`](MEMORY.md) first** — current state, backups, boot-chain facts.

> Turning a bricked 2020 budget MediaTek phone into a fully documented, pocket-sized
> Arch Linux ARM computer — and writing down every dead end along the way.

![status](https://img.shields.io/badge/boot-U--Boot%20%E2%86%92%20systemd--boot%20%E2%86%92%20Linux-brightgreen)
![status](https://img.shields.io/badge/userspace-Arch%20Linux%20ARM%20%2B%20Phosh-blue)
![status](https://img.shields.io/badge/modem-work%20in%20progress-orange)
![license](https://img.shields.io/badge/license-MIT-lightgrey)

---

## Why this exists

The **Tecno Spark 6 (KE7)** is a 2020 budget phone built on the MediaTek **Helio G70
(MT6768)**. It shipped with Android 10, never received meaningful updates, and is now
end-of-life. This project documents, step by step, how to:

1. Recover one from a **completely wiped state** (all NVRAM/protect partitions zeroed,
   no IMEI, no calibration data).
2. Replace Android with **mainline Linux 6.18 + Arch Linux ARM + GNOME Phosh**.
3. Bring up the hardware one block at a time — display, touch, charging, USB
   networking, modem — using nothing but public sources, the device itself, and a
   lot of reverse engineering.

Everything here is reproducible. If you own a KE7 — or any MT6768 device — you should
be able to follow the same path, avoid our dead ends, and reuse the tooling.

**This is a work-in-progress port, not a finished product.** The status table below is
kept honest.

---

## Status

| Subsystem | State | Notes |
|---|---|---|
| Boot chain (BROM → preloader → LK → U-Boot → systemd-boot → Linux) | ✅ working | U-Boot UEFI payload packed into the `boot` partition |
| Arch Linux ARM (aarch64) + GNOME Phosh | ✅ working | pure 64-bit userspace, `systemd-boot` entries |
| Display | ✅ working (SimpleFB) | 720×1640 panel up; mainline DRM/DSI driver still on the roadmap |
| Touchscreen | ✅ working | Novatek NVT-ts SPI (`mtk-tpd`, `event3`) |
| USB gadget networking | ✅ working | `usb0` 172.16.42.2/24, SSH + HTTP proxy over USB |
| Charging during gadget mode | ✅ working | RT9471 at 1.5 A while USB data is active |
| Battery reporting | ✅ working | MT6358 + RT9471 `power_supply` link |
| GPU | ⚠️ software rendering | last verified boot used SimpleFB + llvmpipe; Panfrost DT/config entries exist but hardware GL is unverified |
| Wi-Fi / Bluetooth (MT6631 CONNSYS) | 🚧 in progress | vendor driver port underway; `wlan0` not yet stable |
| Cellular modem (MT6768 CCCI) | 🚧 in progress | driver ported to 6.18; blocked on a gated MD EINT clock (fix built, not yet flashed) |
| Audio (MT6358 + GPIO 39 amp) | ⬜ planned | amplifier GPIO already identified |
| Camera | ⬜ planned | main sensor identified: **Samsung S5K3P9SX** (16 MP); no mainline driver yet |
| Sensors (via SCP) | ⬜ planned | MXC6655 accel, STK33562 ALS/PS, MMC5603 mag — behind SCP |
| Fingerprint | 🚧 feasible | trustlets are plain ELF; sensor protocol extractable → libfprint backend |
| NFC | n/a | not fitted on this unit |

Legend: ✅ works · 🚧 actively worked on · ⬜ not started

---

## Android 16 on downstream 4.19 (current, 2026-12-31)

The phone currently runs **PixelOS 16.2 (Android 16, SDK 36)** on a ported
**4.19.325 downstream kernel** (`v113`) with Magisk 31.1, Google apps and
hardware bring-up in progress. Highlights:

- **Smoothness:** printk/UART flood fix, PHH SF backpressure off, blur off,
  `persist.sys.phh.mtk_ged_kpi=1`, fixed CPU DVFS/`schedutil`, and kernel touch
  GPU boost (823 MHz, 800 ms hold). Real physical app-drawer swipes are
  user-verified smooth; HWC still client-composes the scaled wallpaper
  (`CLI(INV,CLI0,DEV,572)`), the main remaining rendering cost.
- **Hardware brought up:** Novatek touch, display/backlight, real fuel gauge and
  charging, Wi-Fi/BT/GPS/FM kernel side, Sunwave fingerprint, camera sensors
  (module `imgsensor.ko`; back preview/capture, front stream/capture tested),
  audio amp, dual-channel OCP81375 front/rear flashlight/torch (+ KE7 Torch
  app), top-left cutout/SystemUI at
  density 272, LK orange-warning patch.
- **Dual physical SIMs working (2026-12-31):** Ufone in slot 0 and Zong in
  slot 1 both register LTE `IN_SERVICE`; mobile data brings up `ccmni0` and a
  CELLULAR network; stable across reboots and airplane toggle. Vendor China
  Unicom vSIM is disabled by `ke7_novsim` without shrinking the 3-modem layout.
  Real calls/SMS/VoLTE field test still open.
- **Checkpoint & sources:** full working snapshot in
  `backup/checkpoint-pixelos16-2-v113-final-20261231/` on the external drive
  ([checkpoint guide](docs/checkpoint.md)); 4.19 kernel changes published as
  [`patches/downstream-4.19/`](patches/downstream-4.19) + exact config
  ([build guide](docs/ke7-4.19-source.md)).
- **Known open items:** front camera lit-scene quality/orientation and extra
  sub-sensors, GCam, Bluetooth stack `0xc5a`, optional HWC wallpaper CLIENT
  fix, LIGHT sensor, GPS/FM field tests, real calls/SMS/VoLTE test.

Full timeline, register facts and dead ends:
**[`docs/ke7-4.19-bringup-journal.md`](docs/ke7-4.19-bringup-journal.md)**
(§3.10–3.20) and **[`MEMORY.md`](MEMORY.md)** §24.

## Android / GSI fixes (2026-12-28)

The Android side got a major smoothness fix and some hardware-behavior notes:

- **[UI smoothness fix for stock kernel](docs/ke7-smoothness-fix.md)** — the stock
  MTK 4.14 kernel floods the serial console with ~300 scheduler debug lines/s,
  stalling the HWC HAL for 0.5–3.5 s. One sysctl (`echo 1 4 1 7 >
  /proc/sys/kernel/printk`) restores 60 fps app scrolling; ready Magisk module:
  [`tools/magisk/ke7_smooth_fix.zip`](tools/magisk/ke7_smooth_fix.zip). Works on
  stock Android 10 and Android 14 GSIs/custom ROMs using the stock kernel.
- **[Wi-Fi NVRAM fix](docs/ke7-wifi-nvram-fix.md)** — clears the permanent fake
  `NVRAM WARNING: Err = 0x10` scan result via `/data/vendor/macwifi` (module:
  [`tools/magisk/ke7_wifi_mac.zip`](tools/magisk/ke7_wifi_mac.zip)).
- **[Stronger vibration](docs/ke7-vibration-strength.md)** — two-byte DTBO tweak
  (`vib_timer` 25→45 ms, `vib_vol` 3.0→3.3 V); Android's vibration intensity
  sliders cannot change amplitude with the HIDL 1.0 vendor vibrator HAL.
- **[Opaque notification/Quick Settings shade](docs/ke7-qs-transparency.md)** —
  `settings put system qs_transparency 100` (DerpFest shade opacity).
- **[Working checkpoints & restore](docs/checkpoint.md)** — full snapshots on the
  external drive: current **PixelOS 16.2 + v113** state
  (`backup/checkpoint-pixelos16-2-v113-final-20261231/`) and the older DerpFest 14 GSI
  state (`backup/checkpoint-gsi-derpfest14-smooth-20261228/`), with restore scripts.
- **[The mystery "China Unicom" SIM](docs/ke7-vsim.md)** — it is a MediaTek/Transsion
  virtual SIM (vSIM) on a third logical slot, not an eUICC eSIM. The first disable
  attempt (modem count 3→2) caused a delayed SystemUI crash; resolved by keeping
  `tsts` and disabling only external/vSIM props (`ke7_novsim`), with two physical
  SIMs now verified working.
- **[PHH Transsion "Enable DT2W"](docs/ke7-dt2w.md)** — toggles the Novatek touch
  gesture node only; unrelated to display smoothness and not the cause of the
  SystemUI crash.

Full measurement notebook: [`docs/android-rendering-bottleneck.md`](docs/android-rendering-bottleneck.md).

**Next steps / newer Android / workspace map:**
- **[Options after the checkpoint](docs/options-newer-android.md)** — why the mainline 6.18 kernel cannot simply run newer Android, and ranked paths (newer GSI on stock 4.14, 4.19 port, custom ROM, mainline+Waydroid).
- **[Workspace map](docs/workspace.md)** — every directory, backup, local-only artifact and safety rule in one place.

---

## The story in one diagram

```mermaid
flowchart TD
    BROM["SoC BootROM<br/>0e8d:0003"] --> PRE["Preloader<br/>eMMC boot0"]
    PRE --> LK["Little Kernel (LK)<br/>partition p27"]
    LK --> UBOOT["U-Boot (UEFI)<br/>packed in boot p30"]
    UBOOT --> SDBOOT["systemd-boot<br/>ESP p40"]
    SDBOOT --> LINUX["Mainline Linux 6.18<br/>+ Arch Linux ARM"]
    LINUX --> PHOSH["GNOME Phosh"]
    LINUX -.-> MODEM["MT6768 modem<br/>CCCI / CLDMA"]

    subgraph Recovery
      BROM -.USB.-> MTK["mtkclient / BROM exploits"]
      MTK -.flash.-> PRE
    end
```

Full boot-chain detail: [`docs/boot-chain.md`](docs/boot-chain.md)

---

## Hardware at a glance

| | |
|---|---|
| **SoC** | MediaTek Helio G70 — MT6769V/MT6768, 2×A75 + 6×A55, Mali-G52 MC2 |
| **RAM / storage** | 4 GB LPDDR4X / 64 GB eMMC 5.1 |
| **Display** | 6.8″ 720×1640, Novatek **NT36525B** DSI panel (BOE glass, TXD) |
| **Touch** | Novatek NVT-ts over SPI @ 13.6 MHz |
| **PMIC / charger** | MT6358 + Richtek **RT9471** (i2c 0x53) |
| **Modem** | integrated LTE (MT6768), CCCI/CLDMA link to the AP |
| **Connectivity** | MT6631 CONNSYS (Wi-Fi/BT/FM/GNSS) |
| **Audio** | MT6358 codec + external speaker amp on **GPIO 39** |
| **Sensors** | accel/light/prox/step — all behind the MTK SCP |

Full inventory with register bases, IRQs, GPIOs and I2C maps:
[`docs/hardware.md`](docs/hardware.md) ·
[`docs/reference/hardware-inventory.md`](docs/reference/hardware-inventory.md)

---

## Reverse-engineering highlights

These are the parts we are most proud of — each one was a hard wall at some point.

- **The phone arrived with every NVRAM partition erased.** `nvram`, `nvdata`, `nvcfg`,
  `persist`, `protect1/2` all read back as zero. We decoded the MediaTek NV file
  format (`NV0S_000`, LID `0xF00A`), proved the records are encrypted with a modem-side
  key derived from OTP, and restored the IMEIs through the **modem's own META API**
  rather than by patching files. → [`docs/imei-restore.md`](docs/imei-restore.md)
- **Found the real META handshake.** The preloader speaks *first*: the host sends
  `METAMETA`, the phone answers `READY` and re-enumerates as `0e8d:202d`. Every guide
  online had the direction backwards. → [`docs/tooling.md`](docs/tooling.md)
- **Bypassed a TEE licensing gate** in the vendor IMEI tool with a one-byte patch
  (`jns` → `jmp`), after proving the licence check is the only TEE consumer in the flow.
- **Ported the CCCI modem driver to mainline 6.18** and traced a bus hang to a gated
  MD EINT clock — fixed by writing `0x21` to `INFRA_AO_MD_SRCCLKENA` in U-Boot before
  the modem boots. → [`docs/modem.md`](docs/modem.md)
- **Identified the panel from a string inside LK** (`nt36525b_hdp_dsi_vdo_txd_boe_ke7`)
  and reconstructed its power/reset/bias wiring (GPIO 45, ENP 153, ENN 152).
- **Ran the whole Windows-only MTK toolchain headlessly** through a QEMU guest agent
  and synthetic input — no clicking screenshots by hand.
  → [`docs/tooling.md`](docs/tooling.md)

---

## Repository map

```
docs/                 curated documentation (start here)
  ├── overview.md     goals, constraints, results
  ├── reproduce.md    THE step-by-step guide (any device state)
  ├── firmware.md     exact build id, image manifest + SHA-256 verifier
  ├── dual-boot.md    Android on eMMC + Linux on SD (AVB findings)
  ├── sources.md      where to obtain firmware, tools and vendor source
  ├── hardware.md     board map, GPIO/I2C/IRQ reference
  ├── hardware-matrix.md  per-component driver matrix (chips, buses, gaps)
  ├── boot-chain.md   BROM → LK → U-Boot → Linux
  ├── linux-bringup.md kernel, DT, display, touch, USB, power
  ├── modem.md        CCCI/CLDMA port and the EINT fix
  ├── imei-restore.md NV format, META, TEE bypass, legality
  ├── android.md      stock ROM, root, debloat, dialer
  ├── tooling.md      mtkclient wrappers, META, VM automation
  ├── roadmap.md      remaining gaps + exact extraction methods
  ├── upstream-strategy.md  future-kernel maintenance plan
  ├── legal.md        ownership, IMEI law, firmware copyright
  └── reference/      raw research logs & inventories (deep detail)
patches/              our kernel + U-Boot changes (mainline + 4.19 Android), apply-ready
configs/              exact kernel and U-Boot .config files (incl. 4.19 v113)
dts/                  stock (decompiled), mainline and porting device trees
hardware/             partition table + dumps, with regeneration script
tools/                flashing, backup, hardware extraction, META, VM automation
cellular-port/        CCCI/CLDMA driver ported to mainline 6.18
```

### Bring your own device

Nothing here depends on our specific unit. The two scripts that make the repo
portable are:

```bash
./tools/extract-hardware.sh     # regenerate every hardware dump from YOUR phone
./tools/backup-partitions.sh    # full GPT + partition backup over BROM
```

Firmware is not hosted (copyright); [docs/firmware.md](docs/firmware.md) gives the
exact build ID, per-image SHA-256 hashes and a verifier so you can confirm your own
download is the right one.

---

## Quick start

If your phone still boots Android and you only want the Linux install:

```bash
git clone https://github.com/imaazkhalid/tecno_ke7_linux_port
cd tecno_ke7_linux_port
# read docs/reproduce.md first — it lists the prerequisites and the risks
```

If your phone is bricked, start with [`docs/reproduce.md`](docs/reproduce.md) §2
(“Recover from any state”).

> ⚠️ **Unlocking the bootloader wipes the device and voids the warranty. Flashing the
> wrong partition can brick it permanently. You are responsible for your own hardware.**
> Read [`docs/legal.md`](docs/legal.md) before you start.

---

## Documentation

Start at [`docs/index.md`](docs/index.md) for the full map, or jump straight to:

- **[Reproduce the port](docs/reproduce.md)** — from stock Android, from a brick, or from a wiped device
- **[Hardware reference](docs/hardware.md)** — everything we measured
- **[Modem deep dive](docs/modem.md)** — CCCI, CLDMA and the clock-gating bug
- **[IMEI restoration](docs/imei-restore.md)** — the NV format and the META protocol
- **[Sources and provenance](docs/sources.md)** — where to obtain firmware, tools and vendor source
- **[Raw research log](docs/reference/hardware-research.md)** — the unfiltered engineering notebook

---

## Legal & ethics

This repository contains **no proprietary firmware, no vendor binaries and no leaked
source code**. It documents methods and contains our own code, device-tree fragments
and measurements. Restoring the IMEI of a device **you own** is legitimate in many
jurisdictions, but it is regulated in some — and changing another device's IMEI is
illegal nearly everywhere. Read [`docs/legal.md`](docs/legal.md).

Tecno, MediaTek, Arm and their logos are trademarks of their respective owners. This
project is not affiliated with or endorsed by any of them.

## License

MIT — see [LICENSE](LICENSE). Reuse it, fork it, improve it.
