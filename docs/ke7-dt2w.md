# PHH Treble Settings → Transsion features → Enable DT2W

**2026-12-31 result — does not work on the KE7 4.19 kernel; feature dropped.**

Tested the real active 4.19 driver
(`drivers/input/touchscreen/mediatek/NT36xxx_HOSTDL_SPI/nt36xxx.c`,
`CONFIG_TOUCHSCREEN_NT36xxx_HOSTDL_SPI=y`; the `NT36672` driver is not
compiled) with kernel builds v114–v116:

- `/sys/touchpanel/double_tap=1` sets `nvt_gesture_flag`; on screen-off the
  driver sends `HOST_CMD 0x13` to `EVENT_BUF_ADDR+0x50`, with the page selected
  (`nvt_set_page`) and the host-command register readback ack `0x00`.
- While "in gesture mode" the chip stops answering SPI reads (FWINFO reads
  `00` instead of `0xA7/18/32`), and **no** touch IRQ (`mt-eint 1 Edge
  NVT-ts`, count unchanged) or gesture packet arrives on real double-taps.
  Screen stays off; power button still wakes normally.
- The stock 4.14 kernel image contains no Novatek wake-gesture symbols
  (`nvt_ts_wakeup_gesture_report` / `nvt_gesture_switch` absent from kallsyms),
  so `/proc/gesture_function` on stock belongs to the Goodix/FocalTech drivers
  built for other panel variants, not the KE7's Novatek driver.
- All experimental kernel edits were reverted; the known-good boot image is
  `boot-4.19-clang-v113-dualflash.img`. `/sys/touchpanel/double_tap` stays 0
  (no service.d script).

**Original note (PHH toggle, stock 4.14 only):** DT2W only changes the
touchscreen gesture node; it does not touch display composition,
SurfaceFlinger, HWC, or GPU frequency. It cannot explain a display smoothness
change, and it did **not** cause the UI crash loop observed on 2026-12-28
(that was a vSIM-disable experiment; see `docs/ke7-vsim.md`).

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

On the KE7 stock 4.14 kernel `/proc/gesture_function` exists, but kallsyms
shows the Novatek driver was built without wake-up gesture functions; the
gesture nodes come from the other touch drivers compiled for panel variants.
The 4.19 downstream driver exposes `/sys/touchpanel/double_tap` instead, which
was tested and does not produce gestures (see top section).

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
