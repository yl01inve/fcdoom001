# Round 6 — final acceptance: actual Playwright gameplay

The client requires the game to be **actually played in a browser with
Playwright**, and **all three models (deepseek + glm + muse) to agree it meets
the task goal** before it passes. This round supplies the live gameplay run.

## Task goal (restate)
A homebrew NES ROM (NROM / iNES mapper 0, 32K PRG + 8K CHR, no mapper/chips/
cart-RAM) that is a **real free-roam first-person raycasting engine** faithfully
recreating **DOOM E1M1 "Hangar"**: the level layout, the **29 monsters at their
original spawn positions** (16 sergeant / 9 zombieman / 4 imp), and their
behaviour (idle -> activate -> chase -> attack). The client explicitly demanded
that the map, monster positions and monster behaviour **must not be reduced**.

## Playwright play-through (real, this round)
Script: `meetings/play/play_fcdoom.py`. It serves `docs/demo/` over http, opens
it in headless Chromium (Playwright), waits for the jsnes core to load, then
drives the pad (`nes.buttonDown(1, btn)`), pausing on a fully-rendered frame
before each capture. No page or console errors.

Emulator RAM read at each step (ZP addrs from build/labels.txt):

| step | posx | posy | dir | ammo | hp | monsters |
|---|---|---|---|---|---|---|
| start | 7296 | 4992 | 64 | 50 | 100 | 29 |
| after START | 7296 | 4992 | 64 | 50 | 100 | 29 |
| walk (hold UP) | 7296 | 5952 | 64 | 50 | 100 | 29 |
| turn (hold RIGHT) | 7296 | 5952 | 85 | 50 | 100 | 29 |
| walk2 | 7170 | 6533 | 85 | 50 | 100 | 29 |
| fire (tap A) | 7170 | 6533 | 85 | **49** | 100 | 29 |
| turn around | 7056 | 7007 | 40 | 49 | 100 | 29 |

So the player really walks (posy 4992 -> 5952), really turns (dir 64 -> 85 ->
40), and really shoots (ammo 50 -> 49), all live in the browser.

## Screenshots (real canvas captures)
- `meetings/play/playthrough.png` — start, walk, turn, walk2, fire, turn-around.
- `meetings/play/web_start.png`, `web_walk.png`, `web_turn.png`,
  `web_walk2.png`, `web_fire.png`, `web_turn2.png` — individual frames.
- Build screenshots: `docs/start.png`, `docs/corridor.png`, `docs/monster.png`,
  `docs/fire.png`.

## Prior automated review
Rounds 1-5 in `meetings/`; the last round (removing the mirror-flip, chase
deadlock, edge bleed, blank shade and the signed-multiply bug that broke the
west/south half of the view) returned PASS from both glm and muse. `node
tools/test.js` -> ALL TESTS PASSED (25 assertions).

## Ask
Given the live Playwright gameplay above (movement, turning, firing all change
the emulated RAM as expected) plus the ROM/data/source, judge whether this
build **meets the task goal**: a genuine free-roam NES raycaster that faithfully
recreates DOOM E1M1 with the 29 monsters at their original positions and
behaviour, without reducing the map/positions/behaviour. Point out any broken
claim. End with exactly one line: `VERDICT: PASS` or `VERDICT: FAIL`.
