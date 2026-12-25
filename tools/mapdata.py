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
    for _t, _x, _y, _a in itm: clear(_x, _y)

    # ---- CPU auto-play route: BFS from the start to E1M1's exit (linedef
    # special 11, the exit switch), then store the waypoints for the ROM. ----
    def solid(c, r): return not (0 <= c < W and 0 <= r < H) or wall[r*W+c]
    start = (px // CELL, py // CELL)
    # exit switch midpoint (from LINEDEFS special 11) -> nearest reachable cell
    ex = ey = None
    for v1, v2, fl, sp, tg, fr, bk in LD:
        if sp == 11:
            x1, y1 = V[v1]; x2, y2 = V[v2]
            ex, ey = (x1 + x2) // 2 - minx, (y1 + y2) // 2 - miny
            break
    from collections import deque
    dist = {start: 0}; par = {}; q = deque([start])
    while q:
        c, r = q.popleft()
        for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c + dc, r + dr)
            if n not in dist and not solid(*n):
                dist[n] = dist[(c, r)] + 1; par[n] = (c, r); q.append(n)
    if ex is None or not dist:
        sys.exit('cannot find an exit / route')
    swc, swr = ex // CELL, ey // CELL
    goal = min(dist, key=lambda p: (abs(p[0] - swc) + abs(p[1] - swr), p[1], p[0]))
    path = []; cur = goal
    while cur != start:
        path.append(cur); cur = par[cur]
    path.append(start); path.reverse()
    # drop points that are collinear (keep every corner) to shorten the list
    simp = [path[0]]
    for i in range(1, len(path) - 1):
        a, b, c = simp[-1], path[i], path[i + 1]
        if (b[0] - a[0], b[1] - a[1]) != (c[0] - b[0], c[1] - b[1]):
            simp.append(b)
    simp.append(path[-1])
    (ROOT / 'build' / 'path.inc').write_text(
        'exit_col = %d\nexit_row = %d\ncpu_path_len = %d\ncpu_path:\n' % (goal[0], goal[1], len(simp)) +
        '  .byte ' + ','.join('%d,%d' % p for p in simp) + '\n')
    print('cpu route: start %s -> exit %s (%d cells, %d waypoints)'
          % (start, goal, len(path), len(simp)))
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
