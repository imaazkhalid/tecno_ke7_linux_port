#!/system/bin/sh
# Start the diagnostics dumper as soon as /data is mounted and decrypted.
MODDIR=${0%/*}
if [ -x "$MODDIR/dump.sh" ]; then
	( "$MODDIR/dump.sh" </dev/null >/dev/null 2>&1 & ) &
fi
