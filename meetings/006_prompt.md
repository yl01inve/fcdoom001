# Round 2 — DOOM E1M1 raycaster (replaces the rejected "FACEDOOM" lane shooter)

The earlier build (fixed facing / auto-hit / crosshair-on-rails) was rejected:
the user demanded a REAL free-roam first-person renderer that faithfully
recreates id Software's DOOM E1M1 (map, monster spawn positions and monster
behaviour "must not be reduced"), on NROM / mapper 0 (32K PRG + 8K CHR).

## What was built
- New src/main.s: a raycasting engine (DDA walls, distance shading, floor/
  ceiling, per-column Z-buffer, free 8.8 fixed-point movement with axis
  collision, NMI + forced-blank nametable blitter).
- tools/mapdata.py extracts the real E1M1 from the shareware DOOM1.WAD:
  467 verts, 475 linedefs, 138 things -> 72x45 solid-cell grid + 29 monsters
  + 75 items + player start. One-sided linedefs are rasterised to the VOID
  side so spawn cells stay open.
- 29 monsters (16 sergeant, 9 zombieman, 4 imp) at their original positions;
  billboard sprites with wall occlusion; AI idle->activate->chase->attack.
- Player hitscan fire (angle + distance test), ammo, HUD stats, death/respawn.

## Known limitations (honest)
- Items (75 things) are parsed but not yet placeable/pickable.
- Monsters are 8x8 billboards (no scaling); imp fireballs are hitscan-approx.

## Evidence
- Screenshots: docs/start.png, docs/corridor.png, docs/monster.png, docs/fire.png
- `node tools/test.js` -> ALL TESTS PASSED (18 assertions).
- Build is clean NROM; no mapper, no extra chips, no cart RAM.

## Ask
Review whether this credibly delivers a free-roam NES raycaster of E1M1 with
faithful monster placement/behaviour and sane engineering (correct point
maths, collision, occlusion, no crash). Point out any correctness bug or
broken claim. End with exactly one line: `VERDICT: PASS` or `VERDICT: FAIL`.
