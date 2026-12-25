#!/usr/bin/env python3
# Copyright (C) 2026 fcdoom001 team (deepseek + glm + muse). GPL-3.0-only.
"""Generate CHR-ROM (8KB) and data tables for FCDOOM (E1M1 raycaster).
All art is original and procedural (no third-party assets)."""
import math, pathlib
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUILD = ROOT / 'build'; BUILD.mkdir(exist_ok=True)

class Bank:
    def __init__(s, flips):
        s.tiles = [tuple([0] * 64)]
        s.map = {s.tiles[0]: (0, 0)}
        s.flips = flips
    def add(s, t):
        t = tuple(t)
        if t in s.map: return s.map[t]
        i = len(s.tiles); s.tiles.append(t); s.map[t] = (i, 0)
        if s.flips:
            h  = tuple(t[y*8+7-x] for y in range(8) for x in range(8))
            v  = tuple(t[(7-y)*8+x] for y in range(8) for x in range(8))
            hv = tuple(t[63-k] for k in range(64))
            for f, a in ((h, 0x40), (v, 0x80), (hv, 0xC0)):
                s.map.setdefault(f, (i, a))
        return s.map[t]
    def chr(s):
        assert len(s.tiles) <= 256, 'bank overflow: %d' % len(s.tiles)
        out = bytearray()
        for t in s.tiles + [tuple([0] * 64)] * (256 - len(s.tiles)):
            for plane in (1, 2):
                for y in range(8):
                    out.append(sum((1 if t[y*8+x] & plane else 0) << (7-x) for x in range(8)))
        return bytes(out)

spr = Bank(True)
bg = Bank(False)
RULE = [3 if y == 3 else 0 for y in range(8) for x in range(8)]
assert spr.add(RULE)[0] == 1 and bg.add(RULE)[0] == 1

# ------------------------------------------------------------------ font (8x8, 3=ink)
glyphs = {
 '0':"01110 10011 10101 10101 11001 10001 01110",'1':"00100 01100 00100 00100 00100 00100 01110",
 '2':"01110 10001 00001 00110 01000 10000 11111",'3':"11110 00001 00001 01110 00001 00001 11110",
 '4':"00010 00110 01010 10010 11111 00010 00010",'5':"11111 10000 11110 00001 00001 10001 01110",
 '6':"00110 01000 10000 11110 10001 10001 01110",'7':"11111 00001 00010 00100 01000 01000 01000",
 '8':"01110 10001 10001 01110 10001 10001 01110",'9':"01110 10001 10001 01111 00001 00010 01100",
 'A':"01110 10001 10001 11111 10001 10001 10001",'B':"11110 10001 10001 11110 10001 10001 11110",
 'C':"01110 10001 10000 10000 10000 10001 01110",'D':"11100 10010 10001 10001 10001 10010 11100",
 'E':"11111 10000 10000 11110 10000 10000 11111",'F':"11111 10000 10000 11110 10000 10000 10000",
 'G':"01110 10001 10000 10111 10001 10001 01111",'H':"10001 10001 10001 11111 10001 10001 10001",
 'I':"01110 00100 00100 00100 00100 00100 01110",'J':"00111 00010 00010 00010 00010 10010 01100",
 'K':"10001 10010 10100 11000 10100 10010 10001",'L':"10000 10000 10000 10000 10000 10000 11111",
 'M':"10001 11011 10101 10101 10001 10001 10001",'N':"10001 10001 11001 10101 10011 10001 10001",
 'O':"01110 10001 10001 10001 10001 10001 01110",'P':"11110 10001 10001 11110 10000 10000 10000",
 'R':"11110 10001 10001 11110 10100 10010 10001",'S':"01111 10000 10000 01110 00001 00001 11110",
 'T':"11111 00100 00100 00100 00100 00100 00100",'U':"10001 10001 10001 10001 10001 10001 01110",
 'V':"10001 10001 10001 10001 10001 01010 00100",'W':"10001 10001 10001 10101 10101 10101 01010",
 'Q':"01110 10001 10001 10001 10101 10010 01101",'X':"10001 10001 01010 00100 01010 10001 10001",
 'Y':"10001 10001 01010 00100 00100 00100 00100",'Z':"11111 00001 00010 00100 01000 10000 11111",
 '.':"00000 00000 00000 00000 00000 01100 01100",' ':"00000 00000 00000 00000 00000 00000 00000",
 '-':"00000 00000 00000 11111 00000 00000 00000",'!':"00100 00100 00100 00100 00100 00000 00100",
 ':':"00000 01100 01100 00000 01100 01100 00000",'/':"00001 00010 00010 00100 01000 01000 10000",
 '%':"10001 00010 00100 00100 01000 10001 00000",'*':"00000 10101 01110 11111 01110 10101 00000",
}
FONT = {}
for ch, g in glyphs.items():
    t = [0] * 64
    for y, row in enumerate(g.split()):
        for x, b in enumerate(row):
            if b == '1': t[y*8+x+1] = 3
    FONT[ch] = bg.add(t)[0]

