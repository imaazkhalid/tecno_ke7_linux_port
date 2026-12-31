#!/system/bin/sh
# KE7 workaround: Pixel Launcher on this GSI renders home-screen icons with a
# square (sharp) mask on every fresh launcher process start (boot or launcher
# restart), even though the saved preference `icon_shape_model` is correct
# (e.g. "circle"). Toggling icon shape in Settings -> Wallpaper & style ->
# Icons -> Shape -> Apply fixes it until the next launcher restart.
#
# This script does the same re-apply automatically: after boot + first unlock
# (CE storage available, launcher running) it toggles the shape through the
# launcher's own customization provider (LauncherCustomizationProvider,
# authority com.google.android.apps.nexuslauncher.grid_control): set a
# different shape, then set the user's saved shape back. The provider update
# is the exact path the Settings picker uses.
#
# Log: /data/local/tmp/ke7_icon_shape.log
PATH=/system/bin:/system/xbin:/vendor/bin:/product/bin:/system_ext/bin:$PATH
AUTH=com.google.android.apps.nexuslauncher.grid_control
LOG=/data/local/tmp/ke7_icon_shape.log

# wait for boot to complete
i=0
while [ "$i" -lt 900 ]; do
    [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ] && break
    i=$((i + 1))
    sleep 2
done

# wait for first unlock (credential-encrypted storage available)
# NOTE: on this GSI the property value is "1", not "true".
i=0
while [ "$i" -lt 900 ]; do
    ce="$(getprop sys.user.0.ce_available 2>/dev/null)"
    [ "$ce" = "1" ] || [ "$ce" = "true" ] && break
    i=$((i + 1))
    sleep 2
done

# wait for the launcher process + its customization provider to answer.
# Only run `content query` while the launcher is actually running: each
# call spawns an ART process, so skip the poll otherwise.
cur=""
i=0
while [ "$i" -lt 180 ]; do
    if ! pidof com.google.android.apps.nexuslauncher >/dev/null 2>&1; then
        sleep 2
        i=$((i + 1))
        continue
    fi
    cur=$(content query --uri "content://$AUTH/shape_options" 2>/dev/null \
        | grep 'is_default=true' \
        | sed -n 's/.*shape_key=\([a-zA-Z_0-9]*\).*/\1/p' | head -1)
    [ -n "$cur" ] && break
    sleep 2
    i=$((i + 1))
done

if [ -z "$cur" ]; then
    echo "$(date +%H:%M:%S) icon shape: provider did not answer, giving up" >> "$LOG"
    exit 0
fi

# toggle to a different shape then back to the user's saved shape
if [ "$cur" = "circle" ]; then tmp=square; else tmp=circle; fi
R1=$(content update --uri "content://$AUTH/shape" --bind "shape_key:s:$tmp" 2>&1)
sleep 2
R2=$(content update --uri "content://$AUTH/shape" --bind "shape_key:s:$cur" 2>&1)
echo "$(date +%H:%M:%S) icon shape re-applied: $cur -> $tmp -> $cur (rc1='$R1' rc2='$R2')" >> "$LOG"
