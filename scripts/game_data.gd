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
## Combat and progression numbers (gcd, crit, monster hp curve, xp curve, drop chance...).
var tuning: Dictionary = {}
## Which clips of the rigged models combat plays: stance clips, moves, and each class's moves.
var animations: Dictionary = {}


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
	tuning = data.get("tuning", {})
	animations = data.get("animations", {})


## A tuning number from the data, e.g. tune("gcd").
func tune(key: String) -> float:
	if not tuning.has(key):
		push_warning("GameData: no tuning value '%s'" % key)
		return 0.0
	return float(tuning[key])


## Experience needed to go from level L to L + 1.
func xp_needed(level: int) -> int:
	return int(round(tune("xp_base") * pow(level, tune("xp_exp"))))


## Race ids for one side, in the order they appear in the data.
func race_ids_for_side(side: String) -> Array[String]:
	var out: Array[String] = []
	for id in races:
		if races[id].get("side", "") == side:
			out.append(id)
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
