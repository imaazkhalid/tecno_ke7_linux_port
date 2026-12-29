#!/system/bin/sh
# KE7 4.19 bring-up diagnostics: dump kernel/userspace logs to persistent /data
# every 10 s from early boot, so they survive a watchdog reset.
# Each boot writes to its own subdirectory keyed by the kernel boot_id.
BASE=/data/local/traces/ke7_419_debug
LOCK=/data/local/traces/ke7_419_debug.lock
PATH=/debug_ramdisk:/sbin:/system/bin:/system/xbin:/vendor/bin:$PATH
export PATH

BOOT_ID=$(cat /proc/sys/kernel/random/boot_id 2>/dev/null | tr -d '-' | cut -c1-12)
[ -n "$BOOT_ID" ] || BOOT_ID="unknown"
OUT="$BASE/$BOOT_ID"

# Recover a stale lock left behind by a reset in an earlier boot.
if [ -d "$LOCK" ]; then
	old=$(cat "$LOCK/boot_id" 2>/dev/null)
	if [ "$old" = "$BOOT_ID" ]; then
		exit 0
	fi
	rm -rf "$LOCK" 2>/dev/null
fi
if ! mkdir "$LOCK" 2>/dev/null; then
	exit 0
fi
echo "$BOOT_ID" > "$LOCK/boot_id"
mkdir -p "$OUT" 2>/dev/null
chmod 0775 "$BASE" "$OUT" 2>/dev/null
echo $$ > "$OUT/pid"
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

logp() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$OUT/progress.log"; }
has_timeout() { command -v timeout >/dev/null 2>&1; }

run_logcat() {
	if has_timeout; then
		timeout 8 logcat "$@" </dev/null
	else
		logcat "$@" </dev/null
	fi
}

{
	echo "=== boot start boot_id=$BOOT_ID ==="
	date
	uname -a
	cat /proc/version
	cat /proc/cmdline
	cat /proc/bootconfig 2>/dev/null
	getprop 2>/dev/null
	echo "=== tombstone dir ==="
	ls -l /data/tombstones 2>/dev/null
} > "$OUT/bootinfo.txt" 2>&1

logp "start pid=$$ boot_id=$BOOT_ID"
dmesg > "$OUT/dmesg_early.txt" 2>&1
cp /proc/last_kmsg "$OUT/last_kmsg.txt" 2>/dev/null
if [ -d /sys/fs/pstore ]; then
	ls -l /sys/fs/pstore > "$OUT/pstore_ls.txt" 2>&1
	cp /sys/fs/pstore/console-ramoops* "$OUT/" 2>/dev/null
fi

i=0
while [ $i -lt 24 ]; do
	sleep 10
	i=$((i + 1))
	logp "iter $i"
	dmesg > "$OUT/dmesg_cur.txt" 2>&1
	run_logcat -d -b all -v threadtime > "$OUT/logcat_cur.txt" 2>&1
	run_logcat -d -b crash -v threadtime > "$OUT/crash_cur.txt" 2>&1
	case $((i % 2)) in
	0)
		cp "$OUT/dmesg_cur.txt" "$OUT/dmesg_$i.txt" 2>/dev/null
		cp "$OUT/logcat_cur.txt" "$OUT/logcat_$i.txt" 2>/dev/null
		cp "$OUT/crash_cur.txt" "$OUT/crash_$i.txt" 2>/dev/null
		ls -l /data/tombstones > "$OUT/tombstones_ls_$i.txt" 2>&1
		cp -r /data/tombstones "$OUT/tombstones_$i" 2>/dev/null
		cp -r /data/anr "$OUT/anr_$i" 2>/dev/null
		chmod -R a+rX "$OUT" 2>/dev/null
		;;
	esac
done
logp "done"
chmod -R a+rX "$OUT" 2>/dev/null
rmdir "$LOCK" 2>/dev/null
trap - EXIT
