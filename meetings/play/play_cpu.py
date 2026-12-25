#!/usr/bin/env python3
# Play the demo with Playwright and watch the CPU auto-play drive the whole
# level to the "LEVEL CLEARED" screen. Serves the same docs/demo that is deployed.
import threading, functools, time, pathlib
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from playwright.sync_api import sync_playwright

DOCS = pathlib.Path('/mnt/disk3/work/21434/temp/w/fcdoom001/docs/demo')
OUT = pathlib.Path('/tmp/opencode/cpu'); OUT.mkdir(exist_ok=True)

class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=str(DOCS)))
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://127.0.0.1:{srv.server_port}/index.html'

def mem(pg, a): return pg.evaluate(f"() => nes.cpu.mem[{a}]")

with sync_playwright() as p:
    b = p.chromium.launch()
    pg = b.new_page(viewport={'width': 900, 'height': 1000})
    errs = []
    pg.on('pageerror', lambda e: errs.append('pageerror: ' + str(e)))
    pg.on('console', lambda m: errs.append(m.type + ': ' + m.text) if m.type == 'error' else None)
    pg.goto(url, wait_until='load', timeout=45000)
    pg.wait_for_function("typeof nes !== 'undefined' && !!nes.cpu", timeout=30000)
    pg.evaluate("window._fc=0; const of=nes.frame.bind(nes); nes.frame=()=>{of();window._fc++;};")
    time.sleep(1.0)
    # the page auto-presses SELECT -> cpu should switch on shortly
    cpu_on = None
    for _ in range(20):
        time.sleep(0.3); cpu_on = mem(pg, 0x52)
        if cpu_on: break
    print('cpu flag after auto-start:', cpu_on)
    idx = 0
    last = None
    winframe = None
    for i in range(200):                      # up to ~60s
        time.sleep(0.3)
        win = mem(pg, 0x54); cpi = mem(pg, 0x53); hp = mem(pg, 0x36); ammo = mem(pg, 0x38)
        px = mem(pg, 0x16) | (mem(pg, 0x17) << 8); py = mem(pg, 0x18) | (mem(pg, 0x19) << 8)
        cur = (win, cpi, hp)
        if cpi != last:
            print(f'cpi={cpi:2d} hp={hp:3d} ammo={ammo} cell=({px>>8},{py>>8}) win={win}')
            last = cpi
        if i % 12 == 0:                        # periodic progress screenshots
            pg.query_selector('#c').screenshot(path=str(OUT / f'cpu_{idx:02d}.png')); idx += 1
        if win:
            winframe = i
            pg.query_selector('#c').screenshot(path=str(OUT / 'cpu_cleared.png'))
            pg.screenshot(path=str(OUT / 'cpu_cleared_full.png'), full_page=True)
            break
    print('win reached at poll', winframe, 'frame', pg.evaluate('window._fc'))
    print('errors:', errs[:10])
    b.close()
print('done')
