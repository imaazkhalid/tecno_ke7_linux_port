#!/usr/bin/env python3
"""Blank the LK 'Orange State' boot warning UI strings in a dumped LK partition image.

Usage: patch-lk-orange.py <in_lk.bin> <out_lk.bin>
The image is patched byte-for-byte in place (strings replaced by NULs); all
code and partition layout stay untouched. Keep a backup of the original.
"""
import sys

STRINGS = [
    b"Your device will boot in 5 seconds\n",
    b"Orange State\n\n",
    b"Your device has been unlocked and can't be trusted\n",
]

def main():
    src, dst = sys.argv[1], sys.argv[2]
    data = bytearray(open(src, "rb").read())
    for s in STRINGS:
        pos = data.find(s)
        if pos < 0:
            raise SystemExit(f"string not found: {s!r}")
        print(f"blanking {s[:32]!r} at 0x{pos:x} ({len(s)} bytes)")
        data[pos:pos + len(s)] = b"\x00" * len(s)
    open(dst, "wb").write(data)

if __name__ == "__main__":
    main()
