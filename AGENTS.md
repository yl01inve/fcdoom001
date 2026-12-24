# AGENTS.md

Homebrew NES game (NROM / iNES mapper 0). Toolchain: cc65 (`ca65`/`ld65`),
Python 3 + Pillow (`tools/art.py`), Node.js (`jsnes`). No linter.

## Build
```
make            # regenerates CHR/data, assembles, links fcdoom001.nes, copies to docs/demo/
make clean      # remove build/ and the ROM
```

## Test (required before committing)
```
make test       # == node tools/test.js  (31 assertions, exits non-zero on failure)
```

## Screenshots (optional, needs ImageMagick to view)
```
node tools/shot.js          # writes build/shot_*.ppm
```

## Notes
- `src/main.s` includes `sound.s` and (generated) `data.inc` / `charmap.inc` from `build/`.
  Always `make` (not a bare `ca65`) so the generated files exist.
- Two `Warning: No reference to unnamed label` from ca65 are benign.
- jsnes does not render nametable row 0; the HUD lives on row 1 on purpose.
- Blood particles live in the 6-slot `fx_*` arrays; `gore_burst` spawns 6.
- `SELECT` opens the automap (loads `nt_map`); the pain flash swaps to `pain_pals` + PPU red emphasis.
