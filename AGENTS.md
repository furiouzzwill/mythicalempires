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
  `data/game_data.json` has a `zones` list from an earlier world layout with capitals: it is
  not the plan any more (see below).

## The main world: set up like New World

Will wants the main world to work the way Amazon's New World works on Aeternum:

- **Home base first, then the main world.** Every hero starts at their race's home base (the
  start zones: Valoria, Frostpeak Pass and Thalindor, Greenleaf Hollow, Gloomspire Wastes,
  Muckroot Thicket, Cinderscar Badlands), levels up there, and is then taken to the main world.
  The home bases stay separate places; there are no capitals in the main world.
- **One big map with no loading screens.** The main world is one continent split into
  **territories**, each with its own look, monsters and level range: the easier ones round
  the edges where new arrivals come in, getting harder toward the middle.
- **A town in each territory**, with crafting stations, a trading post, storage, an inn to
  respawn at, a town board of jobs and vendors. Players travel between towns over land, with
  **shrines** for fast travel and an inn to recall to.
- **Guilds own towns, as in New World.** A guild belongs to a side (the Good Realms or the Dark
  Realms, where New World has three factions). Players on a side raise their side's influence
  in a territory through PvP missions; when it's full their side can declare war on the guild
  holding it, and the war is fought at the territory's **fort**. The winning guild owns the
  territory and runs its town: it sets the taxes and pays for the town's upgrades.
- **Open world between towns:** gathering nodes, monster camps, points of interest, world
  events and dungeons (New World's expeditions), with PvP opt-in in the open world.
- **Godot can't hold a map that size at once**, so build it to load in pieces as the player
  moves (chunks streamed in and out around them) from the first territory on; it's hard to
  add later.
- **15 territories, as in New World**, laid out like this (Will agreed the plan; names, exact
  levels and sizes are still open, so show him before settling them):
  - **West coast, 3 territories:** where the Good Realms land. Easiest, levels about 10-25.
  - **East coast, 3 territories:** where the Dark Realms land. The same levels.
  - **The middle ring, 6 territories** north and south between the coasts, levels about
    25-45, where both sides meet: the main war zone.
  - **The heart, 3 territories** in the middle, levels about 45-60: the hardest monsters, world
    bosses, the best resources and the endgame dungeons. No towns or forts there (like New
    World's Great Cleave, Shattered Mountain and Edengrove), so 12 towns can be owned.
  Any town with a fort can be fought over by either side, the coasts included.
- **How heroes get there: the Crossing**, a nod to New World's shipwreck. When a hero finishes
  their home base's story (its last quest, at its level cap), its ruler (King Aldric in
  Valoria, King Durin in Thalindor, and so on) sends them to the new land. They sail with
  others of their side; a storm wrecks the ship and they wash up on their side's coast with
  only what they carry, and the first quest there is to reach the nearest town. Good ships
  wreck on the west coast, Dark ships on the east. Once there, a ship at each coast town's
  docks takes them home to their home base and back.
- Build the first coast territory small (its town, a fort, a shrine, the wreck where heroes
  land), test it, and show Will before building the next.
