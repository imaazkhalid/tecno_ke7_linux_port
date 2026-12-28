# PHH Treble Settings → Transsion features → Enable DT2W

**Short answer:** DT2W only changes the touchscreen gesture node; it does not
touch display composition, SurfaceFlinger, HWC, or GPU frequency. It cannot
explain a display smoothness change, and it did **not** cause the UI crash loop
observed on 2026-12-28 (that was a vSIM-disable experiment; see
`docs/ke7-vsim.md`).

## What the toggle does

The PHH Treble settings app stores the preference `key_transsion_dt2w` and sets:

```text
persist.sys.phh.transsion.dt2w
```

The GSI `vndk.rc` has a property trigger:

```
on property:persist.sys.phh.transsion.dt2w=*
    exec u:r:phhsu_daemon:s0 root -- /system/bin/phh-prop-handler.sh "persist.sys.phh.transsion.dt2w"
```

`phh-prop-handler.sh` accepts only values `1` or `2` and writes `cc<value>` to
`/proc/gesture_function`:

```sh
echo cc${prop_value} > /proc/gesture_function
```

On the KE7 stock 4.14 kernel, `/proc/gesture_function` is the Novatek touch
gesture interface (`[NVT-ts]` driver); `/proc/gesture_state` lists gesture bits
(`w,o,m,e,c,z,s,v,^,>,all,cc`). This configures the touch controller's
double-tap-to-wake gesture. It is unrelated to the display pipeline.

## Observed state on 2026-12-28

- PHH SharedPreferences had `key_transsion_dt2w=false`, while the property was
  `persist.sys.phh.transsion.dt2w=2` (2 is treated as the non-enabled value by
  Transsion toggle scripts; PHH's handler accepts 1 or 2).
- A direct root shell write to `/proc/gesture_function` from the Magisk domain
  gave `Operation not permitted`, while the PHH handler path (via the GSI's
  `phh-prop-handler.sh` with the proper domain) is the intended route.
- No display frame-pacing benefit is expected from this toggle. Any perceived
  smoothness difference after toggling it is likely placebo or from the reboot /
  background load settling. Objective A/B tests of the printk fix were run with
  the display stack unchanged; the real fix is `docs/ke7-smoothness-fix.md`.

## Recommendation

- Leave DT2W off or on purely based on whether you want double-tap wake (minor
  battery cost). It is not a smoothness fix.
- It did not cause the SystemUI `CarrierTextManager` crash; that was triggered by
  the vSIM-disable module changing the phone count from 3 to 2 (now reverted).
