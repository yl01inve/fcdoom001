# Round 4 — DOOM E1M1 raycaster (fixes after the round-3 FAIL)

Round 3 review (`meetings/m8_glm.txt`) returned `VERDICT: FAIL`. Every listed
bug was fixed this round. Please re-review.

## Round-3 bugs and the fixes
A. **The rendered world was mirror-flipped.** The render cast column c at
   `angle = dir + (c-16)`, so screen-right showed the viewer's left. Fixed to
   `angle = dir - (c-16)`; the sprite horizontal placement (`calc_mon`) was
   flipped by the same amount so sprites and walls agree. Verified against your
   own counterexample: player (28.5,22.5) facing east -> the near wall at
   (30,23) now renders on the LEFT (zbuf cols 0-6 ~= 1.5 cells, cols 11-31
   ~= 4.5 cells). Sprite test updated to the true handedness (facing east, a
   monster to the north / +y draws on the left, X<128).

B. **Chase deadlocked in open space.** `mu_move` did one axis per frame and
   skipped y whenever x was open, so a monster straight ahead oscillated in x
   and never closed y. Now BOTH axes are attempted every update, so monsters
   converge from any direction. New assertion: a monster directly ahead
   (pure-y) closes the gap (my 4992 -> 5328).

C. **Off-screen monsters bled onto both screen edges.** `calc_mon` accepted
   q=16 -> mcol 0 or 32 -> 2x2 tiles emitted at X=-4 (byte 252) AND X=4, plus
   an out-of-bounds `zbuf[32]` read. Fixed: q>=16 is now rejected (mcol stays
   in 1..31).

D. **Shade bucket 3 was the blank tile** (`wall_shade_tbl = 2D 2E 2F 00`), so
   walls at 12-24 cells vanished. `wall_shade` now keeps a visible dark panel
   for every level (no blank tile).

E. **Undisclosed ~6 Hz flicker.** Now disclosed in README: one game update
   spans ~10 video frames and the nametable upload overruns vblank, producing
   a periodic dark band in the top scanlines. Stated as a known limitation.

## What was built (unchanged)
- Real raycasting engine in src/main.s: DDA walls, distance shading, floor/
  ceiling, per-column Z-buffer, free 8.8 movement with axis collision, LOS via
  the same Z-buffer, NMI + forced-blank blit. NROM / mapper 0, 32K PRG + 8K CHR.
- E1M1 from the shareware DOOM1.WAD: 467 verts, 475 linedefs, 138 things ->
  72x45 grid + 29 monsters (16 sergeant / 9 zombieman / 4 imp) + player start.
- 16x16 (2x2) monster billboards, per-type palettes, wall-occluded, OAM-capped.

## Known limitations (honest)
- Items (75 things) parsed but not pickable.
- Imp fireballs are hitscan-approximated.
- ~6 Hz update with a periodic forced-blank band at the very top (disclosed).

## Evidence
- Screenshots: docs/start.png, docs/corridor.png, docs/monster.png, docs/fire.png
- `node tools/test.js` -> ALL TESTS PASSED (23 assertions), incl. spawn facing,
  x- and y-chase, hitscan blocked by a wall, correct sprite side (north=left),
  no wall-spawn, death/respawn, 2400 frames without crashing.
- Clean NROM.

## Ask
Review whether this credibly delivers a free-roam NES raycaster of E1M1 with
faithful monster placement/behaviour and sane engineering (correct point maths,
collision, occlusion, LOS, no crash). Point out any remaining correctness bug
or broken claim. End with exactly one line: `VERDICT: PASS` or `VERDICT: FAIL`.
