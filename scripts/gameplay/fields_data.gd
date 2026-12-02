class_name FieldsData
extends RefCounted
## The starting zone's gameplay content from data/valorian_fields.json: people, monsters,
## camps, quest items and quests. Loaded once and shared.
##
## Monsters are built from a base in game_data.json (its health, damage, speed and aggro
## multipliers) with this file's changes on top (name, levels, drops, size...).

const PATH := "res://data/valorian_fields.json"

static var _data: Dictionary = {}
static var _quests: Dictionary = {}
static var _monsters: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if typeof(d) != TYPE_DICTIONARY:
			push_error("FieldsData: %s is not valid JSON" % PATH)
			return {}
		_data = d
		for q in _data.get("quests", []):
			_quests[q.id] = q
	return _data


static func tune(key: String) -> float:
	return float(data().get("tuning", {}).get(key, 0.0))


static func quest(id: String) -> Dictionary:
	data()
	return _quests.get(id, {})


static func quest_ids() -> Array:
	data()
	return _quests.keys()


static func item(id: String) -> Dictionary:
	return data().get("items", {}).get(id, {})


static func npc(id: String) -> Dictionary:
	return data().get("npcs", {}).get(id, {})


static func place(id: String) -> Dictionary:
	return data().get("places", {}).get(id, {})


## A monster's full description: the base kind from game_data.json plus this zone's version.
static func monster(id: String) -> Dictionary:
	if _monsters.has(id):
		return _monsters[id]
	var own: Dictionary = data().get("monsters", {}).get(id, {})
	var m: Dictionary = GameData.monsters.get(own.get("base", id), {}).duplicate(true)
	for k in own:
		m[k] = own[k]
	m["id"] = id
	_monsters[id] = m
	return m


## Experience needed to go from this level to the next.
static func xp_to_next(level: int) -> int:
	var t: Array = data().get("xp_to_next", [])
	if t.is_empty():
		return 1000
	return int(t[clampi(level - 1, 0, t.size() - 1)])
