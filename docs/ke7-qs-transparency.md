# Opaque notification / Quick Settings shade (DerpFest 14 GSI)

DerpFest's Android 14 GSI ships with a translucent notification shade and Quick
Settings panel. On the KE7 the panel can be made fully opaque with one framework
setting — no overlay, Magisk module, or SystemUI patch is needed.

## Setting

`Settings.System.QS_TRANSPARENCY` is DerpFest's "Background opacity" value (0–100).
The framework reads it in `ScrimController.setCustomScrimAlpha(value / 100f)` and
applies it to the shade scrim state.

```bash
adb shell settings put system qs_transparency 100
adb shell settings get system qs_transparency   # 100
```

The observer in `CentralSurfacesImpl` applies the change live when the shade is
expanded; a SystemUI restart or reboot also works. Value `100` is fully opaque
(`alpha = 1.0`); lower values restore partial transparency. To return to the
DerpFest default (unset → resource default), delete the key:

```bash
adb shell settings delete system qs_transparency
```

Setting the key requires no root, and because it lives in `Settings.System` it is
part of the `userdata` checkpoint image.

## Verified state (2026-12-28)

- `settings get system qs_transparency` → `100`, persisted across reboot.
- Captured in the working checkpoint:
  `backup/checkpoint-gsi-derpfest14-smooth-20261228/` (`meta/settings_system.txt`
  and `chunks/userdata.chunks.gz`); `restore-checkpoint.sh` checks the value after
  restoring.
- Related theme/transparency controls (notification row transparency, smart
  replies, etc.) are separate DerpFest keys and were not changed.

## Caveat

This controls the shade's background scrim opacity, which is shared by the
notification shade and Quick Settings panel. It does not itself control blur;
some other ROMs use the separate property `persist.sysui.disableBlur` (not
changed or tested in this checkpoint).
