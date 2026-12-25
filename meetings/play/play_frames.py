#!/usr/bin/env python3
# Dense frame-by-frame capture of the demo while operating, on the SAME files
# that are deployed to GitHub Pages (docs/demo). No fakery: real jsnes, real pad.
import threading, functools, time, pathlib
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from playwright.sync_api import sync_playwright

DOCS = pathlib.Path('/mnt/disk3/work/21434/temp/w/fcdoom001/docs/demo')
OUT = pathlib.Path('/tmp/opencode/seq'); OUT.mkdir(exist_ok=True)
B = {'a': 0, 'b': 1, 'start': 3, 'up': 4, 'down': 5, 'left': 6, 'right': 7}

class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=str(DOCS)))
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{srv.server_port}/index.html'

def snap(pg, name):
    # wait until a fully-rendered frame, then freeze and grab the canvas
    pg.evaluate("""() => new Promise(res => { window._pause=false; let t=0;
        function chk(){ const d=document.getElementById('c').getContext('2d').getImageData(0,0,256,240).data;
            let nz=0; for(let i=0;i<d.length;i+=4) if(d[i]||d[i+1]||d[i+2]) nz++;
            if(nz>30000){ window._pause=true; res(nz);} else if(++t>150) res(nz); else requestAnimationFrame(chk);} chk();});""")
    pg.query_selector('#c').screenshot(path=str(OUT / (name + '.png')))
    pg.evaluate("window._pause=false")

with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={'width': 900, 'height': 1000})
    errs = []
    pg.on('pageerror', lambda e: errs.append('pageerror: ' + str(e)))
    pg.on('console', lambda m: errs.append(m.type + ': ' + m.text) if m.type == 'error' else None)
    pg.goto(url, wait_until='load', timeout=45000)
    pg.screenshot(path=str(OUT / 'a_loading.png'), full_page=True)   # loader overlay
    pg.wait_for_selector('#c', timeout=15000)
    pg.wait_for_function("typeof nes !== 'undefined' && !!nes.cpu", timeout=30000)
    pg.evaluate("window._fc=0; window._pause=false; const of=nes.frame.bind(nes); nes.frame=()=>{ if(window._pause) return; of(); window._fc++; };")
    time.sleep(1.0)
    snap(pg, 'b_start')
    pg.evaluate(f"nes.buttonDown(1,{B['start']})"); time.sleep(0.1); pg.evaluate(f"nes.buttonUp(1,{B['start']})")
    # walk forward, one frame every ~0.25s
    pg.evaluate(f"nes.buttonDown(1,{B['up']})")
    for i in range(6):
        time.sleep(0.25); snap(pg, f'c_walk{i}')
    pg.evaluate(f"nes.buttonUp(1,{B['up']})")
    # turn right
    pg.evaluate(f"nes.buttonDown(1,{B['right']})")
    for i in range(6):
        time.sleep(0.2); snap(pg, f'd_turn{i}')
    pg.evaluate(f"nes.buttonUp(1,{B['right']})")
    # fire
    pg.evaluate(f"nes.buttonDown(1,{B['a']})"); time.sleep(0.15); pg.evaluate(f"nes.buttonUp(1,{B['a']})")
    snap(pg, 'e_fire')
    print('frames run:', pg.evaluate('window._fc'))
    print('errors:', errs[:10])
    b.close()
print('done')
