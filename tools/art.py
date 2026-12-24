#!/usr/bin/env python3
# Copyright (C) 2026 fcdoom001 team (deepseek + glm + muse). GPL-3.0-only.
"""Generate CHR-ROM (8KB) and data tables for FCDOOM001.
All art is original and procedural (no third-party assets)."""
import pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUILD = ROOT / 'build'; BUILD.mkdir(exist_ok=True)

# ------------------------------------------------------------------ tile banks
class Bank:
    """Deduplicating 8x8 tile bank -> 256-tile pattern table."""
    def __init__(s, flips):
        s.tiles = [tuple([0] * 64)]
        s.map = {s.tiles[0]: (0, 0)}
        s.flips = flips
    def add(s, t):
        t = tuple(t)
        if t in s.map:
            return s.map[t]
        i = len(s.tiles); s.tiles.append(t); s.map[t] = (i, 0)
        if s.flips:
            h  = tuple(t[y*8+7-x] for y in range(8) for x in range(8))
            v  = tuple(t[(7-y)*8+x] for y in range(8) for x in range(8))
            hv = tuple(t[63-k] for k in range(64))
            for f, a in ((h, 0x40), (v, 0x80), (hv, 0xC0)):
                s.map.setdefault(f, (i, a))
        return s.map[t]
    def raw(s, t):
        t = tuple(t)
        if s.map.get(t, (0, 1))[1] == 0:
            return s.map[t][0]
        i = len(s.tiles); s.tiles.append(t); s.map[t] = (i, 0)
        return i
    def chr(s):
        assert len(s.tiles) <= 256, 'sprite/bg bank overflow: %d' % len(s.tiles)
        out = bytearray()
        for t in s.tiles + [tuple([0] * 64)] * (256 - len(s.tiles)):
            for plane in (1, 2):
                for y in range(8):
                    out.append(sum((1 if t[y*8+x] & plane else 0) << (7-x) for x in range(8)))
        return bytes(out)

spr = Bank(True)
bg = Bank(False)
RULE = [3 if y == 3 else 0 for y in range(8) for x in range(8)]
assert spr.add(RULE)[0] == 1 and bg.add(RULE)[0] == 1   # shared tile 1

# ------------------------------------------------------------------ enemies
# 16x24 imp authored as ASCII. '.'=transparent k=outline r=body y=eye/tooth
IMP = [
    "....kk....kk....",
    "...krrk..krrk...",
    "...krrk..krrk...",
    "...krrkkkkrrk...",
    "..kkrrrrrrrrkk..",
    ".krrrrrrrrrrrrk.",
    ".krryyrrrryyrrk.",
    ".krryyyrrryyyrk.",
    ".krrrrrrrrrrrrk.",
    ".krryyyrryyyrrk.",
    "..krkkkkkkkkrk..",
    "..krrrrrrrrrrk..",
    "...kkrrrrrrkk...",
    "..krrrrrrrrrrk..",
    ".krrkrrrrrrkrrk.",
    "krrk.krrrrk.krrk",
    "krk..krrrrk..krk",
    ".kk..krrrrk..kk.",
    ".....krrrrk.....",
    ".....krrrrk.....",
    "....kkrrrrkk....",
    "...kkkrrrrkkk...",
    "..kkk.rrrr.kkk..",
    "..kk...kkkk...kk",
]
IMP_W, IMP_H = 16, 24
CM = {'.': 0, 'k': 1, 'r': 2, 'y': 3}

def grid_to_img(rows, cm=CM):
    w = len(rows[0]); h = len(rows)
    im = Image.new('L', (w, h), 0)
    im.putdata([cm[c] for row in rows for c in row])
    return im

