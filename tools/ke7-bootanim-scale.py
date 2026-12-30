#!/usr/bin/env python3
"""Rescale a trimmed-frame Android bootanimation.zip to a smaller panel.

The GSI's libbootanimation.so has a TrebleDroid/Phh "Making animation smaller"
patch that halves animation.width/height when display width < animation width,
but only fixes full-screen frames (trimX/Y=0, trimW=animation.width). PixelOS's
1080x2424 trimmed (trim.txt) animation is mispositioned to the bottom-right on
KE7's 720x1640 panel. Rebuild desc.txt + trim.txt for 720x1616 (2/3 scale, then
centered vertically on 720x1640) while keeping the original PNG payloads; the
GL quad stretches each PNG to the scaled trim rectangle.

Usage: ke7-bootanim-scale.py <in.zip> <out.zip> [width height]
"""
import io, re, struct, sys, zipfile

def main():
    if len(sys.argv) not in (3, 5):
        raise SystemExit(__doc__)
    src, dst = sys.argv[1], sys.argv[2]
    out_w = int(sys.argv[3]) if len(sys.argv) == 5 else 720
    out_h = int(sys.argv[4]) if len(sys.argv) == 5 else 1616
    zin = zipfile.ZipFile(src)
    desc = zin.read('desc.txt').decode()
    m = re.match(r'(\d+)\s+(\d+)\s+(\d+)(.*)', desc.splitlines()[0])
    if not m:
        raise SystemExit('bad desc.txt')
    aw, ah, fps, rest = int(m.group(1)), int(m.group(2)), int(m.group(3)), m.group(4)
    sx, sy = out_w / aw, out_h / ah
    new_desc = f'{out_w} {out_h} {fps}{rest}\n' + '\n'.join(desc.splitlines()[1:]) + '\n'

    def scale_line(line):
        mm = re.fullmatch(r'(\d+)x(\d+)\+(\d+)\+(\d+)', line.strip())
        if not mm:
            return line, False
        w, h, x, y = map(int, mm.groups())
        nw = max(1, round(w * sx)); nh = max(1, round(h * sy))
        nx = round(x * sx); ny = round(y * sy)
        return f'{nw}x{nh}+{nx}+{ny}', True

    zout = zipfile.ZipFile(dst, 'w')
    for info in zin.infolist():
        name = info.filename
        if name.endswith('/'):
            continue
        if name == 'desc.txt':
            data = new_desc.encode()
        elif name.endswith('/trim.txt') or name == 'trim.txt':
            lines = zin.read(name).decode().splitlines()
            out_lines = []
            for l in lines:
                nl, ok = scale_line(l)
                if not ok:
                    raise SystemExit(f'unparsed trim line in {name}: {l!r}')
                out_lines.append(nl)
            data = ('\n'.join(out_lines) + '\n').encode()
        else:
            data = zin.read(name)
        zi = zipfile.ZipInfo(name, date_time=info.date_time)
        zi.compress_type = zipfile.ZIP_STORED  # bootanimation only accepts stored entries
        zi.external_attr = info.external_attr
        zout.writestr(zi, data)
    zout.close()
    print(f'scaled {aw}x{ah} -> {out_w}x{out_h} ({sx:.4f},{sy:.4f}) -> {dst}')

if __name__ == '__main__':
    main()
