# Working on Mythical Empires

Notes for any AI agent (ChatGPT, Codex, Claude, Grok) picking up this repo. Read this, then
[README.md](README.md) and [GAMEPLAY.md](GAMEPLAY.md), before changing anything. Will owns the
project and decides; when something here and what Will asks disagree, do what Will asks.

## What it is

An online fantasy RPG in Godot 4.7.2 (GDScript, standard build, not .NET). Two sides (the Good
Realms and the Dark Realms), races with their own start zones, WoW-style questing, fighting and
vendors. `web/` is the old browser version, kept for reference only: don't build there.

## Where things stand (December 2026)

- **Start zones are done enough to move on from.** Valoria (the Valorian home city, its fields
  and the castle) is the most complete. Frostpeak Pass (dwarves) has its war camp, the Gates of
  Thalindor, and King Durin's hall inside the mountain (`scenes/thalindor_hall.tscn`): a
  causeway over chasms to the throne, carved gold pillars from the deep to the roof, and side
  walkways to shut doors (the Deep Forges, the Market Halls) with the shopkeepers waiting by
  them. Greenleaf Hollow, Gloomspire Wastes, Muckroot Thicket and Cinderscar Badlands are
  placeholders built from their zone files.
- **Next: the world beyond the start zones.** Players leave their start zone and meet
  everyone on their side, then fight the other side. That map isn't built yet.
  `data/game_data.json` has a `zones` list from the earlier world layout (the Valoria and
  Gloomspire capitals, The Ember Heart, Noxmarsh Fen, The Shattered Crags): ask Will before
  treating it as the plan.

## The main world: set up like New World

Will wants the main world laid out the way Amazon's New World lays out Aeternum:

- **One continent, no loading screens between regions.** It's split into **territories**,
  each with its own look, monsters and level range: the low-level ones on the outer coasts
  (the race start zones lead into them), getting harder toward the middle, with the hardest
  regions in the heart of the continent.
- **A settlement in each territory**: a town with crafting stations, a trading post,
  storage, an inn to respawn at, a town board of jobs, and vendors. Players move between
  towns over land, with **shrines** for fast travel and an inn to recall to.
- **Territories are owned and fought over.** Each has a **fort**. The two sides (the Good
  Realms and the Dark Realms, where New World has three factions) raise their influence in a
  territory, then go to war over its fort; the winners run its town (taxes, upgrades).
- **Open world between towns:** gathering nodes, monster camps, points of interest, world
  events and dungeons (New World's expeditions), with PvP opt-in in the open world.
- **Not decided yet, ask Will:** whether territories are owned by a whole side or by guilds
  on a side (New World uses guilds, called companies); how big the continent is and how many
  territories; whether the two capitals (Valoria and Gloomspire) are territories of their own
  that can't be attacked; and how the start zones join the continent (by road over the land,
  or by travel). Build the first territory small, test it, and show Will before building the
  next.

## How the world is built

- **Zones are data.** Each start zone is a file in `data/zones/` (land, sky, ground textures,
  outpost, gate, paths, streams, bridges, border, monster camps, NPCs, quests) built by
  `scripts/world/start_zone.gd` and `zone_terrain.gd`, with a scene in `scenes/zones/`. A new
  region should follow the same pattern (a zone file plus a small scene), not be hand-placed.
  Positions are metres from the zone's centre (x east, z south).
- **Moving between places:** `GameState.travel(scene_path, {"pos": ..., "yaw": ...})`, as the
  hall's doors do back to the pass. Saving inside a building stores the spot outside it.
- **People and vendors** are NPCs in the zone file; `"in": "<place_tag>"` puts one inside a
  building scene instead of the open zone. Quests, items, monsters and loot live in the zone
  files and `data/game_data.json`.
- GAMEPLAY.md's sections "Start zones for the other races" and "How it's wired in" explain
  the rest; keep them up to date when you change how something works.

## Rules

- **Run the three test suites before every push**, headless:
  `godot --headless --path . -s res://tests/start_zones_test.gd` (and `gameplay_test.gd`,
  `smoke_test.gd`). All must end `RESULT: PASS`. When you add a zone, add checks for it in
  `tests/start_zones_test.gd` (floor underfoot, the way in and out, its people standing).
  Under a virtual display (xvfb) the gameplay suite runs slowly enough to fail on timing; use
  `--headless`.
- **Commit and push finished work to `main`** with a plain-English message saying what changed
  in the game. Don't leave work only on a branch unless Will asks. (`hall-plaza` is a kept
  branch: a plaza layout for the dwarves' hall from Will's map, saved for another part of the
  city.)
- **Every new asset gets a row in `assets/CREDITS.md`** (what made it, who, the terms, the
  date). Meshy downloads: shrink textures with `tools/shrink_glb.py`, and cut heavy models
  (over about 100k triangles) with `tools/decimate_glb.gd` before committing.
- **Will's look rules:** dwarves stand about 1.3-1.45 m tall and their tables and counters are
  at their height; no knotwork on pillars or walls; cavern rock on cave walls; no Valorian
  barrels or boxes in dwarven forges. Concept art Will makes goes in `assets/concept/`; match
  it when building from it.
- **Check your work by looking at it.** Scenes take `-- --view=<name> --shot=<png>` (and
  `--nohud --hideplayer`) to render a view; render and look before saying something is done.
- Update README.md / GAMEPLAY.md in the same commit as the change they describe.
