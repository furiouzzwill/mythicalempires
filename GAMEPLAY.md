# Gameplay: quests, monsters and fighting

This branch turns Valoria into the first stretch of an MMO: people with quests, wolves and
boars in the fields, real fights, loot, levels, dying and coming back. It follows the
"Mythical Empires — Valorian Starting Quests" doc. All of it lives in new files, so it
merges cleanly with the work on Valoria itself.

## Play it

Run the game (F5), make a character and press Enter: a new hero starts at Brightmeadow Farm
next to Farmer Tobin, and a returning one comes back where they left off. Running
`scenes/valoria.tscn` on its own (F6) works too. Progress saves per character in Godot's user
folder (`progress/<name>.json`). `scenes/valoria_gameplay.tscn` is for tests and screenshots:
`-- --fresh` starts over, `--class=mage` plays another class, `--tour=<folder>` saves a set of
screenshots.

| Key | What it does |
| --- | --- |
| Tab, or click a monster | Target it (auto-attack starts when you're in range) |
| 1 to 4 | Class abilities (the 4th opens at level 5) |
| 5 | Eat or drink the first food or potion in your bags |
| F | Talk to people, use quest things (sheep, the shard), open doors |
| L | Quest log |
| B (or I) | Gear and bags: click gear to wear it, food to eat it, right-click to throw away |
| Esc | Closes windows, then clears the target, then opens the menu |

## What's in it

- **People:** Farmer Tobin, Marta Hale (with her cookfire), Watchman Brenn, Captain Vance at
  the south gate, Bram Ironhand in the smithy, Willa Pratt behind the counter at Valoria
  Provisions, and Oswin Mallory behind the bar at the Gilded Lion. "!" means they have a quest
  for you, a gold "?" that you can hand one in, a grey "?" that one of theirs is under way.
- **Quests 1–11, Old Greymane and the Wishing Well** from the doc: talking, killing,
  collecting drops, shooing sheep home with F, searching the den, handing in to someone else,
  taking the shard to the Captain, trying your abilities on the practice dummies in the gate
  yard with Bram's Oak weapon, asking Oswin about the grey cloaks, carrying Willa's crate (and
  her 6-slot satchel) to Brenn, and cranking her ring up out of the well. The tracker on the
  right shows progress and an arrow with the distance to where you need to go. You get 50 XP
  the first time you walk into Valoria.
- **Shops:** Bram (weapons and armor), Willa (loaves, potions, a linen bag) and Oswin (ale and
  bread). Pick "Browse goods" when you talk to them; while a shop is open, clicking things in
  your bags sells them.
- **Not yet:** quests 12–16 need the Miller's Ruin, the Shadow Totems, Elsbeth's cage and
  Vessa, which aren't built yet.
- **Monsters:** 7 Grey Wolves in the East Pasture, 3 at the Greymane Den, 9 Thornback Boars
  in the Barley Fields, and Old Greymane (elite, level 3) once you take quest 5. Wolves attack
  when you come close; boars only fight back. They give up if you lead them too far or into
  the city, and come back 25 seconds after they die (Old Greymane takes 10 minutes).
- **Fighting:** all 12 class abilities from `game_data.json` (casts, cooldowns, charge, blink,
  disengage, frost nova, volley...), rage, mana and focus, armor, crits, damage numbers.
- **Loot and levels:** copper, quest items (only while a quest needs them), random gear with
  Bear, Hawk and Owl suffixes, the XP table from the doc (400 / 1,000 / 1,600 / 2,200), and the
  Valorian +10% bonus.
- **Dying:** a short wait, then you're back at the farm with full health.

## Where it lives

```
data/valorian_fields.json      the zone's content: people, monsters, camps, items, quests, XP table
scenes/valoria_gameplay.tscn   Valoria with the gameplay attached (until it's merged)
scripts/gameplay/
  hero.gd                      the Hero autoload: level, XP, health, gear, bags, quests, saving
  gameplay.gd                  puts people, quest things and monster camps in the world; loot and XP
  combat.gd                    targeting, abilities, auto-attack, getting hit, dying
  monster.gd                   wander, aggro, chase, leash, respawn
  npc.gd, quest_object.gd      people you talk to; sheep and the shard
  creature_body.gd             stand-in wolf, boar and sheep bodies
  items.gd, fields_data.gd     gear rules and loading the zone file
  combat_fx.gd                 damage numbers, bolts, arrows, rings, the level-up pillar
scripts/ui/gameplay_hud.gd     bars, target frame, ability bar, tracker, dialogue, quest log, bags
tests/gameplay_test.gd         end-to-end check (119 checks): godot --headless --path . -s res://tests/gameplay_test.gd
```

## Adding content

Everything is in `data/valorian_fields.json`:

- **A quest:** add it to `quests` with a giver, an ender, `requires`, and objectives of type
  `kill` (a monster id), `collect` (an item id), `use` (an object kind) or `ability` (a class
  ability on a practice dummy). A quest with no
  objectives is a "go talk to someone" quest.
- **A person:** add them to `npcs` with `x`/`z` and who they face, or `building` plus `local`
  for someone inside the smithy, store or tavern. Add `vendor` with a `sells` list to give
  them a shop.
- **A monster camp:** add it to `camps`; monsters are based on a kind in `game_data.json`.

## Meshy models drop in by name

- Monsters: `assets/creatures/grey-wolf/grey-wolf_v01.glb`, `assets/creatures/thornback-boar/thornback-boar_v01.glb`
  (clips named idle, walk, run, attack and die are picked up automatically)
- People: `assets/characters/npcs/tobin_v01.glb`, `brenn_v01.glb`, `vance_v01.glb`, `bram_v01.glb`,
  `marta_v01.glb`, `willa_v01.glb`, `oswin_v01.glb` (all seven are in, facing +Z with their
  feet at 0). Without a rig they stand in their A-pose and breathe a little; once they're
  rigged in Meshy with an "Idle" clip, that plays instead.

Until then they use stand-in bodies. The Grey Wolf is in (`grey-wolf_v01.glb`, with Meshy's
walk and run). Models are lifted so their feet sit on the ground and can be resized with
`model_scale` in the zone file. Without idle, attack or death clips, a monster stands in its
resting pose, lunges to bite and falls on its side. Old Greymane borrows the wolf model, made
bigger, until he has his own. Shrink Meshy downloads first: `python tools/shrink_glb.py in.glb out.glb`.

## How it's wired in

- `valoria.gd` attaches `Gameplay` at the end of `_ready()` (not in `--demo` runs, or with
  `--nogameplay`), so it's there after the throne room too.
- `WorldHud.use_gameplay_hud()` hides the world HUD's fixed hero frame (the gameplay HUD draws
  one with live bars) and puts the fighting keys on the controls card.
- The character creator starts play with `Hero.begin()` and enters at `Hero.spawn_point()`.
- Fights drive the hero's animations through the player's hooks: `play_ability`, `start_cast`
  and `stop_cast`, `play_attack`, `play_hit`, `play_death`, `revive` and `set_combat_ready`.
  The player's 1-4 preview keys are off while the gameplay layer is on.
