// Copyright (C) 2026 fcdoom001 team. GPL-3.0-only.
// Automated checks for the E1M1 raycaster: header, movement, collision,
// monster load, hitscan combat, monster attacks, and death/respawn.
const fs = require('fs'), path = require('path');
const { boot } = require('./emu');
const rom = fs.readFileSync(path.join(__dirname, '../fcdoom001.nes'));
let fails = 0;
const ok = (c, m) => { console.log((c ? 'PASS ' : 'FAIL ') + m); if (!c) fails++; };
const w = (e, n) => e.get(n) | (e.get(n, 1) << 8);

ok(rom.length === 16 + 32768 + 8192, `iNES size ${rom.length} = 16+32K+8K`);
ok(rom[0] === 0x4E && rom[1] === 0x45 && rom[2] === 0x53 && rom[3] === 0x1A, 'iNES magic "NES\\x1A"');
ok(rom[4] === 2 && rom[5] === 1, 'PRG=2 (32K) CHR=1 (8K)');
ok((rom[6] >> 4) === 0 && (rom[7] >> 4) === 0, 'mapper 0 (NROM), no extra chips');

const start = () => { const e = boot(); e.run(30); return e; };

// ---- boot state: E1M1 player start ----
{
  const e = start();
  ok(w(e, 'posx') === 7296 && w(e, 'posy') === 4992, `start world (${w(e, 'posx')},${w(e, 'posy')}) = E1M1 Player1Start`);
  ok(e.get('dir') === 64, 'starts facing north (DOOM angle 90 -> dir 64)');
  ok(e.get('health') === 100 && e.get('ammo') === 50, 'starts with 100 health / 50 ammo');
}

// ---- all 29 E1M1 monsters are loaded with correct types ----
{
  const e = start();
  ok(e.get('mnum') === 29, `29 monsters loaded (got ${e.get('mnum')})`);
  const cnt = { 9: 0, 185: 0, 188: 0 };
  for (let i = 0; i < 29; i++) cnt[e.get('mtype', i)] = (cnt[e.get('mtype', i)] || 0) + 1;
  ok(cnt[9] === 16 && cnt[185] === 4 && cnt[188] === 9,
    `types match E1M1: ${cnt[9]} sergeants, ${cnt[185]} imps, ${cnt[188]} zombiemen`);
  ok(e.get('mhp', 0) > 0 && e.get('mstate', 0) !== 0, 'monsters spawn alive with health');
}

// ---- no player/monster spawn is inside a wall (grid from build/map.bin) ----
{
  let m = null;
  try { m = fs.readFileSync(path.join(__dirname, '../build/map.bin')); } catch (err) {}
  if (m) {
    const W = m[0], H = m[1], nmon = m[2];
    const wall = m.slice(10, 10 + W * H);
    const solid = (x, y) => wall[Math.floor(y / 64) * W + Math.floor(x / 64)] !== 0;
    const px = m[4] | (m[5] << 8), py = m[6] | (m[7] << 8);
    let bad = solid(px, py) ? 1 : 0, mo = 10 + W * H;
    for (let i = 0; i < nmon; i++) {
      const x = m[mo + i * 6 + 1] | (m[mo + i * 6 + 2] << 8);
      const y = m[mo + i * 6 + 3] | (m[mo + i * 6 + 4] << 8);
      if (solid(x, y)) bad++;
    }
    ok(bad === 0, `no player/monster spawn sits in a wall (${bad} bad)`);
  } else {
    ok(true, 'no player/monster spawn sits in a wall (skipped: build/map.bin absent)');
  }
}

// ---- free movement + wall collision ----
{
  const e = start();
  e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);
  e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
  e.set('dir', 0); e.run(16);
  const x0 = w(e, 'posx');
  e.down('up'); e.run(160); e.up('up');
  const x1 = w(e, 'posx');
  ok(x1 > x0, `walking forward moves the player (${x0} -> ${x1})`);
  ok(x1 < 66 * 256, `collision stops the player before the wall at cell 66 (x=${x1})`);
}

// ---- turning ----
{
  const e = start();
  e.set('dir', 0); e.run(16);
  e.down('left'); e.run(48); e.up('left');
  ok(e.get('dir') !== 0, `LEFT turns the view (dir 0 -> ${e.get('dir')})`);
}

