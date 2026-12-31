#!/system/bin/sh
# KE7 4.19: vendor pnpmgr busy-loops at 100% CPU because /sys/power/pnpmgr is
# not provided by this kernel. init starts it on property:sys.boot_completed=1;
# a one-shot stop can race that start (seen 2026-12-31: pnpmgr ran the whole
# 11:45 boot at ~99% CPU and system_server's watchdog fired at 13:22/13:30).
# Stop it after boot AND keep watching, re-stopping if it ever comes back.
i=0
while [ "$i" -lt 300 ]; do
    [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ] && break
    i=$((i + 1))
    sleep 1
done
sleep 2
(
    while true; do
        if pidof pnpmgr >/dev/null 2>&1; then
            setprop ctl.stop pnpmgr
            killall pnpmgr 2>/dev/null
            sleep 1
            setprop ctl.stop pnpmgr
            echo "$(date +%H:%M:%S) stopped pnpmgr" >> /data/local/tmp/ke7_no_pnpmgr.log
        fi
        sleep 5
    done
) >/dev/null 2>&1 &
