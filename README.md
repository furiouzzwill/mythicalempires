# Mythical Empires

An online fantasy RPG in the Mythic Realms. Pick a side (the Good Realms or the Dark Realms),
one of six races (three a side at launch, four more later) and a class, level up in your
race's start zone, then meet everyone on your side and fight the other.

This repo is a **Godot 4.7** project. Built so far: the character creator, and the first
playable area, **Valoria** (the Valorian home city, its fields and the royal road up to the
castle) with third-person WASD movement, plus its first quests, monsters and fighting (see
[GAMEPLAY.md](GAMEPLAY.md)). The other five launch races each have a placeholder start zone
to build on: Frostpeak Pass (Dwarves), Greenleaf Hollow (Forest Elves), Gloomspire Wastes
(Gloomspire Sorcerers), Muckroot Thicket (Goblins) and Cinderscar Badlands (Drakefang).

## Shared-start playtest branch

On this branch **F5** opens the shared-start creator and Adventure Atlas. The atlas
leads to the solo South Road opening or an isolated LAN party preview. The rest of this
README describes the original game mode. See the [co-op realm campaign](docs/coop-realm-campaign.md)
and [creator guide](docs/shared-start-playtest.md) for the current branch.

## Open it

1. Install Godot 4.7.2 (standard version, not .NET) from https://godotengine.org/download.
2. Clone this repo, then open Godot, choose **Import**, and pick `project.godot` here.
3. Press **F5** (Run Project).

Make a character and press **Enter**: a new Valorian starts at Brightmeadow Farm outside
Valoria, next to Farmer Tobin and his first quest; the other races start at the outpost in
their own start zone. A returning hero comes back where they left off. To jump straight into
the world, open `scenes/valoria.tscn` (or a zone in `scenes/zones/`) and press **F6** (Run
Current Scene).

**Controls in the world:** WASD move (relative to the camera) · Shift walk · Space jump ·
Q/E or the arrow keys turn · right- or left-drag orbits the camera · mouse wheel zooms ·
H hides the controls card · Esc opens the menu (Resume, Character Select, Quit).
Fighting and quests: Tab or click to target · 1-4 abilities · 5 eat · F talk to people ·
L quest log · B gear and bags (more in [GAMEPLAY.md](GAMEPLAY.md)).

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
                       throne_room.tscn (inside the castle), zones/ (the other races' start zones)
scripts/               game_data.gd (loads the JSON), game_state.gd (the character in play),
                       character_creator.gd, characters/ (preview, stand-in body),
                       player/player.gd (WASD movement and camera), world/ (Valoria layout,
                       terrain, materials), ui/ (shared look, in-world HUD)
shaders/               menu backdrop blur, terrain blend, swaying grass
assets/                concept art, models, textures, icons, fonts (see assets/README.md)
tools/                 Python helpers: portraits and icons from concept art, Valoria textures,
                       shrink_glb.py for Meshy downloads, decimate_glb.gd (cuts a model's
                       triangles with Godot's own simplifier), borrow_clip.gd (gives a
                       rig clips from another Meshy rig: an idle, or a hero's class moves),
                       split_room_materials.py (splits a whole-room model's floor, walls and rock off so the hall can paint them in its own stone), make_texture.py (a picture
                       of a surface into a seamless texture with a normal map),
                       blender/ (the Valoria kit)
web/                   the earlier browser version (Three.js + Supabase), kept for reference
```

Content lives in `data/game_data.json`: add a race or class there and it appears in the
character creator. Run a screenshot of a given setup from the command line with
`godot --path . -- --race=grimgrove --sex=female --cls=mage --shot=creator.png`.

## Heroes, their moves and their weapons

Each class has its own rigged Meshy model per race and sex
(`assets/characters/<side>/<race>/<race>_<sex>_<class>_v01.glb`; a female one shows up in
the creator and the game as soon as it's added). `scripts/player/hero_animator.gd` plays
their clips: the moving ones every class shares, and each ability's own move
(`HeroAnimator.MOVES`). The female walks with her own walk (Walking Woman) and, with
shorter legs, plays the moving clips a little faster so her feet keep up with the ground
(`HeroAnimator.REF_HIPS`). `tools/pose_sheet.gd` draws any model's clips as a contact sheet.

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
`tools/hand_closeup.gd` shows the hand round it in any clip.)

**On the back, out of a fight:** every class's weapon rides on the back until he fights (a
wand stays in hand): a sword hilt-up over his right shoulder, an axe or mace head-up over it,
a bow or staff across the back (`Weapons.STOW`). It comes to hand when he swings, shoots,
casts or is hit (picking a target alone doesn't draw it) and goes back 3 seconds after the
fighting stops (`Combat.SHEATHE_AFTER`). How far out from the back it sits is measured from
the body itself (the mesh skinned to the idle's first frame), so it lies on the back, or on a
quiver, on any body. `tools/gear_check.gd` shows it from four sides:
`godot --path . -s res://tools/gear_check.gd -- out.png class=ranger where=back`.

**A race's own classes:** dwarves play the Warrior with hammer and shield, the Crossbowman and
the Runesmith, each with abilities of their own (`races.thalindor.classes` in
`game_data.json`, read through `GameData.class_for`; GAMEPLAY.md lists them). Their moves
reuse the clips the dwarf bodies borrow. The Crossbowman's crossbow is built from simple
shapes (`Weapons._standin_crossbow`) until there's a Meshy one (`ranger_crossbow_<mat>_v01.glb`
drops in by name): held up along the line between the hands when he shoots, across the
body otherwise, flat across the back out of a fight.

**The archer aims across his body:** Meshy's archery clips stand side-on and shoot 93 degrees
to the archer's left (`aim` on the move in `HeroAnimator.MOVES`), so while a shot plays he
turns that far from the target, standing, or twists at the waist on the move
(`scripts/player/aim_twist.gd`), and the arrow leaves the bow on the clip's release frame
(`release`). Shots use Archery_Shot (bow up at 2.0 s, full draw from 3.3 s, let go at 3.92 s);
Archery_Shot_1 is only a nock and half a draw. `--film=carry` and `--film=archery` on
`scenes/valoria_gameplay.tscn` play short scenes of both for `--write-movie`.

**The warrior's kit:** eight abilities on 1-8 (food moves to 9), each with a painted icon in
`assets/ui/icons/abilities/<id>.png`, and Momentum: every hit on the same target adds 4%
damage, up to 5 stacks, shown under the hero's frame with Battle Fury's time left.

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

## Branches

- `main`: the project's home: the Godot game, its assets, and the browser version in `web/`.
- `gh-pages`: the live browser version that GitHub Pages serves at
  https://furiouzzwill.github.io/mythicalempires/ (multiplayer on Supabase Realtime).
  Keep big assets off it.
