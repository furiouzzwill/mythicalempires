extends Node
## All of the game's content (sides, races, classes, abilities, monsters, zones and loot),
## loaded once from data/game_data.json. Available everywhere as the GameData autoload.
##
## The JSON is the single source of truth for content; tuning code reads from here
## instead of hard-coding numbers.

const DATA_PATH := "res://data/game_data.json"

var sides: Dictionary = {}
var races: Dictionary = {}
var classes: Dictionary = {}
var abilities: Dictionary = {}
var monsters: Dictionary = {}
var spawns: Array = []
var zones: Array = []
var rarity: Array = []
var items: Dictionary = {}
var start_zones: Dictionary = {}


func _init() -> void:
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("GameData: can't open %s" % DATA_PATH)
		return
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		push_error("GameData: %s is not valid JSON" % DATA_PATH)
		return
	sides = data.get("sides", {})
	races = data.get("races", {})
	classes = data.get("classes", {})
	abilities = data.get("abilities", {})
	monsters = data.get("monsters", {})
	spawns = data.get("spawns", [])
	zones = data.get("zones", [])
	rarity = data.get("rarity", [])
	items = data.get("items", {})
	start_zones = data.get("start_zones", {})


## A class as a race plays it: the class itself, with whatever the race changes laid over it
## (races.<race>.classes.<class> in game_data.json: dwarves have their own abilities, the
## Crossbowman and the Runesmith their own name, weapon and loot). Health, power, armour and
## the resource stay the class's.
func class_for(race_id: String, cls_id: String) -> Dictionary:
	var key := race_id + "/" + cls_id
	if _kits.has(key):
		return _kits[key]
	var out: Dictionary = classes.get(cls_id, {})
	var own: Dictionary = races.get(race_id, {}).get("classes", {}).get(cls_id, {})
	if not own.is_empty():
		out = out.duplicate()
		for k in own:
			out[k] = own[k]
	_kits[key] = out
	return out


var _kits := {}


## Race ids for one side, in the order they appear in the data: the playable ones (marked
## "launch" in game_data.json, three a side for now), or every race with all = true.
func race_ids_for_side(side: String, all: bool = false) -> Array[String]:
	var out: Array[String] = []
	for id in races:
		if races[id].get("side", "") == side and (all or races[id].get("launch", false)):
			out.append(id)
	return out


## Where a race starts: {"zone", "scene", "data"}. Races whose start zone isn't built yet
## start in Valoria.
func start_for(race_id: String) -> Dictionary:
	var s: Dictionary = races.get(race_id, {}).get("start", {})
	if s.is_empty():
		s = races.get("valoria", {}).get("start", {})
	return s


## The beasts of a start zone, from its zone file: "Frost Wolf", "Crag Ram"...
func start_beasts(race_id: String) -> Array[String]:
	var out: Array[String] = []
	var d = JSON.parse_string(FileAccess.get_file_as_string(start_for(race_id).get("data", "")))
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for id in d.get("monsters", {}):
		var m: Dictionary = d.monsters[id]
		var n: String = m.get("name", monsters.get(m.get("base", ""), {}).get("name", id))
		if not m.get("elite", false) and not m.get("dummy", false) and not out.has(n):
			out.append(n)
	return out


func zone(name: String) -> Dictionary:
	for z in zones:
		if z.get("name", "") == name:
			return z
	return {}


## Monster names that live in a zone, each listed once.
func monsters_in_zone(zone_name: String) -> Array[String]:
	var out: Array[String] = []
	for s in spawns:
		if s.get("zone", "") != zone_name:
			continue
		var m: Dictionary = monsters.get(s.get("type", ""), {})
		var n: String = m.get("name", "")
		if n != "" and not out.has(n):
			out.append(n)
	return out


## Level range text like "1–3" from the data's "1-3".
static func level_range(lv: String) -> String:
	return lv.replace("-", "–")
