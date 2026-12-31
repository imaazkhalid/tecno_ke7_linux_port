# Spontaneous reboots on 4.19 v113 (2026-12-31) — diagnosis + interim fix

Status: **interim userspace mitigation applied; root-cause kernel fix pending**
(phone is usable again; revisit only if the phone still misbehaves).

## What was observed

* Resets happened while idle / charging / screen off, multiple times:
  22:00, 22:26, 22:42, 23:05, 09:18 (after 10.2 h overnight), ~09:35,
  ~10:15, 11:07, 11:45 (2026-12-31). Not SIM-related: the 11:45 reset
  happened with no SIMs inserted.
* `bootreason=HW_reboot`, expdb `BOOT_REASON: 4`.
* No panic text, no pstore entry visible from Android (`/sys/fs/pstore` empty).
  `panic_timeout=1` is active.
* The last reset (11:45:23 boot) is fully captured in the expdb pstore text
  (SYS_PSTORE_RAW at `0x4d010000`, 0xe0000 B). It shows:

```
11:45:11.830  PM: suspend entry (deep)
              ... rt9471_suspend, devices suspended ...
              Disabling non-boot CPUs ...   CPU1..CPU7: shutdown
              scp status: sleep mode ... [SPM] sec = 4800, wakesrc=0x687ddef
              md_settle = 99, settle = 33
              -> then a storm of ~1500x:
                 rt9471 5-0053: rt9471_irq_handler
                 rt9471 5-0053: rt9471_chg_mivr_irq_handler
              (interleaved with charger ADC/PBM/DLPT prints, ke7_wdt hb 17400)
              -- log ends abruptly; NO "Enabling non-boot CPUs ...",
                 NO rt9471_resume, NO PM: suspend exit
```

* 3 earlier suspend attempts in the same log aborted cleanly before touching
  CPUs (`alarmtimer failed to suspend: error -16`), resumed, and the charger
  thread set `__rt9471_set_mivr mivr = 4400000 (0x05)` with `VChr=4399 mV`
  (VBUS right at the MIVR threshold).
* ATF log for the 11:45 event has no `MTK System Reset` -> the reset came from
  the hardware TOPORGU WDT (ke7 keepalive kthread starved), not PSCI reboot.
* 09:18 (K:36750) and other deaths were recorded as ATF `MTK System Reset`
  (kernel-initiated, consistent with panic_timeout=1 auto-reboot).

## Mechanism (best explanation)

1. While charging, the rt9471 MIVR condition (VBUS ~= MIVR 4.4 V) triggers the
   charger interrupt repeatedly. `rt9471_chg_mivr_irq_handler()` only prints
   and returns (nothing masks the IRQ or notifies the charging algorithm), so
   the falling-edge INT line re-triggers as long as the condition holds.
2. In deep suspend, after `Disabling non-boot CPUs`, the SPM sleep code returns
   from WFI and re-enables IRQs (`spin_unlock_irqrestore(&__spm_lock, flags)`
   in `mtk_spm_sleep.c`) before `syscore_resume()` / `enable_nonboot_cpus()`.
   With only CPU0 online, the FIFO-priority threaded charger IRQ handler
   starves the suspend task and the `ke7_wdt` heartbeat thread on CPU0.
3. The 8 s hardware watchdog (ke7_boot_wdt_disable, mode 0x15) fires -> reset.
   Hence "reboot" with no panic text and unresolved suspend.

## Interim fix applied (no kernel rebuild)

* Forced **suspend-to-idle**: `/sys/power/mem_sleep` = `s2idle`.
  s2idle keeps all CPUs online and never runs the CPU-hotplug / SPM deep sleep
  path, so the storm can no longer strand the resume path; kernel wakeup irqs
  (PMIC power key via `enable_irq_wake`, touchscreen via `pm_wakeup_event` /
  `enable_irq_wake`) end s2idle through `irq_pm_check_wakeup -> s2idle_wake`.
* Persisted in Magisk `service.d`:
  - `/data/adb/service.d/98-ke7-s2idle.sh` (sets `s2idle` at boot; source:
    `tools/ke7-s2idle.sh`)
  - `/data/adb/service.d/97-ke7-pmdebug.sh` (leaves `console_suspend=N` and
    appends a marker to `/data/local/tmp/ke7_pmdebug.log`; source:
    `tools/ke7-pmdebug.sh`) — diagnostic aid to keep suspend/panic output in
    the RAM console for the next death.
* Deep suspend stays available (`echo deep > /sys/power/mem_sleep`).

## Next steps (when time allows / if it recurs)

* Root fix in `drivers/power/supply/rt9471.c` (both `rt9471.c` copies; the
  mediatek/charger one is the one that logs "rt9471_chg_mivr_irq_handler"):
  mask/disable the chg_mivr IRQ inside its handler (or notify/raise MIVR)
  so the storm cannot recur; verify with `console_suspend=N` + expdb.
* Consider whether `mtk_spm_sleep.c` should not re-enable IRQs before
  `syscore_resume()`/`enable_nonboot_cpus()` (or keep the charger IRQ
  disabled across the SPM exit).
* At least one death (09:18, ATF K:36750) was a PSCI `MTK System Reset` —
  could be a separate panic path (check pstore text of older expdb records
  when investigating).
* The pre-fix checkpoint `backup/checkpoint-pixelos16-2-v113-20261231/` was
  replaced and deleted on 2026-12-31 after the fresh checkpoint
  `backup/checkpoint-pixelos16-2-v113-final-20261231/` (with the s2idle and
  pnpmgr/Chrome/icon fixes applied) was created and verified.
