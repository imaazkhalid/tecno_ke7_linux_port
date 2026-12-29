#!/usr/bin/env python3
"""brom-restore-checkpoint.py — restore a KE7 checkpoint from BROM/DA (offline fallback).

Use this when Android/fastbootd is not reachable. Put the phone into BROM/DA
(0e8d:0003) first (e.g. arm the mtkclient polling listener, press Power briefly),
then run with mtkclient's venv:

  ./mtk-venv/bin/python tools/brom-restore-checkpoint.py [CHECKPOINT_DIR] [--all-raw]

Default restores: boot, dtbo, recovery, vbmeta, vbmeta_system, vbmeta_vendor,
misc, metadata, cache + super + userdata (from sparse chunks).
--all-raw also restores every raw/*.img present (including NV/persist/lk —
careful, only for emergency full restore on the same device).
After it finishes the phone stays in DA; exit normal boot with:
  ./tools/brom-reboot-normal.sh
"""
import argparse
import gzip
import os
import struct
import sys
import time
import zlib

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(REPO, "mtkclient"))

import logging
from mtkclient.config.mtk_config import MtkConfig
from mtkclient.Library.mtk_class import Mtk
from mtkclient.Library.DA.mtk_da_handler import DaHandler
from mtkclient.Library.Partitions.gpt import GptSettings

DEFAULT_RAW = ["boot", "dtbo", "recovery", "vbmeta", "vbmeta_system",
               "vbmeta_vendor", "misc", "metadata", "cache"]


def iter_chunks(path):
    with gzip.open(path, "rb") as f:
        while True:
            hdr = f.read(16)
            if len(hdr) != 16:
                raise RuntimeError("truncated chunk header")
            off, length, crc = struct.unpack("<QII", hdr)
            if length == 0:
                total = off
                return
            data = f.read(length)
            if len(data) != length:
                raise RuntimeError("truncated chunk data")
            if zlib.crc32(data) & 0xFFFFFFFF != crc:
                raise RuntimeError(f"CRC mismatch at offset {off}")
            yield off, length, data


def write_chunks(mtk, entry, path, pagesize):
    base = entry.sector * pagesize
    buf = bytearray()
    buf_off = 0

    def flush():
        nonlocal buf, buf_off
        if not buf:
            return
        ok = mtk.daloader.writeflash(addr=base + buf_off, length=len(buf),
                                     filename="", parttype="user",
                                     wdata=bytes(buf), display=False)
        if not ok:
            raise RuntimeError(f"writeflash failed at 0x{base + buf_off:x}")
        buf = bytearray()
        buf_off = 0

    n = written = 0
    for off, length, data in iter_chunks(path):
        if buf and (off != buf_off + len(buf) or len(buf) + length > 8 * 1024 * 1024):
            flush()
        if not buf:
            buf_off = off
        buf.extend(data)
        n += 1
        written += length
        if n % 256 == 0:
            print(f"    {entry.name}: {n} chunks / {written / 1048576:.1f} MiB", flush=True)
    flush()
    print(f"    {entry.name}: done ({n} chunks, {written / 1048576:.1f} MiB)", flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ckpt", nargs="?",
                    default=os.path.join(REPO, "backup",
                                         "checkpoint-gsi-derpfest14-smooth-20261228"))
    ap.add_argument("--all-raw", action="store_true")
    ap.add_argument("--skip-raw", action="store_true")
    ap.add_argument("--skip-super", action="store_true")
    ap.add_argument("--skip-userdata", action="store_true")
    args = ap.parse_args()
    ckpt = args.ckpt
    raw_dir = os.path.join(ckpt, "raw")
    chunks_dir = os.path.join(ckpt, "chunks")
    if not os.path.isdir(raw_dir):
        raise SystemExit(f"not a checkpoint: {ckpt}")

    logging.basicConfig(level=logging.INFO, format="%(message)s")
    config = MtkConfig(loglevel=logging.INFO, gui=None, guiprogress=None)
    config.gpt_file = None
    config.gpt_settings = GptSettings(0, 0, 0)
    config.preloader_filename = None
    mtk = Mtk(config=config, loglevel=logging.INFO, serialportname=None)
    da = DaHandler(mtk, logging.INFO)
    mtk = da.connect(mtk, directory=REPO)
    if mtk is None:
        raise SystemExit("failed to connect to phone in BROM/DA (0e8d:0003)")
    mtk = da.configure_da(mtk)
    if mtk is None:
        raise SystemExit("failed to configure DA")

    parts = {e.name.lower(): e for e in mtk.daloader.get_partition_data(parttype="user")
             if hasattr(e, "name")}
    pagesize = mtk.config.pagesize

    if args.skip_raw:
        raws = []
    elif args.all_raw:
        raws = sorted(os.path.basename(p)[:-4] for p in
                      os.listdir(raw_dir) if p.endswith(".img") and not p.startswith("mmcblk0"))
    else:
        raws = [p for p in DEFAULT_RAW if os.path.exists(os.path.join(raw_dir, p + ".img"))]

    for name in raws:
        if name not in parts:
            print(f"!! partition not found in GPT: {name}", flush=True)
            continue
        path = os.path.join(raw_dir, name + ".img")
        data = open(path, "rb").read()
        e = parts[name]
        print(f"== raw {name} ({len(data)} bytes)", flush=True)
        ok = mtk.daloader.writeflash(addr=e.sector * pagesize, length=len(data),
                                     filename="", parttype="user", wdata=data,
                                     display=False)
        if not ok:
            raise SystemExit(f"write failed: {name}")

    for name, fname in (("super", "super.chunks.gz"), ("userdata", "userdata.chunks.gz")):
        if name == "super" and args.skip_super:
            continue
        if name == "userdata" and args.skip_userdata:
            continue
        p = os.path.join(chunks_dir, fname)
        if not os.path.exists(p) or name not in parts:
            print(f"!! missing {p} or partition {name}", flush=True)
            continue
        print(f"== sparse chunks {name} <- {fname}", flush=True)
        write_chunks(mtk, parts[name], p, pagesize)

    print("done; phone remains in DA/BROM. Run ./tools/brom-reboot-normal.sh to boot.",
          flush=True)


if __name__ == "__main__":
    main()
