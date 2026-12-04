# What q12 / q13 need that the game can't do yet

Read from `furiouzzwill/mythicalempires` branch `main`. Every item cites the code that causes it.
The draft is `valoria_ending.json` (same folder). Nothing in the repo was touched.

## Blockers (the content loads but the quests don't play right)

1. **The throne room has no quest layer, so Aldric can't take a hand-in.**
   - `scripts/world/throne_room.gd` never creates `Gameplay`. `scripts/world/thalindor_hall.gd` (the dwarf equivalent) does it at the end of `_ready()`: `gameplay = Gameplay.new(); add_child(gameplay); gameplay.attach(self)`.
   - `Gameplay.attach` reads `scene.player`, `scene.hud` and `scene.terrain`. The throne room has `player` and `hud` but no `terrain`. Add `var terrain = null`, as the hall does.
   - `Gameplay._place()` reads `place_tag` and `_spawn_npcs` only places people whose `"in"` matches it. Add `var place_tag := "throne_room"`. The `aldric` entry in the draft uses `"in": "throne_room"`.
   - `Gameplay.save_now()` calls `save_spot()` if the scene has one, otherwise saves the player's raw position. Add `func save_spot() -> Dictionary: return OUTSIDE.duplicate()` (the const already exists in `throne_room.gd`). Without it, the 30 s autosave and the save on exit would store throne-room coordinates as a Valoria position.
   - `Gameplay.is_safe()` calls `is_safe_spot(p)` if present. Add `func is_safe_spot(_p) -> bool: return true`, as the hall does.

2. **King Aldric today is not an `Npc`.**
   - `scripts/world/king_aldric.gd` (`KingAldric`, spawned in `throne_room.gd` `_ready()` at (0, 0.9, -13.6)) is a hardcoded 3-line "press F" speaker. It has no quest dialog, no `?` marker, and doesn't use `Hero.quest_options`.
   - With the `aldric` NPC in the data, remove the `KingAldric.new()` block from `throne_room.gd`, or there will be two Aldrics on the dais, both interactable.
   - `Npc._build_body` loads `assets/characters/npcs/<id>_v0N.glb`, and `aldric_v01.glb` exists, so the id `aldric` gets his model with no extra work. `model_height` 1.85 matches `KingAldric.HEIGHT`.

3. **Monsters can't attack at range, so "shadow casters" will walk up and bite.**
   - `ranged` is a real data field (`data/game_data.json`: `lurker` has `"ranged": 16`, `wolf` 0), but nothing reads it. Grep for `ranged` in `scripts/` returns nothing.
   - In `Monster._physics_process`, the CHASE branch always closes to `reach = 1.4 * size() + 0.55` and then calls `_bite(player)`. `_bite` is a melee swish plus `gameplay.combat.take_hit(self, damage())`.
   - To make acolytes and Vessa cast: in the CHASE branch, stop at `def.ranged` metres when it is above 0 and line of sight is clear. Then fire a bolt (`CombatFx` already has bolts and arrows for the player) and call `take_hit` when it lands. Also needs a leash/aggro check against the longer range.

4. **There is no humanoid monster body and no art for these two.**
   - `CreatureBody.build(kind, ...)` knows only `boar`, `sheep`, `dummy`, and falls through to the **wolf** for anything else. `Monster._build_body` uses it when `assets/creatures/<model>/<model>_v01.glb` is missing.
   - The draft uses `"body": "wolf"`, as the other zones do (`ember_wyrmling`, `cinderjaw`). Until Meshy models exist at `assets/creatures/gloomspire-acolyte/` and `assets/creatures/vessa/`, a purple wolf will stand in for each, and Vessa is a size-1.25 wolf.
   - A small `CreatureBody._caster()` (robed capsule plus hood and staff) would be a better placeholder.

5. **Camp and place coordinates are `null`, which the code isn't safe with yet.**
   - `Gameplay._spawn_camps` does `Vector3(float(camp.x), 0, float(camp.z))`. `WorldMap.markers()` skips a camp only if the key `x` is missing, and a `null` value still has the key. `GameplayHud.quest_target` does `float(pl.get("x", 0))`.
   - Godot may error on `float(null)` or return 0.0 depending on version. If it returns 0.0, the acolytes and Vessa would spawn at (0, 0), which is inside Valoria's market area (a safe zone). Fill in `x`/`z` for the `miller_ruin` and `vessa` camps and the `miller_ruin` place before merging into the live file.

