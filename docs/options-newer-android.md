# Options after the working checkpoint — newer Android, mainline Linux, and the 4.19 port

**Date:** 2026-12-29 (research + workspace exploration; no phone changes made)
**Baseline preserved:** working Android 14 DerpFest QPR1 GSI on stock 4.14.141 kernel +
Magisk 31.1, saved as `backup/checkpoint-gsi-derpfest14-smooth-20261228/`
(verified 68-file manifest). Everything below is about what to try *next*, without
risking that checkpoint.

---

## 1. What we already have

| Asset | State | Where |
|---|---|---|
| Android 14 DerpFest GSI on stock **4.14** | **Daily-driver, hardware working** (camera, Wi-Fi, BT, RIL, fingerprint, sensors, audio); smooth after printk fix | Phone; `backup/checkpoint-...-20261228/` |
| Stock Android 10 firmware | V060 full SP Flash package; V478 factory component set (15/15 verified; factory super.img not downloaded); V472→V478 OTA | `firmware/stock/`, `firmware/stock_retail/`, `firmware/ota/` |
| Mainline **Linux 6.18** port | Boots Arch Linux ARM + Phosh via LK → U-Boot → systemd-boot; SimpleFB, touch, USB gadget, charging work; **archived, not currently flashed** | `linux/`, `u-boot/`, `patches/`, `configs/`, `dts/`, `backup/arch_state_20261025/` |
| Vendor **4.19.325** kernel (LineageOS `lineage-24.0` MT6768 tree) | Builds; parked at v46: reaches kernel init, hangs in cpufreq late init before init/userspace | `downstream-src/`, `out-4.19/`, `out-4.19-clang/`, `flash_images/boot-4.19-*` |
| GSI tooling / backups | `flash-gsi-ke7.sh`, `restore-checkpoint.sh`, image + checkpoint backups | `tools/`, `roms/`, `backup/` |
| Reference project | Same-family Redmi 9 (`lancelot`, MT6769T) mainline 6.18 notes/U-Boot/kernel patches | `mt6768-mainline-notes/` |

Current phone facts checked read-only on 2026-12-29: `ro.treble.enabled=true`,
`ro.vndk.version=29`, `ro.build.version.release=14`, `arm64-v8a`; `super` is 5.24 GB
with system ≈4.66 GB + vendor ≈0.53 GB (~54 MB free inside `super`), A-only, dynamic
partitions.

---

## 2. Why can't we just use the mainline 6.18 kernel for newer Android?

**Short answer:** the mainline kernel is newer than any Android release, but it is a
*desktop Linux* kernel for this phone, not an Android device kernel. It is missing
both the Android kernel interfaces and nearly all of the hardware drivers/HALs that
Android needs. Kernel version is not the blocker; userspace/vendor/kernel contract is.

### 2.1 What "Android on a device" actually requires

A GSI replaces **only `/system`** (`TARGET_NO_KERNEL := true`); the boot image
(kernel + ramdisk), `dtbo`, and `/vendor` stay as they are on the device. On this
phone:

```
Android framework (GSI /system)
        ↓  Binder, SELinux, DMA-BUF fences/heaps, dm-verity, F2FS, etc.
Vendor HALs (/vendor: composer, gralloc, camera, audio, RIL, Wi-Fi, sensors, TEE)
        ↓  vendor ioctls / sysfs / device nodes built for MTK kernel 4.14
Stock vendor kernel 4.14 (mtkfb, ion, mtk_wifi/wmt, CCCI, SCP, TEE, thermal, …)
```

Android's Treble design only guarantees a stable **userspace** HAL boundary; the
vendor HALs themselves still rely on vendor kernel drivers and MTK-specific
interfaces. That is why swapping `/system` for a newer GSI works today: the 4.14
vendor kernel and stock Android 10 vendor partition remain untouched.

### 2.2 State of our mainline kernel against Android's needs

Checked directly in `linux/.config` and the working tree (2026-12-29):