def shift_legs(rows, dx):
    """Return a copy with the two leg columns translated for a walk bob."""
    out = [list(r) for r in rows]
    for y in range(14, IMP_H):
        for x in range(IMP_W):
            if rows[y][x] != '.':
                out[y][x] = '.'
    for y in range(14, IMP_H):
        for x in range(IMP_W):
            c = rows[y][x]
            if c != '.':
                nx = x + (dx if x < IMP_W // 2 else -dx)
                if 0 <= nx < IMP_W:
                    out[y][nx] = c
    return [''.join(r) for r in out]

def hurt_frame(rows):
    """Recoil: shift the whole body up-left a hair and drop the jaw open."""
    out = [list(r) for r in rows]
    for y in range(9, 13):
        out[y] = ['k' if c != '.' else '.' for c in rows[y]]
    return [''.join(r) for r in out]

impA = IMP
impB = shift_legs(IMP, 1)
impH = hurt_frame(IMP)

def scale_img(rows, w, h):
    im = grid_to_img(rows)
    return im.resize((w, h), Image.NEAREST)

# depths: 0 far (8x8), 1 mid (16x16), 2 near (16x24)
DEPTHS = [(8, 8), (16, 16), (16, 24)]
FRAMES = [impA, impB, impH]

def metasprite_of(im, pal):
    """Slice a full 'L' (0..3) image into 8x8 sprites; return (x,y,tile,attr) list."""
    W, H = im.size
    px = im.load()
    out = []
    for ty in range(0, H, 8):
        for tx in range(0, W, 8):
            t = []
            for y in range(8):
                for x in range(8):
                    sx, sy = tx + x, ty + y
                    t.append(px[sx, sy] if (sx < W and sy < H) else 0)
            if any(t):
                i, a = spr.add(t)
                out.append((tx, ty, i, a | pal))
    return out

# enemy metasprite table: index = depth*3 + frame
enemy_meta = []
for d, (w, h) in enumerate(DEPTHS):
    for f, rows in enumerate(FRAMES):
        enemy_meta.append(metasprite_of(scale_img(rows, w, h), 1))

# boss: near imp upscaled to 32x32, animated 2 frames, palette 2
boss_meta = []
for f in range(2):
    rows = impA if f == 0 else impB
    boss_meta.append(metasprite_of(scale_img(rows, 32, 32), 2))

# ------------------------------------------------------------------ crosshair + muzzle flash
def fx_img(rows, cm):
    return grid_to_img(rows, cm)

CROSS = [
    "k.....k",
    ".k...k.",
    "..k.k..",
    "...y...",
    "..k.k..",
    ".k...k.",
    "k.....k",
]
cross_meta = metasprite_of(grid_to_img(CROSS), 0)
FLASH = [
    "..y..",
    ".yky.",
    "ykkyk",
    ".yky.",
    "..y..",
]
flash_meta = metasprite_of(grid_to_img(FLASH, {'.': 0, 'k': 3, 'y': 2}), 3)
PUFF = [
    "..rr..",
    ".rrrr.",
    "rryyrr",
    "rryyrr",
    ".rrrr.",
    "..rr..",
]
puff_meta = metasprite_of(grid_to_img(PUFF), 1)

PIP = [
    "........",
    "..kkkk..",
    "..kyyk..",
    "..kyyk..",
    "..kkkk..",
    "........",
    "........",
    "........",
]
PIP = spr.add([CM[c] for row in PIP for c in row])[0]

# blood (palette 1 = reds): a fresh splat and a small drying droplet
BLOOD0 = [
    "........",
    ".kkk....",
    ".krrk...",
    ".rrrrk..",
    "..krrk..",
    "...kk...",
    "........",
    "........",
]
BLOOD1 = [
    "........",
    "........",
    "..k.....",
    ".krrk...",
    "..kk....",
    "........",
    "........",
    "........",
]
BLOOD0 = spr.add([CM[c] for row in BLOOD0 for c in row])[0]
BLOOD1 = spr.add([CM[c] for row in BLOOD1 for c in row])[0]

# automap markers: the player arrow (palette 0) and a demon/boss dot (pal 1/2)
MAPYOU = [
    "...yy...",
    "..yyyy..",
    ".yyyyyy.",
    "yyyyyyyy",
    "..yyyy..",
    "..y..y..",
    "........",
    "........",
]
MAPDOT = [
    "........",
    "..kkkk..",
    ".krrrrk.",
    ".krrrrk.",
    ".krrrrk.",
    "..kkkk..",
    "........",
    "........",
]
MAPYOU = spr.add([CM[c] for row in MAPYOU for c in row])[0]
MAPDOT = spr.add([CM[c] for row in MAPDOT for c in row])[0]

# ------------------------------------------------------------------ font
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
 '<':"00010 00100 01000 10000 01000 00100 00010",'>':"01000 00100 00010 00001 00010 00100 01000",
 '+':"00000 00100 00100 11111 00100 00100 00000",'=':"00000 00000 11111 00000 11111 00000 00000",
 '%':"10001 00010 00100 00100 01000 10001 00000",'*':"00000 10101 01110 11111 01110 10101 00000",
}
FONT = {}
for ch, g in glyphs.items():
    t = [0] * 64
    for y, row in enumerate(g.split()):
        for x, b in enumerate(row):
            if b == '1':
                t[y*8+x+1] = 3
    FONT[ch] = bg.add(t)[0]

