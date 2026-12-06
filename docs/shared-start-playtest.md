# Mythical Empires: Shared Start Playtest

The direction has shifted from MMO to [a private co-op realm campaign](coop-realm-campaign.md).
The creator, kits, and isolated saves described below still apply. The MMO milestones
are archived context, not the current scope.

## Original shared-start plan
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

Open the branch's root `project.godot` and press **F5**. In **Appearance**,
choose a body, face proportion preset, skin tone, hair color, optional cheek
scar, and outfit dye. Face categories automatically open close-up mode; drag
the live model to turn it, or use the buttons below it. **Identity** is for
names, existing characters, and a one-time starting kit. Both kits enter the same campaign atlas and share the
Valoria South Road opening:

- **Guard:** worn sword equipped, hatchet and bread in the pack.
- **Scout:** worn bow equipped, spare sword and a healing potion in the pack.

Press **B** and select a weapon from your bag outside combat to equip it. The
bow uses archery animations and abilities; the sword and hatchet use melee
abilities. Your appearance, quest progress and chosen origin are unchanged by
a weapon swap. Both kits can buy a practice bow from Bram in Valoria (temporary
playtest stock, not a Western Landing shop). Continuing an existing character
restores their saved gear rather than granting their kit again. Shield/knife
kits, weapon mastery XP and trade-skill bonuses are not part of this build.

Saves stay in the **Mythical Empires - Shared Start Playtest** Godot user-data
folder. Earlier playtest saves without the new fields get the original look.
Face proportions use the existing head joint, and skin, hair and the cheek
mark use UV coverage maps fitted to the two human warrior meshes so the look
carries into the world. Rebuild maps after replacing a mesh with
`python tools/bake_valorian_look_masks.py` (NumPy, Pillow and SciPy).

Swappable hairstyles, facial hair and eye colors are not included yet. Their
geometry and color are part of the base Meshy models. The old creator scene,
main project branch and Meshy settlement are unaffected by this change.

Fresh-data smoke test on Linux:
```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --fixed-fps 60 -s res://tests/shared_start_creator_smoke.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --path . --fixed-fps 60 -s res://tests/shared_start_kits_smoke.gd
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