| Requirement | Current mainline config/tree | Needed for Android |
|---|---|---|
| Binder IPC / binderfs | `# CONFIG_ANDROID_BINDER_IPC is not set` | `CONFIG_ANDROID_BINDER_IPC=y` + `binderfs` |
| SELinux | not enabled | `CONFIG_SECURITY_SELINUX=y` (plus policy) |
| dm-verity / device-mapper | not enabled | integrity + AVB/verity support if using vendor/system images |
| F2FS | `# CONFIG_F2FS_FS is not set` | F2FS if mounting Android userdata |
| DMA-BUF heaps / ION | `DMABUF_HEAPS` off | gralloc/graphics/allocators |
| DRM/KMS display | `CONFIG_DRM_SIMPLEDRM=y`, `CONFIG_DRM_MEDIATEK` **off**; panel driver exists only as module; desktop uses bootloader SimpleFB | Mediatek DRM + DSI/panel + composer/gralloc |
| GPU | `CONFIG_DRM_PANFROST=y`, `&gpu` DT node present; last confirmed boot used software rendering, hardware GL unverified | Panfrost + Android graphics stack (Mesa/minigbm/drm_hwcomposer or custom HWC/gralloc) |
| Display panel/backlight | SimpleFB fallback; NT36525B panel driver/binding in `patches/linux/0011`; real DSI/mmsys bring-up still pending | working KMS display + backlight |
| Touch | Novatek SPI touch works | works |
| USB gadget | works (ECM/ACM) | Android adb/MTP/ECM configs + HAL |
| Charger/battery | RT9471 + adc-battery work; last archived boot had charging | Android Health/Battery HAL |
| Wi-Fi/BT | `wifi-port/` vendor stack port in progress; `wlan0` not stable; MT6631/CONNSYS mainline driver absent | full CONNSYS/WMT + HAL |
| Modem/RIL | out-of-tree CCCI port; blocked on U-Boot MD EINT clock fix not yet flashed; userspace FSD/AT scripts | RIL HAL + working modem |
| Audio | codec upstream, machine driver + GPIO39 amp not done | audio HAL |
| Sensors | behind SCP; no mainline drivers | sensor HAL |
| Camera/TEE/fingerprint | not started | camera provider, keymaster/gatekeeper, fingerprint HAL |
| Boot/AVB | LK → U-Boot UEFI → systemd-boot chain; Android expects AVB footer/DTBO format + Android ramdisk | repackaged boot/init flow |

So enabling a few `CONFIG_ANDROID_*` options would still leave the phone without
working display (beyond SimpleFB), GPU acceleration in Android, Wi-Fi, modem, audio,
camera, sensors and fingerprint — i.e. without the parts that make it a phone.

### 2.3 What about running a GSI on mainline with stock Android 10 vendor HALs?

Not practical. Stock Android 10 vendor HALs were compiled against vendor kernel 4.14
interfaces (MTK display/ION/gralloc, audio/DSP, camera/ISP, CONNSYS Wi-Fi/BT,
CCCI/RIL, SCP sensors, Trustonic TEE). Mainline replaces those with generic Linux
subsystems (DRM, ALSA, V4L2, cfg80211, etc.), so the vendor HALs would fail to talk
to the hardware. Even if you enabled binder/SELinux/DMA-BUF heaps, you would have
to write a complete new **open vendor** (new HALs + VINTF + SELinux policy) and
finish the missing mainline drivers.

Known projects in 2026 confirm this split:

- **Mainline + unmodified Android GSI with a new open vendor** exists on some
  devices (e.g. Galaxy J5 2016 on mainline 6.12/LineageOS 22; Galaxy Tab S3 mainline
  7.3; Galaxy S10+ mainline 7.2/Android 16; Galaxy Tab A 2016/SM-T290 with a full
  LineageOS mainline stack). They all replace the vendor HALs with Mesa/Panfrost,
  `drm_hwcomposer`, `minigbm`, custom audio/BT/sensor HALs and years of board work;
  most still lack RIL/camera. **No MT6768 open-vendor Android GSI exists.**
- **Halium / libhybris / Ubuntu Touch** keeps the **vendor Android kernel** and runs
  an Android container for HALs — not mainline. Recent 2026 MT6768-family Halium
  ports (e.g. Realme Pad/MT8786 Ubuntu Touch 13) still use a **4.14** kernel.
