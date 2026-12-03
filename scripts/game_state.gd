extends Node
## What carries over between screens: the character the player made or picked.
## Available everywhere as the GameState autoload.

const MODEL_PATH := "res://assets/characters/%s/%s/%s_%s_v%02d.glb"
const SAVE_PATH := "user://characters.json"

## {"name", "side", "race", "sex", "class", "level", "city"}, plus progress once they've
## played: "xp", "gold", "equip" {"weapon", "armor", "trinket"} and "bag" (items, see Loot).
var character: Dictionary = {}
## Where to put the hero in the next scene: {"pos": Vector3, "yaw": float}. Empty = default.
var spawn: Dictionary = {}
## The walkthrough being recorded (--demo=...), kept across scene changes.
var demo := ""

var _fade: ColorRect
var _travelling := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)


## Fade to black, change scene (putting the hero at spawn_at), and fade back in.
func travel(scene_path: String, spawn_at: Dictionary = {}) -> void:
	if _travelling:
		return
	_travelling = true
	spawn = spawn_at
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0, 0.45)
	await t.finished
	get_tree().paused = false
	get_tree().change_scene_to_file(scene_path)
	for i in 3:
		await get_tree().process_frame
	t = create_tween()
	t.tween_property(_fade, "modulate:a", 0.0, 0.7)
	await t.finished
	_travelling = false


func is_travelling() -> bool:
	return _travelling


func current() -> Dictionary:
	if character.is_empty():
		character = {"name": "Aldren", "side": "good", "race": "valoria", "sex": "male",
			"class": "warrior", "level": 1, "city": "Valoria"}
	return character


## Fills in the progress fields a hero needs to fight (xp, gold, starting gear, an empty bag),
## for new heroes and ones saved before combat existed.
func ensure_progress() -> Dictionary:
	var c := current()
	c.level = maxi(1, int(c.get("level", 1)))
	c.xp = int(c.get("xp", 0))
	c.gold = int(c.get("gold", 0))
	if typeof(c.get("bag")) != TYPE_ARRAY:
		c.bag = []
	if typeof(c.get("equip")) != TYPE_DICTIONARY:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(c.get("name", "")))
		c.equip = Loot.starter_gear(str(c.get("class", "warrior")), rng)
	return c


## Writes the hero in play into characters.json (replacing the save with the same name).
func save_character() -> void:
	if character.is_empty():
		return
	var saved: Array = []
	if FileAccess.file_exists(SAVE_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if typeof(data) == TYPE_DICTIONARY and typeof(data.get("characters")) == TYPE_ARRAY:
			saved = data.characters
	var n := str(character.get("name", "")).to_lower()
	saved = saved.filter(func(c): return str(c.get("name", "")).to_lower() != n)
	saved.append(character)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"characters": saved}, "\t"))


## The newest rigged model for a race and sex, or null if it doesn't have one yet.
## The model for a race and sex, dressed for a class when there's one for it
## (valorian_male_mage_v01.glb: the mage in robes), otherwise the race's own.
func model_scene(race_id: String, sex: String, cls: String = "") -> PackedScene:
	var race: Dictionary = GameData.races.get(race_id, {})
	var slug: String = race.get("slug", "")
	var side: String = race.get("side", "good")
	for look in ([sex + "_" + cls] if cls != "" else []) + [sex]:
		for v in range(9, 0, -1):
			var path := MODEL_PATH % [side, slug, slug, look, v]
			if ResourceLoader.exists(path):
				return load(path)
	return null


## A body for the character: the real model when there is one, otherwise the stand-in.
func build_body(c: Dictionary) -> Node3D:
	var scene := model_scene(c.get("race", ""), c.get("sex", "male"), str(c.get("class", "")))
	if scene:
		return scene.instantiate()
	return PlaceholderHumanoid.build(GameData.races.get(c.get("race", ""), {}), c.get("class", "warrior"))