# ------------------------------------------------------------------ world tiles
def tile_from(rows):
    m = {'.':0,'a':1,'b':2,'c':3}
    return [m[c] for row in rows for c in row]

# Wall textures: a tech-panel look in 4 brightness steps (c=3 brightest .. a=1 darkest)
_WALLPAT = ["cccccccc", "cbbbbbbc", "cbaaaabc", "cba..abc",
            "cba..abc", "cbaaaabc", "cbbbbbbc", "cccccccc"]
def wall_shade(s):
    m = {'.': 0, 'a': 1, 'b': 2, 'c': 3}
    idx = {0: '.', 1: 'a', 2: 'b', 3: 'c'}
    return tile_from([''.join(idx[max(1, m[c] - s)] if c != '.' else '.'
                               for c in row) for row in _WALLPAT])
WALLS = [bg.add(wall_shade(v))[0] for v in range(4)]      # 0=bright .. 3=dark
# a brick-ish variant for variety (4 shades)
def brick_shade():
    return tile_from([
        "bbbbbbbb",
        "b......b",
        "b......b",
        "bbbbbbbb",
        "..b..b..",
        "..b..b..",
        "..b..b..",
        "bbbbbbbb",
    ])
BRICK = [bg.add(brick_shade())[0] for _ in range(4)]
FLOOR = bg.add(tile_from(["bbbbbbbb","b.b..b.b","bbbbbbbb","b.b..b.b",
                          "bbbbbbbb","b.b..b.b","bbbbbbbb","b.b..b.b"]))[0]
CEIL  = bg.add(tile_from(["aaaaaaaa","abaaaaaa","aaaaaaaa","aaabaaaa",
                          "aaaaaaaa","abaaaaaa","aaaaaaaa","aaabaaaa"]))[0]
SLIME = bg.add(tile_from(["aaaaaaaa","abbbbbba","abbbbbba","abbbbbba",
                          "abbbbbba","abbbbbba","abbbbbba","aaaaaaaa"]))[0]
BLANK = FONT[' ']

# ------------------------------------------------------------------ sprites (spr bank)
def sv(rows): return spr.add(tile_from(rows))[0]
def sv16(rows16):                                   # 16x16 -> 4 contiguous CHR tiles
    assert len(rows16) == 16 and all(len(r) == 16 for r in rows16)
    out = []
    for ty in range(2):
        for tx in range(2):
            out.append(spr.add(tile_from([rows16[ty * 8 + y][tx * 8:tx * 8 + 8]
                                          for y in range(8)]))[0])
    return out

MON_ZOM = sv16([
    "................", "................", ".....cccccc.....",
    "....cbbbbbbc....", "....cb.aa.bc....", "....cbaaaabc....",
    "....cb.aa.bc....", ".....cbbbbc.....", "...cbbbbbbbbc...",
    "..c.bbbbbbbb.c..", "..c.bbbbbbbb.c..", "..c.bbbbbbbb.c..",
    "...cbbbbbbbc....", "....bb....bb....", "....bb....bb....",
    "...cbb....bbc..."])
MON_SGT = sv16([
    "................", "................", ".....cccccc.....",
    "....cbbbbbbc....", "....cbaaaabc....", "....cbbbbbbc....",
    ".....cbbbbc.....", "...cbbbbbbbbc...", "..c.bbbbbbbb.c..",
    "..c.bbbbbbbb.c..", "..c.bbbbbbbb.c..", "...cbbbbbbbc....",
    "...cbbbbbbbc....", "....bb....bb....", "....bb....bb....",
    "...cbb....bbc..."])