- **Waydroid** is an LXC container sharing the Linux kernel with its own
  LineageOS-based Android image (still Android 13-based in current docs; 1.6.3 added
  initial Android 16 image support). It is not a booted GSI, uses host DRM/GPU, and
  does **not** provide the stock vendor HALs/RIL/camera. On our arch port it is
  blocked as a practical daily option by SimpleFB/no verified GPU acceleration and
  no Wi-Fi/audio; even after fixing those it would give Android *apps*, not a phone.

**Bottom line:** mainline 6.18 is a great Linux desktop kernel and should stay the
Linux-port track; it cannot be dropped into Android to get a newer phone OS. Making
it Android-capable means either finishing a full open-vendor stack (extreme effort)
or using it only as the Linux host for Waydroid/containers after the missing drivers
work.

### 2.4 Why port 4.19 rather than go straight to a 6.x/7.x Android kernel?

This is not a version-number shortcut; it is a choice of **which driver/vendor
stack is compatible**:

- **What the 4.19 port is:** `downstream-src/` is LineageOS'
  `android_kernel_xiaomi_mt6768` tree (`lineage-24.0`, Linux **4.19.325**). It
  already contains the MediaTek vendor drivers (display/HWC, GPU, audio, camera,
  Wi-Fi/Bluetooth/CONNSYS, CCCI/modem, SCP, TEE, thermal, PMIC, etc.) and
  MT6768-family board support. It is an **Android vendor kernel**, just a newer
  downstream base than stock 4.14. Our remaining work is board bring-up (currently
  the cpufreq late-init hang at mark 107), not writing all of Android's hardware
  stack from scratch. MT6768-family phones (Redmi 9/Note 9, `lancelot`/`merlinx`)
  ship official LineageOS 23.2/24.0 (Android 16/17) on maintained **4.19** trees
  with backported BPF/netd/kernel fixes.
- **Why a 6.x/7.x "Android kernel" is much harder here:**
  1. **GKI/Android Common Kernels are not generic hardware kernels.** GKI
     (kernel 5.10+ for Android 12+ launches) contains generic core code plus a
     stable KMI, **not** MT6768 clocks/PMIC/display/DSI panel/GPU/ISP/CCCI/CONNSYS/
     SCP/TEE drivers. Those are delivered as vendor kernel modules built against
     one specific GKI KMI by the SoC vendor. No MTK GKI modules exist for MT6768,
     and the 4.14 vendor modules cannot be loaded into a 6.x/7.x kernel.
  2. **Stock Android 10 vendor HALs need the vendor kernel interfaces.** Even if
     we replaced the kernel with mainline 6.18 or an ACK 6.x/7.x, stock `/vendor`
     HALs still issue MTK-specific ioctls/sysfs/device nodes (`mtkfb`, ION,
     `wmt`/CONNSYS, CCCI, SCP, TEE, MTK power/thermal, etc.). We would need a new
     open vendor stack (Mesa/Panfrost, drm_hwcomposer, minigbm, AIDL audio/sensors/
     radio/camera/health, SELinux/VINTF policy) — the open-vendor work on other
     phones took years and still often lacks RIL/camera.
  3. **The mainline 6.18 port is a desktop kernel, not an Android kernel.** Its
     current config has no binder, SELinux, dm-verity, F2FS or DMA-BUF heaps;
     `DRM_MEDIATEK` is off (SimpleFB only); Wi-Fi/BT, modem, audio, sensors, camera
     and fingerprint are missing or work-in-progress. Porting all missing drivers
     to mainline/GKI is a multi-year SoC-enablement project with no MT6768
     precedent — much larger than finishing 4.19 board bring-up.
  4. **Boot/partition format and ABI expectations** differ: GKI boot images and
     vendor_boot/vendor_dlkm layouts don't match a 2020 non-GKI MTK device; GKI
     requires vendor module signing/KMI matching and is aimed at Android 12+
     launch devices, not pre-GKI Android 10 hardware.
  5. **Not enough payoff for Android 16/17 GSIs:** 4.19 is still below AOSP's
     unpatched `netbpfload` floors (5.4/5.10/5.15), so 4.19 also needs community
     BPF/backports (already present in the LineageOS 4.19 trees). Going to 6.x
     removes that BPF issue but replaces it with the far larger driver/HAL problem.
