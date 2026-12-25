# Round 3 — DOOM E1M1 raycaster (fixes after the round-2 FAIL)

Round 2 review returned `VERDICT: FAIL` with concrete bugs. All of them were
fixed this round. This is the re-review of the corrected build.

## Bugs reported in round 2, and the fix
1. Player spawned facing 180° wrong. -> `reset` now sets `dir=64` (engine 0=+x
   east, 64=+y north; DOOM angle 90 = north). Start view now opens into the
   Hangar room instead of a wall.
2. "Chase" made monsters flee. -> `mu_move` branch swapped; an active monster
   now closes the distance (asserted in tests: mx 16064 -> 16040).
3. Sprite billboards were mirrored and half the monsters vanished. -> `calc_mon`
   side test now uses the viewer-right vector (dy*cos - dx*sin) with signed
   integer division (|side|>>3 * 38 / (mfwd>>3)); quotient > 16 => off-screen.
   Verified: monster north -> X~8, centre -> X~128, south -> X~248.
4. Hitscan passed through walls (no line of sight). -> player_fire now requires
   the target to be in front of the wall in its column, i.e. the SAME Z-buffer
   used for rendering (mfwd>>5 < zbuf[mcol]); monsters also require an open
   midpoint cell before attacking (probe). Test: shooting a monster behind a
   wall leaves hp unchanged.
5. Distance shading did nothing (wall_shade ignored its argument). -> wall_shade
   now produces 4 real brightness steps from the distance bucket.
6. Two of 29 monsters spawned inside walls. -> mapdata.py clears each monster's
   spawn cell (wall rasterised to the void side instead).
7. Monsters drawn too small to read. -> monsters are now 16x16 billboards
   (2x2 CHR tiles), still per-type palettes, still wall-occluded and OAM-capped.

## What was built (unchanged from round 2)
- Real raycasting engine in src/main.s: DDA walls, distance shading, floor/
  ceiling, per-column Z-buffer, free 8.8 movement with axis collision, NMI +
  forced-blank nametable blit. NROM / mapper 0, 32K PRG + 8K CHR, no chips.
- E1M1 extracted from the shareware DOOM1.WAD: 467 verts, 475 linedefs, 138
  things -> 72x45 solid-cell grid + 29 monsters + player start.
- 29 monsters (16 sergeant, 9 zombieman, 4 imp) at original positions:
  idle -> activate -> chase -> attack with cooldown and per-type damage.

## Known limitations (honest)
- Items (75 things) are parsed but not yet pickable.
- Imp fireballs are hitscan-approximated (no travelling projectile).
- Sprites are billboards (no distance scaling beyond the 16x16 block).

## Evidence
- Screenshots: docs/start.png, docs/corridor.png, docs/monster.png, docs/fire.png
- `node tools/test.js` -> ALL TESTS PASSED (22 assertions), including:
  spawn facing, monster approaches, hitscan blocked by a wall, correct sprite
  side, no wall-spawn, death/respawn, 2400 frames without crashing.
- Build is clean NROM.

## Ask
Review whether this credibly delivers a free-roam NES raycaster of E1M1 with
faithful monster placement/behaviour and sane engineering (correct point maths,
collision, occlusion, LOS, no crash). Point out any remaining correctness bug
or broken claim. End with exactly one line: `VERDICT: PASS` or `VERDICT: FAIL`.
