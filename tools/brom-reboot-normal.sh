#!/usr/bin/env bash
# brom-reboot-normal.sh — reboot the KE7 out of BROM/DA into normal Android
# without unplugging USB or pressing Power. Verified 2026-12-28.
#
# Preconditions:
#   - Phone is in BROM/DA mode (0e8d:0003) and reachable by mtkclient.
#     mtkclient must include the MT6768 BROM handshake fix (accept same-byte
#     echo + interface 1 for PID 0x0003; local patch in
#     tools/mtkclient-patches/ke7-mtkclient-local.patch).
#   - Boot partition contains a working boot image (e.g. boot_magisk31.img).
#
# How it works: we arm the TOPRGU watchdog with a short timeout and the
# AUTO_RESTART ("bypass power key") bit:
#   WDT_LENGTH 0x10007004 = 0x808       (0x40 units = ~1 s @ 32 kHz/512; key 0x8)
#   WDT_MODE   0x10007000 = 0x22000015  (KEY | EN | EXTEN | AUTO_RESTART)
# The WDT reset sets reset reason BR_WDT_BY_PASS_PWK (4), so LK's is_force_boot
# forces Normal Boot instead of KERNEL_POWER_OFF_CHARGING (which happens with
# plain EN-only mode 0x22000001 -> Android charger screen).
# Empirically the reset happens ~20-25 s after arming; wait and watch for
# 0e8d:2000 (preloader) -> 0e8d:201c (Android) / adb. Don't run other USB
# pollers while it reboots.
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
PY="$REPO/mtk-venv/bin/python"
MTK="$REPO/mtkclient/mtk.py"
"$PY" "$MTK" multi \
  "da poke 0x10007004 0x808 --registers;da peek 0x10007004 4 --registers;da poke 0x10007000 0x22000015 --registers"
echo "WDT armed (bypass-pwk). Phone should leave BROM and boot normal Android in ~20-25 s."
