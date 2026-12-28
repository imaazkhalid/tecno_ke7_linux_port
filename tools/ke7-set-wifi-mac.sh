#!/system/bin/sh
# ke7-set-wifi-mac.sh — set the persistent KE7 Wi-Fi MAC override.
# Run as root:  adb shell su -c 'sh /path/ke7-set-wifi-mac.sh [MAC]'
# Default MAC: 02:4b:65:37:00:01 (locally administered; no newline in file).
MAC="${1:-02:4b:65:37:00:01}"
case "$MAC" in
  [0-9a-fA-F][0-9a-fA-F]:[0-9a-fA-F][0-9a-fA-F]:[0-9a-fA-F][0-9a-fA-F]:[0-9a-fA-F][0-9a-fA-F]:[0-9a-fA-F][0-9a-fA-F]:[0-9a-fA-F][0-9a-fA-F]) ;;
  *) echo "invalid MAC: $MAC (expected aa:bb:cc:dd:ee:ff)" >&2; exit 2 ;;
esac
mkdir -p /data/vendor
printf '%s' "$MAC" > /data/vendor/macwifi
chown root:system /data/vendor/macwifi
chmod 644 /data/vendor/macwifi
chcon u:object_r:vendor_data_file:s0 /data/vendor/macwifi 2>/dev/null || true
echo "wrote /data/vendor/macwifi = $MAC; reboot (or restart wlan_assistant) to apply"
