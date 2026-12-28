#!/system/bin/sh
# Tecno KE7 (stock 4.14.141 kernel) serial-console printk flood fix.
#
# Stock cmdline: console=ttyS0,921600n1 printk.disable_uart=0
# Stock printk:  console loglevel 7 (all messages, incl. MTK sched-rt debug)
# The kernel emits ~300 "[name:rt&]sched:" debug lines/s from the RT HWC thread.
# At 921600 baud the UART blocks printk callers, stalling
# DISP_IOCTL_PREPARE_INPUT_BUFFER for up to 3.5 s and pegging composer CPU.
#
# Runs in Magisk post-fs-data, before zygote/SurfaceFlinger start, so Android
# sees a quiet console from startup. Only the console loglevel changes; all
# messages still go to the kernel ring buffer (dmesg/logcat -b kernel).
echo 1 4 1 7 > /proc/sys/kernel/printk
LOG=/data/adb/ke7_smooth_fix.log
echo "$(date) printk=$(cat /proc/sys/kernel/printk)" >> "$LOG" 2>&1
