# ke7_sysui — SystemUI RRO for KE7 top-left cutout (density-independent)

Static vendor RRO targeting `com.android.systemui`, delivered at
`/system/product/overlay/Ke7SysUIOverlay.apk` via module `ke7_sysui`
(`system/product/overlay/Ke7SysUIOverlay.apk`). All values are fixed **px** so
clearance from the physical punch-hole does not shrink when the user lowers
display density (e.g. 272 dpi):

- `dimen/large_screen_shade_header_left_padding` = 104px —
  `ShadeHeaderController.onConfigChanged()` resets **only the left** header
  padding to this dimen (stock = `qs_horizontal_margin` 16dp), which otherwise
  re-places the expanded QS big clock under the punch-hole at every boot/config
  change. Right padding stays stock `qs_panel_padding` (16dp), avoiding a
  double cutout-like inset on both sides.
- `dimen/clock_padding_start` = 104px — lock-screen clock start margin

Paired with `ke7_cutout` whose cutout path is fixed raw px
(`M 0,0 L 0,80 L 96,80 L 96,0 Z @left`, 96×80px).

Vendor/product overlays are accepted for SystemUI on the GSI (idmap maps all
three dimens). Rebuild with build-tools r34 `aapt2`/`zipalign`/`apksigner`
using `backup/v95-modules/ke7_cutout/ke7-overlay.jks` and GSI
`framework-res.apk` as `-I`.

Verify:

```sh
cmd overlay list --user 0 | grep org.ke7.sysui
cmd overlay lookup com.android.systemui com.android.systemui:dimen/large_screen_shade_header_left_padding
# 104.0px
```
