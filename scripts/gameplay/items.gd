class_name Items
extends RefCounted
## Items in bags and on the hero. Two kinds:
##   stacks  {"id": "wolf_pelt", "count": 3}   quest items, food and potions from valorian_fields.json
##   gear    {"slot": "weapon", "rar": 1, "ilvl": 2, "name": "Worn Sword of the Hawk", "dmg": ..}
## Gear follows the browser version's item rules: material from the item level (Worn, Oak,
## Iron...), base from the class (Sword, Robe, Charm...), stats scaled by rarity, and a suffix
## (of the Bear / Hawk / Owl) on anything better than common.

const SLOTS := ["weapon", "armor", "trinket"]
const SLOT_NAMES := {"weapon": "Weapon", "armor": "Armor", "trinket": "Trinket"}


static func is_gear(it) -> bool:
	return it is Dictionary and it.has("slot")


## Makes a piece of gear. rar is an index into the rarity list (0 common, 1 uncommon, 2 rare,
## 3 epic). suffix is "hp", "crit" or "regen"; empty picks one at random when one is due.
static func make_gear(cls: String, slot: String, ilvl: int, rar: int, suffix: String = "", name: String = "", base_index: int = 0, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var rarity: Array = GameData.rarity
	rar = clampi(rar, 0, rarity.size() - 1)
	var mult := float(rarity[rar].get("mult", 1.0))
	var mat := "Worn"
	for pair in GameData.items.get("materials", []):
		if ilvl >= int(pair[0]):
			mat = pair[1]
	# a race can name its own weapons (a dwarf Crossbowman finds crossbows)
	var own: Dictionary = GameData.class_for(Hero.race, cls).get("bases", {})
	var bases: Array = own.get(slot, GameData.items.get("bases", {}).get(cls, {}).get(slot, ["Gear"]))
	var base: String = bases[clampi(base_index if base_index >= 0 else rng.randi() % bases.size(), 0, bases.size() - 1)]
	var it := {"slot": slot, "rar": rar, "ilvl": ilvl}
	if slot == "weapon":
		it["dmg"] = snappedf((2.0 + 1.7 * ilvl) * mult, 0.1)
	elif slot == "armor":
		it["armor"] = roundi((3.0 + 2.3 * ilvl) * mult)
		it["hp"] = roundi(ilvl * 4.0 * mult)
	var add_suffix := ""
	if slot == "trinket" or rar >= 1:
		var pick: String = suffix if suffix != "" else ["hp", "crit", "regen"][rng.randi() % 3]
		var trink := slot == "trinket"
		match pick:
			"hp":
				it["hp"] = int(it.get("hp", 0)) + roundi((6.0 + ilvl * 5.0) * mult * (1.4 if trink else 0.6))
			"crit":
				it["crit"] = snappedf((0.006 + ilvl * 0.002) * mult * (1.6 if trink else 0.8), 0.001)
			"regen":
				it["regen"] = snappedf((0.05 + ilvl * 0.012) * mult * (1.5 if trink else 0.7), 0.01)
		if rar >= 1:
			add_suffix = " " + str(GameData.items.get("suffixes", {}).get(pick, ""))
	it["name"] = name if name != "" else "%s %s%s" % [mat, base, add_suffix]
	return it


## Gear from a reward spec in the quest data: {"slot", "rarity", "ilvl", "suffix", "name"}.
static func from_spec(cls: String, spec: Dictionary) -> Dictionary:
	return make_gear(cls, spec.get("slot", "trinket"), int(spec.get("ilvl", 1)), int(spec.get("rarity", 0)), spec.get("suffix", ""), spec.get("name", ""), int(spec.get("base", 0)))


static func name_of(it: Dictionary) -> String:
	if is_gear(it):
		return it.get("name", "Gear")
	return FieldsData.item(it.get("id", "")).get("name", it.get("id", "?"))


static func color_of(it: Dictionary) -> Color:
	if is_gear(it):
		return Color(str(GameData.rarity[clampi(int(it.get("rar", 0)), 0, GameData.rarity.size() - 1)].get("color", "#ffffff")))
	var def := FieldsData.item(it.get("id", ""))
	if def.get("kind", "") == "quest":
		return Color("#f6dc9a")
	return Color("#e8e8e8")


## The little colour on a bag square: steel for weapons, leather for armor, gold for
## trinkets (the square's frame shows the rarity), or the item's own colour.
static func swatch_of(it: Dictionary) -> Color:
	if is_gear(it):
		return {"weapon": Color("#9aa0a8"), "armor": Color("#8a6a4a"), "trinket": Color("#c9a24a")}.get(it.slot, Color.GRAY)
	return Color(str(FieldsData.item(it.get("id", "")).get("color", "#a8987f")))


## A short label for a bag square, e.g. "Pelt" or "Sword".
static func short_of(it: Dictionary) -> String:
	var n := name_of(it)
	if is_gear(it):
		var words := n.split(" ")
		return words[1] if words.size() > 1 else n
	var parts := n.split(" ")
	return parts[parts.size() - 1]


## Lines for a tooltip.
static func describe(it: Dictionary) -> String:
	var lines: Array[String] = [name_of(it)]
	if is_gear(it):
		var r: Dictionary = GameData.rarity[clampi(int(it.get("rar", 0)), 0, GameData.rarity.size() - 1)]
		lines.append("%s %s · item level %d" % [r.get("name", ""), SLOT_NAMES.get(it.slot, it.slot), int(it.get("ilvl", 1))])
		if it.has("dmg"):
			lines.append("+%s weapon damage" % str(it.dmg))
		if it.has("armor"):
			lines.append("%d armor" % int(it.armor))
		if it.has("hp"):
			lines.append("+%d health" % int(it.hp))
		if it.has("crit"):
			lines.append("+%.1f%% critical strike" % (float(it.crit) * 100.0))
		if it.has("regen"):
			lines.append("+%d%% health regeneration" % roundi(float(it.regen) * 100.0))
	else:
		var def := FieldsData.item(it.get("id", ""))
		if def.get("kind", "") == "quest":
			lines.append("Quest item")
		if int(it.get("count", 1)) > 1:
			lines.append("%d in your bag" % int(it.count))
		if def.has("text"):
			lines.append(def.text)
	return "\n".join(lines)


## A rough "is this better" number, from the browser version.
static func score(it) -> float:
	if not (it is Dictionary):
		return 0.0
	return float(it.get("dmg", 0)) * 3.0 + float(it.get("armor", 0)) + float(it.get("hp", 0)) * 0.3 + float(it.get("crit", 0)) * 300.0 + float(it.get("regen", 0)) * 80.0


## What a vendor pays for one: gear by level and rarity, goods at a quarter of their price.
## Quest items can't be sold (0).
static func sell_price(it: Dictionary) -> int:
	if is_gear(it):
		return int(it.get("ilvl", 1)) * 8 * (int(it.get("rar", 0)) + 1)
	var def := FieldsData.item(it.get("id", ""))
	if def.get("kind", "") == "quest":
		return 0
	return maxi(1, int(def.get("price", 4)) / 4)


## A vendor's listing, as an item to show: gear made from its spec, or a single stack.
static func from_listing(cls: String, entry: Dictionary) -> Dictionary:
	if entry.has("gear"):
		return from_spec(cls, entry.gear)
	return {"id": entry.get("item", ""), "count": 1}


## Money as "1 silver 20 copper".
static func money(copper: int) -> String:
	var g := copper / 10000
	var s := (copper / 100) % 100
	var c := copper % 100
	var out: Array[String] = []
	if g > 0:
		out.append("%d gold" % g)
	if s > 0:
		out.append("%d silver" % s)
	if c > 0 or out.is_empty():
		out.append("%d copper" % c)
	return " ".join(out)
