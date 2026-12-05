# The Crossing: Western Landing prototype

This is the first playable test territory for the shared continent described in
[AGENTS.md](../AGENTS.md). **Western Landing** is a temporary label, not final lore.
See [the shared-continent plan](shared-continent-and-settlements.md) for the latest design.
It is a standalone greybox scene, so there are no changes to Valoria, Thalindor,
the character flow, saves, faction ownership, or the existing economy.

## Play it

1. Open the project in Godot 4.7.2.
2. Open `scenes/frontier/west_coast.tscn` and press **F6** (Run Current Scene).
3. You wake in a cove with the wreck, but no map pin, distance counter, or road
   sign. Follow red sailcloth to the gap in the bluff, then look for a stone cairn,
   a cold campfire, and bootprints toward the settlement. Press **F** near the
   sailcloth, cairn, or camp for an optional hint; inspecting clues is never a
   requirement. The settlement gets a name and objective only when discovered.
4. Optional: at the old campsite, take the worn uphill switchback to an abandoned
   lean-to. Search its cache with **F**. Loot is shown in the prototype's expedition
   pack and lasts for this session only. Return down the same trail if you want
   to continue to town.
5. Speak to the watch with **F**. Walk into Town Hall and press **F** near the
   steward to begin **A Light for the Lost**. After that, the waystone and fort are
   on a marked trail. **R** recalls to the waystone after attunement. **WASD** moves and dragging
   orbits the camera.
6. Optional: gather green wood, rough stone, and bog iron ore with **F**. Find
   the forge awning just off the square and press **F** to open its recipe list.
   The Iron Shortblade uses 1 wood and 2 ore; the Stone Hatchet uses 1 wood and
   2 stone. Close the forge with **Esc**. These crafted items are put in the
   session pack; equipping, tool bonuses, combat, and saves are a later pass.

The prototype covers roughly 300 meters of coast and inland terrain. Terrain and landmarks stream in
48-meter chunks around the player. Chunk height, lighting normals, and road color
derive from shared world coordinates rather than from separate per-chunk seeds.
The cove opens into a pine pass flanked by two ridges. Existing Godot pine,
rock, and grass assets dress the approach. Chunk-local placement seeds keep
the foliage stable after streaming out and back; the walkable corridor and
clue clearings stay open. Trunks have colliders, while shrubs are decorative.
The prototype's visible quest progress and checkpoint are session-only.

```sh
godot --headless --path . --fixed-fps 60 -s res://tests/west_coast_smoke.gd
```

## Next decisions

- Confirm what level a hero should be when they land. The existing Valoria story
  ends around level 5, while the handoff suggests roughly 10–25 for the coasts.
  Then hook the home-base finale into the Crossing and add the return ferry.
- Confirm whether unclaimed towns start with an in-game gold purchase, another
  kind of claim, or a different rule. The handoff describes guild wars over
  already-held towns. No guild ownership, purchase, tax, or war mechanic is live.
- Replace the greybox pieces, add the first real quest chain, and test the
  route before expanding to a second territory.


## Settlement pass

The square keeps the working forge and gives the market a clearer edge. Town Hall
is a walk-in space in the same scene, with an open doorway, steward, noticeboard
and council table. A town manifest in `data/frontier/settlement.json` sets the
hall location, story text and four reserved housing plots. The town now has the walk-in Wayfarer's Rest, a market stall with a local
vendor, an enterable Trading Post and storage counter, four walk-in homes, and
an outdoor tannery. Trading Post listings are read-only examples, and the four
homes cannot be rented yet. No guild ownership or live auction system is connected.


### District service loop (F to interact)

- The **ridge cache** adds rawhide and a few coins to the expedition pack.
- At the **tannery**, refine one rawhide into one rough leather. A **Trail
  Buckler** recipe at the forge uses leather and wood.
- At the **market** stall, buy one ration for two coins or sell one rough
  stone for one coin. This is a local NPC/vendor exchange, not player trade.
- The **Trading Post** has an example listings screen. Its adjacent **storage**
  counter deposits and withdraws this session's gathering/crafting materials.
- At the **Wayfarer's Rest**, bind an inn recall point. **R** returns there
  until a waystone has been attuned; the waystone then takes priority.
- Cross the lane and use the open doorways to inspect **four homes** with shared
  floor plans. Interiors are in the same scene. No keys, rent, or ownership.

The pack, market, storage, and recall state last only as long as the prototype
scene. They're separate from Hero saves. All geometry, station positions and
service rules remain testable without continuing the story quest.


### Walled town and streets

Western Landing occupies an 85 × 65 m graded shelf, enclosed by a
collidable timber palisade with corner lookouts and an open roofed west gate.
The beach approach and optional ridge trail stay outside the walls. The east
gate still leads toward the waystone and fort.

- **Market Street:** Wayfarer's Rest just inside the west gate, then Trading
  Post and storage, market stalls and the watch, with Town Hall visible ahead.
- **Crafting Yard:** A short side street off the market puts the forge and
  tannery next to each other.
- **Hearth Lane:** Four staggered walk-in homes around the village green,
  with a well, gardens and a loop back past the hall.

Gate widths, street centerlines, and house positions/facings are in
`data/frontier/settlement.json`. `coast_enclosure.gd` builds walls by terrain
chunk and samples the same ground used by player collision for the roads.
Ownership, rental, auction and siege rules are unchanged. Run the smoke test
above to walk both gates, the housing loop, the ridge trail and existing
services. Capture the layout with `-- --coast-view=overview --coast-shot=/tmp/town.png`,
or use `market-street`, `home-row` or `tannery` for street-level views.


### Lantern Bridge and town art pass

The west approach crosses a flowing, rock- and reed-lined brook on a lantern
bridge aligned with the main gate. The bridge has a solid deck and rails, with
ramps down to both banks of the road. The river grade and its animated surface
share the same profile in `coast_river.gd`. The bridge is outside the arrival
trigger and leaves the optional mountain trail intact.

`coast_set_dressing.gd` places the existing painted Valoria shopfronts, storage
and vendor props, banners, gardenside props, and background townsfolk by chunk.
The market, working forge, inn, storage, and four homes retain their tested
interaction points; decorative facades are not new shops or rentals. Capture
`--coast-view=riverside` or `--coast-view=bridge` to see the approach.