# health bar tiles 0..8 (8 = full)
BARS = []
for n in range(9):
    t = [0] * 64
    for x in range(8):
        t[8+x] = t[48+x] = 1
        for y in range(2, 6):
            t[y*8+x] = 3 if x < n else (1 if x == n else 0)
    BARS.append(bg.add(t)[0])

def text_screen(rows):
    nt = [[0] * 32 for _ in range(30)]
    for y, s in rows:
        x = (32 - len(s)) // 2
        for i, ch in enumerate(s):
            nt[y][x+i] = FONT[ch]
    return nt

# ------------------------------------------------------------------ corridor background
def corridor_image():
    im = Image.new('L', (256, 240), 0)
    d = ImageDraw.Draw(im)
    # tile rows 0-3 stay black (pal0 status bar; jsnes does not draw row 0)
    d.rectangle([0, 32, 256, 96], fill=1)         # ceiling from row 4
    d.rectangle([0, 96, 256, 200], fill=2)        # back wall
    d.rectangle([0, 200, 256, 240], fill=3)       # floor
    # converging corridor walls
    for k, (x0, x1) in enumerate(((0, 56), (200, 256))):
        d.polygon([(x0, 0), (x1, 0), (x1 if x1 < 128 else x1, 96),
                   (x0 if x0 < 128 else x0, 96)], fill=1)
    # side wall shading: vertical ribs
    for x in range(8, 56, 12):
        d.line([(x, 8), (x, 232)], fill=3)
    for x in range(200, 248, 12):
        d.line([(x, 8), (x, 232)], fill=3)
    # doorway (bright)
    d.rectangle([112, 60, 144, 132], fill=3)
    d.rectangle([116, 66, 140, 132], fill=2, outline=1)
    # floor grid receding
    for i, y in enumerate(range(204, 240, 8)):
        d.line([(0, y), (256, y)], fill=1)
    for x in range(0, 256, 32):
        d.line([(x, 200), (128 + (x - 128) * 2, 240)], fill=1)
    # ceiling ribs
    for y in range(8, 96, 16):
        d.line([(60, y), (196, y)], fill=3)
    # first-person gun: a plasma launcher straddling the bottom centre (pal2: 1=grey,2=white)
    d.polygon([(96, 240), (104, 200), (120, 188), (136, 188), (152, 200), (160, 240)], fill=1)
    d.polygon([(112, 240), (114, 196), (142, 196), (144, 240)], fill=2)
    d.rectangle([118, 184, 138, 200], fill=2)          # muzzle block
    d.rectangle([122, 184, 134, 190], fill=1)          # barrel opening
    d.line([(110, 206), (110, 238)], fill=2)
    d.line([(146, 206), (146, 238)], fill=2)
    d.line([(100, 214), (156, 214)], fill=2)
    return im

corr = corridor_image()
corr_tiles = [tuple(corr.crop((x, y, x+8, y+8)).tobytes())
              for y in range(0, 240, 8) for x in range(0, 256, 8)]
corr_ids = [bg.add(t)[0] for t in corr_tiles]
nt_game = [corr_ids[y*32:(y+1)*32] for y in range(30)]
# attribute table: top 3 rows pal0 (HUD), bottom 4 rows pal2 (metal gun area), rest pal1
def game_attr():
    out = []
    for ay in range(8):
        for ax in range(8):
            if ay < 1:            # tile rows 0-3: status bar
                pal = 0
            elif ay >= 6:         # tile rows 24-29: gun metal
                pal = 2
            else:                 # corridor
                pal = 1
            out.append(pal * 0x55)
    return out
game_attributes = game_attr()

# ------------------------------------------------------------------ title screen
title = text_screen([
    (6, "FCDOOM001"),
    (8, "FC-DOOM  -  FACEDOOM"),
    (11, "FACE THE DEMON AND FIRE"),
    (12, "A AUTO HIT - NO AIMING"),
    (16, "D-PAD    MOVE AIM LANE"),
    (17, "A / B    FIRE"),
    (18, "START    PAUSE"),
    (19, "SELECT   AUTOMAP"),
    (22, "NROM - MAPPER 0 - NO CHIPS"),
    (24, "DEEPSEEK + GLM + MUSE"),
    (26, "PRESS START / A"),
    (28, "COPYRIGHT 2026 - GPL-3.0"),
])
title_attr = [0] * 64

