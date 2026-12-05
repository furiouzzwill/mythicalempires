# The Crossing: Western Landing prototype

This is the first playable test territory for the shared continent described in
[AGENTS.md](../AGENTS.md). **Western Landing** is a temporary label, not final lore.
It is a standalone greybox scene, so there are no changes to Valoria, Thalindor,
the character flow, saves, faction ownership, or the existing economy.

## Play it

1. Open the project in Godot 4.7.2.
2. Open `scenes/frontier/west_coast.tscn` and press **F6** (Run Current Scene).
3. From the wreck, follow the marked road to the settlement watch. Press **F**
   by the watch, then at the waystone and at the fort banner. **R** recalls to
   the waystone after attunement. Use **WASD** to move and drag to orbit the camera.

The route is about 300 meters of marked trail. Terrain and landmarks stream in
48-meter chunks around the player. Chunk height, lighting normals, and road color
derive from shared world coordinates rather than from separate per-chunk seeds.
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
