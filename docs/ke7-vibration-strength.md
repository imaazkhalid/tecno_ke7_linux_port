# Stronger vibration on Tecno KE7 (MT6768 / MT6358)

The stock KE7 vibration feels weak because the vendor DT overlay caps the motor at
3.0 V and treats every short haptic tap as a 25 ms pulse. Android's vibration-intensity
sliders cannot raise the motor amplitude on this vendor stack — the change has to be
made in the DT overlay read by the stock 4.14 `mtk_vibrator` driver.

## Why the Android settings do nothing

- Vendor vibrator HAL is HIDL 1.0:
  `/vendor/bin/hw/android.hardware.vibrator@1.0-service` loads the legacy
  `vibrator.default.so` (AOSP `vibrator.c`), which only writes decimal duration to
  `/sys/class/leds/vibrator/duration` and `1`/`0` to
  `/sys/class/leds/vibrator/activate`. There is no amplitude or voltage interface.
- `dumpsys vibrator_manager` reports `VibratorInfo{... mCapabilities=[] ...
  mHapticChannelMaxVibrationAmplitude=0.0}` — the framework's `VibrationScaler`
  only scales amplitude when the HAL supports amplitude control, so
  `vibration_intensity_*` / Settings sliders have no physical effect.
- The LED class is registered by `downstream-src/drivers/misc/mediatek/vibrator/`
  (`odm:vibrator@0`). The running 4.14 kernel exposes only `activate`, `state`,
  `duration` and generic LED attributes; `brightness` is not used.

## Stock hardware values (from DTBO)

The DTBO overlay (`fragment@2/__overlay__/vibrator@0`, same node in
`dts/vendor-stock.dts` and `dts/ke7_dtbo.dts`) sets:

```dts
vibrator@0 {
    compatible = "mediatek,vibrator";
    vib_timer = <25>;   /* 0x19: minimum pulse, ms */
    vib_limit = <9>;    /* 0x09 */
    vib_vol   = <11>;   /* 0x0b: MT6358 RG_VIBR_VOSEL = 3.0 V */
};
```

`mtk_vibrator` (stock 4.14) maps `vib_vol` directly into MT6358 PMIC register
`0x1e44` bits `[11:8]` (`PMIC_RG_VIBR_VOSEL`, from `upmu_hw.h`). The driver comment
lists the supported codes: `0=1.2V, 1=1.3V, 2=1.5V, 4=1.8V, 9=2.8V, 10=2.9V,
11=3.0V, 13=3.3V`. Regulator constraints report `1200–3300 mV`, so `3.3 V` is the
supported maximum.

In `vibrator_enable()`, a requested duration `>=10 ms` and below `vib_timer` is
replaced by `vib_timer`; anything above is used as-is (clamped to 15 s). Stock
`dmesg` shows `[vibrator]cancel hrtimer, cust:25ms, value:20, ...` and PMIC debugfs
shows `Reg[0x1e44]=0xb00` (code 11 = 3.0 V).

## Applied change (2026-12-28)

Two bytes in the current KE7 DTBO image:

| DT property | Stock | Patched | Effect |
|---|---|---|---|
| `vib_timer` | 25 ms (`0x19`) | 45 ms (`0x2d`) | short taps/typing/fingerprint clicks pulse ~1.8× longer |
| `vib_vol` | 11 = 3.0 V (`0x0b`) | 13 = 3.3 V (`0x0d`) | motor driven ~10 % harder |

Only those 4-byte values change (bytes `0x627` and `0x647` in the 8 MB dtbo
partition); every other byte is identical.

### Reproduce / adjust

`tools/ke7-vibrate-boost.py` parses the DTBO header and FDT structure, finds
`vibrator@0`, and patches the two properties in a copy (it preserves the 8 MB
partition layout and works with any stock KE7 dtbo image):

```bash
# dtbo_stock.img: raw dump of /dev/block/by-name/dtbo (e.g. stock: 3e84168c...)
python3 tools/ke7-vibrate-boost.py dtbo_stock.img dtbo_vibstrong.img
# optional: --timer-ms 35 --volsel 11 (back to 3.0 V)

# LK fastboot is required; fastbootd cannot open the dtbo partition.
adb reboot bootloader
fastboot flash dtbo dtbo_vibstrong.img
fastboot reboot
```

Current checkpoint `backup/checkpoint-gsi-derpfest14-smooth-20261228/raw/dtbo.img`
already contains the patched image (`sha256 89a3c1c3...`); the stock image is
`backup/dtbo_android_20261031.bin` (`3e84168c...`). Restoring the checkpoint restores
the boosted dtbo; to revert manually, flash the stock dtbo in LK fastboot.

### Verify on device (`su`)

```text
od -An -tx1 /proc/device-tree/odm/vibrator@0/vib_timer   # 00 00 00 2d (45)
od -An -tx1 /proc/device-tree/odm/vibrator@0/vib_vol     # 00 00 00 0d (13)
cat /sys/kernel/debug/mtk_pmic/dump_pmic_reg | grep -o 'Reg\[0x1e44\]=0x[0-9a-f]*'
# -> Reg[0x1e44]=0xd00   (code 13 = 3.3 V)
```

Trigger test:

```text
echo 20 > /sys/class/leds/vibrator/duration
echo 1  > /sys/class/leds/vibrator/activate
# dmesg: [vibrator]cancel hrtimer, cust:45ms, value:20, ... (stock logged cust:25ms)
```

A 20 ms request with the patched DT stays active for ~45 ms (measured 63 ms with
shell-process overhead in a polling loop).

## Notes

- No kernel, Magisk module, or framework change is involved; it is a two-byte DTBO edit
  and survives reboots.
- `vib_timer` only raises the floor for short pulses; long ringtone/notification
  patterns (>45 ms) keep their original durations. Max is the driver's 15 s clamp.
- 3.3 V is the MT6358 LDO's configured maximum (`max_microvolts=3300000`), and the
  driver retains its over-current interrupt handler (`vibrator_oc_handler`). If the
  feel is too harsh, rebuild with `--timer-ms 35 --volsel 11` and flash again.
- The stock 4.19 port kernel does not include this vendor vibrator driver; this tweak
  is specific to the Android 4.14 stock-kernel environment.
