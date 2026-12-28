#!/usr/bin/env python3
"""Pack a KE7 (Tecno Spark 6 / MT6768) boot image around a rebuilt 4.19 kernel.

Usage: pack-boot-4.19.py <Image.gz-dtb> <ramdisk> <fdt.dtb> <out.img>

- Wraps the raw FDT in an Android dt_table_header (magic d7 b7 ab 1e), the format
  KE7's LK expects in a boot-image header v2.
- Mirrors boot_magisk31.img header fields (base/offsets/os version/board/cmdline).
- Patches second_addr to 0x40f00000 (mkbootimg leaves it zero with second_size=0
  on some versions; the stock working boot image has 0x40f00000).
- Verifies the result against flash_images/boot_magisk31.img and the gzip/FDT
  payload so a broken image is caught before flashing.

Note: KE7's retail LK overlays the stock `dtbo` partition onto the boot image's
DTB (LK_MAIN_DTB_BUILT_IN). The FDT must therefore carry every symbol referenced
by the stock dtbo __fixups__ (otg_iddig, flashlights_aw36515,
flashlights_ocp81375, ...), or LK panics at bootargs.c:96. See MEMORY.md §15.
"""
import gzip
import os
import struct
import subprocess
import sys
import zlib

MAGIC_FDT = 0xD00DFEED
MAGIC_DT_TABLE = 0xD7B7AB1E
SECOND_ADDR = 0x40F00000


def wrap_fdt(fdt: bytes) -> bytes:
    if fdt[:4] == struct.pack(">I", MAGIC_DT_TABLE):
        return fdt
    if fdt[:4] != struct.pack(">I", MAGIC_FDT):
        raise SystemExit(f"not an FDT/dt_table: {fdt[:4].hex()}")
    total = 32 + 32 + len(fdt)
    hdr = struct.pack(">8I", MAGIC_DT_TABLE, total, 32, 32, 1, 32, 2048, 0)
    ent = struct.pack(">8I", len(fdt), 64, 0, 0, 0, 0, 0, 0)
    return hdr + ent + fdt


def check_gzip_dtb(path: str) -> None:
    raw = open(path, "rb").read()
    if raw[:3] != b"\x1f\x8b\x08":
        raise SystemExit(f"{path}: not gzip")
    d = zlib.decompressobj(16 + zlib.MAX_WBITS)
    img = d.decompress(raw)
    if not d.eof:
        raise SystemExit(f"{path}: truncated gzip stream")
    if d.unused_data[:4] != struct.pack(">I", MAGIC_FDT):
        raise SystemExit(f"{path}: missing/!valid appended FDT")
    if img[56:60] != b"ARMd":
        raise SystemExit(f"{path}: ARM64 Image magic missing")
    size = struct.unpack_from("<Q", img, 16)[0]
    print(f"kernel: gz={len(raw)-len(d.unused_data):,} decompressed={len(img):,} "
          f"appended_fdt={len(d.unused_data):,} image_size={size/1048576:.2f} MiB")


def main() -> None:
    if len(sys.argv) != 5:
        raise SystemExit(__doc__)
    kernel, ramdisk, fdt_path, out = sys.argv[1:5]
    check_gzip_dtb(kernel)

    fdt = open(fdt_path, "rb").read()
    dtimg = wrap_fdt(fdt)
    dtimg_path = os.path.join(os.path.dirname(os.path.abspath(out)), ".dtb.dtimg.tmp")
    open(dtimg_path, "wb").write(dtimg)
    print(f"dtb: fdt={len(fdt):,} dt_table={len(dtimg):,}")

    cmd = [
        "mkbootimg", "--header_version", "2",
        "--kernel", kernel, "--ramdisk", ramdisk, "--dtb", dtimg_path,
        "--base", "0x40000000", "--kernel_offset", "0x00080000",
        "--ramdisk_offset", "0x07c80000", "--second_offset", "0x00f00000",
        "--tags_offset", "0x0bc80000", "--dtb_offset", "0x0bc80000",
        "--pagesize", "2048", "--os_version", "10.0.0", "--os_patch_level", "2022-07",
        "--board", "CY-KE7-H693-G",
        "--cmdline", "bootopt=64S3,32N2,64N2 buildvariant=user",
        "-o", out,
    ]
    subprocess.run(cmd, check=True)
    os.unlink(dtimg_path)

    # Patch second_addr (byte offset 0x1c) to match the working boot image.
    b = bytearray(open(out, "rb").read())
    if struct.unpack_from("<I", b, 0x1C)[0] != SECOND_ADDR:
        struct.pack_into("<I", b, 0x1C, SECOND_ADDR)
        open(out, "wb").write(b)
        print("patched second_addr=0x40f00000")

    repo = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ref_path = os.path.join(repo, "flash_images", "boot_magisk31.img")
    if os.path.exists(ref_path):
        ref = open(ref_path, "rb").read(2048)
        cur = open(out, "rb").read(2048)
        diffs = []
        for off in range(0, 2048, 4):
            if 576 <= off < 608:  # SHA1 id
                continue
            if ref[off:off + 4] != cur[off:off + 4]:
                diffs.append((off, ref[off:off + 4].hex(), cur[off:off + 4].hex()))
        print("header diffs vs boot_magisk31 (excluding id):", diffs)
        if len(diffs) != 2 or {d[0] for d in diffs} != {0x08, 0x670}:
            raise SystemExit("unexpected header differences vs working boot image")
    print(f"wrote {out} ({os.path.getsize(out):,} bytes)")


if __name__ == "__main__":
    main()