- **When 6.x/7.x would make sense:** only as a long-term **mainline Linux**
  project (finish DRM/DSI panel, Panfrost, Wi-Fi/BT CONNSYS, audio, modem CCCI,
  sensors, then possibly Waydroid or a new open Android vendor). If the immediate
  goal is newer Android with working camera/RIL/Wi-Fi/sensors, 4.19 is the
  realistic Android kernel path; 6.18 remains the separate Linux desktop path.

---

## 3. Other options for newer Android

### 3.1 What newer GSI versions actually require

Android's GSI release notes and AOSP `NetBpfLoad.cpp` impose kernel-version checks
for BPF loading; if failed, netd/connectivity can break/bootloop. TrebleDroid and
community GSI builders patch these checks to warnings for old kernels.

| Android version | AOSP `netbpfload` kernel floor (unpatched) | Notes for KE7 (stock 4.14) |
|---|---|---|
| Android 14 | works today on KE7 | current checkpoint, proven |
| Android 15 | **4.19** | needs TrebleDroid/community BPF relaxation on 4.14; old/stale builds |
| Android 16 (QPR2) | **5.4**; QPR2/25Q4 **5.10** | current legacy sweet spot with community builds that patch the gate; still 64-bit and arm64_bgN EXT4 |
| Android 17 (2026) | **5.10**, later 5.15 | community GSIs exist (Dec 2026) but first builds; experimental |
| Android 18 | beta only (Dec 2026) | not for daily use |

Important constraints for a 4.14, Android-10-launch, A-only Treble phone:

- GSI is **system-only**; vendor stays stock Android 10 (`VNDK 29`). Use **EXT4**
  images, not EROFS (EROFS needs kernel 5.4+ and newer builders drop VNDK 28/29).
- The GSI must keep VNDK 28/29 compatibility (TrebleDroid old builds / Doze-off
  VNDK 28–34 builds). `ro.treble.enabled=true`, `ro.vndk.version=29` verified on
  KE7, but vendor linker isolation should be confirmed before first flash.
- MTK 4.14 BPF quirks are real: recent reports on MT6768/MT6771 4.14 include
  `BpfMaps` init `EINVAL`, `netd.o` load failures, VPN crashing system_server.
  Community Android 16 QPR2 builds with relaxed BPF and EXT4 are the best bet.
- No public report of Android 15/16/17 on a KE7 exists; current TrebleDroid wiki
  still documents only Android 14 DerpFest (June 2024).
- GKI policy does **not** block KE7: GKI is a launch requirement for Android 12+
  devices with 5.10+ kernels; a pre-GKI Android 10 device can keep its old kernel.
  The blockers are userspace/kernel features, not a GKI rule.

### 3.2 Ranked options

| Rank | Option | Effort | Risk | What has to happen / be tested |
|---|---|---|---|---|
| **1** | **Keep the saved Android 14 DerpFest checkpoint as daily driver** | none | none | Already known-good; restore with `tools/restore-checkpoint.sh` |
| **2** | **Try Android 16 QPR2 EXT4 TrebleDroid GSI on stock 4.14** — e.g. Doze-off DerpFest 16.2, PixelOS 16.2, or MisterZtr LineageOS 23.2 (super/`system` resized as needed) | low–medium (1–2 evenings) | medium | Download ext4 `arm64_bgN` image to external drive; verify download hash; `super` has ~54 MB free so delete/recreate `system` logical partition as in `tools/flash-gsi-ke7.sh`; wipe data; test calls/VoLTE, data, Wi-Fi/BT/hotspot, camera, fingerprint, charging, audio, GPS, sensors, VPN/BPF, Magisk, performance. Keep checkpoint; rollback if worse |
| **3** | **Test Android 17 first-build community GSI (Doze-off DerpFest/crDroid/PixelOS A17) on 4.14** | low–medium | medium–high | Only after A16; expect first-build bugs (reported internet/Wi-Fi bug), VNDK 28–34, legacy BPF toggle; not daily |
| **4** | **Finish the 4.19.325 downstream kernel port, then run A16/A17 GSI or build LineageOS** | high (weeks–months) | medium–high | Fix cpufreq late-init hang (v46 stops at mark 107); validate vendor HALs; 4.19 is still below AOSP's 5.4/5.10 netbpfload floors, so TrebleDroid patches/backports are still needed. Precedent: Redmi 9/Note 9 (`lancelot`/`merlinx`, MT6768 family) have official LineageOS 23.2/24.0 on 4.19 with a maintained kernel/full ROM. 4.19 gives a more modern base than 4.14 and is the prerequisite for "Android 16/17 from source" |
| **5** | **Build a device-specific LineageOS/DerpFest ROM from source** (4.14 or fixed 4.19) | very high | high | Existing `transsion-mt6768-devs` tree is only older LineageOS 20 (last push 2024); Xiaomi MT6768 device/vendor trees are references but not drop-in. Only worth it if you want long-term maintenance beyond GSI |
| **6** | **Mainline 6.18 Linux + Waydroid** | high (finish drivers) + medium | medium | Complete DRM panel/backlight, verify Panfrost, Wi-Fi/BT, audio, modem; then enable binderfs/DMA-BUF heaps etc. and run Waydroid. Gives Android apps in a window, not a full phone OS; no stock HAL/RIL/camera |
| **7** | **Mainline 6.18 + Android GSI via new open vendor** | extreme | very high | All missing MT6768 mainline drivers + new HAL/VINTF/SELinux stack + Android boot/AVB integration; no MT6768 precedent. Research project only |
| **—** | **Android 18 beta GSI** | — | — | Do not use for daily use |

