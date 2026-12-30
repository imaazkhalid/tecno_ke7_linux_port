# ke7_torch — on-demand front/rear/both flashlight app

Normal Android app `org.ke7.torch` ("KE7 Torch") controlling the two channels
of the KE7 OCP81375 flash LED controller independently through the standard
`CameraManager.setTorchMode()` API:

- **Rear flash (camera 0)** -> OCP81375 channel 0 / LED2
- **Front flash (camera 1)** -> OCP81375 channel 1 / LED1
- **Turn BOTH ON**, **Turn ALL OFF**

The activity also listens for external torch state changes (for example the
built-in Quick Settings flashlight tile, which now controls the rear flash via
camera 0). CAMERA permission is required and must be granted
(`adb shell pm grant org.ke7.torch android.permission.CAMERA` if not prompted).

Requires kernel `flashlights-ocp81375` dual-channel driver (v113+).

Source files:
- `TorchActivity.java`
- `TorchListener.java`
- `AndroidManifest.xml`

Prebuilt APK is kept on the external drive at
`backup/ke7-torch/Ke7Torch.apk` (built with build-tools r34 `aapt2`/`d8`/
`zipalign`/`apksigner` and a local Android framework resource APK; no
resources are used by the app, only programmatic views).
