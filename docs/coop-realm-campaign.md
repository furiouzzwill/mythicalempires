# Mythical Empires | Co-op realm campaign

## What the game is now

A fantasy action RPG for one player or a private party of up to four. Keep the
large world and realm identities, but tell the story through focused adventures
instead of asking players to live on an MMO server. Use the [Wyldheart
reference](https://wyldheartgame.com/) for a group-friendly campaign structure,
not its world, assets, or rules.

- **The realms are destinations.** Everyone starts on Valoria's South Road.
  Elarion, Thalindor, and the Shattered Wastes become places the party visits
  with their own stories, inhabitants, landmarks, and enemies. The atlas is
  the map between them; the places players enter are real walkable 3D areas.
  A separate race start or one continuously streamed continent is not required.
- **Keep the town work.** Western Landing is the first settlement hub to build
  around: local quests, crafting, a tavern, and reasons to come back. Keep the
  Meshy town's layout and improve assets in place. The stand-alone fortress
  material review is not the playable town, and this commit changes neither.
- **Keep the creator and weapon-led kits.** Guard and Scout set initial supplies
  only. No permanent class, different spawn, or exclusive campaign track.
- **One party, one adventure.** Target a 15–25 minute first quest, with clear
  checkpoints to rejoin at. The host owns the campaign state. Guests should
  retain their own character progress and earn rewards without resetting or
  bypassing the host's story.
- **No MMO dependency.** No always-online shard, compulsory guild ownership,
  server-wide auction house, territory wars, or PvP requirement. Local town
  upgrades and crafting still fit; build those around the party's adventure.

## First playtest (in this branch)

1. Launch the root project in Godot and press **F5**. Make or select a character,
   then choose **Open Adventure Atlas**. Browse the realm markers and Western
   Landing. Only the Valoria opening is playable today; the others are previews,
   not finished terrain.
2. **Play Solo** opens the original playable South Road sequence and continues
   your solo save if you have one.
3. **Party Preview** opens an isolated LAN test. One player chooses **Host
   Party**. Friends on the same LAN enter the host's local IP and choose
   **Join Party** (UDP 24680). For two instances on one computer use
   `127.0.0.1`. Meet at the gold road marker to complete the shared rendezvous.
   The host can continue when a guest leaves. The party preview does not use
   or write the solo progress file.

The LAN test synchronizes party membership, appearance, movement, and one
checkpoint. It does not yet include Internet matchmaking, NAT traversal,
shared enemy combat, shared loot, or campaign saves. The preview replicates
cosmetic movement from clients; use host-owned simulation before networking
combat or durable rewards.

## Next playable adventure: The Missing Caravan

Start on the South Road and reach Western Landing in one session. Read missing
caravan signs along the road, search a roadside camp, fight a small encounter,
and bring the salvage back to the settlement forge. The first shared system
to build is one host-owned encounter: any peer can help, a late joiner sees
the same enemy and objective, and rewards are granted once. Then connect one
new realm adventure instead of building four empty zones.

## LAN smoke test

Run both commands from the project root in separate terminals. For development
on one computer, the smoke host binds loopback only.

```sh
godot --headless --path . -s res://tests/road_party_smoke.gd -- --party-test=host
godot --headless --path . -s res://tests/road_party_smoke.gd -- --party-test=guest
```
