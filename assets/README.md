# Mythical Empires: source assets

Every 3D model, texture, sound and piece of concept art for Mythical Empires lives here.
The game is a Godot 4.7 project at the repo root, so Godot imports straight from this
folder: drop a file in, and the editor picks it up.

## Where things go

```
assets/
  concept/              concept art and reference images (the input for Meshy image-to-3D)
  characters/
    good/               valorian, dwarf, high-elf, forest-elf, northman, elarian
    dark/               goblin, noxmarsh-witch, drakefang, gloomspire-sorcerer
  creatures/            grey-wolf, thornback-boar, bog-lurker, stone-golem, ember-wyrmling, ashmaw
  gear/
    weapons/            swords, staves, bows, shields
    armor/              helms, chest pieces, shoulders, cloaks
  world/
    valoria/            the Valoria kit made in Blender (tools/blender/build_valoria_kit.py):
                        houses, walls, towers, gate, castle, stalls, props, trees, rocks
    buildings/          houses, towers, walls, gates, market stalls
    props/              barrels, crates, carts, signs, lanterns, banners
    nature/             trees, rocks, bushes, grass, cliffs
  textures/             tiling ground, stone, wood and metal materials
    valoria/            Valoria's set (made by tools/make_valoria_textures.py)
  vfx/                  spell and hit textures, flipbooks, glows
  ui/
    icons/              class icons (made by tools/make_class_icons.py)
    portraits/          character-creator portraits (made by tools/make_portraits.py)
  fonts/                Cinzel, Cinzel Decorative and Alegreya Sans (all SIL Open Font License)
  audio/                sound effects and music
```

## File names

Lowercase words joined with dashes, then a variant and a version number:

```
grey-wolf_base_v01.glb
high-elf_male_v02.glb
valoria_tower_v01.glb
fireball_impact_v01.png
```

When a model comes from a concept image, give the image the same name and put it in
`concept/`, so you can always find what a model was made from.

## Formats

| What | Format |
|------|--------|
| Models (static or rigged) | `.glb`, Godot's favourite 3D format |
| Textures and icons | `.png` (`.tga` or `.exr` if a tool needs it) |
| Sounds | `.wav` (music can be `.ogg`) |

## Making models with Meshy

1. Pick one art style for the whole game and keep every concept image in it.
2. Use image-to-3D from a concept image, not text-to-3D, so models match each other.
3. Remesh to a game-ready size before downloading. Starting targets:

| Asset | Triangles |
|-------|-----------|
| Player characters | 15k–30k |
| Creatures | 8k–15k (Ashmaw up to 40k) |
| Weapons and armor pieces | 1k–5k |
| Props | 500–5k |
| Buildings | 5k–20k |

4. Download as `.glb`, shrink its 4K textures to 2K with
   `python tools/shrink_glb.py download.glb <folder>/<name>.glb`, and save it in the matching folder.

Player race models are found by name, so the character creator shows them as soon as
they're in place: `characters/<side>/<race>/<race>_<sex>_v01.glb`, for example
`characters/good/valorian/valorian_male_v01.glb`. The highest version number wins.

## Concept art to portraits and icons

The character creator shows concept art until a race has its 3D model. After adding
character concept art named `<race>_<sex>_v01_front.png` (and `_back.png`) to `concept/`,
run `python3 tools/make_portraits.py` from the repo root to cut the character out of its
grey background. `python3 tools/make_class_icons.py` rebuilds the class icons from the
weapon art.

## Big files

Models (`.glb`) and images stay in normal Git, so keep each file well under 25 MB:
`tools/shrink_glb.py` takes a Meshy character from about 50 MB to about 5 MB.
Heavy source files (`.blend`, `.psd`, `.exr`, `.hdr`, `.fbx`) and audio and video go through
Git LFS (see `.gitattributes` at the repo root). Git for Windows already includes Git LFS;
run `git lfs install` once on a new computer.

## Credits

Log every asset you didn't make yourself in `CREDITS.md`: where it came from and its license.
You'll need that list when the game ships.
