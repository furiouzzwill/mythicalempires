class_name Loot
extends RefCounted
## Items: what drops, what it's called, how good it is. Ported from the browser build so both
## versions roll the same kinds of gear. Items are plain dictionaries so they save as JSON:
## {"id", "slot", "rar", "ilvl", "name", "base", "mat", "dmg"?, "armor"?, "hp"?, "crit"?, "regen"?}
## (base and mat, e.g. "Mace" and "Worn", pick the model shown in the hand)

const SLOTS := ["weapon", "armor", "trinket"]
const STAT_TEXT := {"dmg": "%s Damage", "armor": "%s Armor", "hp": "+%s Health", "crit": "+%s%% Critical Strike", "regen": "+%s%% Regeneration"}

static var _seq := 0


## A new item for a class, slot and item level, at a rarity index (0 common .. 3 epic).
static func make_item(cls: String, slot: String, ilvl: int, rar: int, rng: RandomNumberGenerator) -> Dictionary:
	var r: Dictionary = GameData.rarity[rar]
	var mult := float(r.get("mult", 1.0))
	var mat_name := "Worn"
	for m in GameData.items.get("materials", []):
		if ilvl >= int(m[0]):
			mat_name = m[1]
	var bases: Array = GameData.items.bases[cls][slot]
	var base: String = bases[rng.randi() % bases.size()]
	_seq += 1
	var it := {"id": "%s%d" % [String.num_int64(int(Time.get_unix_time_from_system() * 1000.0), 36), _seq],
		"slot": slot, "rar": rar, "ilvl": ilvl, "name": "", "base": base, "mat": mat_name}
	var suffix := ""
	if slot == "weapon":
		it.dmg = snappedf((2.0 + 1.7 * ilvl) * mult, 0.1)
	if slot == "armor":
		it.armor = int(round((3.0 + 2.3 * ilvl) * mult))
		it.hp = int(round(ilvl * 4.0 * mult))
	if slot == "trinket" or rar >= 1:
		var pick: String = ["hp", "crit", "regen"][rng.randi() % 3]
		var trinket := slot == "trinket"
		match pick:
			"hp":
				it.hp = int(it.get("hp", 0)) + int(round((6.0 + ilvl * 5.0) * mult * (1.4 if trinket else 0.6)))
			"crit":
				it.crit = snappedf((0.006 + ilvl * 0.002) * mult * (1.6 if trinket else 0.8), 0.001)
			"regen":
				it.regen = snappedf((0.05 + ilvl * 0.012) * mult * (1.5 if trinket else 0.7), 0.01)
		if rar >= 1:
			suffix = " " + str(GameData.items.suffixes[pick])
	it.name = "%s %s%s" % [mat_name, base, suffix]
	return it


## A rarity index for a drop from a monster of this level (epics only from level 5 up).
static func roll_rarity(level: int, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for r in GameData.rarity:
		if level >= int(r.get("minLevel", 0)):
			total += float(r.weight)
	var x := rng.randf() * total
	for i in GameData.rarity.size():
		var r: Dictionary = GameData.rarity[i]
		if level < int(r.get("minLevel", 0)):
			continue
		x -= float(r.weight)
		if x < 0.0:
			return i
	return 0


## One number for "is this better": used to suggest upgrades.
static func score(it) -> float:
	if typeof(it) != TYPE_DICTIONARY or it.is_empty():
		return 0.0
	return float(it.get("dmg", 0)) * 3.0 + float(it.get("armor", 0)) + float(it.get("hp", 0)) * 0.3 \
		+ float(it.get("crit", 0)) * 300.0 + float(it.get("regen", 0)) * 80.0


static func color(it: Dictionary) -> Color:
	var rar := clampi(int(it.get("rar", 0)), 0, GameData.rarity.size() - 1)
	return Color(str(GameData.rarity[rar].color))


static func rarity_name(it: Dictionary) -> String:
	var rar := clampi(int(it.get("rar", 0)), 0, GameData.rarity.size() - 1)
	return str(GameData.rarity[rar].name)


## The item's stats as short lines, e.g. ["7.4 Damage", "+12 Health"].
static func stat_lines(it: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k in ["dmg", "armor", "hp", "crit", "regen"]:
		if not it.has(k):
			continue
		var v: float = float(it[k])
		var shown := str(v) if k == "dmg" else str(int(round(v)))
		if k == "crit" or k == "regen":
			shown = str(snappedf(v * 100.0, 0.1))
		out.append(STAT_TEXT[k] % shown)
	return out


## What a level 1 hero starts wearing.
static func starter_gear(cls: String, rng: RandomNumberGenerator) -> Dictionary:
	return {"weapon": make_item(cls, "weapon", 1, 0, rng), "armor": make_item(cls, "armor", 1, 0, rng), "trinket": {}}
