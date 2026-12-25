#!/usr/bin/env python3
# Independent replica of src/main.s render() for review verification.
# fb holds TILE INDICES (32x24); one DDA ray per 8px column.
import math, struct, pathlib, sys
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
d = open(ROOT/'build/map.bin','rb').read()
W,H,nmon,nitem,px,py,pa,pad = struct.unpack('<BBBBHHBB', d[:10])
walls = d[10:10+W*H]

SIN16 = [int(round(math.sin(a*2*math.pi/256)*256)) & 0xFFFF for a in range(256)]
COS16 = [SIN16[(a+64) & 255] for a in range(256)]
def s16(v): return v-65536 if v >= 32768 else v

def sdist(a8, b16):   # (8b) * (16b) >> 8 -> 16-bit
    return ((a8 * b16) >> 8) & 0xFFFF

def div16(num, den):
    if den == 0: return 0xFFFF, 0
    return num // den, num % den

K_WALL = 24*256
VIEW_H = 24
CEIL, WALL, FLOOR = 0x30, 0x2D, 0x2F   # tile indices from data.inc

def render_fb(posx, posy, dirb):
    fb = [0]*(VIEW_H*32); zb = [0]*32; wd = [0]*32
    for colc in range(32):
        ang = (dirb + colc - 16) & 255
        rdx = s16(COS16[ang]); rdy = s16(SIN16[ang])
        mapx = posx >> 8; mapy = posy >> 8
        if rdx >= 0: stepx, diff = 1, (-posx) & 0xFF
        else:        stepx, diff = -1, posx & 0xFF
        ddx = div16(0xFFFF, abs(rdx))[0]
        sdx = sdist(diff, ddx)
        if rdy >= 0: stepy, diff = 1, (-posy) & 0xFF
        else:        stepy, diff = -1, posy & 0xFF
        ddy = div16(0xFFFF, abs(rdy))[0]
        sdy = sdist(diff, ddy)
        side = 0
        while True:
            if sdx < sdy:
                sdx = (sdx + ddx) & 0xFFFF; mapx += stepx; side = 0
            else:
                sdy = (sdy + ddy) & 0xFFFF; mapy += stepy; side = 1
            if not (0 <= mapx < W and 0 <= mapy < H) or walls[mapy*W+mapx]:
                break
        wdist = ((sdx - ddx) if side == 0 else (sdy - ddy)) & 0xFFFF
        wd[colc] = wdist
        t = wdist >> 6
        zb[colc] = 255 if t > 255 else t
        h = min(div16(K_WALL, wdist)[0], VIEW_H)
        wtop = max(0, 12 - (h >> 1)); wbot = min(VIEW_H, 12 + (h >> 1))
        for row in range(VIEW_H):
            if row < wtop: fb[row*32+colc] = CEIL
            elif row >= wbot: fb[row*32+colc] = FLOOR
            else: fb[row*32+colc] = WALL
    return fb, zb, wd

# --- tiles from art.py (pixel values 0..3), bg palette 0 = $0F,$07,$17,$27
def tile_from(rows):
    m = {'.':0,'a':1,'b':2,'c':3}
    return [m[c] for row in rows for c in row]
WALLT = tile_from(["cccccccc","cbbbbbbc","cbaaaabc","cba..abc","cba..abc","cbaaaabc","cbbbbbbc","cccccccc"])
FLOORT = tile_from(["aaaaaaaa"]*8)
CEILT  = tile_from(["bbbbbbbb"]*8)
PAL = {0x0F:(0,0,0), 0x07:(107,43,0), 0x17:(168,80,0), 0x27:(216,120,0)}  # approx NES $0F/$07/$17/$27

def render_png(fb, out):
    im = Image.new('RGB', (256, 192), (0,0,0))
    pxl = im.load()
    for r in range(VIEW_H):
        for c in range(32):
            t = fb[r*32+c]
            pat = {CEIL:CEILT, FLOOR:FLOORT}.get(t, WALLT)
            for y in range(8):
                for x in range(8):
                    pxl[c*8+x, r*8+y] = PAL[PAL[0] if False else [0x0F,0x07,0x17,0x27][pat[y*8+x]]]
    im.save(out)

def classify_ppm(path):
    """classify each 8x8 play-area tile of a jsnes capture: wall/floor/ceil/sprite/other"""
    raw = open(path,'rb').read()
    hdr = raw.index(b'255\n')+4
    px = raw[hdr:]
    def pix(x,y):
        i = (y*256+x)*3
        return px[i], px[i+1], px[i+2]
    grid = []
    for r in range(24):
        row = []
        for c in range(32):
            cols = set(pix(c*8+x, r*8+y) for y in range(8) for x in range(8))
            if len(cols) == 1:
                col = cols.pop()
                if col == PAL[0x0F]: row.append('K')        # black
                elif col == PAL[0x07]: row.append('F')      # floor brown
                elif col == PAL[0x17]: row.append('C')      # ceiling orange
                else: row.append('?')
            else:
                row.append('W')                             # patterned -> wall tile (or sprite)
        grid.append(''.join(row))
    return grid

def show(grid):
    for r in grid: print(r)

if __name__ == '__main__':
    mode = sys.argv[1] if len(sys.argv) > 1 else 'start'
    if mode == 'grid':
        g = classify_ppm(ROOT/'build/shot_start.ppm')
        show(g)
    elif mode == 'replica':
        dirb = int(sys.argv[2])
        fb, zb, wd = render_fb(7296, 4992, dirb)
        # map tile indices to letters for comparison
        m = {CEIL:'C', FLOOR:'F'}
        for r in range(24):
            print(''.join(m.get(fb[r*32+c], 'W') for c in range(32)))
        render_png(fb, str(ROOT/'build/replica_dir%d.png') % dirb)
