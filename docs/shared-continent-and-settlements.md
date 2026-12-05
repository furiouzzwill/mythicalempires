# Mythical Empires: wilderness to settlement

Design direction from Will, December 5, 2026. This supersedes the split east/west
arrival in the earlier world notes. Names, distances, prices and district sizes
are provisional.

## The Crossing

Both Realms share the main continent, the Western Landing shipwreck, and the
opening story. Good and Dark still exist as identities. Players do not need to
visit a small onboarding village before the first real town. This does not change
the separate racial home stories.

The first stretch is wooded wilderness. Let players follow clues to town or
scramble up switchbacks and explore. Rock cairns, worn routes and the remains of
old camps give direction without forcing a marker. Add wolves and boars along
the verges, where they can teach combat without making fights mandatory for
players who stay on the route. Camps can hold useful supplies, gathering
materials or a glimpse of local history. The highest reachable spots should offer
a better find or view, not make climbing mandatory. The main story starts when
the player reaches the first full settlement and talks to its watch.

## First full settlement

Make the settlement compact and dense with useful interiors instead of a large
block of façade-only houses. Suggested layout: enter through the forest gate,
see Town Hall at the head of the square, put the tavern across from the market,
and reserve one quieter lane for **four or five rentable houses**. Put the
trading post next to the market, not behind housing or guild access.

| Place | First useful interaction |
| --- | --- |
| Town Hall | Story NPC, settlement status, guild claim and housing ledger |
| Tavern | Innkeeper, a place to rest and talk, side jobs |
| Market | NPC vendors selling supplies and entry equipment |
| Trading Post / Auction House | Player listings and purchases, separate from NPC prices |
| Residential lane | Four or five modest homes with actual doors and usable interiors |

Use a shared shell-and-interior kit: one or two open floor plans, reusable
doors/windows, furnishings and exterior variants. Give players a clear threshold
between public space and a rental unit. Build one complete enterable house
first, then reuse its proven dimensions for the rest. Crafting and storage can
share space with the market until there is reason to expand.

## Progression and control

- Harder wildlife, elites, bosses and higher-tier finds as players travel deeper
  into the continent. Raise the quality of rewards together with the difficulty;
  use regional stories and landmarks to make the route worth taking even after
  players outlevel ordinary drops.
- Guilds purchase unclaimed settlements; players rent houses inside them. Use
  the same provisional purchase price in the first test and tune price, tax and
  upkeep later. The economy uses in-game currency as a design assumption.
- Make taking a held settlement an **opt-in PvP** activity, separate from whether
  a player can shop, quest, or rent. A fight at a fort is one candidate. Decide
  how war eligibility, defenses, and tenant protection work before connecting
  ownership changes to real player holdings.

## Build order

1. Prove one wilderness detour: walk a ridge, reach an abandoned fire and loot
   its cache while the story stays off. Then try the same approach with a small
   wildlife encounter that can be bypassed.
2. Replace the current first-town blockout with the square, Town Hall, tavern and
   trade corner. Build the first story beat and one finished rentable interior.
3. Test one settlement purchase and one rental. Add public market trading and
   opt-in territory conflict in separate passes. Expand to more settlements only
   once the loop is worth repeating.

## First town reference pass

The [official Steam screenshot gallery](https://store.steampowered.com/app/1063730/New_World_Aeternum/) is a visual reference for scale and sightlines: a compact common square with useful workshop and market edges, readable roofs, and nearby stalls. [Amazon Games’ settlement design overview](https://www.newworld.com/en-us/news/articles/making-your-mark-on-aternum-settlements-and-governance) is a reference for town roles. We are using those principles, not copying an Aeternum settlement or importing its assets.

The current branch is a **local prototype**: cliff trail, abandoned camp, a
one-time cache, renewable wood/stone/ore nodes, a forge with two recipes and a
first square blockout. One typed session inventory serves the cache and field
materials. Gather nodes, yields, cooldowns, recipes and station placement live
in `data/frontier/crafting.json`, separate from town geometry for ease of handoff.
The market stalls, trading post, tavern and Town Hall are placeholders. No new
wildlife combat, active economy, equipping, persistent inventory, or PvP is live.
Ore-to-ingot refining, tool tiers, resource quality and synchronized respawns
are future decisions, not requirements for this test.


### First settlement build

The first Town Hall now has an in-world entrance and the Town Steward starts
**A Light for the Lost**. The watch directs arrivals there from the square.
Four furnished, enterable home shells sit south of the main road. The forge,
tannery, local NPC market, inn recall, and local storage can all be tested.
The Trading Post has a clearly labeled non-networked listings preview.
No changes to faction rules or guild ownership; homes are not rentable yet.
No alchemy station was added. See the prototype guide for the local test loop.


### Enclosure and sense of place

The next pass makes the shared settlement read as a small frontier town:
stone-footed timber walls define the perimeter, two open gates connect the
woods to the square and the road east, and cobbled pedestrian lanes connect
the square to the homes. Gardens, lamps, blue-gray roofs, porch overhangs and
flower boxes are local dressing. Keep major services visible from the square
and leave quieter front doors facing the residential lane. Keep the shared
Town Steward story and local service mechanics independent of any future
gate locking or guild-control state.
