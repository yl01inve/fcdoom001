# Round 8 — CPU auto-play mode that clears the level (client request)

Client request: "加 cpu 自主遊玩模式 要到過關" — add a CPU auto-play mode that
reaches level completion ("過關").

## What was added
- **Route at build time** (`tools/mapdata.py`): after building the grid it BFS-
  searches from the player start to E1M1's real exit (linedef special 11, the
  exit switch), picks the reachable cell nearest the switch, reconstructs the
  path, drops collinear points, and writes `build/path.inc`
  (`cpu_path`, `cpu_path_len`, `exit_col/row`). `art.py` folds it into
  `data.inc`. Result: start (28,19) -> exit (59,4), 57 cells, 32 waypoints.
- **CPU mode in the ROM** (`src/main.s`):
  - `cpu_control`: follows the waypoints. Each step is a cardinal cell move, so
    it turns to the required heading (min step, clamped so `dir` lands exactly)
    then walks; when the player's cell equals the target it advances.
  - `cpu_fire`: fires only when a live monster is near the crosshair (saves
    ammo, aims). Reuses `calc_mon`/player_fire.
  - Reaching the last waypoint sets `win`; `draw_win` shows "LEVEL CLEARED" /
    "CPU AUTO-PLAY", then the level resets.
  - **SELECT** toggles CPU mode.
- **Web demo** (`docs/demo/index.html`): an "自動遊玩（CPU）" button, auto-start
  on load (presses SELECT), and it re-engages CPU so the attract mode loops.
- **Two latent bugs fixed along the way**:
  1. `walk`'s X-axis product read a stale `tmp+8` (speed); it now sets it, so
     diagonal/axis movement was corrected.
  2. `cpu_path_len` is an equate and was used without `#` (absolute addressing);
     now immediate.

## Evidence (real, frame-by-frame, Playwright on the exact docs/demo files)
`meetings/play/play_cpu.py` serves docs/demo, lets the page auto-start CPU, and
polls the emulated RAM (ZP: cpu $52, cpi $53, win $54, health $36, ammo $38):

```
cpi= 1 cell=(28,20) hp=100 ammo=50
cpi= 9 cell=(34,24) hp=100 ammo=50
cpi=19 cell=(54,24) hp= 94 ammo=49
cpi=24 cell=(59,20) hp= 74 ammo=49
cpi=30 cell=(59, 8) hp= 51 ammo=49
cpi=32 cell=(59, 4) hp= 51 ammo=49 win=1
```
So the CPU really walks the level, turns corners, shoots (ammo 50->49), takes
damage (100->51) and **reaches win=1** (the exit). `meetings/play/cpu_cleared.png`
shows the "LEVEL CLEARED / CPU AUTO-PLAY" screen; `cpu_progress.png` shows the
journey. No pageerror/console error.

`node tools/test.js` -> ALL TESTS PASSED (27), including new:
- SELECT toggles CPU auto-play,
- CPU auto-play clears E1M1 (win=1, hp=51, 32/32 waypoints),
- a monster dead ahead is drawn in all facings, and the fixed collision test.

## Ask
Judge whether the CPU auto-play mode genuinely and autonomously reaches level
completion (過關) on the real ROM/web build, and whether it's implemented sanely
(no cheating like teleporting or invincibility; real navigation + real combat).
Point out any broken claim. End with exactly one line:
`VERDICT: PASS` or `VERDICT: FAIL`.
