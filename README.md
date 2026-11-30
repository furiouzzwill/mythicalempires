# Mythical Empires

An online fantasy RPG in the Mythic Realms. Pick a side (the Good Realms or the Dark Realms),
one of ten races and a class, level up around your race's home city, then meet everyone on
your side and fight the other.

This repo is a **Godot 4.7** project. Built so far: the character creator.

## Open it

1. Install Godot 4.7.2 (standard version, not .NET) from https://godotengine.org/download.
2. Clone this repo, then open Godot, choose **Import**, and pick `project.godot` here.
3. Press **F5** (Run Project).

The character creator shows the real 3D model for a race when there's one in
`assets/characters/`, the concept art when there's a portrait in `assets/ui/portraits/`,
and a simple stand-in body otherwise. Saved characters go to Godot's user folder as
`characters.json`.

## What's where

```
project.godot          Godot project settings (main scene, window, the GameData autoload)
data/game_data.json    all game content: sides, races, classes, abilities, monsters, zones, loot
scenes/                Godot scenes (character_creator.tscn is the first screen)
scripts/               GDScript: game_data.gd (loads the JSON), character_creator.gd,
                       characters/ (preview and stand-in body), ui/ui_kit.gd (shared look)
shaders/               menu backdrop blur
assets/                concept art, models, icons, fonts, sounds (see assets/README.md)
tools/                 Python helpers that turn concept art into portraits and icons
web/                   the earlier browser version (Three.js + Supabase), kept for reference
```

Content lives in `data/game_data.json`: add a race or class there and it appears in the
character creator. Run a screenshot of a given setup from the command line with
`godot --path . -- --race=grimgrove --sex=female --cls=mage --shot=creator.png`.

## Branches

- `main`: the project's home: the Godot game, its assets, and the browser version in `web/`.
- `gh-pages`: the live browser version that GitHub Pages serves at
  https://furiouzzwill.github.io/mythicalempires/ (multiplayer on Supabase Realtime).
  Keep big assets off it.
