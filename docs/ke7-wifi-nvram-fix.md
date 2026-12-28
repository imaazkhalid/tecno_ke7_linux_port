# Tecno KE7 — fix the permanent "NVRAM WARNING: Err = 0x10" Wi-Fi warning

**Symptom:** Wi-Fi scans show a fake network:

```
ff:ff:ff:ff:ff:ff   2412   0   0.629   NVRAM WARNING: Err = 0x10   [ESS]
```

and `wlan0` gets a random `00:08:22:xx:xx:xx` MAC every boot instead of a stable
one. This happens after the NVRAM was wiped/lost on this unit (the `WIFI` record in
`/mnt/vendor/nvdata/APCFG/APRDEB/WIFI` has zeros at bytes `0x04..0x09`).

## Why patching the nvdata file did not stick

`/mnt/vendor/nvdata/APCFG/APRDEB/WIFI` (2050 bytes) is regenerated/restored by
MediaTek NVRAM machinery after reboot, so direct edits disappear. The vendor
`wlan_assistant` daemon has a proper override file:

- It reads `/mnt/vendor/nvdata/APCFG/APRDEB/WIFI`, prepends `WR-BUF:NVRAM`, and
  sends the buffer to `/dev/wmtWifi`.
- Before sending, it reads `/data/vendor/macwifi` (17-character
  `aa:bb:cc:dd:ee:ff` string, no newline). If present, it overwrites the 6 MAC
  bytes at WIFI NVRAM offset `0x04..0x09` with that MAC.
- `/data/vendor/macwifi` is ordinary userdata, so it survives reboots and is
  included in a `/data` checkpoint.

## Permanent fix

Create `/data/vendor/macwifi` with a stable locally administered MAC (this repo
uses `02:4b:65:37:00:01`):

```bash
adb shell su -c 'printf 02:4b:65:37:00:01 > /data/vendor/macwifi; \
  chown root:system /data/vendor/macwifi; chmod 644 /data/vendor/macwifi; \
  chcon u:object_r:vendor_data_file:s0 /data/vendor/macwifi'
adb reboot
```

Or install `tools/magisk/ke7_wifi_mac.zip` (or the `tools/magisk/ke7_wifi_mac/`
directory) with Magisk/KernelSU/APatch — its `post-fs-data.sh` recreates the
file if missing (e.g., after a data wipe). Manual helper:
`tools/ke7-set-wifi-mac.sh [MAC]`.

The file must be 17 bytes with no trailing newline. Change the MAC in the module
or pass a different one to the helper if you want another locally administered
address.

## Verification (after reboot)

```bash
adb shell 'ip link show wlan0'                    # link/ether 02:4b:65:37:00:01
adb shell 'cmd wifi start-scan; sleep 3; cmd wifi list-scan-results | grep -iE "NVRAM|Err = 0x10"'
# no output -> fake SSID is gone
```

Measured 2026-12-28: `wlan0` reports `02:4b:65:37:00:01` after reboot, Wi-Fi
connects normally, and the fake scan result `NVRAM WARNING: Err = 0x10` is gone.

## Other checks on this device (2026-12-28)

- **Bluetooth MAC:** `00:00:46:00:00:01` from `/mnt/vendor/nvdata/APCFG/APRDEB/BT_Addr`
  (valid default-style address; Bluetooth works, no warning). Left unchanged.
- **keybox TA errors** in dmesg (`keybox ta inner error -14`) are normal on an
  unlocked/GSI device without a valid Widevine keybox; not a hardware fault.
- **Virtual SIM:** the built-in China Unicom vSIM on logical slot 3 is still
  present; disabling it via 3→2 modem count caused a delayed SystemUI crash and
  was reverted (see `docs/ke7-vsim.md`).
- **UI smoothness fix:** `ke7_smooth_fix` (`printk=1 4 1 7`) is active and in
  the checkpoint (see `docs/ke7-smoothness-fix.md`).