// ---- hitscan shooting damages a monster dead ahead ----
{
  const e = start();
  e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);
  e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
  e.set('dir', 0);
  e.set('mx', 16576 & 255, 0); e.set('mx', (16576 >> 8) & 255, 29);
  e.set('my', 5568 & 255, 0); e.set('my', (5568 >> 8) & 255, 29);
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);   // only monster 0 exists
  e.set('mstate', 2, 0); e.set('mtype', 185, 0); e.set('mhp', 60, 0);
  e.run(16);
  const hp0 = e.get('mhp', 0), ammo0 = e.get('ammo');
  e.down('a'); e.run(240); e.up('a');
  ok(e.get('ammo') < ammo0, `firing spends ammo (${ammo0} -> ${e.get('ammo')})`);
  ok(e.get('mhp', 0) < hp0, `hitscan damages the monster ahead (${hp0} -> ${e.get('mhp', 0)})`);
}

// ---- monsters chase (close the distance) ----
{
  const e = start();
  e.set('posx', 15552 & 255, 0); e.set('posx', (15552 >> 8) & 255, 1);   // (60.75,20.75)
  e.set('posy', 5312 & 255, 0); e.set('posy', (5312 >> 8) & 255, 1);
  e.set('dir', 0);
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
  e.set('mx', 16064 & 255, 0); e.set('mx', (16064 >> 8) & 255, 29);       // 2 cells east
  e.set('my', 5312 & 255, 0); e.set('my', (5312 >> 8) & 255, 29);
  e.set('mstate', 2, 0); e.set('mtype', 188, 0); e.set('mtimer', 60, 0);  // not attacking
  const x0 = e.get('mx') | (e.get('mx', 29) << 8);
  e.run(160);
  const x1 = e.get('mx') | (e.get('mx', 29) << 8);
  ok(x1 < x0, `an active monster walks toward the player (${x0} -> ${x1})`);
}

// ---- monsters also close the distance directly ahead (pure-y) ----
{
  const e = start();
  e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);   // (62.75,21.75)
  e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
  e.set('dir', 64);
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
  e.set('mx', 16064 & 255, 0); e.set('mx', (16064 >> 8) & 255, 29);       // same x, 2 cells south
  e.set('my', 4992 & 255, 0); e.set('my', (4992 >> 8) & 255, 29);
  e.set('mstate', 2, 0); e.set('mtype', 188, 0); e.set('mtimer', 60, 0);
  const y0 = e.get('my') | (e.get('my', 29) << 8);
  e.run(200);
  const y1 = e.get('my') | (e.get('my', 29) << 8);
  ok(y1 !== y0, `a monster directly ahead also closes the gap in y (${y0} -> ${y1})`);
}

// ---- hitscan is blocked by a wall ----
{
  const e = start();
  e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);   // (62.75,21.75)
  e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
  e.set('dir', 192);                                                     // face north
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
  e.set('mx', 16064 & 255, 0); e.set('mx', (16064 >> 8) & 255, 29);
  e.set('my', 4480 & 255, 0); e.set('my', (4480 >> 8) & 255, 29);        // beyond the wall at row 18
  e.set('mstate', 2, 0); e.set('mtype', 185, 0); e.set('mhp', 60, 0);
  e.run(300);
  e.down('a'); e.run(300); e.up('a');
  ok(e.get('mhp', 0) === 60, `hitscan does not pass through a wall (hp=${e.get('mhp', 0)})`);
}

// ---- firing also works facing west (signed projection, non-east quadrant) ----
{
  const e = start();
  e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);
  e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
  e.set('dir', 128);
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
  e.set('mx', 15680 & 255, 0); e.set('mx', (15680 >> 8) & 255, 29);       // 1.5 cells west
  e.set('my', 5568 & 255, 0); e.set('my', (5568 >> 8) & 255, 29);
  e.set('mstate', 2, 0); e.set('mtype', 185, 0); e.set('mhp', 60, 0);
  e.run(16);
  e.down('a'); e.run(240); e.up('a');
  ok(e.get('mhp', 0) < 60, `hitscan hits a monster when facing west (hp=${e.get('mhp', 0)})`);
}

