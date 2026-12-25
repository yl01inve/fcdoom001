# Round 7 — the LIVE GitHub Pages demo, verified frame-by-frame (client complaint)

The client opened the deployed demo and saw "a blob, nothing visible", and
suspected the earlier Playwright evidence was faked. This round fixes what was
actually wrong and verifies the **live site** (not a local server).

## What was wrong (not faked — a real legibility problem)
The engine was correct, but the rendered view was dominated by a flat ceiling
and floor with very short, dark walls, so the Hangar looked like a featureless
brown mass — and on a slow first load the canvas was pure black (the ROM fetch
had no visible loading state). Both are now fixed:

1. Wall height raised ×1.5 (K_WALL = VIEW_H*384) and distance shading slowed
   (bucket /8 instead of /4) so walls read as tall, bright corridor/room walls.
2. Ceiling given a texture (it was a single flat fill).
3. Demo page: a visible `載入中…` overlay while jsnes+ROM load, and an error
   message on fetch failure — no more silent black canvas.

## Live verification (deployed site, frame-by-frame, with input)
URL: https://yl01inve.github.io/fcdoom001/demo/ (Pages rebuilt; NES
last-modified updated, loader string present in the served HTML).
Script `meetings/play/live_frames.py` drives the real pad in headless Chromium
and captures each step after pausing on a fully-rendered frame:

`meetings/play/live_deployed_sequence.png` — 5 canvases: on-load view, +START,
+hold UP, +hold RIGHT, +tap A. `meetings/play/live_deployed_fullpage.png` — the
full page as a visitor sees it.

Canvas pixel readback each step: non-black ≈ 39,300–39,527 px (out of 61,440),
and the frame changes with every operation (fc 15→44→…→433); ammo 50→49 on
fire. No pageerror/console error (only a benign Canvas2D readback hint).

## Also re-checked this round
- `node tools/test.js` -> ALL TESTS PASSED (25) on the rebuilt ROM.
- The map/monsters are unchanged: still the real E1M1 72×45 grid, 29 monsters
  (16 sergeant / 9 zombieman / 4 imp) at original positions, same behaviour.
- Build screenshots refreshed: docs/start.png, corridor.png, monster.png, fire.png.

## Ask
Given the **live deployed** frame-by-frame captures with real button input,
judge whether the demo now clearly renders a free-roam NES raycaster of DOOM
E1M1 (not a blank/blob) and still meets the task goal (faithful map, 29 monster
positions/behaviour, NROM mapper 0). Say if anything is still wrong. End with
exactly one line: `VERDICT: PASS` or `VERDICT: FAIL`.
