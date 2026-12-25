#!/usr/bin/env python3
# Drive the real fcdoom001 web build (jsnes) with Playwright: load, walk, turn,
# shoot, and record live gameplay + emulator RAM. Evidence for the 3-model review.
import threading, functools, time, pathlib, json
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from playwright.sync_api import sync_playwright

DOCS = pathlib.Path('/mnt/disk3/work/21434/temp/w/fcdoom001/docs/demo')
OUT = pathlib.Path('/tmp/opencode/play'); OUT.mkdir(exist_ok=True)

class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *a): pass

srv = ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=str(DOCS)))
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{srv.server_port}/index.html'
print('serving', url)

B = {'a': 0, 'b': 1, 'select': 2, 'start': 3, 'up': 4, 'down': 5, 'left': 6, 'right': 7}
# ZP addresses from build/labels.txt
ADDR = {'posx': 0x16, 'posy': 0x18, 'dir': 0x1A, 'health': 0x36, 'ammo': 0x38, 'mnum': 0x47}

def rd(pg):
    return pg.evaluate("() => { const m = nes.cpu.mem; const w = a => m[a] | (m[a+1] << 8);"
                       "return {px: w(0x16), py: w(0x18), dir: m[0x1A], hp: m[0x36], ammo: m[0x38], mnum: m[0x47], fr: window._fc}; }")

def down(pg, k): pg.evaluate(f"nes.buttonDown(1, {B[k]})")
def up(pg, k):   pg.evaluate(f"nes.buttonUp(1, {B[k]})")
def hold(pg, k, sec):
    down(pg, k); time.sleep(sec); up(pg, k)
def tap(pg, k, n=1):
    for _ in range(n):
        down(pg, k); time.sleep(0.08); up(pg, k); time.sleep(0.12)

with sync_playwright() as p:
    b = p.chromium.launch(args=['--autoplay-policy=no-user-gesture-required'])
    pg = b.new_page(viewport={'width': 560, 'height': 640})
    errs = []
    pg.on('pageerror', lambda e: errs.append('pageerror: ' + str(e)))
    pg.on('console', lambda m: errs.append('console.' + m.type + ': ' + m.text) if m.type == 'error' else None)
    pg.goto(url)
    pg.wait_for_function("typeof nes !== 'undefined' && !!nes.cpu", timeout=60000)
    pg.evaluate("window._fc = 0; window._pause = false; const of = nes.frame.bind(nes); nes.frame = () => { if (window._pause) return; of(); window._fc++; };")
    time.sleep(1.0)
    log = {}
    def shot(name):
        pg.evaluate("""() => new Promise(res => { window._pause = false; let t = 0;
            function chk() { const d = document.getElementById('c').getContext('2d')
                .getImageData(0,0,256,240).data; let nz = 0;
                for (let i = 0; i < d.length; i += 4) if (d[i] || d[i+1] || d[i+2]) nz++;
                if (nz > 30000) { window._pause = true; res(nz); }
                else if (++t > 120) res(nz); else requestAnimationFrame(chk); }
            chk(); });""")
        cv = pg.query_selector('#c')
        cv.screenshot(path=str(OUT / (name + '.png')))
        pg.evaluate("window._pause = false")
        s = rd(pg); log[name] = s
        print(name, s)
    shot('web_start')
    tap(pg, 'start')
    time.sleep(0.5)
    shot('web_after_start')
    hold(pg, 'up', 1.6)                       # walk forward
    shot('web_walk')
    hold(pg, 'right', 1.2)                    # turn right
    shot('web_turn')
    hold(pg, 'up', 1.2)                       # walk in the new direction
    shot('web_walk2')
    tap(pg, 'a', 3)                           # fire three shots
    shot('web_fire')
    hold(pg, 'left', 2.4)                     # turn around
    hold(pg, 'up', 1.0)
    shot('web_turn2')
    print('frames run:', pg.evaluate('window._fc'))
    print('errors:', errs[:10])
    (OUT / 'log.json').write_text(json.dumps(log, indent=1))
    b.close()
print('done')
