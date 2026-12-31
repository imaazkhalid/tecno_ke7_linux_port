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

Fix: `tools/ke7-no-pnpmgr.sh` installed as
`/data/adb/service.d/98-ke7-no-pnpmgr.sh`. First version looped every 5 s
forever (verified alive after the 16:33 reboot). Optimized later the same day:
wait for `boot_completed=1` + 3 s (so init's start trigger has fired), stop
pnpmgr, confirm it stays stopped for ~10 s, then exit — avoids waking the CPU
every 5 s. Verified on the 18:12 clean-v113 boot (`stopped pnpmgr` logged in
`/data/local/tmp/ke7_no_pnpmgr.log`).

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

## 3. Home-screen icon shape resets to "sharp squares" after reboot — REPRODUCED + workaround

Symptom: after boot, home icons are drawn as sharp squares (white square tile with
the un-clipped adaptive icon inside). Toggling the icon shape in Wallpaper & style ->
Icons -> Shape -> Apply fixes them until the next launcher restart.

Diagnosis (all verified on device 16:33-16:42):
- Saved pref is fine: `icon_shape_model` = "circle" in
  `/data/user/0/com.google.android.apps.nexuslauncher/shared_prefs/com.android.launcher3.prefs.xml`,
  unchanged across reboot (mtime 13:33).
- The launcher's own customization provider agrees:
  `content query --uri content://com.google.android.apps.nexuslauncher.grid_control/shape_options`
  -> 5 shapes (circle, square, four_sided_cookie, seven_sided_cookie, arch),
  `shape_key=circle ... is_default=true`.
- Frame after boot: screenshot = sharp-square icons. **Reproduced** by
  `am force-stop com.google.android.apps.nexuslauncher` (fresh launcher
  process = same as cold start): icons square again while pref stays "circle".
- `content update --uri .../grid_control/shape --bind shape_key:s:square`
  (same path the Settings picker uses: LauncherCustomizationProvider /
  GridCustomizationsProxy `/shape` -> LauncherPrefs.put(PREF_ICON_SHAPE))
  -> rounded-square icons; then `shape_key:s:circle` -> circles. Screenshots
  verified each state.
- Setting the pref to empty `""` at runtime -> icons render CIRCLES (fallback
  `config_icon_mask` circle path works), so the cold-start failure is inside
  Pixel Launcher's ThemeManager icon-shape init (iconState / iconShapeData
  race: icons get generated before the real shape is applied, using the
  empty/square default mask), not in our config, not in framework resources.
- Workaround (installed): `/data/adb/service.d/96-ke7-icon-shape-fix.sh`
  (source `tools/ke7-icon-shape-fix.sh`). Waits for `sys.boot_completed=1` and
  CE storage (`sys.user.0.ce_available`, value is `"1"` on this GSI — the
  first version checked only `"true"` and hung 30 min; fixed), waits for the
  launcher process + its `/shape_options` provider, then toggles
  shape -> other -> saved shape via `content update` (log
  `/data/local/tmp/ke7_icon_shape.log`). Verified after the clean v113 boot:
  `18:14:10 icon shape re-applied: circle -> square -> circle`, screenshot
  shows circular icons.
- The framework `android:string/config_icon_mask` resolves to the circle path;
  `Settings.Secure.icon_shape` is unset; `theme_customization_overlay_packages`
  has only colour keys (no overlay involved in icon shape).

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

Measured 2026-12-31 with laptop controller `C8:15:4E:B7:2F:EA` (hci0) and
`btmgmt conn-info` polling (`/tmp/opencode/bt_rssi_log.txt`): KE7 BR/EDR RSSI
near laptop -3…-12 dBm (median -9), -25…-30 dBm when hand-covered; adapter
reports **TX power 8 dBm, max TX power 8 dBm** (Pixel 8 also connected for
reference). A/B TX boost test: Magisk overlay raised `WMT_SOC.cfg`
`bt_tssi_target` 3776 -> 4200 (`bt_tssi_from_wifi=3` kept, stock file backed
up) and rebooted; KE7 reconnected, but `btmgmt` still showed TX power 8/8 and
RSSI stayed -10/-11 dBm near the laptop. Overlay was removed and stock
`WMT_SOC.cfg` (`bt_tssi_target=3776`) restored on the next reboot. No reliable
kernel/config TX boost knob was found; remaining suspects are the missing
factory RF calibration (nvram/nvdata zeroed) or antenna path (GPIO 108 swap).
Phone audio still cuts in hand/pocket; left unchanged.
