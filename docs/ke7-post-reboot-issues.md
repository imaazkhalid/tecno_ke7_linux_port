# 2026-12-31 afternoon issues (post-v113): findings + fixes

Context: after the deep-suspend reboot fix was replaced by s2idle
(`docs/ke7-spontaneous-reboots.md`), the phone was up 3h45m with no resets.
The following 4 issues were then reported.

## 1. "System UI crashed once" -> system_server watchdog x2

Evidence (`/data/system/dropbox`):
- `system_server_watchdog@1798705346290` (13:22:16): "Blocked in handler on i/o
  thread (android.io) for 200s", io pressure some avg10=46.9 avg60=43.8,
  kswapd active. CPU: system_server 15%, mtkfusionrild 8%, media 5%...
- `system_server_watchdog@1798705808182` (13:29:57): same, 94s, io pressure
  some avg10=48.8; CPU: gms 154%, **pnpmgr 99%**, system_server 73%,
  systemui 37%...
- `SYSTEM_RESTART` dropbox entries at 13:22 and 13:30 (system_server killed
  and restarted by the Watchdog); hard boot at ~13:31 with bootstat
  `reboot,,` (no known reason) -> looks like a "System UI crash" to the user.

Root cause: vendor `pnpmgr` was running at 100% CPU on that boot. init starts
it from `on property:sys.boot_completed=1 -> start pnpmgr`
(`/vendor/etc/init/init.pnpmgr6768_v2.rc`); the one-shot
`98-ke7-no-pnpmgr.sh` stop raced that start, so pnpmgr survived, spinning on
`/sys/power/pnpmgr/*` (missing on this 4.19 kernel). Combined with heavy
gms load / memory pressure this starved system_server's android.io handler
past the 60 s watchdog.

Fix: robust watcher `tools/ke7-no-pnpmgr.sh` installed as
`/data/adb/service.d/98-ke7-no-pnpmgr.sh`: after boot it loops every 5 s
(`pidof pnpmgr` -> `setprop ctl.stop pnpmgr` + `killall`). Verified alive
after the 16:33 reboot (busybox sh pid alive; pnpmgr stopped at 16:34:36).

Also seen: `org.lineageos.mediatek.incallservice` crashed once (13:41:25,
`VolumeChangeReceiver` NPE: `AudioDeviceInfo.getPort()` on null in
`VOLUME_CHANGED_ACTION`). Benign LineageOS-MTK in-call app bug; process
restarts; left enabled (needed for MTK in-call audio).

## 2. Chrome download pauses when screen turns off -> Doze net block

Evidence (event log 15:02-15:15, main log):
- Chrome download progress notifications every ~1 s (15:02:38..15:04:24).
- 15:03:54-15:05:10 DeviceIdle stepped to deep idle:
  `device_idle [5,s:alarm]`, `device_idle_light [7,deep]`,
  `device_idle_on_phase net` (15:05:10.374). Chrome's download notifications
  stopped at exactly that moment; "Download paused" notification (id 1000006)
  appeared.
- Chrome was NOT on the DeviceIdle (battery optimisation) whitelist:
  `cmd deviceidle whitelist | grep chrome` -> nothing (only gms/vending/
  calendar/contacts/downloads). On a Pixel, Chrome is pre-whitelisted.

Fix applied: `cmd deviceidle whitelist +com.android.chrome` ->
`user,com.android.chrome,10187` (Settings -> Apps -> Chrome -> Battery ->
Unrestricted). Persists in /data/system/deviceidle.xml; verified after the
16:33 reboot.

Not the cause: WiFi stays connected through screen-off in our tests
(`SETSUSPENDMODE 1` at SCREEN_OFF is normal; ping kept working for 40 s
screen-off on simulated battery). One disconnect at 16:05:58 was a weak-AP
roam (RSSI -73/-75, reason=3) not reproducible.

## 3. Home-screen icon shape resets to "sharp squares" after reboot

Known facts:
- Framework `android:string/config_icon_mask` resolves to the circle path
  ("M50 0C77.6 ..."), `Settings.Secure.icon_shape` is unset,
  `theme_customization_overlay_packages` has only colour keys.
- Launcher pref `icon_shape_model` = "circle" in
  `/data/user/0/com.google.android.apps.nexuslauncher/shared_prefs/com.android.launcher3.prefs.xml`
  (file mtime 13:33 - written when the user re-picked the shape after the
  13:31 boot).
- Android 16 icon shapes live in Launcher3: `ThemeManager` reads
  `PREF_ICON_SHAPE` (= backedUpItem "icon_shape_model"), `ShapesProvider`
  gives circle/square/four_sided_cookie/seven_sided_cookie/arch,
  `pickBestShape()` falls back to RoundedSquare(0) (= sharp square) for an
  unparsable/unknown mask. Picker writes via GridCustomizationsProxy
  `/shape` update (WallpaperPicker `com.android.customization.picker`
  CustomizationPickerActivity).
- Not yet reproduced after a reboot (phone was PIN-locked; CE prefs are not
  readable before first unlock). Pending: after unlock read
  `icon_shape_model` + screenshot. Suspects: pref read before CE storage
  available, or shapes flag gating at cold boot (ShapesProvider).
- Reboot test: 16:33 reboot, boot_completed 16:34:38, boot scripts verified
  (s2idle, console_suspend=N, pnpmgr watcher, Chrome whitelist).

## 4. Bluetooth range very bad (headphones cut out when phone is upside down)

Context: the unit arrived with **all factory partitions zeroed** (nvram,
nvdata, nvcfg, persist, protect1/2 = 0x00, see `docs/imei-restore.md`), so
Wi-Fi/BT RF calibration data is gone. `/mnt/vendor/nvdata/APCFG/APRDEB/` has
only BT_Addr (valid 00:00:46:00:00:01), GPS, WIFI (2050 B, 1908 zero bytes -
only some template arrays), WIFI_CUSTOM. `/vendor/firmware/WMT_SOC.cfg`:
`coex_wmt_ant_mode=1`, `bt_tssi_from_wifi=3`, `bt_tssi_target=3776`,
`wifi_ant_swap_mode=0`; consys DTS has `wifi_ant_swap_gpio = <&pio 108>`.
`wmt_stp_init_wifi_ant_swap` / `consys_is_ant_swap_enable_by_hwid(pin 108)`
decide antenna path from a hwid pin state.

Status: no measurement yet. No bonded headset on the phone (Bonded devices:
0), phone not BT-discoverable (laptop `bluetoothctl scan on` saw nothing;
`btmgmt find` needs host root). Plan: measure RSSI from laptop (hci0 present:
C8:15:4E:B7:2F:EA) at different orientations/distances once phone is
discoverable or headphones are connected; compare to Pixel 8. If TX is low
everywhere -> missing RF calibration / TSSI config (check WMT_SOC.cfg
`bt_tssi_from_wifi`/`bt_tssi_target`); if orientation-dependent -> antenna
contact/antenna-path (GPIO 108 swap, physical antenna spring).
