#!/system/bin/sh
# KE7: vendor RIL (libmtk-ril.so) treats SIM slot 3 as an "external SIM only"
# slot because ro.vendor.mtk_external_sim_support=1 and
# ro.vendor.mtk_external_sim_only_slots=4 (bit 2), then sends AT+EVSIM=1 and
# exposes a persistent China Unicom test vSIM even with no OSI/vSIM service
# (stock /system/bin/osi is absent on GSI). Disable external/vSIM support.
RP=/debug_ramdisk/resetprop
[ -x "$RP" ] || RP=resetprop
$RP ro.vendor.mtk_external_sim_support 0
$RP ro.vendor.mtk_external_sim_only_slots 0
$RP ro.vendor.mtk_persist_vsim_disabled 1
