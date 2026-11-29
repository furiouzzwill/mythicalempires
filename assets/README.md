# Mythical Empires: source assets

Every 3D model, texture, sound and piece of concept art for Mythical Empires starts here.
The Unreal 5.8 project imports from this folder. Keep Unreal's own `.uasset` and `.umap`
files in the Unreal project, not here.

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
    buildings/          houses, towers, walls, gates, market stalls
    props/              barrels, crates, carts, signs, lanterns, banners
    nature/             trees, rocks, bushes, grass, cliffs
  textures/             tiling ground, stone, wood and metal materials
  vfx/                  spell and hit textures, flipbooks, glows
  ui/                   ability icons, item icons, portraits, frames
  audio/                sound effects and music
```

## File names

Lowercase words joined with dashes, then a variant and a version number:

```
grey-wolf_base_v01.fbx
high-elf_male_v02.fbx
valoria_tower_v01.fbx
fireball_impact_v01.png
```

When a model comes from a concept image, give the image the same name and put it in
`concept/`, so you can always find what a model was made from.

## Formats

| What | Format |
|------|--------|
| Models for Unreal (static or rigged) | `.fbx` |
| Models for the browser version | `.glb` |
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

4. Download as `.fbx` for Unreal and drop it in the matching folder.

## Big files

Models, textures, audio and video in this folder are stored with Git LFS
(see `.gitattributes` at the repo root), which keeps the repo fast to clone.
Git for Windows already includes Git LFS; run `git lfs install` once on a new computer.
Concept art in `concept/` is the exception: those images are small, so they stay in normal Git.

## Credits

Log every asset you didn't make yourself in `CREDITS.md`: where it came from and its license.
You'll need that list when the game ships.
