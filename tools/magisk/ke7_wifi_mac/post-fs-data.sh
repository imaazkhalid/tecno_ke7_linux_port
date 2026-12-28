#!/system/bin/sh
# MediaTek wlan_assistant reads /data/vendor/macwifi (17-char aa:bb:cc:dd:ee:ff,
# no newline) and overrides the zero/invalid MAC from nvdata WIFI NVRAM before
# sending the buffer to /dev/wmtWifi. Without it the driver exposes the fake
# scan result "NVRAM WARNING: Err = 0x10" and picks a random MAC each boot.
# File lives in /data, so it survives reboots (and is in the checkpoint image).
# Change MAC here if you want a different locally administered address.
MAC=02:4b:65:37:00:01
D=/data/vendor
if [ -d "$D" ] && [ ! -f "$D/macwifi" ]; then
  printf '%s' "$MAC" > "$D/macwifi"
  chown root:system "$D/macwifi" 2>/dev/null
  chmod 644 "$D/macwifi"
  chcon u:object_r:vendor_data_file:s0 "$D/macwifi" 2>/dev/null
fi