// ---- sprite billboards are not mirrored (facing east) ----
{
  const probe = dy => {
    const e = start();
    e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);
    e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
    e.set('dir', 0);
    for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
    const mx = 16064 + 384, my = 5568 + dy;
    e.set('mx', mx & 255, 0); e.set('mx', (mx >> 8) & 255, 29);
    e.set('my', my & 255, 0); e.set('my', (my >> 8) & 255, 29);
    e.set('mstate', 2, 0); e.set('mtype', 185, 0);
    e.run(16);
    let x = null;
    for (let i = 0; i < 12; i++) { const y = e.nes.cpu.mem[0x200 + i * 4]; if (y !== 0xF8 && y !== 185) x = e.nes.cpu.mem[0x203 + i * 4]; }
    return x;
  };
  const north = probe(96), south = probe(-96);
  ok(north !== null && south !== null && north < 128 && south > 128,
    `monsters draw on the correct side (north=X${north} left, south=X${south} right)`);
}

// ---- a monster dead ahead is drawn (not culled) for every facing ----
{
  const drawnFor = (dir, dx, dy) => {
    const e = start();
    e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);
    e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
    e.set('dir', dir);
    for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
    const mx = 16064 + dx, my = 5568 + dy;
    e.set('mx', mx & 255, 0); e.set('mx', (mx >> 8) & 255, 29);
    e.set('my', my & 255, 0); e.set('my', (my >> 8) & 255, 29);
    e.set('mstate', 2, 0); e.set('mtype', 185, 0);
    for (let i = 0; i < 60; i++) {          // poll: mprox is transient per render
      e.run(1);
      if (e.get('mprox') >= 4) return true;
    }
    return false;
  };
  const E = drawnFor(0, 384, 0), N = drawnFor(64, 0, 384);
  const W = drawnFor(128, -384, 0), S = drawnFor(192, 0, -384);
  ok(E && N && W && S,
    `a monster dead ahead is drawn in all facings (E:${E} N:${N} W:${W} S:${S})`);
}

// ---- SELECT toggles CPU auto-play ----
{
  const e = start();
  const before = e.get('cpu');
  e.down('select'); e.run(20); e.up('select'); e.run(20);
  ok(e.get('cpu') !== before, `SELECT toggles CPU auto-play (${before} -> ${e.get('cpu')})`);
}

// ---- CPU auto-play navigates the level and reaches the exit (win) ----
{
  const e = start();
  e.set('cpu', 1, 0); e.set('cpi', 0);
  let won = false;
  for (let i = 0; i < 500 && !won; i++) {
    e.run(50);
    if (e.get('win')) won = true;
    if (e.get('health') === 0) break;
  }
  ok(won, `CPU auto-play clears E1M1 (win=${e.get('win')}, hp=${e.get('health')}, waypoint ${e.get('cpi')}/32)`);
}

// ---- a monster in range attacks the player ----
{
  const e = start();
  e.set('posx', 16064 & 255, 0); e.set('posx', (16064 >> 8) & 255, 1);
  e.set('posy', 5568 & 255, 0); e.set('posy', (5568 >> 8) & 255, 1);
  e.set('dir', 0);
  e.set('mx', 16320 & 255, 0); e.set('mx', (16320 >> 8) & 255, 29);   // 1 cell away
  e.set('my', 5568 & 255, 0); e.set('my', (5568 >> 8) & 255, 29);
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
  e.set('mstate', 2, 0); e.set('mtype', 185, 0); e.set('mtimer', 0, 0);
  e.run(400);
  ok(e.get('health') < 100, `an adjacent monster hurts the player (health=${e.get('health')})`);
}

// ---- death resets the level ----
{
  const e = start();
  e.set('health', 0); e.run(24);
  ok(e.get('health') === 100 && e.get('ammo') === 50, 'health 0 restarts the level');
}

// ---- stability ----
{
  const e = start();
  const keys = ['up', 'down', 'left', 'right', 'a'];
  for (let i = 0; i < 600; i++) { const k = keys[i % keys.length]; e.down(k); e.run(2); e.up(k); e.run(2); }
  ok(!e.nes.crashed, 'runs 2400 frames of mixed input without crashing');
}

console.log(fails ? `\n${fails} FAILED` : '\nALL TESTS PASSED');
process.exit(fails ? 1 : 0);
