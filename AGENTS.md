# AGENTS.md

Homebrew NES game (NROM / iNES mapper 0): a free-roam raycasting engine
recreating DOOM E1M1. Toolchain: cc65 (`ca65`/`ld65`), Python 3 + Pillow
(`tools/mapdata.py`, `tools/art.py`), Node.js (`jsnes`). No linter.

## Build
```
make            # map.bin from doom1.wad -> CHR/data -> assemble/link -> fcdoom001.nes -> docs/demo/
make clean      # remove build/ and the ROM
```
`tools/doom1.wad` (shareware DOOM1.WAD) is required but not committed. Fetch it
(e.g. from the embeddedDOOM repo) into `tools/doom1.wad`.

## Test (required before committing)
```
make test       # == node tools/test.js  (exits non-zero on failure)
```

## Screenshots (optional, needs ImageMagick to view)
```
node tools/shot.js          # writes build/shot_*.ppm
```

## Notes
- `src/main.s` includes the generated `data.inc` / `charmap.inc` from `build/`.
  Always run `make` (not a bare `ca65`) so the generated files exist.
- `mul16` is UNSIGNED; use `smul16` for anything signed (e.g. the cos/sin
  products in `calc_mon`). The monster column projection uses `div24` (a
  24-bit numerator) so it does not overflow at wide angles.
- jsnes does not render nametable row 0 and clips the leftmost column; the HUD
  text is written starting at column 1 on purpose.
- `.macpack longbranch` is present but this ca65 does not apply it to cheap
  local labels — use the `bXX :+ / jmp far / :` idiom for far branches.
- Fixed-point: player/monster positions are 8.8 (1 cell = 256). The renderer
  uses `mul16`/`sdist` (24-bit-capable) for view transforms; keep the shift
  arithmetic in mind when touching them.
- `build/map.bin` layout: u8 W,H,nmon,nitem, u16 playerX/Y, u8 playerAng,pad,
  then `walls[W*H]` (1=solid), then monsters and items as `{u8 type,u16 x,u16 y,u8 ang}`.
- Monster behaviour lives in `mon_update` (idle->activate->chase->attack);
  rendering in `draw_one_mon` via `calc_mon`; hitscan in `player_fire`.
- CPU auto-play: `tools/mapdata.py` BFS-routes start->E1M1 exit switch and
  writes `build/path.inc` (`cpu_path`, `cpu_path_len`, `exit_col/row`), which
  `art.py` folds into `data.inc`. `cpu_control` follows the waypoints (cardinal
  cell steps: turn then walk); reaching the end sets `win`, and `draw_win`
  shows "LEVEL CLEARED". `cpu_fire` fires when a monster is near the crosshair.
  SELECT toggles `cpu`. NB: `cpu_path_len` is an equate -> use `#cpu_path_len`.
- `walk` needs `tmp+8` (speed) set before mulspeed; it used to be stale for the
  X axis. Away from walls: `mprox`/`mcol` are transient per render — poll them
  in tests rather than reading once.
