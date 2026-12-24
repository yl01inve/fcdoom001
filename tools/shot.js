// Copyright (C) 2026 fcdoom001 team. GPL-3.0-only.
// Capture PPM screenshots for review: title, play, firing, boss.
const { boot } = require('./emu');
const dir = __dirname + '/../build';
const e = boot();
e.run(30);
e.shot(dir + '/shot_title.ppm');
e.tap('start'); e.run(60);          // start the game
e.run(120);
e.shot(dir + '/shot_play.ppm');
e.down('a'); e.run(2); e.shot(dir + '/shot_fire.ppm'); e.up('a');
// let some demons advance, aim and shoot a few
for (let k = 0; k < 30; k++) {
  const l = k % 3;
  for (let i = 0; i < l; i++) { e.tap('right'); }
  for (let i = 0; i < l; i++) { e.tap('left'); }
  e.tap('a'); e.run(20);
}
e.shot(dir + '/shot_combat.ppm');
e.run(400);
e.shot(dir + '/shot_late.ppm');
console.log('hp=' + e.get('hp'), 'score=' + (e.get('score') + e.get('score', 1) * 256),
  'wave=' + e.get('wave'), 'gstate=' + e.get('gstate'));