### 3.3 Recommended practical order

1. Keep the existing Android 14 checkpoint untouched as the fallback (already done).
2. **If the goal is "newer Android with working phone features now":** test an
   **Android 16 QPR2 EXT4 TrebleDroid/Doze-off GSI** on stock 4.14 first. It is the
   smallest step that can deliver a newer UI/kernel-userspace while keeping the
   working vendor blobs; only after it works consider Android 17.
3. **If the goal is Android 16/17 from source or a long-lived kernel:** resume the
   **4.19.325** port (`out-4.19/`, `downstream-src/`, `flash_images/boot-4.19-*`)
   and compare/fix cpufreq late-init; keep the stock 4.14 checkpoint as rollback.
4. **If the goal is a Linux pocket computer:** continue the **mainline 6.18** port
   (DRM panel/backlight → Panfrost → Wi-Fi/BT → audio → modem → sensors). Do not
   expect it to run stock-HAL Android; Waydroid is the only realistic container
   route after display/GPU/binder/Wi-Fi work.
5. **If both are wanted:** dual-boot is theoretically possible via U-Boot on the SD
   card/ESP, but the current 6-partition Android boot set and AVB rules make each
   switch an atomic reflash (`docs/dual-boot.md`); the Linux state is archived, not
   currently installed.

### 3.4 Before the first newer-GSI experiment

- Backup is already verified (`backup/checkpoint-...-20261228`); do **not** rely on
  dirty `userdata` after flashing; `tools/restore-checkpoint.sh` restores the exact
  state (verified manifest, device partition checks) but full end-to-end sparse
  `super`/`userdata` flash was still untested as of 2026-12-28.
- Use `firmware/stock/`/`backup/` for recovery; never flash preloader/boot0/NV.
- `tools/flash-gsi-ke7.sh` hard-codes `SYSTEM_SIZE=4658950144` (DerpFest 14) and
  wipes data; check the new image size and `lpdump` before flashing. `fastbootd`
  cannot flash `dtbo`/`recovery`/`vbmeta*` (`Could not open partition`) — use LK
  fastboot for those, as `restore-checkpoint.sh` does.
- Keep all new downloads on the external drive under `roms/` (ignored) and record
  their SHA-256; never commit images.

---

## 4. Why mainline is tempting but not a shortcut (summary)

- It boots a modern **6.18** kernel and runs full Arch/Phosh; the phone becomes a
  normal Linux ARM device.
- Android's Treble GSI is only `/system`; stock vendor HALs need MTK vendor kernel
  drivers that mainline does not implement. Newer Android does not change that.
- Mainline config is a desktop config (no binder, SELinux, dm-verity, F2FS,
  DMA-BUF heaps; DRM Mediatek off, SimpleFB only) and hardware coverage is still
  partial (Wi-Fi/BT/modem/audio/sensors/camera/fingerprint missing or work-in-progress).
