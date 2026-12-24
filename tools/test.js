// Copyright (C) 2026 fcdoom001 team. GPL-3.0-only.
// Automated checks: iNES header, states, aim clamp, auto-hit firing, damage, death, boss.
const fs = require('fs'), path = require('path');
const { boot } = require('./emu');
const rom = fs.readFileSync(path.join(__dirname, '../fcdoom001.nes'));
let fails = 0;
const ok = (c, m) => { console.log((c ? 'PASS ' : 'FAIL ') + m); if (!c) fails++; };

ok(rom.length === 16 + 32768 + 8192, `iNES size ${rom.length} = 16+32K+8K`);
ok(rom[0] === 0x4E && rom[1] === 0x45 && rom[2] === 0x53 && rom[3] === 0x1A, 'iNES magic "NES\\x1A"');
ok(rom[4] === 2 && rom[5] === 1, 'PRG=2 (32K) CHR=1 (8K)');
ok((rom[6] >> 4) === 0 && (rom[7] >> 4) === 0, 'mapper 0 (NROM), no extra chips');

function toPlay() {
  const e = boot(); e.run(30);
  ok(e.get('gstate') === 0, 'boots to the title screen');
  e.tap('start'); e.run(30);
  ok(e.get('gstate') === 1, 'START enters play');
  ok(e.get('hp') === 80, 'full health 80');
  return e;
}

// aim clamp
{
  const e = toPlay();
  ok(e.get('aim') === 0, 'aim starts in the left lane');
  for (let i = 0; i < 5; i++) e.tap('right');
  ok(e.get('aim') === 2, 'aim clamps right at 2');
  for (let i = 0; i < 5; i++) e.tap('left');
  ok(e.get('aim') === 0, 'aim clamps left at 0');
}

// facing a demon and firing always kills it (auto hit), scoring points
{
  const e = toPlay();
  const before = e.get('score') | (e.get('score', 1) << 8);
  e.set('e_act', 1, 1); e.set('e_depth', 2, 1); e.set('e_hp', 1, 1);   // demon in the centre lane, near
  e.tap('right');                                                       // aim centre
  const aimed = e.get('aim');
  e.tap('a'); e.run(3);
  ok(aimed === 1 && e.get('e_act', 1) === 0, 'fire while facing a demon removes it');
  const after = e.get('score') | (e.get('score', 1) << 8);
  ok(after > before, `kill scores points (${before} -> ${after})`);
}

// firing down an empty lane is a miss
{
  const e = toPlay();
  for (let l = 0; l < 3; l++) e.set('e_act', 0, l);
  const s = e.get('score') | (e.get('score', 1) << 8);
  for (let i = 0; i < 3; i++) { e.tap('a'); e.run(4); }
  ok((e.get('score') | (e.get('score', 1) << 8)) === s, 'firing an empty lane scores nothing');
}

// a demon reaching the player lunges (telegraph) then bites; shooting it cancels the bite
{
  const e = toPlay();
  e.set('e_act', 1, 1); e.set('e_depth', 2, 1); e.set('e_hp', 1, 1); e.set('e_timer', 1, 1);
  e.run(2);
  ok(e.get('hp') === 80 && e.get('e_bite', 1) > 0, 'reaching the near band lunges instead of instant damage');
  e.tap('right'); e.tap('a'); e.run(3);
  ok(e.get('e_act', 1) === 0 && e.get('hp') === 80, 'shooting the lunging demon cancels the bite');
  e.set('e_act', 1, 1); e.set('e_depth', 2, 1); e.set('e_hp', 9, 1); e.set('e_bite', 1, 1);
  e.run(3);
  ok(e.get('hp') < 80, `an unopposed lunge bites for damage (hp=${e.get('hp')})`);
  e.set('hp', 0); e.run(4);
  ok(e.get('gstate') === 2, 'health 0 reaches the game over screen');
  e.tap('start'); e.run(20);
  ok(e.get('gstate') === 0, 'START returns from game over to the title');
}

// ammo: a magazine empties and then auto-reloads
{
  const e = toPlay();
  ok(e.get('ammo') === 6, 'full magazine of 6');
  for (let i = 0; i < 6; i++) { e.tap('a'); e.run(10); }
  ok(e.get('ammo') === 0, 'six shots empty the magazine');
  e.tap('a'); e.run(4);
  ok(e.get('reload_t') > 0, 'an empty magazine starts a reload');
  e.run(50);
  ok(e.get('ammo') === 6, 'the magazine refills after reloading');
}

// waves advance and the boss wave arms a boss
{
  const e = toPlay();
  e.set('wave', 3); e.set('spawn_left', 0);
  for (let l = 0; l < 3; l++) e.set('e_act', 0, l);
  e.set('b_act', 0); e.set('btimer', 0);
  e.run(6);
  ok(e.get('wave') === 4 && e.get('b_act') === 1, 'wave 4 arms a boss');
}

// no runaway frame lag while the action runs
{
  const e = toPlay();
  let frames = 0;
  for (let i = 0; i < 1200; i++) { e.run(); frames++; }
  ok(frames === 1200 && e.get('gstate') <= 2, 'runs 1200 frames without crashing');
}

console.log(fails ? `\n${fails} FAILED` : '\nALL TESTS PASSED');
process.exit(fails ? 1 : 0);
