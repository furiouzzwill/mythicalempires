class_name FieldsData
extends RefCounted
## The current start zone's gameplay content: people, monsters, camps, quest items and
## quests. Valorians use data/valorian_fields.json; every other race's start zone has its
## own file in data/zones/ (see "start" on each race in game_data.json). Loaded once and shared.
##
## A zone file only needs its own people, monsters and quests: the tuning, the experience
## table and the common items (potions, bread, bags) come from valorian_fields.json unless the
## zone file sets its own.
##
## Monsters are built from a base in game_data.json (its health, damage, speed and aggro
## multipliers) with this file's changes on top (name, levels, drops, size...).

const PATH := "res://data/valorian_fields.json"
## What a zone file gets from valorian_fields.json when it doesn't say otherwise.
const SHARED := ["tuning", "xp_to_next"]

static var _path := PATH
static var _data: Dictionary = {}
static var _quests: Dictionary = {}
static var _monsters: Dictionary = {}


## Switch to another start zone's file (does nothing if it's already the one in use).
static func use(path: String) -> void:
	if path == "" or path == _path:
		return
	_path = path
	_data = {}
	_quests = {}
	_monsters = {}


## The file in use.
static func path() -> String:
	return _path


static func _read(p: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(d) != TYPE_DICTIONARY:
		push_error("FieldsData: %s is not valid JSON" % p)
		return {}
	return d


static func data() -> Dictionary:
	if _data.is_empty():
		_data = _read(_path)
		if _path != PATH and not _data.is_empty():
			var base := _read(PATH)
			for k in SHARED:
				if not _data.has(k):
					_data[k] = base.get(k)
			var items: Dictionary = base.get("items", {}).duplicate(true)
			items.merge(_data.get("items", {}), true)
			_data["items"] = items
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
