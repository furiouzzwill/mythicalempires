# Mythical Empires

An online fantasy RPG in the Mythic Realms. Pick a side (the Good Realms or the Dark Realms),
one of ten races and a class, level up around your race's home city, then meet everyone on
your side and fight the other.

This repo is a **Godot 4.7** project. Built so far: the character creator, the first
playable area, **Valoria** (the Valorian home city, its fields and the royal road up to the
castle) with third-person WASD movement, and **monsters and combat** in Valorian Fields:
wolves and boars to fight, all three classes' abilities, experience and level-ups, gold and
gear drops, dying and rising again.

## Open it

1. Install Godot 4.7.2 (standard version, not .NET) from https://godotengine.org/download.
2. Clone this repo, then open Godot, choose **Import**, and pick `project.godot` here.
3. Press **F5** (Run Project).

Make a character and press **Enter**: you walk into Valoria. (Every race starts in Valoria
until its own city is built.) To jump straight into the world, open `scenes/valoria.tscn`
and press **F6** (Run Current Scene).

**Controls in the world:** WASD move (relative to the camera) · Shift walk · Space jump ·
Q/E or the arrow keys turn · right- or left-drag orbits the camera · mouse wheel zooms ·
H hides the controls card · Esc opens the menu (Resume, Character Select, Quit).

**Fighting:** click a monster (or press **Tab** for the nearest one ahead) to target it; your
auto-attack starts when you're in range. **1–8** use the class's abilities (they open as you
level; hover a button for what it does). **B** opens your character and bag: click an item
to wear it. If you die, press **Rise in Valoria** (or R) after a few seconds.

## Monsters and combat

Out of the south gate, the **Grey Wolves** (levels 1–2, they attack on sight: red names) roam
across the road from the farm, and the **Thornback Boars** (levels 2–3, they leave you be
unless you hit them: yellow names) are further down the road. Monsters leash back home if you
run far enough, and come back 25 seconds after dying.

- `scripts/combat/monster.gd` is one monster's brain (wander, notice, chase, bite, leash,
  die, respawn); `monster_field.gd` spawns the camps; `monster_body.gd` is how they look.
- `scripts/combat/hero_combat.gd` is the hero's side: stats, targeting, every class's
  abilities, the class passive, auto-attacks, experience, loot, death. `loot.gd` names and
  rolls the gear.
- `scripts/ui/combat_hud.gd` is the target frame, action bar, cast bar, log, death screen
  and bag window.
- Every number (damage curves, xp per level, drop chance, respawn times...) is in the
  `tuning` block of `data/game_data.json`, next to the monsters, abilities and classes.
  Where each camp sits on the map is `CAMPS` at the top of `scripts/world/valoria.gd`.

**Meshy monsters:** the Thornback Boar is Will's Meshy model (rigged by Meshy, with idle,
walk and run); the others are stand-ins made of boxes until their models exist. Save a
creature as `assets/creatures/<slug>/<slug>_base_v01.glb` (slugs: `grey-wolf`,
`thornback-boar`, `bog-lurker`, `stone-golem`, `ember-wyrmling`, `ashmaw`; shrink its textures
with `tools/shrink_glb.py`) and it replaces the stand-in, scaled to the right height. If it's
rigged, clips with run, walk, idle, attack (or bite) and death (or die) in their names play by
themselves: it walks when wandering and runs when chasing, each played at the pace its feet
cover the ground (measured from the clip's toe bones, so they don't slide). Without an attack
clip it lunges forward head down; without a death clip it rolls onto its side and lies still.

Watch the hero fight by itself (handy for clips):
`godot --path . scenes/valoria.tscn -- --view=wolves --fight`. Add `--cls=mage`,
`--race=lorienvale` or `--level=10` to try another hero, `--bag` to open the bag, and
`--showcam` to film from the front instead of from behind.

## The warrior