- Other projects that run Android on mainline either replace the vendor with a new
  open HAL stack (years of work, still often no RIL/camera) or run Android in a
  container (Waydroid/Halium) — neither is a drop-in newer Android phone OS today.

---

## 5. Open questions / device tests

1. Confirm vendor `ld.config` isolation for cross-version GSI (`namespace.default.isolated`).
2. Pick and download a specific Android 16 QPR2 EXT4 arm64_bgN GSI; record hash and
   size; confirm it fits after deleting `product`/recreating `system` in `super`.
3. On first A16 boot: check netd/BPF logs (`BpfMaps`, `netd.o`), calls/VoLTE (MediaTek
   Q-vendor IMS APK), data, Wi-Fi/BT/hotspot, camera, fingerprint, charging, audio,
   GPS, sensors, VPN, encryption, Magisk, smoothness.
4. If A16 is unusable, inspect the exact failure before touching the 4.19 port; some
   failures may be GSI/vendor-interface issues, not kernel-version issues.
5. For 4.19: debug cpufreq late-init hang at mark 107, then test whether vendor
   HALs work and which eBPF/BPF backports are needed for Android 16/17.
6. For mainline: finish DRM panel + backlight, verify Panfrost, then Wi-Fi/BT and
   audio; Waydroid requires binderfs/DMA-BUF heaps/DRM and enough RAM (4 GB).

---

## 6. Sources used for this analysis

- AOSP GSI release notes / docs:
  - https://developer.android.com/topic/generic-system-image
  - https://developer.android.com/topic/generic-system-image/releases
  - https://developer.android.com/about/versions/17/gsi-release-notes
  - https://developer.android.com/about/versions/18/gsi-release-notes
  - https://source.android.com/docs/core/architecture/kernel/android-common
  - https://source.android.com/docs/core/architecture/kernel/generic-kernel-image
  - https://docs.kernel.org/admin-guide/binderfs.html
  - https://source.android.com/docs/core/architecture/kernel/dma-buf-heaps
- AOSP `NetBpfLoad` kernel-version gates / TrebleDroid patching:
  - `platform/packages/modules/Connectivity` `bpf/loader/NetBpfLoad.cpp` (AOSP)
  - https://github.com/TrebleDroid/treble_experimentations/wiki/Generic-System-Image-(GSI)-list
  - https://github.com/TrebleDroid/treble_experimentations/releases
  - https://github.com/MisterZtr/LineageOS_gsi/releases
- Community GSI releases:
  - https://github.com/Doze-off/Derpfest_treble/releases
  - https://github.com/Doze-off/PixelOS_GSI_treble/releases
  - https://github.com/Doze-off/Derpfest_treble/releases/tag/2026-12-04 (A17 first build, VNDK 28–34)
- MTK 4.14/4.19 & MT6768 evidence:
  - https://github.com/TrebleDroid/treble_experimentations/issues/239 (MT6768 4.14 BPF issues)
  - https://wiki.lineageos.org/devices/lancelot (Redmi 9, MT6768 family)
  - https://wiki.lineageos.org/devices/merlinx
  - https://github.com/hataketsu/mt6768-mainline-notes (Redmi 9 mainline 6.18 reference)
  - https://github.com/mt6768-mainline/linux and `/u-boot` (the forks our patches target)
  - https://lists.infradead.org/pipermail/linux-mediatek/2026-November/117283.html (MT6768 SoC upstream series)
  - https://wiki.nura.eco/wiki/MediaTek_Helio_P65_(MT6768) (postmarketOS MT6768 partial status)
- Mainline Android / container approaches:
  - https://docs.halium.org/en/latest/project/Scope.html
  - https://github.com/libhybris/libhybris
  - https://docs.waydro.id/ ; https://github.com/waydroid/waydroid/releases/tag/1.6.3
  - Open-vendor mainline Android examples: `SamuraiArtem/android_device_samsung_j5xnlte`,
    `shyderc/android_device_samsung_gts3`,
    `Redminote11tech/exynos9820-mainline-android`,
    `yarons/gtowifi_lineageos` (community self-reports; cited for existence, not as KE7 proof)
- TrebleDroid Tecno Spark 6 wiki (dated June 2024, only A14 DerpFest documented):
  - https://github.com/TrebleDroid/treble_experimentations/wiki/Tecno-Spark-6
