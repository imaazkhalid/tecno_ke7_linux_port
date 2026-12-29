#!/system/bin/sh
# Fallback start in late_start if post-fs-data did not run (dump.sh locks itself).
MODDIR=${0%/*}
if [ -x "$MODDIR/dump.sh" ]; then
	( "$MODDIR/dump.sh" </dev/null >/dev/null 2>&1 & ) &
fi