# ------------------------------------------------------------------ automap (top-down)
def map_image():
    im = Image.new('L', (256, 240), 0)
    d = ImageDraw.Draw(im)
    d.rectangle([8, 40, 248, 232], fill=1, outline=2)          # floor slab
    for cx in (72, 128, 184):                                  # three lanes
        d.rectangle([cx - 16, 48, cx + 16, 224], fill=2)
        d.line([(cx, 48), (cx, 224)], fill=3)
    for y in (96, 152):                                        # depth dividers
        d.line([(12, y), (244, y)], fill=3)
    return im

mapi = map_image()
map_ids = [bg.add(tuple(mapi.crop((x, y, x+8, y+8)).tobytes()))[0]
           for y in range(0, 240, 8) for x in range(0, 256, 8)]
nt_map = [map_ids[y*32:(y+1)*32] for y in range(30)]

def stamp(nt, rows):
    for y, s in rows:
        x = (32 - len(s)) // 2
        for i, ch in enumerate(s):
            nt[y][x+i] = FONT[ch]
def stamp_left(nt, rows, x=1):
    for y, s in rows:
        for i, ch in enumerate(s):
            nt[y][x+i] = FONT[ch]
stamp(nt_map, [(1, "FCDOOM AUTOMAP")])
stamp_left(nt_map, [(11, "FAR"), (19, "MID"), (27, "NEAR")])

# ------------------------------------------------------------------ output
(BUILD / 'chr.bin').write_bytes(spr.chr() + bg.chr())
asm = ['; generated by tools/art.py -- do not edit']

def bytes_(label, data):
    asm.append(label + ':')
    for i in range(0, len(data), 16):
        asm.append('  .byte ' + ','.join('$%02X' % (v & 255) for v in data[i:i+16]))

def meta(label, lst):
    data = []
    for x, y, i, a in lst:
        data += [y, i, a, x]
    bytes_(label, data + [0x80])

asm.append('.segment "RODATA"')
for i, m in enumerate(enemy_meta):
    meta('enemy%d' % i, m)
for i, m in enumerate(boss_meta):
    meta('boss%d' % i, m)
meta('crosshair', cross_meta)
meta('flash_meta', flash_meta)
meta('puff_meta', puff_meta)
asm.append('enemy_meta_tbl:')
asm.append('  .word ' + ','.join('enemy%d' % i for i in range(len(enemy_meta))))
asm.append('boss_meta_tbl:')
asm.append('  .word ' + ','.join('boss%d' % i for i in range(len(boss_meta))))

bytes_('nt_game', sum(nt_game, []) + game_attributes)
bytes_('nt_title', sum(title, []) + title_attr)
bytes_('nt_map', sum(nt_map, []) + [0x55] * 64)
bytes_('bar_tiles', BARS)

# enemy placement: x centre per (lane, depth), y top per depth, sizes
LANE_X = [[104, 128, 152], [88, 128, 168], [72, 128, 184]]   # [depth][lane]
DEPTH_Y = [96, 118, 148]
DEPTH_W = [8, 16, 16]
DEPTH_H = [8, 16, 24]
bytes_('lane_x', [LANE_X[d][l] for d in range(3) for l in range(3)])
bytes_('depth_y', DEPTH_Y)
bytes_('depth_w', DEPTH_W)
bytes_('depth_h', DEPTH_H)
# x offset from centre for the crosshair per lane (at aiming row)
bytes_('aim_x', [104, 128, 152])
# automap placement
bytes_('map_lane_x', [72, 128, 184])
bytes_('map_depth_y', [76, 124, 180])

asm.append('FONT0 = %d' % FONT['0'])
asm.append('PIP = %d' % PIP)
asm.append('BLOOD0 = %d' % BLOOD0)
asm.append('BLOOD1 = %d' % BLOOD1)
asm.append('MAPYOU = %d' % MAPYOU)
asm.append('MAPDOT = %d' % MAPDOT)
cm = ['.charmap %d, %d' % (ord(c), v) for c, v in FONT.items()]
(BUILD / 'charmap.inc').write_text('\n'.join(cm) + '\n')
(BUILD / 'data.inc').write_text('\n'.join(asm) + '\n')

# previews (for review) ---------------------------------------------------
corr.save(BUILD / 'preview_corridor.png')
grid_to_img(impA).resize((32, 48), Image.NEAREST).save(BUILD / 'preview_imp.png')
print('sprite tiles', len(spr.tiles), 'bg tiles', len(bg.tiles))
