// Copyright (C) 2026 fcdoom001 team. GPL-3.0-only.
// Capture PPM screenshots for review: title, play, firing, blood, map, boss, over.
const { boot } = require('./emu');
const dir = __dirname + '/../build';

// title + plain gameplay
{
  const e = boot();
  e.run(30);
  e.shot(dir + '/shot_title.ppm');
  e.tap('start'); e.run(140);
  e.shot(dir + '/shot_play.ppm');
  e.down('a'); e.run(2); e.shot(dir + '/shot_fire.ppm'); e.up('a');
  for (let k = 0; k < 30; k++) { const l = k % 3; for (let i = 0; i < l; i++) e.tap('right'); for (let i = 0; i < l; i++) e.tap('left'); e.tap('a'); e.run(20); }
  e.shot(dir + '/shot_combat.ppm');
}

// blood: a demon takes a non-lethal hit (small splat) then is killed (gore burst)
{
  const e = boot();
  e.run(30); e.tap('start'); e.run(20);
  e.tap('right');                                   // aim centre lane
  e.set('e_act', 1, 1); e.set('e_depth', 2, 1); e.set('e_hp', 3, 1); e.set('e_timer', 90, 1);
  e.tap('a'); e.run(3);                             // non-lethal hit -> splat
  e.shot(dir + '/shot_blood.ppm');
  e.set('e_act', 1, 1); e.set('e_depth', 2, 1); e.set('e_hp', 1, 1); e.set('e_timer', 90, 1);
  e.run(12);                                        // let the fire cooldown clear
  e.tap('a'); e.run(3);                             // kill -> gore burst
  e.shot(dir + '/shot_gore.ppm');
}

// automap with a normal demon wave (three demons at different lanes/depths)
{
  const e = boot();
  e.run(30); e.tap('start'); e.run(30);
  e.set('e_act', 1, 0); e.set('e_depth', 0, 0);
  e.set('e_act', 1, 1); e.set('e_depth', 2, 1);
  e.set('e_act', 1, 2); e.set('e_depth', 1, 2);
  e.run(2);
  e.tap('select'); e.run(40);
  e.shot(dir + '/shot_map.ppm');
  e.tap('select'); e.run(20);
}

// automap during a boss wave (reachable: all demons cleared, boss on screen)
{
  const e = boot();
  e.run(30); e.tap('start'); e.run(30);
  e.set('wave', 3); e.set('spawn_left', 0); e.set('btimer', 0);
  for (let l = 0; l < 3; l++) e.set('e_act', 0, l);
  e.run(2);                                    // step_wave -> new_wave -> boss armed
  e.set('b_y', 120); e.run(40);                // let the boss approach
  e.shot(dir + '/shot_boss.ppm');
  e.tap('select'); e.run(40);
  e.shot(dir + '/shot_mapboss.ppm');
  e.tap('select'); e.run(20);
}

// genuine game over: drain health and capture the HP=0 "GAME OVER" state
{
  const e = boot();
  e.run(30); e.tap('start'); e.run(40);
  e.set('hp', 0); e.run(4);
  e.shot(dir + '/shot_over.ppm');
  console.log('hp=' + e.get('hp'), 'score=' + (e.get('score') + e.get('score', 1) * 256),
    'wave=' + e.get('wave'), 'gstate=' + e.get('gstate'));
}
