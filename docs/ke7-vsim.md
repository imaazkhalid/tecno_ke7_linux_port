# Tecno Spark 6 (KE7) — the mystery "China Unicom" SIM

**Short answer:** it is a **MediaTek/Transsion virtual SIM (vSIM / soft SIM)** on a
third logical SIM slot, not a removable SIM and not a GSMA eUICC eSIM. It cannot be
replaced with a Pakistani eSIM profile.

**Status (2026-12-31): resolved.** The Magisk module `ke7_novsim` disables the
vendor external/vSIM support at post-fs-data, so slot 2 is `ABSENT` and both
physical SIM slots work normally. Source: [`../tools/magisk/ke7_novsim/`](../tools/magisk/ke7_novsim).
Do **not** shrink the modem count to `dsds`/2 (see crash below); keep the
3-modem layout (`tsts`) and only disable external/vSIM support.

---

## What it is

With both physical SIM trays empty, Android still shows China Unicom:

```text
$ adb shell dumpsys isub
Active modem count=3
Logical SIM slot sub id mapping:
  Logical SIM slot 2: subId=1
ICCID:
  slot 0:
  slot 1:
  slot 2: 89886...        (redacted)
Active subscriptions:
  id=1 ... simSlotIndex=2 ... isEmbedded=0 isRemovableEmbedded=0
  carrierId=1436 displayName=China Unicom carrierName=Emergency calls only
  mcc=460 mnc=01 countryIso=cn iccId=89886... imsi=46001...
  type=LOCAL_SIM
Euicc enabled=false
```

Properties:

```text
gsm.sim.state=ABSENT,ABSENT,LOADED
gsm.current.phone-type=1,1,1
gsm.slot3.type=10
gsm.sim.operator.alpha=,,China Unicom
gsm.sim.operator.numeric=,,46001
vendor.gsm.sim.ril.testsim.3=1
ro.vendor.mtk_external_sim_support=1
ro.vendor.mtk_external_sim_only_slots=4     # bit 2 => slot index 2 is VSIM-only
ro.vendor.radio.max.multisim=tsts           # triple SIM / triple standby
persist.radio.multisim.config=tsts
```

Vendor RIL evidence:

- `/vendor/lib64/librilfusion.so` exports `dispatchVsimEvent`,
  `onVsimEventIndication`, `sendVsimOperation`, `onVirtualSimStatusChanged`.
- `/vendor/lib64/libmtk-ril.so` contains `AT+EVSIM`, `AT+ETESTSIM`, `AT+EAPVSIM`,
  and the property checks `ro.vendor.mtk_external_sim_support`,
  `ro.vendor.mtk_external_sim_only_slots`, `ro.vendor.mtk_persist_vsim_disabled`,
  `persist.vendor.radio.external.sim`.
- `isExternalSimOnlySlot(rid)` in MTK's RIL checks
  `atoi(ro.vendor.mtk_external_sim_only_slots) & (1 << rid)`; `4` marks slot 2
  VSIM-only.

The likely profile source is the modem/NVRAM (a factory/test virtual SIM profile);
it survives a `/data` wipe.

## Can I put a Pakistani eSIM/vSIM in it?

No, not through this mechanism:

- There is no eUICC hardware/LPA stack (`Euicc enabled=false`, no eSIM packages),
  so you cannot scan/install standard GSMA eSIM profiles (Jazz/Ufone/Telenor/Zong).