An axe fighter who builds **rage** by hitting and being hit. **Passive, Momentum:** every hit
on the same enemy adds 4% damage, up to 5 times (20%); it shows as a counter under your frame
and resets when you change target or leave combat.

| Key | Ability | Level | What it does |
|---|---|---|---|
| 1 | Crushing Blow | 1 | A heavy blow; the main way to spend rage (25) |
| 2 | Leaping Strike | 1 | Leap at an enemy 5–25 m away, stun it 1.5 s, gain 25 rage (a light hit: it's for getting in, not damage) |
| 3 | Rending Cut | 2 | A cut that bleeds for 12 seconds (10 rage) |
| 4 | Whirlwind | 3 | Spin, hitting every enemy within 6 m (30 rage) |
| 5 | Earthshaker | 4 | Slam the ground: hurt and stun everything within 5 m for 2 s |
| 6 | Second Wind | 5 | Heal 35% of your health |
| 7 | Headsman's Chop | 7 | Only under 20% health: a finisher that spends all your rage |
| 8 | Battle Fury | 10 | 10 seconds of +30% damage at half the rage cost |

Every blow lands when the axe does in the animation, not when you press the key.

### Animations

The Valorian's clips come from Meshy (its animation library, plus `Leaping_Axe_Strike` made with
Text to Motion) and live in `assets/characters/good/valorian/valorian_male_v04.glb` (21 clips;
the game always loads the highest `vNN`). How combat uses them is
the `animations` block of `data/game_data.json`: each **move** is a slice of a clip (`from`,
`to`), when its blow lands (`hit`) and how fast it plays (`speed`); `classes.warrior` says
which move each ability and auto-attack plays. `scripts/characters/combat_animator.gd` blends
standing, the fighting stance, walking and running, plays moves over the top (from the waist up
while running, so you swing on the move), flinches when hit, and plays the death fall (and
the fall backwards to stand up again). It also takes the drift out of clips that walk the
body off its spot. A leap move has an `air` window: the game flies the hero along an arc in that
window, so the clip's own travel is taken out frame by frame, and `ground_feet` keeps its
lowest foot on the ground (Text to Motion clips jump metres high on their own).

A class can stand its own way: `classes.warrior.stance` swaps the relaxed idle for Meshy's
`Axe_Breathe_and_Look_Around`, so out of combat he holds his weapon low and ready.

A class can also wear its own body: the game looks for `<sex>_<class>` before `<sex>`, so a
Valorian male mage is `valorian_male_mage_v01.glb` (Meshy's Lionheart Alchemist: robes and his
own spell-cast clips). `classes.mage` gives each spell a cast: Fireball is `Charged_Spell_Cast`,
Ice Lance and the auto-attack bolts are quick one-hand throws, Frost Nova flings both arms out
and Blink raises an arm. A spell with a cast time plays its wind-up through the cast bar at the
pace that lets go as the bar fills; moving stops it. Bolts and spells leave from the hand that
throws them (`hand`: right, left or both) on the frame the hand lets go.

`stance.run_speed` is how fast the run clip's feet move along the ground at 1x (`Running`:
4.51 m/s), so at the hero's 5.6 m/s it plays at 1.24x and the feet don't slide. Measure it again
if the run clip changes (`walk_speed` works the same way for the walk).

To see every clip of a model with the weapon in hand:
`godot --path . --rendering-driver opengl3 -s res://tools/preview_clips.gd -- res://assets/characters/good/valorian/valorian_male_v04.glb clips.png 6 all warrior`.

Meshy downloads at most 20 added animations at once, so new clips can come in their own file
(download with Animation: Current). `python tools/merge_clips.py old.glb new.glb extra.glb ...`
adds their clips to the character we have, matching bones by name. To pick between run
clips, `tools/compare_runs.gd` plays up to four side by side with the game's animator and the
axe (see the top of the file; record it with `--write-movie`).

