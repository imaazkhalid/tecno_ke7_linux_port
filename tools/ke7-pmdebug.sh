#!/system/bin/sh
# KE7: keep consoles live during suspend/resume + PM device timing logs.
#
# The spontaneous resets (2026-12-31, five kernel resets while idle on the
# charger, screen off) are kernel panics that auto-reboot via panic_timeout=1
# (ATF log: "MTK System Reset", RGU STATUS:0x0 -- the hardware watchdog never
# fired). The panic text was lost every time because consoles are suspended
# across suspend and pstore/ddrsv is dead on this device, so nothing reaches
# the MTK RAM console (expdb kedump).
#
# With console_suspend=N and pm_print_times=1, suspend/resume logs and any
# panic text land in the RAM console and survive the reset via expdb kedump.
echo N > /sys/module/printk/parameters/console_suspend
echo 1 > /sys/power/pm_print_times
echo "$(date +%H:%M:%S) console_suspend=$(cat /sys/module/printk/parameters/console_suspend) pm_print_times=$(cat /sys/power/pm_print_times)" >> /data/local/tmp/ke7_pmdebug.log
