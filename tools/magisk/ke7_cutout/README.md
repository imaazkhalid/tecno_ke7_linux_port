# ke7_cutout — top-left display cutout RRO (density-independent)

The Tecno Spark 6 (KE7) has a top-left punch-hole camera. Stock 4.14
framework-res RRO used a 40dp top-left cutout, but dp values shrink in pixels
when the user sets a smaller display density (e.g. 272 dpi), so the cutout box
no longer clears the physical hole. This module uses a fixed **pixel** cutout
(`M 0,0 L 0,80 L 96,80 L 96,0 Z @left`, 96x80px at the top-left) via a static
RRO `org.ke7.cutout` at `/vendor/overlay/Ke7CutoutOverlay.apk`, with
`config_fillMainBuiltInDisplayCutout=false`.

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