**Ability icons:** the action bar shows a painted icon for an ability when there's one in
`assets/ui/icons/abilities/<ability id>.png` (the passive and Battle Fury's buff too), and a
drawn symbol until then. The ChatGPT prompts are in the "Warrior ability icon prompts" doc; save
each picture under its id and run `python tools/make_ability_icons.py pictures/*.png`.

**Weapons in hand:** the warrior holds the weapon he has equipped (`scripts/characters/weapons.gd`).
Models live in `assets/gear/weapons/<class>_<type>_<material>_v01.glb`, e.g.
`warrior_mace_worn_v01.glb`; so far the three Worn ones (sword, axe, mace) are made. An item
without its own model shows the same type in the nearest material, so a Runed Sword drop shows
the Worn sword until the Runed one exists. Each model is scaled to its type's length (sword
95 cm, axe 90 cm, mace 75 cm). His fingers close round the handle whatever the animation
does with them (`scripts/characters/grip_fist.gd`), so every handle has to be about 2.8 cm
across; Meshy makes them twice that, so each model's handle is thinned first. To add one:

```
python tools/shrink_glb.py meshy.glb /tmp/w.glb --size 1024 --yaw 90          # blade faces +Z
python tools/thin_grip.py /tmp/w.glb assets/gear/weapons/warrior_axe_iron_v01.glb --type axe
```

(`tools/preview_model.gd` shows the edge-on view from the front when the turn is right;
`tools/hand_closeup.gd` shows the hand round it in any clip.) The ChatGPT prompts for every
warrior weapon are in the "Warrior weapon prompts" doc.

**Buildings you can walk into:** Ironhand Smithy (left, just inside the south gate),
Valoria Provisions (the general store across the street) and The Gilded Lion (the tavern on
the west side of the market square). Their doors swing open and shut with **F** when you're
close (a prompt shows), and their windows are real glass you can see through both ways. Walk
up the royal road and through the castle gate to reach King Aldric's throne room; open its
great doors and walk out to return.

The character creator shows the real 3D model for a race when there's one in
`assets/characters/`, the concept art when there's a portrait in `assets/ui/portraits/`,
and a simple stand-in body otherwise. Saved characters go to Godot's user folder as
`characters.json`.

## What's where

```
project.godot          Godot project settings (main scene, window, GameData and GameState autoloads)
data/game_data.json    all game content: sides, races, classes, abilities, monsters, zones, loot
scenes/                character_creator.tscn (first screen), valoria.tscn (the starting area),
                       throne_room.tscn (inside the castle)
scripts/               game_data.gd (loads the JSON), game_state.gd (the character in play),
                       character_creator.gd, characters/ (preview, stand-in body),
                       player/player.gd (WASD movement and camera), world/ (Valoria layout,
                       terrain, materials), ui/ (shared look, in-world HUD)
shaders/               menu backdrop blur, terrain blend, swaying grass
assets/                concept art, models, textures, icons, fonts (see assets/README.md)
tools/                 Python helpers: portraits and icons from concept art, Valoria textures,
                       shrink_glb.py and merge_clips.py for Meshy downloads, blender/ (the Valoria building kit)
web/                   the earlier browser version (Three.js + Supabase), kept for reference
```

Content lives in `data/game_data.json`: add a race or class there and it appears in the
character creator. Run a screenshot of a given setup from the command line with
`godot --path . -- --race=grimgrove --sex=female --cls=mage --shot=creator.png`.

## The Valoria kit (Blender)

Every building and prop in Valoria (houses, walls, towers, the gate, the castle, market
stalls, the well, lamps, carts, barrels, trees, rocks, fences, hay) is modelled by a Python
script in Blender, following the ChatGPT concept prompts, and saved as a GLB in
`assets/world/valoria/`. They're stand-ins we can keep or swap one by one for Meshy models:
a Meshy GLB saved under the same name drops straight in.

To rebuild them you need Blender 5 (or the `bpy` Python module):

