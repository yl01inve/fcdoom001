#!/usr/bin/env python3
# Copyright (C) 2026 fcdoom001 team. GPL-3.0-only.
"""Extract DOOM E1M1 from the shareware IWAD into build/map.bin for the engine.

Source IWAD: the freely-redistributable shareware DOOM1.WAD (id Software,
1993). It is NOT committed; fetch it (see README) to tools/doom1.wad.
map.bin layout:
  u8 W, u8 H, u8 nmon, u8 nitem, u16 playerX, u16 playerY, u8 playerAng, u8 pad
  u8 walls[W*H]                 (1 = solid)
  { u8 type, u16 x, u16 y, u8 ang } * nmon
  { u8 type, u16 x, u16 y, u8 ang } * nitem
World coords are (doom - mapMin), in DOOM map units (1 cell = 64 units).
"""
import struct, pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
WAD = ROOT / 'tools' / 'doom1.wad'
OUT = ROOT / 'build' / 'map.bin'
CELL = 64

def read_lumps(path, marker):
    d = path.read_bytes()
    _, n, off = struct.unpack('<4sii', d[:12])
    dirs = [struct.unpack('<ii8s', d[off+i*16:off+i*16+16]) for i in range(n)]
    dirs = [(nm.rstrip(b'\0').decode(), p, s) for p, s, nm in dirs]
    names = [x[0] for x in dirs]; i = names.index(marker)
    L = {}
    for j in range(i+1, i+11):
        nm, p, s = dirs[j]
        if nm in ('THINGS','LINEDEFS','VERTEXES'): L[nm] = d[p:p+s]
    return L

def main():
    if not WAD.exists():
        sys.exit('missing %s (fetch the shareware DOOM1.WAD)' % WAD)
    L = read_lumps(WAD, 'E1M1')
    V = [struct.unpack('<hh', L['VERTEXES'][i:i+4]) for i in range(0, len(L['VERTEXES']), 4)]
    LD = [struct.unpack('<HHHHHhh', L['LINEDEFS'][i:i+14]) for i in range(0, len(L['LINEDEFS']), 14)]
    T = [struct.unpack('<hhhhh', L['THINGS'][i:i+10]) for i in range(0, len(L['THINGS']), 10)]
    minx = min(v[0] for v in V); miny = min(v[1] for v in V)
    maxx = max(v[0] for v in V); maxy = max(v[1] for v in V)
    W = (maxx-minx)//CELL + 1; H = (maxy-miny)//CELL + 1
    wall = bytearray(W*H)
    def mark(x, y):
        c = int((x-minx)//CELL); r = int((y-miny)//CELL)
        if 0 <= c < W and 0 <= r < H: wall[r*W+c] = 1
    for v1, v2, fl, sp, tg, fr, bk in LD:
        if bk != -1: continue                       # two-sided = walkable
        x1, y1 = V[v1]; x2, y2 = V[v2]
        dx, dy = x2-x1, y2-y1
        ln = max(1.0, (dx*dx+dy*dy) ** 0.5)
        # the void is on the left of v1->v2; push samples half a cell into it
        ox, oy = -dy/ln*CELL/2.0, dx/ln*CELL/2.0
        dist = max(abs(dx), abs(dy)); steps = max(1, dist//8)
        for k in range(steps+1):
            mark(x1+dx*k//steps + ox, y1+dy*k//steps + oy)
    MON = {9, 3004, 3001, 3002, 3003, 3005, 3006, 65, 66, 68, 64, 71}
    ITM = {2001,2002,2003,2004,2005,2006,2007,2008,2010,2047,2011,2012,2013,2014,
           2015,2018,2019,2022,2023,2024,2025,2026,2028,2045,2046,2048,2049}
    mon = []; itm = []; px = py = pa = 0
    for x, y, a, t, f in T:
        if t == 1: px, py, pa = x-minx, y-miny, a
        elif t in MON: mon.append((t, x-minx, y-miny, a))
        elif t in ITM: itm.append((t, x-minx, y-miny, a))
    # guarantee spawns sit in open cells (grid quantisation can clip them to a wall)
    def clear(x, y):
        c = int(x // CELL); r = int(y // CELL)
        if 0 <= c < W and 0 <= r < H: wall[r*W+c] = 0
    clear(px, py)
    for _t, _x, _y, _a in mon: clear(_x, _y)
    def rec(lst):
        b = bytearray()
        for t, x, y, a in lst: b += struct.pack('<BHHB', t & 255, x, y, a & 255)
        return b
    out = bytearray(struct.pack('<BBBBHHBB', W, H, len(mon), len(itm), px, py, pa, 0))
    out += wall + rec(mon) + rec(itm)
    OUT.parent.mkdir(exist_ok=True); OUT.write_bytes(out)
    print('map.bin: %dx%d, %d monsters, %d items, start (%d,%d) ang %d, %d bytes'
          % (W, H, len(mon), len(itm), px, py, pa, len(out)))

if __name__ == '__main__':
    main()
