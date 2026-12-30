# ke7_bootanim — fix Google boot animation position on 720x1640

`PixelOS` GSIs ship `/product/media/bootanimation.zip` authored for a
1080x2424 canvas with trimmed frames (`part*/trim.txt`, absolute offsets).
The GSI's TrebleDroid/Phh patched `libbootanimation.so` has a
"Making animation smaller" workaround that halves `animation.width/height`
when display width < animation width, but only updates full-canvas frames
(`trimX=trimY=0`). On the KE7 720x1640 panel the trimmed frames keep their
1080-canvas offsets and appear in the bottom-right corner.

Fix: overlay `/product/media/bootanimation.zip` with desc.txt `720 1616 60`
and trim.txt coordinates/sizes scaled by 2/3 (the PNG payloads stay unchanged;
the GL quad stretches each frame to its trim rectangle). Animation 720x1616 is
centered vertically on 720x1640 by bootanimation.

Rebuild from the PixelOS GSI image:

```bash
debugfs -R 'dump /product/media/bootanimation.zip /tmp/orig.zip' \
  roms/PixelOS-16.2-GSI_treble_arm64-ab-20260628.img
python3 tools/ke7-bootanim-scale.py /tmp/orig.zip /tmp/bootanimation.zip 720 1616
# place it in the module at system/product/media/bootanimation.zip and reboot
```
