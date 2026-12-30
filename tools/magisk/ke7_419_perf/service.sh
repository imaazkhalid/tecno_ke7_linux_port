#!/system/bin/sh
# Vendor pnpmgr spins at 100% CPU on this 4.19 kernel because
# /sys/power/pnpmgr (and /proc/perfmgr) do not exist. Stop it once Android is up.
i=0
while [ "$i" -lt 180 ]; do
    [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ] && break
    i=$((i + 1))
    sleep 1
done
sleep 2
setprop ctl.stop pnpmgr
sleep 1
if pidof pnpmgr >/dev/null 2>&1; then
    setprop ctl.stop pnpmgr
fi
