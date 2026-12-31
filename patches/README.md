# Patches, configs and DTS for the KE7 ports

Everything needed to rebuild the mainline 6.18 kernel/U-Boot port **and** the
Android 4.19.325 downstream kernel (PixelOS 16.2) for the KE7 from public trees,
without shipping vendor firmware.

**Source-of-truth policy (updated 2026-12-29):** the working trees live in the
local, gitignored `linux/`, `u-boot/` and `dts/` directories; this repo stores
apply-ready copies that were regenerated and verified against those trees.

## Base repositories

| Tree | Base URL | Branch | Base commit | Local head |
|---|---|---|---|---|
| Linux | `https://github.com/mt6768-mainline/linux` | `6.18` | `c75a6bdd2a48359f1f099e5dc26859a4e8a6613d` (`origin/6.18`) | `ffb1c4fa8` + working-tree changes in `0011` |
| U-Boot | `https://github.com/mt6768-mainline/u-boot` | `master` | `0f587c97b74dbc161769a82b63249948eb15e143` (`origin/master`) | `35c51953b` + working-tree changes in `0005` |

> The forks already contain the shared MT6768 SoC/U-Boot support that is not in
> `torvalds/linux` or `source.denx.de/u-boot`. Apply the series to the forks at the
> base commits above, not to a fresh upstream tag. The former, incomplete
> `kernel-patches/ke7-mainline/` directory was migrated here on 2026-12-29.

## Android 4.19 downstream kernel series (PixelOS 16.2)

The working Android 16 build uses the LineageOS 4.19.325 MT6768 kernel, kept as a
9-patch series in `downstream-4.19/` (base `9aa3fdfd82e9`, branch
`lineage-24.0`; patch-applied tree verified identical to local head
`df0021441345`). The exact live config is
`../configs/ke7-4.19-clang.config`; apply/build/pack steps and the LK 10 MB
payload limit are in [`../docs/ke7-4.19-source.md`](../docs/ke7-4.19-source.md).

## Contents

| Path | What it is |
|---|---|
| `downstream-4.19/0001-*.patch` … `0009-*.patch` | complete 4.19.325 Android kernel series: bring-up, camera, CPU DVFS, GED/touch boost, dual-channel OCP81375 flashlight |
| `linux/0001-*.patch` … `0010-*.patch` | ten committed KE7/MT6768 patches on the fork (ADC/battery/PMIC/board DTS/SIM hot-plug) |
| `linux/0011-ke7-drm-panel-touch-spi-and-poweroff.patch` | working-tree patch: NT36525B panel binding/driver + DT panel/mmc1 nodes, Novatek SPI touch fixes, MT6358 poweroff driver rework |
| `u-boot/0001-*.patch` … `0004-*.patch` | committed U-Boot fork changes (serial_memlog, MT6768 board/DRAM/reserved-memory, KE7 EFI boot) |
| `u-boot/0005-ke7-board-bootcmd-and-efi-tweaks.patch` | working-tree U-Boot changes: KE7 board config, SD-card `bootcmd`, EFI/DRAM tweaks |
| `../configs/linux-6.18-ke7.config` | exact Linux `.config` from the working tree (`sha256 09b9d881…`, synced 2026-12-29) |
| `../configs/ke7_defconfig` | saved minimal defconfig (`sha256 e6103607…`, copied from `linux/defconfig`) |
| `../configs/u-boot-ke7.config` | exact U-Boot `.config` (`sha256 9f337f5c…`, synced 2026-12-29; SD bootcmd) |
| `../dts/mainline-mt6768-tecno-ke7.dts` | board DTS, synced from `linux/arch/arm64/boot/dts/mediatek/mt6768-tecno-ke7.dts` (`sha256 2e459881…`) |

## Apply and build

```bash
# Linux
git clone -b 6.18 https://github.com/mt6768-mainline/linux
cd linux
git checkout c75a6bdd2a48359f1f099e5dc26859a4e8a6613d
for p in ../patches/linux/*.patch; do git apply "$p"; done
cp ../configs/linux-6.18-ke7.config .config
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- olddefconfig
make ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc) Image dtbs

# U-Boot
git clone -b master https://github.com/mt6768-mainline/u-boot
cd u-boot
git checkout 0f587c97b74dbc161769a82b63249948eb15e143
for p in ../patches/u-boot/*.patch; do git apply "$p"; done
cp ../configs/u-boot-ke7.config .config
make ARCH=arm CROSS_COMPILE=aarch64-linux-gnu- olddefconfig
make ARCH=arm CROSS_COMPILE=aarch64-linux-gnu- -j$(nproc)
```

Or run `APPLY=1 ./tools/check-kernel.sh /path/to/linux`.

### Verification performed (2026-12-29)

- Created temporary detached worktrees at `origin/6.18` (Linux) and
  `origin/master` (U-Boot).
- Applied every patch in `patches/linux/` and `patches/u-boot/` with `git apply`:
  all applied cleanly.
- Compared every changed/added file in both worktrees against the local working
  trees (`linux/`, `u-boot/`): byte-identical, including the new panel driver,
  binding and DTS nodes. Temporary worktrees were then removed.

## What each Linux patch set changes

- `0001`–`0003`: MT6358/MT6359 auxadc fixes (ready bit mask, 12-bit resolution scale,
  VBAT resistor ratio).
- `0004`–`0005`: `generic-adc-battery` no phantom charging; OCV-table capacity.
- `0006`: battery + fuel gauge DT for Xiaomi Redmi 9 (`mt6769t-xiaomi-common.dtsi`).
- `0007`–`0008`: MT6358 MFD IRQ offset fix and unserviced-IRQ storm mask.
- `0009`: initial KE7 board DTS (`mt6768-tecno-ke7.dts` + Makefile).
- `0010`: SIM1 hot-plug EINT descriptor and pinctrl/RF clock details in the KE7 DTS.
- `0011`: `panel-novatek-nt36525b` binding + driver, DSI panel and SD (`mmc1`) DT
  nodes, Novatek NVT-ts SPI transport fixes, MT6358 poweroff driver rework.

## Not included (on purpose)

- Firmware images and vendor blobs (copyrighted; see `../docs/firmware.md`).
- Vendor modem firmware source; the CCCI driver port is in
  [`../cellular-port/`](../cellular-port) (GPL-2.0) and is not part of this patch
  series.
- Device dumps (`hardware-dump/`, `ke7_dump/`, backups) — regenerate from your own
  phone with [`../tools/extract-hardware.sh`](../tools/extract-hardware.sh).
