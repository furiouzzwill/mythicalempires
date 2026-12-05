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
  Provisions, Oswin Mallory behind the bar at the Gilded Lion, and King Aldric on the dais of
  his throne room. "!" means they have a quest for you, a gold "?" that you can hand one in, a
  grey "?" that one of theirs is under way.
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
- **The ending (quests 12 and 13, written by Grok):** Captain Vance sends you to the Miller's
  Ruin in the Ashen Hollow, a burned mill in a scorched dip south-west of the Barley Fields
  (`scripts/world/millers_ruin.gd`, simple shapes until there's a Meshy model). Six Gloomspire
  Acolytes stand watch round it and throw shadow bolts from range, and Vessa the Shadowbinder
  (elite, level 5) waits at her altar: at half health she calls two Shadowbound Wolves, and she
  drops the Sealed Orders. Vance sends you up the royal road with them (the arrow points to the
  castle gate) to King Aldric, who takes them in his throne room and gives you a choice of
  gear. The zone ends there, at about level 5, the doc's longer quests 12–16 (the Shadow Totems,
  Elsbeth's cage) folded into these two so every start zone stays short.
- **Monsters:** 7 Grey Wolves in the East Pasture, 3 at the Greymane Den, 9 Thornback Boars
  in the Barley Fields, Old Greymane (elite, level 3) once you take quest 5, and the
  acolytes and Vessa at the Miller's Ruin once you take quest 12. Wolves attack when you come
  close; boars only fight back. They give up if you lead them too far or into the city, and
  come back 25 seconds after they die (Old Greymane and Vessa take 10 minutes).
- **Monsters that cast:** a monster with `"ranged"` in the zone file stops at that range when
  nothing solid stands between it and you, and throws a bolt (`"bolt"` sets its colour) for
  the damage of a bite. A boss with `"calls": {"at": 0.5, "monster": "...", "n": 2, "say":
  "..."}` calls adds once a fight when its health drops that low; they leave for good when
  they die or the fight ends. Until there are Meshy models (`assets/creatures/gloomspire-acolyte/`,
  `assets/creatures/vessa/`) the casters are hooded, robed stand-ins with a glowing staff.
- **Full bags:** a quest item always goes in, taking a slot past the end until you make room,
  so a boss's drop or a quest's papers are never lost.
- **Fighting:** every class ability from `game_data.json` (casts, cooldowns, charge, blink,
  disengage, frost nova, volley...), rage, mana and focus, armor, crits, damage numbers.
- **Dwarves play their own classes** (see below): none of their abilities are the Valorians'.
- **Loot and levels:** copper, quest items (only while a quest needs them), random gear with
  Bear, Hawk and Owl suffixes, the XP table from the doc (400 / 1,000 / 1,600 / 2,200), and the
  Valorian +10% bonus.
- **Dying:** a short wait, then you're back at the farm with full health.

## Where it lives

```
data/valorian_fields.json      the zone's content: people, monsters, camps, items, quests, XP table
data/zones/<zone>.json         the other races' start zones: the same, plus how the land looks
scenes/zones/<zone>.tscn       one scene per start zone (just says which zone file to use)
scripts/world/start_zone.gd    builds a start zone from its file; zone_terrain.gd is its ground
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
scripts/ui/minimap.gd          the round map top right: overhead view, people, monsters, quest spots
scripts/ui/world_map.gd        the big map on M: the whole zone, its places, camps, people and quests
scripts/ui/character_window.gd the character window on C: the hero on a little stage, gear, stats
tests/gameplay_test.gd         end-to-end check (119 checks): godot --headless --path . -s res://tests/gameplay_test.gd
tests/start_zones_test.gd      each race's start zone, start to finish: same, with start_zones_test.gd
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

## A race's own classes (dwarves)

A race can play a class its own way: `races.<race>.classes.<class>` in `game_data.json` lays
its own name, text, abilities, passive, auto attack, weapon and loot names over the class
(`GameData.class_for(race, class)`; health, power, armour and the resource stay the class's).
Dwarves have all three, each with abilities of their own:

| Dwarf class | Abilities (level) | Passive / weapon |
| --- | --- | --- |
| **Warrior** (rage) | Hammer Blow (1, dents armour: +10% damage taken), Shield Rush (1, charges along the ground knocking down all in the way), Shield Bash (2, 2 s stun), Shockwave (3, cone, 50% slow), Stoneform (4, 40% less damage), Hearty Ale (5, heals 30% over 6 s, +20 rage), Avenging Blow (7, harder the more hurt), Wrath of the Mountain (10, hits taken bounce half back) | **Grudge:** each hit taken adds 8% to the next damaging ability, up to 5 |
| **Crossbowman** (focus) | Piercing Bolt (1, goes through into everything behind), Blackpowder Bolt (1, bursts 4 m), Iron Trap (1, holds the first to step on it 4 s), Rapid Reload (5, shoots twice as often for 10 s) | A crossbow (a stand-in of simple shapes until its Meshy model); slower, harder auto shots; finds Crossbows |
| **Runesmith** (mana) | Lightning Rune (1, jumps to 2 more), Rune of Fire (1, cast, burns the ground 6 s), Rune of Warding (1, soaks 40% of health), Thunder Hammer (5, 2 s stun) | A rune hammer (the warrior's mace model for now); finds Rune Hammers |

Every self-buff shows its time left under the player frame, and the passive its stacks. The
gameplay test plays each of them and checks what it does.

## Start zones for the other races

Every launch race has `start` in `data/game_data.json`: its zone's name, scene and file. The
creator sends a new hero there, and `Hero.begin()` loads that zone's file. Races without one
(the four coming later) start in Valoria.

| Race | Zone | Outpost | Ends at |
| --- | --- | --- | --- |
| Dwarves | Frostpeak Pass | Stonegate Watch | The Gates of Thalindor |
| Forest Elves | Greenleaf Hollow | Moonwell Camp | The Gates of Lorienvale |
| Gloomspire Sorcerers | Gloomspire Wastes | The Ashen Vigil | The Gates of Gloomspire |
| Goblins | Muckroot Thicket | Muckroot Camp | The Gates of Grimgrove |
| Drakefang | Cinderscar Badlands | Scorchrock Camp | The Gates of Drakefang |

Each is a placeholder with the same shape: an outpost round a cookfire with a leader, a
quartermaster who sells food, potions and bags, two beast camps, an elite and a road north to
the capital's gate (shut, with a warden, until the city is built). Four quests run through
it: kill six beasts, collect five drops, slay the elite, report at the gate. The ground, sky,
weather, trees, rocks and outpost style come from the file's `land`; the huts, fences and gate
are simple shapes until real buildings are made, and the people and beasts use stand-in
bodies until they have Meshy models (drop them in by id, as below).

To grow a zone, edit its file the same way as `valorian_fields.json` (more quests, people and
camps), and put hand-made art in its scene. Open a zone on its own with F6: you play a new
hero of that race. `-- --view=over|outpost|gate|bridge|camp:<id> --shot=/tmp/zone.png` saves a
screenshot (or `--at=x,z --yaw=degrees` for anywhere). A zone file only needs its own content:
the tuning, experience table and common items come from `valorian_fields.json`.

### Real buildings: Frostpeak Pass

A zone swaps its stand-in huts and gate for Meshy models by listing them as a `kit`
(`StartZone._build_kit_outpost` and `_build_kit_gate`). Frostpeak Pass is the first, with
the dwarves' pieces in `assets/world/thalindor/`:

- **Stonegate Watch** is an open war camp where a new dwarf starts: the Mountainwatch Keep
  stands at the back as its watchtower (the hero starts at the foot of its steps), with
  canvas tents in the race's colour (`kit.tents`: x, z, scale, each facing the fire),
  banner poles flying the Azure Peaks either side of the road (`kit.banner_poles`) and
  Dwarven Stone Braziers burning (`kit.braziers`). `kit.props` adds Valoria's crates,
  barrels, carts, sacks and the quartermaster's stall, placed from the fire. The camp, and
  the pass around it, is where the dwarves' quests happen.
- **The pass's border** is walled with Mountainhold Bastion sections (`land.border`: the
  model, its scale and `runs` of [x1, z1, x2, z2], each run's inner side on its left) running
  east, west and south into the cliff, instead of a ring round the camp. The ground is
  levelled under them (`terrain.level_lines`).
- **The Gates of Thalindor** are carved into a cliff that closes off the end of the pass
  (`gate.kit.cliff`): Will's Dwarven Mountain Gate (`gate_model`, its gold-banded doors part
  of the stone) set flat against a smooth carved face, or without it a tall doorway in a
  stepped gold frame with stone doors that swing, and a
  giant guardian statue either side (Stonebeard the Mountain King, `statue.model`, on his own
  carved plinth), banners and braziers. The gate stands open from the start: walking up to it
  takes you into the mountain (`leads_to`) whenever you like. (A zone can still keep its gate
  shut until a quest is handed in with `opens_after`.)
- **The mountains** round the pass and the cliff the gate is carved into are Will's snowy
  cliff rock (`textures/thalindor/frost_cliff`). The zone's ground names it as its rock layer
  with `"side": true`: a picture of a cliff face is laid on the slopes from the side, upright,
  so the snow stays on the ledges, and the gate's cliff takes the same stone. Any zone's ground
  can name a texture from another folder this way (`"tex": "thalindor/frost_cliff"`).
- **The hall of King Durin** (`scenes/thalindor_hall.tscn`, `scripts/world/thalindor_hall.gd`)
  is inside: a gold-ribbed tunnel opens, under Will's Golden Mountain Gate arch
  (`thalindor_arch_v01.glb`, on a landing at the tunnel's mouth), onto a causeway 130 m long
  over chasms glowing with
  the forges far below, between rows of giant square pillars that rise out of the deep into
  the dark, with shafts of light falling from above. At the end, Will's Stone Staircase
  (`STAIR_SCALE`) climbs to a gold-edged landing, his Gilded Stone Dais (`DAIS_SCALE`) stands on
  it with its own carpeted steps, and his Dwarven Throne (`THRONE_SCALE`) on the dais, with a
  guardian statue each side and Will's Dwarven Crest Emblem, 13 m tall, on the wall above
  the throne (`CREST_LOW`, `CREST_TALL`; without it, gold peaks) (hidden ramps
  and boxes make them walkable; without the models it falls back to built steps). Will's Dwarven
  Long Wall lines every chasm edge (the causeway, the side walkways, the landing under the
  arch and the throne platform; `PARAPET_SCALE`, an unseen block behind it). Will's
  Dwarven Wall Sconce burns between the tunnel's ribs, on every pilaster down the hall and in
  the side halls, either side of their doorways and on the landing's front wall, each with a
  flame in its dish and a flickering light (`_sconce`). King Durin Stoneheart
  (`ThroneKing`, press F) and two royal guards stand there. The hall is the dwarves' home
  once the gates open, and a side walkway leads through doorways in the walls into two
  halls cut back into the rock: **the Deep Forges** (east: Will's Emberforge Hall,
  `thalindor_emberforge_v01.glb`, the whole forge in one Meshy model, with three forges, the
  great anvil, weapon and tool racks, benches, barrels, a grindstone and coal, in a rock-walled
  hall with its open front to the doorway, `EMBERFORGE_SCALE` 0.8 so the anvil's face is at a
  dwarf's chest; the room is cut to its size and roofed over it, the model is solid where it's
  drawn, and fire and sparks burn in its hearths. Its own dark rock shell, floor and side
  pillars are split off as parts of their own (`tools/split_room_materials.py` makes
  `thalindor_emberforge_split_v01.glb`) and painted with the hall's cavern rock, ashlar and
  brick, laid on in the world the same way as the hall's own, so they run on into its walls
  and floor while the beams, pillars and chimneys stay set into them just as Meshy built them. Without that file the room is built as
  before, after Will's picture `assets/concept/thalindor_deep_forges_v01.jpg`: three of his Dwarven Blacksmith Forges on a
  gold-edged step along the back wall with fire and sparks in their hearths, their chimneys
  carried up into the rock with gold-framed panels and the Thalindor banner on the middle one,
  his Blacksmith Tool Racks between them, his Forge Bellows at either end and a
  molten channel along the step; his Dwarven Anvil in the middle of the floor with a hammer
  against it and a smaller one before each side forge; his Dwarven Workbench, a grindstone and
  another tool rack and a coal chest down the left wall, his Dwarven Weapon Racks hung on
  both side walls, an ore cart, his ingot store and his Mining Coal Chest Set down the right,
  lanterns on chains and a glowing slot in the floor by the door; `FORGE_SCALE`, `FORGE_STEP`, `FORGE_DEEP`) where
  Dorrin Emberhand the blacksmith works the great anvil and sells weapons and armour, and
  the west side, where the doorway opens into a short stone lane between two of Will's whole
  rooms: on its right **the Stone Flagon**, his Hearthstone Hall (`thalindor_hearthstone_v01.glb`,
  `HEARTHSTONE_SCALE` 0.85: a bar with casks and stools, a great stone fireplace with the fire
  burning, three feasting tables with lanterns, banners and barrels; Orrin Deepcask keeps the
  open end of the bar by the fire), and on its left **Stonepurse Goods**, his Golden Hammer
  Armory (`thalindor_armory_v01.glb`, cut down from 3.4 million triangles to about 106,000 with
  `tools/decimate_glb.gd`, `ARMORY_SCALE` 0.8: shelves of potions and goods, armour, shields,
  crystals and sacks) turned to face it, with his Artisan's Strongbox across its middle as the
  counter and Hilda Stonepurse behind it, to walk up, buy and go. Both open fronts face the
  lane, both are solid where they're drawn with a gentle step up onto their floors, and the
  room round them is the hall's cavern rock. Their own floors and walls are painted in the
  hall's ashlar and brick (`_paint_room`, after `tools/split_room_materials.py` splits them
  off), so the lane's flagstones run straight on into them and every room is the same stone. (Without those files the west side builds as
  before: a small `SHOP` with a stone counter and the Stone Flagon through a door, `TAVERN_DEEP`
  by `TAVERN_WIDE`.) They are vendors from the zone file marked
  `"in": "thalindor_hall"`: the game's gameplay layer runs in the hall, places only those
  people (at their own `y`) and no beasts, and saving in there stores the spot just outside
  the gate (`save_spot`), so logging back in puts you at the mountain's door. Will's textures
  (`assets/textures/thalindor/`) dress it: ashlar floors, brick walls, cavern rock on the
  entrance and back walls, Will's Dwarven Pillar standing
  twice its own height from the causeway on brick shafts into the deep and up into the dark
  (`PILLAR_WIDE`, `PILLAR_STRETCH`), cavern rock on the side
  walls, a chiselled ceiling, a Celtic-inlaid floor on the throne platform, iron-plated
  doors, a goldwork throne and the royal blue carpet with its gold borders. Walk back into the doors to go
  out. The same statue stands either side of the dais. King Durin is Will's Ironbeard
  Highking (`npcs/durin_v01.glb`, `KING_HEIGHT`) and his guards the Ironbeard Mountain King
  (`npcs/thalindor_guard_v01.glb`, `GUARD_HEIGHT`), both rigged and idling. Throne model:
  `thalindor_throne_v01.glb`. Will's map of a plaza layout for the hall
  (`assets/concept/thalindor_city_hall_map_v01.png`) was built and is kept on the `hall-plaza`
  branch, for another part of the city later.
- **A frozen stream** crosses the pass (`land.streams`: the ground cuts an icy bed that
  follows the lie of the land) and the road crosses it on the Fantasy Stone Bridge
  (`land.bridges`). Its steps are too steep to climb, so the hero walks on a hidden walkway
  (`walk`, in the model's own metres) with rails and ramps down to the ground.

The wall ring fits itself to the outpost: sections go end to end round a circle `out` metres
past its edge, stretched a little so each run between two roads fills exactly, and
`tests/start_zones_test.gd` checks every road still leaves through a gap, the gate stands
open, and there's floor underfoot all the way through the hall.

## Meshy models drop in by name

- Monsters: `assets/creatures/grey-wolf/grey-wolf_v01.glb`, `assets/creatures/thornback-boar/thornback-boar_v01.glb`
  (clips named idle, walk, run, attack and die are picked up automatically)
- People: `assets/characters/npcs/tobin_v01.glb`, `brenn_v01.glb`, `vance_v01.glb`, `bram_v01.glb`,
  `marta_v01.glb`, `willa_v01.glb`, `oswin_v01.glb` (all seven are in, facing +Z with their
  feet at 0). Without a rig they stand in their A-pose and breathe a little; once they're
  rigged in Meshy with an "Idle" clip, that plays instead.
- The dwarf heroes: Bristleforge the Stout (`assets/characters/good/dwarf/dwarf_male_v01.glb`)
  and the Ironbraid Sentinel (`dwarf_female_v01.glb`), rigged on Meshy's Mixamo skeleton with
  their own walk, run, axe stance, axe attacks and idle. Meshy exports them 1.7 m tall, so
  `model_height` on the race in `game_data.json` brings them down to 1.42 m and 1.34 m (the
  armature is scaled rather than the model's root, so the stride shrinks with it and the feet
  don't slide). Every class plays its moves on them: the Valorian warrior's, mage's and ranger's
  class clips are worked onto each dwarf's skeleton by `tools/borrow_clip.gd` and saved beside
  the model as `<model>_moves.res`, which `GameState.fit_body` adds to any hero model that
  lacks those clips. The dwarves stand in their own Axe Stance when fighting.
- The dwarves of Frostpeak Pass and Thalindor, all rigged with Meshy's walk, run and an idle:
  King Durin (`durin_v01.glb`, the Ironbeard Highking), the royal guards and Thane Haldrek
  (`thalindor_guard_v01.glb`, the Ironbeard Mountain King; Haldrek borrows it with
  `"model": "thalindor_guard"` in the zone file), Gatewarden Torvik (`fp_torvik_v01.glb`,
  the Mountainforge Tinker, who keeps the gate's works), Brunna the quartermaster
  (`fp_brunna_v01.glb`, the Ironbraid Matriarch), Dorrin the blacksmith (`fp_dorrin_v01.glb`,
  the Ironbeard Tinkersmith), Hilda the merchant (`fp_hilda_v01.glb`, the Braided Dwarven
  Artisan) and Orrin the innkeeper (`fp_orrin_v01.glb`, the Alewarden). Their heights are
  `model_height` in the zone file (dwarves stand 1.3 to 1.45 m). The Highking came without
  an idle, so he has the Mountain King's, worked onto his skeleton by
  `tools/borrow_clip.gd` and saved beside him as `durin_v01_idle.res`: any model with no idle
  of its own picks up `<model>_idle.res` (`Npc.idle_clips`).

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
- The character creator starts play with `Hero.begin()` and enters the race's start scene at
  `Hero.spawn_point()`. `start_zone.gd` attaches `Gameplay` the same way `valoria.gd` does.
- Fights drive the hero's animations through the player's hooks: `play_ability`, `start_cast`
  and `stop_cast`, `play_attack`, `play_hit`, `play_death`, `revive` and `set_combat_ready`.
  The player's 1-4 preview keys are off while the gameplay layer is on.
