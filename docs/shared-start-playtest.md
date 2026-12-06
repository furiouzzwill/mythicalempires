# Mythical Empires: Shared Start Playtest

## Direction
Build a New World-inspired action MMO with original Mythical Empires lore, art,
and maps. This branch tests whether one shared start and a player economy are
more compelling than separate race campaigns. It is not a rewrite of the old
game, and it does not change main.

- **One playable people at first:** Valorian humans, with character
  customization. Keep the elves, dwarves, other realms, and their existing
  content. Do not delete races, class data, or saved characters.
- **One start:** Valoria's South Road, outside the capital. Use signs and
  landmarks to guide exploration toward Western Landing. No shipwreck or
  race-specific tutorial in this playtest. Keep Valoria as a story hub, not
  a purchasable settlement.
- **Weapons over permanent classes:** Start with sword and shield. Light and
  heavy attacks, stamina-limited dodge and block, and a readable enemy windup.
  Test one boar encounter before adding another weapon or mastery system.
- **A reason to return to town:** Harvest wood and ore on the way to an encounter.
  Use a self-service forge to make and equip an upgrade. Trade surplus materials
  at a player-run trading post rather than relying on an NPC vendor.

## Open the first creator build

Open the branch's root `project.godot` and press **F5**. Choose a human body
type, preview a cloth dye, and name your adventurer. Drag the live model, use
**Turn**, or switch to **Face view**. A name is not a class choice: the current
gameplay uses the legacy warrior internally, with a Worn Sword as the starting
item. Enter Valoria starts the character on the South Road. The old creator
can still be opened directly via `scenes/character_creator.tscn`.

Saves on this branch are scoped to the **Mythical Empires - Shared Start
Playtest** Godot user-data folder. Returning characters can be selected from
the creator. The cloth dye carries into gameplay; the original textures and
rigs are unchanged. Standalone face, hair, beard and scar options are not in
this build. The fused character meshes still need independent appearance
parts for those controls. Shield combat and the route to Western Landing
remain future work; the creator does not modify the Meshy settlement.

Fresh-data smoke test on Linux:
```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --fixed-fps 60 -s res://tests/shared_start_creator_smoke.gd
```

## Build sequence

1. **Shared spawn.** Add a separate playtest entry point, human-only character
   creation for that entry point, and a safe South Road spawn. Reuse our existing
   character looks. Give the playtest its own saves so the old experience can
   still run without changing existing characters.
2. **One playable loop.** Connect the route to Western Landing, place two useful
   resource types, wire one boar fight, and make the forged weapon equipable.
   Use existing gathering and recipe logic where practical. The [coast
   prototype](west-coast-prototype.md) has gathering and recipes already, but its
   shipwreck opening and session-only inventory are not the target.
3. **First multiplayer check.** Two players join the same settlement. One
   lists gathered ore; the other buys it and crafts a weapon. Both reconnect
   and verify the trade, gold, gear, and inventory persisted. Check that a
   simultaneous purchase cannot sell the same listing twice.

## Playtest gates

- A new player can find the settlement without a forced breadcrumb quest.
- The boar can be beaten by reading and reacting to its attack, not by
  passively auto-attacking.
- A player can gather, craft, equip, and feel the upgrade on a second run.
- Two players can complete the trade and reconnect without losing or
  duplicating an item.

Defer new playable races, more settlements, rentals, guild claims, taxes,
and territory wars until the core loop works. When we get to housing and
ownership, keep crafting and trade open to non-guild players and protect
renters when a town changes hands.

References: [New World combat design](https://www.amazongamestudios.com/en-au/news/articles/aeternum-interview)
and [crafting and player economy footage](https://www.youtube.com/watch?v=F1CfLPEPzKE).
