// PROTOTYPE - NOT FOR PRODUCTION
// Question: Does hunting monsters with a friend in a shared 3D world feel better than alone?
// Date: 2026-11-28
// Every tuning value lives here, each with value, min, max and step. The game reads them live
// through tune.<name>; content (races, classes, monsters, loot names) is in js/data.js.
window.CONFIG = {
  seed: 1, // every gameplay random call reads rng(), seeded from this (or ?seed= in the address)
  volume: { value: 0.5, min: 0, max: 1, step: 0.05 },

  // ---- Moving and the camera ----
  move_speed: { value: 7, min: 3, max: 14, step: 0.5 },            // m/s
  turn_speed: { value: 12, min: 2, max: 30, step: 1 },             // rad/s the body turns toward its heading
  cam_distance: { value: 9, min: 4, max: 20, step: 0.5 },          // m behind the player
  cam_height: { value: 4.2, min: 1, max: 10, step: 0.1 },          // m above the player
  cam_drag: { value: 0.006, min: 0.001, max: 0.02, step: 0.001 },  // rad per pixel dragged
  view_distance: { value: 120, min: 50, max: 300, step: 5 },       // m: fog end; things farther are hidden

  // ---- Combat ----
  gcd: { value: 1.0, min: 0.3, max: 2, step: 0.1 },                // s between abilities
  crit_chance: { value: 0.05, min: 0, max: 0.5, step: 0.01 },      // base
  crit_mult: { value: 1.8, min: 1, max: 3, step: 0.1 },
  rage_per_hit: { value: 12, min: 0, max: 40, step: 1 },            // warrior rage per auto-attack landed
  rage_per_hurt: { value: 5, min: 0, max: 30, step: 1 },            // warrior rage per hit taken
  rage_decay: { value: 2, min: 0, max: 10, step: 0.5 },             // rage lost per second out of combat
  mana_regen: { value: 0.03, min: 0, max: 0.2, step: 0.005 },       // share of max mana per second
  focus_regen: { value: 12, min: 0, max: 40, step: 1 },             // focus per second
  out_of_combat_regen: { value: 0.04, min: 0, max: 0.2, step: 0.005 }, // share of max health per second after 5 s out of combat
  respawn_delay: { value: 4, min: 0, max: 30, step: 1 },            // s dead before you can rise in your capital
  armor_k: { value: 30, min: 5, max: 200, step: 5 },                // armor / (armor + k + 8 x monster level) = damage cut

  // ---- Monsters (level L) ----
  mob_hp_base: { value: 30, min: 5, max: 300, step: 1 },            // hp = (base + per_level x L) x type hp
  mob_hp_per_level: { value: 25, min: 1, max: 200, step: 1 },
  mob_dmg_base: { value: 5, min: 0, max: 60, step: 0.5 },           // per swing = (base + per_level x L) x type dmg
  mob_dmg_per_level: { value: 3.1, min: 0, max: 30, step: 0.1 },
  mob_respawn: { value: 25, min: 3, max: 300, step: 1 },            // s
  boss_respawn: { value: 120, min: 10, max: 900, step: 5 },         // s
  leash: { value: 45, min: 15, max: 150, step: 1 },                 // m from its spawn before it gives up
  wander: { value: 6, min: 0, max: 20, step: 0.5 },                 // m an idle monster strolls

  // ---- Levels and loot ----
  level_cap: { value: 10, min: 2, max: 60, step: 1 },
  xp_base: { value: 180, min: 20, max: 2000, step: 10 },            // xp to next level = base x L ^ exp
  xp_exp: { value: 1.25, min: 1, max: 2.5, step: 0.05 },
  xp_per_kill_base: { value: 40, min: 1, max: 500, step: 1 },       // xp = (base + per_level x L) x type xp
  xp_per_kill_level: { value: 12, min: 0, max: 100, step: 1 },
  drop_chance: { value: 0.35, min: 0, max: 1, step: 0.01 },         // an item from a normal monster
  gold_per_level: { value: 4, min: 0, max: 50, step: 1 },           // copper-ish gold per monster level, x 0.5 to 1.5
  bag_slots: { value: 16, min: 4, max: 40, step: 1 },

  // ---- Online ----
  presence_rate: { value: 12, min: 2, max: 30, step: 1 },           // your position updates per second
  mob_sync_rate: { value: 4, min: 1, max: 15, step: 1 },            // shared monster updates per second (from the host)
  save_every: { value: 20, min: 5, max: 120, step: 5 },             // s between character saves (also on level and loot)
};