- The vSIM is a vendor/modem-provisioned soft SIM with no consumer-facing profile
  loader; you cannot inject an arbitrary carrier profile. Copying a physical SIM's
  credentials into it would need carrier-issued provisioning (and cloning is not
  something we'll do).

Practical alternatives: put a normal Pakistani nano-SIM in either physical slot,
or use a physical eSIM adapter card (5ber/9eSIM/etc.) that presents profiles to
the phone as a regular SIM.

## Working disable — `ke7_novsim` (keep 3 modems, disable external/vSIM only)

Final module (`tools/magisk/ke7_novsim/post-fs-data.sh`) runs before
`mtkfusionrild` starts and resets only the vendor external/vSIM gates:

```sh
resetprop ro.vendor.mtk_external_sim_support 0
resetprop ro.vendor.mtk_external_sim_only_slots 0
resetprop ro.vendor.mtk_persist_vsim_disabled 1
```

It deliberately leaves `persist.radio.multisim.config` /
`persist.vendor.radio.msimmode` / `ro.vendor.radio.max.multisim` as `tsts`
(3 logical modems), so phone/carrier arrays stay length 3 and the old crash does
not happen. Verified on PixelOS 16.2 after reboot with two physical SIMs:

- props read `0 / 0 / 1`; `gsm.sim.state=LOADED,LOADED,ABSENT`
  (slot 0 Ufone, slot 1 Zong, slot 2 absent).
- `dumpsys isub`: `Active modem count=3`; active subscriptions id=2 (Zong,
  slot 1) and id=3 (Ufone, slot 0). A stale inactive subscription id=1
  (`simSlotIndex=-1`, old China Unicom vSIM) remains in the telephony DB but is
  harmless; do not delete rows by hand unless also prepared to fix the DB.
- Both phones register `IN_SERVICE` LTE (`Phone0 UFONE`, `Phone1 Zong`,
  `Phone2 POWER_OFF` with absent SIM); mobile data brings up `ccmni0` and a
  `CELLULAR` network. Details in `ke7-4.19-bringup-journal.md` §3.20.
- `SystemUI` stays up; no carrier-text crash. Keep the module installed on every
  clean flash/restore (the checkpoint includes it).

## Failed attempt — DO NOT USE (shrinking modem count causes SystemUI crash loop)

A Magisk post-fs-data watcher was tested to override the vendor props before
`mtkfusionrild` starts (RIL starts ~36 s uptime; vendor build.prop loads ~33.5 s):

```sh
resetprop persist.radio.multisim.config dsds
resetprop persist.vendor.radio.external.sim 0
resetprop ro.vendor.radio.max.multisim dsds
resetprop ro.vendor.mtk_external_sim_support 0
resetprop ro.vendor.mtk_external_sim_only_slots 0
```

Result after reboot:

- `Active modem count=2`, `gsm.sim.state=ABSENT,ABSENT`, `gsm.current.phone-type=1,1`,
  no active subscriptions — the vSIM did disappear.
- **But ~3 minutes after boot `com.android.systemui` entered a crash loop:**

```text
FATAL EXCEPTION: main
Process: com.android.systemui
java.lang.ArrayIndexOutOfBoundsException: length=2; index=2
  at com.android.keyguard.CarrierTextManager.updateCarrierText(CarrierTextManager.java:332)
```

Cause: reducing the phone/modem count from 3 to 2 leaves stale telephony state with
`simSlotIndex=2` (the old China Unicom subscription stayed in the subscription
database, and carriers/phone arrays were length 2). The UI crashes when Keyguard
refreshes carrier text. This is **not** related to the PHH DT2W toggle.

How it was reverted (device stable again after reboot):

```sh
su -c 'rm -rf /data/adb/modules/ke7_disable_vsim'
su -c '/debug_ramdisk/resetprop persist.radio.multisim.config tsts'
su -c '/debug_ramdisk/resetprop ro.vendor.radio.max.multisim tsts'
su -c '/debug_ramdisk/resetprop ro.vendor.mtk_external_sim_support 1'
su -c '/debug_ramdisk/resetprop ro.vendor.mtk_external_sim_only_slots 4'
reboot
```

After reboot: Active modem count=3, `gsm.sim.state=ABSENT,ABSENT,LOADED`,
SystemUI running, crash count 0.

### Safer paths (path 1 is now implemented as `ke7_novsim`)

1. **Done:** keep the 3-slot configuration and disable only the vSIM/test-SIM
   load on slot 2 via `ro.vendor.mtk_external_sim_support=0`,
   `ro.vendor.mtk_external_sim_only_slots=0`,
   `ro.vendor.mtk_persist_vsim_disabled=1` (see above), so carrier arrays stay
   length 3.
2. Or, if shrinking to `dsds`, also clear telephony data/subscription databases
   (`com.android.phone` / telephony provider; or clean flash) so no `simSlotIndex=2`
   record survives, then verify SystemUI stays up.
3. `isVsimEnabledByRid(slot2)` also checks `vendor.gsm.external.sim.enabled` and
   `vendor.gsm.external.sim.inserted`, but `ro.vendor.mtk_external_sim_only_slots=4`
   overrides them for slot 2. `persist.vendor.radio.external.sim=0` only affects
   persistent vSIM, not the VSIM-only slot.

Rule: test after reboot for several minutes with `logcat -b crash` and
`dumpsys isub`; the crash only appeared ~3 min after boot, not immediately.