```
blender --background --python tools/blender/build_valoria_kit.py            # all of them
blender --background --python tools/blender/build_valoria_kit.py -- house_a  # just one
blender --background --python tools/blender/build_valoria_interiors.py      # the enterable buildings
python tools/make_valoria_textures.py                                      # the tiling textures
```

The enterable buildings (`build_valoria_interiors.py`) have real doorways, rooms and
furniture, and each saves a small `.json` beside its GLB: the room's lights (hearth, forge,
lanterns, braziers), named spots like `door_in`/`door_out`, and the box that counts as indoors.
Indoors, the sky light dims and the camera stays close. Doors are separate models
(`door_tavern`, `door_store`, `door_smithy`, `door_throne`) hung on hinges by
`scripts/world/door.gd`; anything in the `interactable` group gets the F prompt
(`scripts/world/interactor.gd`), so NPCs and chests can plug into the same thing later.

**Ground and wall textures from ChatGPT:** ask for a flat, top-down, evenly lit, seamless
square image, then run `python tools/make_tiling_texture.py picture.png <name>`: it evens out
the seams, builds a normal map from the image and saves `<name>_albedo.jpg` and
`<name>_normal.jpg` in `assets/textures/valoria/`, ready to point a material at.

The kit uses plain named materials (`stone_white`, `slate_blue`, `timber`…); Godot swaps them
for the textured ones in `scripts/world/material_library.gd`, so the look is tuned in one place.

**Meshy models:** download as GLB, then run
`python tools/shrink_glb.py big.glb assets/characters/<side>/<race>/<race>_<sex>_v01.glb`
to bring the 4K textures down to 2K (50 MB → about 5 MB) before committing.

**Meshy buildings you can walk into:** a Meshy building is a hollow, thin-walled shell with its
doors and windows painted on or set in shallow alcoves. `tools/blender/cut_shell.py` deletes the
faces inside given boxes (the alcove, a window recess, everything inside the ground floor), and
`build_valoria_interiors.py` builds `<building>_inside`: a lined room measured to fit that shell,
with its own floor, walls, ceiling, real doors, lights and named furniture spots. When
`meshy/<building>.glb` and `<building>_inside.glb` both exist, the game uses the pair. The
smithy is done this way; its furniture (`anvil`, `forge`, `bellows`, `workbench`,
`weapon_rack`, `quench_trough`) are separate models, so Meshy versions drop straight in.

**Swapping a kit piece for a Meshy one:** save it in `assets/world/valoria/meshy/` under the
kit piece's name (`barrel.glb`, `crate.glb`, `lamp_post.glb`...), with 1K textures for small
props (`--size 1024`). The game uses it everywhere instead of the Blender stand-in, including
the barrels and crates inside the buildings, which are placed as separate models for this
reason. Rebuilding the Blender kit never touches the `meshy/` folder. Kit pieces face +Z (the
front of a stall, the door of a house); to see which way a new model faces, run
`godot --path . -s res://tools/preview_model.gd -- res://<model>.glb views.png` (front, side, top, back).

## Recording walkthroughs

`scenes/valoria.tscn` takes `-- --demo=fields`, `--demo=interiors` or `--demo=castle` to walk a set
route (add `--write-movie out.avi --fixed-fps 24` to record it). `tests/smoke_test.gd` checks the
creator, WASD movement, the tavern door (shut blocks you, F opens it), walking in and out, and
loading the throne room:
`godot --headless --path . -s res://tests/smoke_test.gd`.
`tests/combat_test.gd` has each class fight the wolves by itself (kills, level 2, gold, loot,
equipping, saving), tries all 12 abilities, then lets the pack win to check dying and rising:
`godot --headless --fixed-fps 60 --path . -s res://tests/combat_test.gd`.

## Branches

- `main`: the project's home: the Godot game, its assets, and the browser version in `web/`.
- `gh-pages`: the live browser version that GitHub Pages serves at
  https://furiouzzwill.github.io/mythicalempires/ (multiplayer on Supabase Realtime).
  Keep big assets off it.
