#!/usr/bin/env python3
# Frame-by-frame capture of the LIVE GitHub Pages demo + button operations, to
# see exactly what a visitor gets. No local server, no faking.
import time, pathlib
from playwright.sync_api import sync_playwright

OUT = pathlib.Path('/tmp/opencode/live'); OUT.mkdir(exist_ok=True)
URL = 'https://yl01inve.github.io/fcdoom001/demo/'
B = {'a': 0, 'b': 1, 'select': 2, 'start': 3, 'up': 4, 'down': 5, 'left': 6, 'right': 7}

def stats(pg):
    return pg.evaluate("""() => { const c=document.getElementById('c');
      const d=c.getContext('2d').getImageData(0,0,c.width,c.height).data;
      let nz=0, s=new Set();
      for(let i=0;i<d.length;i+=4){ const v=d[i]+','+d[i+1]+','+d[i+2]; if(v!=='0,0,0') nz++; s.add(v); }
      let rom=0; try{ rom = nes.rom.length; }catch(e){}
      let fc=0; try{ fc = window._fc||0; }catch(e){}
      return {nz, colors:s.size, rom, fc}; }""")

with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={'width': 900, 'height': 900})
    errs = []
    pg.on('pageerror', lambda e: errs.append('pageerror: ' + str(e)))
    pg.on('console', lambda m: errs.append(m.type + ': ' + m.text) if m.type in ('error','warning') else None)
    pg.goto(URL, wait_until='load', timeout=45000)
    pg.wait_for_selector('#c', timeout=15000)
    # install frame counter + pause hook
    try:
        pg.wait_for_function("typeof nes !== 'undefined' && !!nes.cpu", timeout=30000)
        pg.evaluate("window._fc=0; window._pause=false; const of=nes.frame.bind(nes); nes.frame=()=>{ if(window._pause) return; of(); window._fc++; };")
    except Exception as e:
        print('nes hook failed:', e)
    # 1) capture the "as seen on load" view frame by frame (no input)
    for i in range(6):
        time.sleep(0.35)
        s = stats(pg)
        pg.query_selector('#c').screenshot(path=str(OUT / f'load_{i}.png'))
        print('load', i, s)
    # 2) operate: START, walk, turn, fire -- capture each step
    def hold(k, sec):
        pg.evaluate(f"nes.buttonDown(1, {B[k]})"); time.sleep(sec); pg.evaluate(f"nes.buttonUp(1, {B[k]})")
    def tap(k):
        pg.evaluate(f"nes.buttonDown(1, {B[k]})"); time.sleep(0.1); pg.evaluate(f"nes.buttonUp(1, {B[k]})"); time.sleep(0.15)
    ops = [('start', lambda: tap('start')), ('walk', lambda: hold('up', 1.5)),
           ('turn', lambda: hold('right', 1.0)), ('fire', lambda: tap('a'))]
    for name, fn in ops:
        fn()
        time.sleep(0.3)
        s = stats(pg)
        pg.query_selector('#c').screenshot(path=str(OUT / f'op_{name}.png'))
        print(name, s)
    print('errors:', errs[:10])
    b.close()
print('done')
