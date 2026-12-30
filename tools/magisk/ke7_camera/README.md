# ke7_camera — load imgsensor.ko

The 4.19 imgsensor subsystem is compiled as a loadable module
(`CONFIG_MTK_IMGSENSOR=m`) so the KE7 camera stack (core + camera_hw + sensor
drivers) does not consume the LK boot-image payload budget. This Magisk module
places `imgsensor.ko` at `system/vendor/lib/modules/imgsensor.ko` and loads it
from `post-fs-data.sh` via `insmod`, before `camerahalserver` starts.

Enabled sensors in `CONFIG_CUSTOM_KERNEL_IMGSENSOR` currently:
`s5k3p9sx_mipi_raw gc8034_mipi_raw gc02m1b_mipi_raw ov02b1b_mipi_raw
gc02m1_mipi_raw gc6153_serial_yuv` (slot 0..4 mapping in `mt6768.dts`
`camN_enable_sensor`; gc8034ext2/ov02b10 drivers still pending).

Build: standard kernel build produces
`out-4.19-clang/drivers/misc/mediatek/imgsensor/src/mt6768/imgsensor.ko`.
Copy that file to `system/vendor/lib/modules/imgsensor.ko` in this module on
the device. The `.ko` binary is not tracked (local build artifact / `.gitignore`
`vendor/` rule).

Verified on v110: module loads (`insmod rc=0`), `/dev/kd_camera_hw` appears,
`dumpsys media.camera` lists Back (Device 0) and Front (Device 1); Aperture
back preview/capture works, front opens/streams/saves a 2448x3264 JPEG (lit
scene quality/orientation check still pending).
