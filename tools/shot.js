// Copyright (C) 2026 fcdoom001 team. GPL-3.0-only.
// Capture PPM screenshots for review: the E1M1 start, an open corridor,
// a monster in view, and a firefight.
const { boot } = require('./emu');
const dir = __dirname + '/../build';

const at = (e, x, y, d) => {
  e.set('posx', x & 255, 0); e.set('posx', (x >> 8) & 255, 1);
  e.set('posy', y & 255, 0); e.set('posy', (y >> 8) & 255, 1);
  e.set('dir', d);
};

// player start (the HANGAR room)
{
  const e = boot(); e.run(30);
  e.shotBest(dir + '/shot_start.ppm');
}

// a long open view down the main corridor
{
  const e = boot(); e.run(30);
  at(e, 63 * 256 + 128, 21 * 256 + 128, 0);
  e.shotBest(dir + '/shot_corridor.ppm');
}

// a monster right in front of the player
{
  const e = boot(); e.run(30);
  at(e, 16064, 5568, 0);
  e.set('mx', 16576 & 255, 0); e.set('mx', (16576 >> 8) & 255, 29);
  e.set('my', 5568 & 255, 0); e.set('my', (5568 >> 8) & 255, 29);
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
  e.set('mstate', 2, 0); e.set('mtype', 185, 0);
  e.shotBest(dir + '/shot_monster.ppm');
}

// firing at the monster
{
  const e = boot(); e.run(30);
  at(e, 16064, 5568, 0);
  e.set('mx', 16576 & 255, 0); e.set('mx', (16576 >> 8) & 255, 29);
  e.set('my', 5568 & 255, 0); e.set('my', (5568 >> 8) & 255, 29);
  for (let i = 1; i < 29; i++) e.set('mstate', 0, i);
  e.set('mstate', 2, 0); e.set('mtype', 185, 0); e.set('mhp', 60, 0);
  e.down('a'); e.shotBest(dir + '/shot_fire.ppm', 24); e.up('a');
  console.log('health=' + e.get('health'), 'ammo=' + e.get('ammo'), 'monster hp=' + e.get('mhp', 0));
}
