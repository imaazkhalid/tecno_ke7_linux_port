# ke7_cutout — top-left display cutout RRO

The Tecno Spark 6 (KE7) has a top-left punch-hole camera. Stock 4.14
framework-res overlays define it via the stock framework RRO:

- `string/config_mainBuiltInDisplayCutout` =
  `M -180,0 L -180,40 L -140,40 L -140,0 Z @dp`
  (path coordinates are relative to top-center on the 360dp-wide display, so
  this is a 40dp x 40dp rectangle at screen x=0..40dp, y=0..40dp)
- `bool/config_fillMainBuiltInDisplayCutout` = `false`

PixelOS GSI ships an empty cutout config, so the status bar clock / Quick
Settings header runs under the physical black hole. This Magisk module installs
a tiny static RRO APK at `/vendor/overlay/Ke7CutoutOverlay.apk` (vendor overlays
may target `android` without the platform key) carrying the identical stock
values. No framework/system modification is needed.

Verify:

```sh
cmd overlay list --user 0 | grep -E 'org\.ke7\.cutout'
dumpsys window displays | grep -A2 mDisplayCutout
```

Expect a top inset equal to 80 px (40dp * density 2.0) on the left and a
`DisplayCutout` bounding rect at `Rect(0,0 - 80,80)`.

Rebuild (needs Android build-tools `aapt2`, `zipalign`, `apksigner` and a
device `framework-res.apk` for `-I`):

```sh
cd overlay
aapt2 compile --dir res -o compiled.zip
aapt2 link -o unsigned.apk -I framework-res.apk --manifest AndroidManifest.xml compiled.zip
zipalign -f 4 unsigned.apk aligned.apk
apksigner sign --ks ke7-overlay.jks --ks-pass pass:ke7overlay --key-pass pass:ke7overlay \
  --v1-signing-enabled true --v2-signing-enabled true --v3-signing-enabled true \
  --out Ke7CutoutOverlay.apk aligned.apk
```