6. **Nothing can send the player "out into the wider Good Realms".**
   - `Hero.turn_in` handles `xp`, `copper`, `items`, `choice` and `take_items`, and nothing else. There is no travel, unlock or flag reward.
   - `GameState.travel(...)` is only called from `valoria.gd` (the castle door and `castle_back`), `throne_room.gd` (`_on_exit`) and the zone gates.
   - No scene exists past Valoria. The `zones` list in `game_data.json` (Noxmarsh Fen 4-6, Shattered Crags 6-8, The Ember Heart 8-12) is map data only.
   - So q13's reward ends with story text and gear, and the player just walks back out of the hall. To make it real, either add a "next zone" scene plus a reward key that travels, or just hand the player level 5 and leave the road open.
   - `races.valoria.start.levels` in `game_data.json` still says `"1-3"`. It would become 1-5 if q12/q13 ship.

## Smaller problems

7. **The objective-less quest arrow is wrong for q13 (and already for q8).**
   - `GameplayHud.quest_target(id)` only uses a quest's `"where"` if `not Hero.is_complete(id)`. A quest with `objectives: []` is always complete the moment it's accepted, so `where` is never used. It falls back to `gp.npcs.get(q.ender)`.
   - `gp.npcs` holds only the people in the current place, so outside the throne room Aldric isn't in it. The tracker arrow and map marker disappear until you're inside.
   - Fix: when the ender isn't in `gp.npcs` and `where` is set, return the place. The draft's `castle_gate` place (0, -175, the castle door trigger in `valoria.gd` `_build_castle_hill`) is ready for that.

8. **Orders are lost if the bags are full.** `Gameplay._on_monster_died` calls `Hero.add_item(drop.item, 1)` and ignores a 0 return, and Vessa won't respawn for 600 s. q8's shard and the greymane fang have the same hole. q11's 6-slot satchel mostly covers it, but a "make room" check or a re-drop on the next Vessa kill would be safer. The same applies to q13's `start_items`, since `Hero.accept` doesn't check space.

9. **Camps never despawn.**
   - `Gameplay._camps_spawned` is write-once, so after q12 the acolytes keep respawning every 25 s and Vessa every 10 min. They stay level 4-5 targets near the ruin forever. It's harmless, but nothing is gated on quest state after spawn.
   - Abandoning q12 doesn't remove them either.

10. **Elite has no boss behavior.** `Monster.is_elite()` only adds "(Elite)" to the name plate. `Gameplay._on_monster_died` guarantees a rarity-1 gear drop for elites, and the `hp`/`dmg`/`size` multipliers are the only difficulty. Vessa has no shadow bolts, no adds and no binding ability, only bigger numbers.

11. **Docs and the old plan.**
    - `GAMEPLAY.md` ("Not yet") says quests 12–16 are the Miller's Ruin, the Shadow Totems, Elsbeth's cage and Vessa. This draft folds the ruin and Vessa into q12 and ends the zone at q13, so the Totems and Elsbeth's cage are dropped or deferred. Update that line.
    - If q14–q16 return later, renumber, or give them ids like `q14` that require `q13`.

## Checked and fine

- The 4th class ability opens at level 5 (`abilities.*.level` is 5 for `last_stand`, `blink` and `volley`; `combat.gd` blocks use below `A.level`), so q13 should ding level 5 and unlock it. The quest gates (`min_level`) are read by `Hero.can_accept`.
- Kill objectives match on the camp's monster id (`Hero.notify_kill(m.kind)`), so `target: "gloomspire_acolyte"` works.
- Quest drops: only the presence of a `"quest"` key matters (`Hero.wants_item`), so Sealed Orders only drop while q12's collect objective is open.
- Camps with `"after": "q12"` spawn on accept (`Gameplay._spawn_camps`; states active, complete or done all count).
- `choice` rewards need a bag slot free (`Hero.turn_in`).
