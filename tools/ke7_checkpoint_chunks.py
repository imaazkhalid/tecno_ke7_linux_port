#!/usr/bin/env python3
"""Convert KE7 sparse chunk streams (*.chunks.gz) to Android sparse images.

Companion to tools/ke7_sparse_tool.c.  The chunk stream format is:
  u64 offset, u32 length (0 = EOF, offset = total size), u32 crc32, data[length]

Usage:
  ke7_checkpoint_chunks.py info <file.chunks.gz> [--verify]
  ke7_checkpoint_chunks.py to-simg <file.chunks.gz> <out.simg>
  ke7_checkpoint_chunks.py to-raw <file.chunks.gz> <out.img>   (sparse raw file)
"""
import gzip
import struct
import sys
import zlib

BLK = 4096
HDR = struct.Struct("<QII")


def records(path):
    with gzip.open(path, "rb") as f:
        while True:
            hdr = f.read(16)
            if len(hdr) != 16:
                raise SystemExit("truncated chunk header")
            off, length, crc = HDR.unpack(hdr)
            if length == 0:
                yield off, 0, 0, b""
                return
            if length > 4 * 1024 * 1024:
                raise SystemExit(f"unreasonable chunk length {length}")
            data = f.read(length)
            if len(data) != length:
                raise SystemExit("truncated chunk data")
            yield off, length, crc, data


def cmd_info(path, verify):
    total = None
    chunks = nbytes = 0
    for off, length, crc, data in records(path):
        if length == 0:
            total = off
            break
        chunks += 1
        nbytes += length
        if verify:
            got = zlib.crc32(data) & 0xFFFFFFFF
            if got != crc:
                raise SystemExit(f"CRC mismatch at offset {off}: {got:08x} != {crc:08x}")
    print(f"total={total} chunks={chunks} nonzero_bytes={nbytes} "
          f"nonzero_MiB={nbytes / 1048576:.1f} crc_ok={verify}")


def cmd_to_simg(src, dst):
    with open(dst, "wb+") as out:
        out.write(b"\0" * 28)  # placeholder header
        cur_blk = 0
        total_chunks = 0
        total_blks = None
        for off, length, crc, data in records(src):
            if length == 0:
                total_blks = off // BLK
                break
            if off % BLK or length % BLK:
                raise SystemExit(f"chunk not block aligned: off={off} len={length}")
            got = zlib.crc32(data) & 0xFFFFFFFF
            if got != crc:
                raise SystemExit(f"CRC mismatch at offset {off}")
            start = off // BLK
            nb = length // BLK
            if start < cur_blk:
                raise SystemExit("overlapping chunks")
            if start > cur_blk:
                gap = start - cur_blk
                out.write(struct.pack("<HHII", 0xCAC3, 0, gap, 12))
                total_chunks += 1
                cur_blk = start
            out.write(struct.pack("<HHII", 0xCAC1, 0, nb, 12 + length))
            out.write(data)
            total_chunks += 1
            cur_blk += nb
        if total_blks is None:
            raise SystemExit("no EOF record")
        if total_blks % BLK:
            raise SystemExit(f"total size not block aligned: {total_blks * BLK}")
        if cur_blk < total_blks:
            out.write(struct.pack("<HHII", 0xCAC3, 0, total_blks - cur_blk, 12))
            total_chunks += 1
        out.seek(0)
        out.write(struct.pack("<IHHHHIIII", 0xED26FF3A, 1, 0, 28, 12, BLK,
                              total_blks, total_chunks, 0))
    import os
    print(f"wrote {dst}: blocks={total_blks} chunks={total_chunks} "
          f"size={os.path.getsize(dst)}")


def cmd_to_raw(src, dst):
    with open(dst, "wb+") as out:
        total = 0
        for off, length, crc, data in records(src):
            if length == 0:
                total = off
                break
            if zlib.crc32(data) & 0xFFFFFFFF != crc:
                raise SystemExit(f"CRC mismatch at offset {off}")
            out.seek(off)
            out.write(data)
        out.truncate(total)
    print(f"wrote sparse raw {dst}: logical_size={total}")


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    cmd, src = sys.argv[1], sys.argv[2]
    if cmd == "info":
        cmd_info(src, "--verify" in sys.argv[3:])
    elif cmd == "to-simg":
        if len(sys.argv) != 4:
            raise SystemExit("usage: to-simg <in.chunks.gz> <out.simg>")
        cmd_to_simg(src, sys.argv[3])
    elif cmd == "to-raw":
        if len(sys.argv) != 4:
            raise SystemExit("usage: to-raw <in.chunks.gz> <out.img>")
        cmd_to_raw(src, sys.argv[3])
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    import os
    main()
