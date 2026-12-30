#!/system/bin/sh
# Tecno KE7 (4.19 downstream kernel) UI smoothness / printk fixes.
#
# Original stock cmdline: console=ttyS0,921600n1 printk.disable_uart=0
# Stock printk:  console loglevel 7 (all messages, incl. MTK sched-rt debug)
# The kernel emits ~300 "[name:rt&]sched:" debug lines/s from the RT HWC thread.
# At 921600 baud the UART blocks printk callers, stalling
# DISP_IOCTL_PREPARE_INPUT_BUFFER for up to 3.5 s and pegging composer CPU.
#
# Runs in Magisk post-fs-data, before zygote/SurfaceFlinger start, so Android
# sees a quiet console from startup. Only the console loglevel changes; all
# messages still go to the kernel ring buffer (dmesg/logcat -b kernel).
echo 1 4 1 7 > /proc/sys/kernel/printk

# PixelOS/PHH enables both SF GL and HWC backpressure by default.  On this
# device the GPU-composition (client composition) backpressure path makes
# SurfaceFlinger skip every other vsync ("wouldBackpressure=true"), so the
# Pixel Launcher home screen/wallpaper swipe runs at 30 Hz and waits ~30 ms
# for buffer release.  Disable backpressure before SurfaceFlinger starts.
resetprop debug.sf.enable_gl_backpressure 0
resetprop debug.sf.enable_hwc_backpressure 0
resetprop persist.sys.phh.enable_sf_gl_backpressure 0
resetprop persist.sys.phh.enable_sf_hwc_backpressure 0

# PHH disables MediaTek's GED KPI frame reporting by default.  With it off,
# libgui never feeds frame/fence timing to GED (ged_kpi stays 0 and GPU DVFS
# has no frame data).  Enable it before zygote/SurfaceFlinger start.
resetprop persist.sys.phh.mtk_ged_kpi 1

# Keep Pixel Launcher/SystemUI blur effects off on this low-end GPU; blur is a
# major per-frame GPU cost and is irrelevant to the requested animations.
resetprop persist.sysui.disableBlur 1

LOG=/data/adb/ke7_smooth_fix.log
echo "$(date) printk=$(cat /proc/sys/kernel/printk) sf_gl=$(getprop debug.sf.enable_gl_backpressure) sf_hwc=$(getprop debug.sf.enable_hwc_backpressure) ged_kpi=$(getprop persist.sys.phh.mtk_ged_kpi) disable_blur=$(getprop persist.sysui.disableBlur)" >> "$LOG" 2>&1
