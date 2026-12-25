# Round 5 — DOOM E1M1 raycaster (fixes after the round-4 FAIL)

Round 4 (`meetings/m9_muse.txt`) returned `VERDICT: FAIL` for one real bug;
`meetings/m9_glm.txt` returned PASS. The bug is fixed and the test suite is
extended. Please re-review.

## Round-4 bug and the fix (muse: "calc_mon/mul16 sign")

`calc_mon` computes `mfwd = dx*cos + dy*sin` and `mrt = dy*cos - dx*sin`, but
`mul16` is UNSIGNED and cos/sin are signed. For `dir` in [96..255] (the
west/south half) the product was wrong, so a monster straight ahead was culled
(mfwd huge) and unshootable. Fixes:
1. New `smul16`: signed (tmp+2/3) x signed (tmp+4/5) -> 32-bit `mul`..`mul+3`
   (take magnitudes, multiply, re-apply the sign). All four products in
   `calc_mon` now use it.
2. The screen-column scale `quo = round(40 * |side| / forward)` now uses a
   24-bit numerator and a new `div24` routine (the old 16-bit numerator
   overflowed: (|side|>>3)*38 exceeded 65535). Constant 40 = 256/(2*pi) matches
   the renderer's 1 unit of angle == 1 column mapping.

Verified: a monster dead ahead now centres for EVERY facing — mcol = 16 for
east / north / west / south (was 16 / 16 / 1 / 1). New tests:
- hitscan hits a monster while facing WEST (hp 60 -> 20),
- a monster dead ahead centres in all four facings (E16 N16 W16 S16),
- no player/monster spawn sits in a wall (checks the grid in build/map.bin).

## Round-3/earlier fixes still in place
- Render handedness: column c casts at `dir-(c-16)`; sprites agree (facing
  east, north/+y draws left). DDA verified column-for-column by the round-4
  reviewer.
- Chase attempts BOTH axes each update (x-chase 16064->16040, pure-y
  4992->5328).
- `calc_mon` rejects q>=16 (no edge bleed; q in 1..31).
- Shade buckets 0..3 all non-blank.
- 16x16 monster billboards, per-type palettes, wall-occluded, OAM-capped 15+gun.
- ~6 Hz flicker disclosed in README.

## Known limitations (honest)
- Items (75 things) parsed but not pickable.
- Imp fireballs are hitscan-approximated.
- Fixed-size billboards; ~8% fisheye (uncorrected); dead `COL`/`mang` tables.

## Evidence
- Screenshots: docs/start.png, docs/corridor.png, docs/monster.png, docs/fire.png
- `node tools/test.js` -> ALL TESTS PASSED (25 assertions).
- Clean NROM / mapper 0; 2400-frame stability.

## Ask
Review whether this credibly delivers a free-roam NES raycaster of E1M1 with
faithful monster placement/behaviour and sane engineering (correct signed point
maths, collision, occlusion, LOS, no crash). Point out any remaining
correctness bug or broken claim. End with exactly one line:
`VERDICT: PASS` or `VERDICT: FAIL`.