MON_IMP = sv16([
    "................", "..c..........c..", "..cc........cc..",
    "..cbc..cc..cbc..", "...cbbbbbbbbc...", "...cb.aa.aabc...",
    "...cbaaaabbbc...", "....cbbbbbbc....", "...cbbbbbbbbc...",
    "..ccbbbbbbbbcc..", "..c.bbbbbbbb.c..", "..c.bbbbbbbb.c..",
    "...cbbbbbbbc....", "....bb....bb....", "...cbb....bbc...",
    "...cbb....bbc..."])
MON_TILES = MON_ZOM + MON_SGT + MON_IMP             # 12 bytes: zom,sgt,imp x 4

ITEM_MED = sv([".bbbbb..", ".bcccb..", ".bcacb..", ".bcccb..",
               ".bbbbb..", "........", "........", "........"])
GUN = sv(["........", "...bb...", "...bcb..", "..bccbb.",
          "..bccbb.", ".bccccb.", ".bbbbbb.", "........"])
FIREBALL = sv(["...cc...", "..cbbc..", "..bbbb..", ".cbbbbc.",
               "..bbbb..", "..cbbc..", "...cc...", "........"])

# ------------------------------------------------------------------ trig tables (16-bit, value*256)
SIN16 = [int(round(math.sin(a*2*math.pi/256)*256)) & 0xFFFF for a in range(256)]
COS16 = [SIN16[(a+64) & 255] for a in range(256)]
FOV = math.radians(60)
COL = []                                            # per-column angle offset (256 = turn)
for c in range(32):
    cam = ((c+0.5) - 16.0) / 16.0
    COL.append(int(round(math.atan(cam*math.tan(FOV/2)) / (2*math.pi) * 256)) & 255)
MAP_W, MAP_H = 72, 45
ROWBASE = [h*MAP_W for h in range(MAP_H)]
MON_BASE = [13] + [min(23, 12 + round(12.0 / d)) for d in range(1, 20)]

# ------------------------------------------------------------------ output
(BUILD / 'chr.bin').write_bytes(spr.chr() + bg.chr())
asm = ['; generated by tools/art.py -- do not edit', '.segment "RODATA"']
def bytes_(label, data):
    asm.append(label + ':')
    for i in range(0, len(data), 16):
        asm.append('  .byte ' + ','.join('$%02X' % (v & 255) for v in data[i:i+16]))
def words_(label, data):
    asm.append(label + ':')
    for i in range(0, len(data), 8):
        asm.append('  .word ' + ','.join('$%04X' % (v & 0xFFFF) for v in data[i:i+8]))
bytes_('sin_lo', [v & 255 for v in SIN16])
bytes_('sin_hi', [(v >> 8) & 255 for v in SIN16])
bytes_('cos_lo', [v & 255 for v in COS16])
bytes_('cos_hi', [(v >> 8) & 255 for v in COS16])
words_('rowbase', ROWBASE)
bytes_('mon_base', MON_BASE)
bytes_('mon_tiles', MON_TILES)
bytes_('wall_shade_tbl', WALLS + BRICK)
bytes_('floor_tile', [FLOOR, CEIL, SLIME])
path_inc = BUILD / 'path.inc'
if path_inc.exists():
    asm.extend(path_inc.read_text().splitlines())
asm.append('map_data:')
asm.append('  .incbin "map.bin"')
asm.append('map_walls = map_data + 10')
asm.append('BLANK = %d' % BLANK)
asm.append('FONT0 = %d' % FONT['0'])
for nm, v in (('ITEM_MED', ITEM_MED), ('GUN', GUN), ('FIREBALL', FIREBALL)):
    asm.append('%s = %d' % (nm, v))
cm = ['.charmap %d, %d' % (ord(c), v) for c, v in FONT.items()]
(BUILD / 'charmap.inc').write_text('\n'.join(cm) + '\n')
(BUILD / 'data.inc').write_text('\n'.join(asm) + '\n')
print('sprite tiles %d  bg tiles %d' % (len(spr.tiles), len(bg.tiles)))
