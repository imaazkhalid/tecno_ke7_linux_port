#!/system/bin/sh
# KE7: force suspend-to-idle instead of deep suspend.
#
# 2026-12-31: spontaneous "reboots" were WDT resets from a hang in the deep
# suspend path: during charging the rt9471 charger fires an MIVR IRQ storm
# (rt9471_irq_handler + rt9471_chg_mivr_irq_handler). After the SPM WFI wake
# re-enables IRQs (with CPUs 1-7 already offlined) the FIFO irq thread starves
# the suspend thread on CPU0 and the suspend path never reaches
# enable_nonboot_cpus or feeds the 8 s hardware watchdog -> TOPRGU reset.
# s2idle keeps all CPUs online and never runs the CPU-hotplug/SPM suspend
# path, so the system survives the storm and stays usable.
echo s2idle > /sys/power/mem_sleep
