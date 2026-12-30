#!/system/bin/sh
MODDIR=${0%/*}
KO="$MODDIR/system/vendor/lib/modules/imgsensor.ko"
LOG=/data/local/tmp/ke7_camera.log
{
	echo "ke7_camera: loading $KO"
	insmod "$KO" 2>&1
	echo "insmod rc=$?"
	sleep 1
	if [ -e /dev/kd_camera_hw ]; then
		chown root:system /dev/kd_camera_hw 2>&1
		chmod 0660 /dev/kd_camera_hw 2>&1
	fi
	ls -lZ /dev/kd_camera_hw 2>&1
} > "$LOG" 2>&1
