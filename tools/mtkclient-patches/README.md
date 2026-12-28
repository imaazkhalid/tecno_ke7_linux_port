# mtkclient local patches

`mtkclient/` is a git clone (ignored by the outer repo). The local copy carries
changes needed for the Tecno KE7 / MT6768 BROM work; the full diff against the
checkout is saved here as `ke7-mtkclient-local.patch`.

Apply to a fresh `mtkclient` checkout (same base commit):

```bash
git -C mtkclient apply ../tools/mtkclient-patches/ke7-mtkclient-local.patch
```

What it contains:

- **MT6768 BROM USB handshake fix** (upstream commit `88baea65c3`): `Port.py`
  accepts the same-byte echo (`a0 0a 50 05`) used by MT6768 BROM USB command
  mode, and `config/usb_ids.py` maps PID `0e8d:0003` to interface 1 (bulk
  endpoints). Without this, a phone in BROM answers `Echo mismatch: got
  array('B', [160]), expected 5f` and mtkclient appears stuck.
- **`mtk.py reboot`**: DA `shutdown(bootmode=1)`.
- **`mtk.py da poke/peek ... --registers`**: XFlash `CUSTOM_WRITEREGISTER` /
  `CUSTOM_READREGISTER` MMIO access, used by `tools/brom-reboot-normal.sh`.
- Pre-existing local debug prints / option adjustments in `xflash.py`,
  `xflash_lib.py`, `mtk_da_handler.py` and `mtk.py`.
