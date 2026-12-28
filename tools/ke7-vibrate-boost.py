#!/usr/bin/env python3
"""Patch a KE7 dtbo image to strengthen the vibration motor (MT6358 vibrator LDO).

The stock KE7 dtbo overlay contains (under fragment@2/__overlay__/vibrator@0):

    vib_timer = <25>;   # minimum vibration pulse in ms (driver raises 10..24 ms to 25)
    vib_vol   = <11>;   # MT6358 RG_VIBR_VOSEL: 9=2.8V, 10=2.9V, 11=3.0V, 13=3.3V

Android's vibration-intensity settings cannot raise the amplitude here: the vendor
vibrator HAL is HIDL 1.0 (legacy sysfs LED HAL, no amplitude-control capability).
Editing these two DT properties changes the actual motor drive voltage and minimum
pulse duration used by the stock 4.14 mtk_vibrator driver.

The script edits the 4-byte big-endian property values in place in a copy of the
image, leaving all other bytes (including the 8 MB partition padding) untouched.
The phone's dtbo partition must be written in LK fastboot (not fastbootd):

    fastboot flash dtbo dtbo_vibstrong.img

Usage:
  tools/ke7-vibrate-boost.py IN_DTBO OUT_DTBO [--timer-ms 45] [--volsel 13]
"""
import argparse
import shutil
import struct
import sys

DTBO_MAGIC = 0xD7B7AB1E
FDT_MAGIC = 0xD00DFEED
FDT_BEGIN_NODE = 1
FDT_END_NODE = 2
FDT_PROP = 3
FDT_NOP = 4
FDT_END = 9

# RG_VIBR_VOSEL codes documented in the MTK driver (mt6768/vibrator.c)
VOSEL_VOLTS = {0: 1.2, 1: 1.3, 2: 1.5, 4: 1.8, 9: 2.8, 10: 2.9, 11: 3.0, 13: 3.3}


def patch_fdt(data, fdt_off, timer_ms, volsel):
    pos = fdt_off + 0
    (magic, totalsize, off_struct, off_strings, off_rsvmap, version,
     last_comp, boot_cpu, size_strings, size_struct) = struct.unpack_from(">10I", data, pos)
    if magic != FDT_MAGIC:
        raise SystemExit(f"not an FDT at 0x{fdt_off:x}: magic=0x{magic:08x}")
    path = []
    changed = []
    p = fdt_off + off_struct
    end = p + size_struct
    while p < end:
        tok = struct.unpack_from(">I", data, p)[0]
        p += 4
        if tok == FDT_BEGIN_NODE:
            nul = data.index(0, p)
            name = data[p:nul].decode("ascii", "replace")
            p = (nul + 1 + 3) & ~3
            path.append(name)
        elif tok == FDT_END_NODE:
            path.pop()
        elif tok == FDT_PROP:
            plen, nameoff = struct.unpack_from(">2I", data, p)
            p += 8
            nul = data.index(0, fdt_off + off_strings + nameoff)
            pname = data[fdt_off + off_strings + nameoff:nul].decode("ascii")
            if path and path[-1] == "vibrator@0" and pname in ("vib_timer", "vib_vol"):
                if plen != 4:
                    raise SystemExit(f"{pname}: expected 4-byte property, got {plen}")
                old = struct.unpack_from(">I", data, p)[0]
                new = timer_ms if pname == "vib_timer" else volsel
                struct.pack_into(">I", data, p, new)
                changed.append(("/".join(path), pname, old, new, p))
            p = (p + plen + 3) & ~3
        elif tok == FDT_NOP:
            continue
        elif tok == FDT_END:
            break
        else:
            raise SystemExit(f"bad FDT token {tok} at 0x{p:x}")
    return changed


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input_dtbo")
    ap.add_argument("output_dtbo")
    ap.add_argument("--timer-ms", type=int, default=45,
                    help="vib_timer minimum pulse (ms, default 45; stock 25)")
    ap.add_argument("--volsel", type=int, default=13,
                    choices=sorted(VOSEL_VOLTS),
                    help="RG_VIBR_VOSEL code (default 13=3.3V; stock 11=3.0V)")
    args = ap.parse_args()
    if not (10 <= args.timer_ms <= 1000):
        raise SystemExit("--timer-ms must be within 10..1000 (driver max pulse is 15000 ms)")

    shutil.copyfile(args.input_dtbo, args.output_dtbo)
    data = bytearray(open(args.output_dtbo, "rb").read())
    if len(data) < 32:
        raise SystemExit("dtbo too small")
    magic, total_size, header_size, entry_size, entry_count, entries_off, page_size, version = \
        struct.unpack_from(">8I", data, 0)
    if magic != DTBO_MAGIC:
        raise SystemExit(f"not a dtbo image: magic=0x{magic:08x}")
    if entry_size != 32:
        raise SystemExit(f"unexpected dt_entry_size={entry_size}")
    all_changed = []
    for i in range(entry_count):
        dt_size, dt_offset = struct.unpack_from(">2I", data, entries_off + i * entry_size)
        all_changed.extend(patch_fdt(data, dt_offset, args.timer_ms, args.volsel))
    if not all_changed:
        raise SystemExit("no vibrator@0 node with vib_timer/vib_vol found in dtbo")
    open(args.output_dtbo, "wb").write(data)
    print(f"patched {args.output_dtbo}:")
    for path, pname, old, new, off in all_changed:
        if pname == "vib_vol":
            print(f"  /{path}/{pname}: {old} ({VOSEL_VOLTS.get(old, '?')}V) -> "
                  f"{new} ({VOSEL_VOLTS.get(new, '?')}V) @0x{off:x}")
        else:
            print(f"  /{path}/{pname}: {old} ms -> {new} ms @0x{off:x}")


if __name__ == "__main__":
    main()
