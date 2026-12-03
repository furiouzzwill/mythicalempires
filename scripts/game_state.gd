extends Node
## What carries over between screens: the character the player made or picked.
## Available everywhere as the GameState autoload.

const MODEL_PATH := "res://assets/characters/%s/%s/%s_%s_v%02d.glb"
## A class's own outfit for a race: valorian_male_mage_v01.glb next to valorian_male_v01.glb.
const CLASS_MODEL_PATH := "res://assets/characters/%s/%s/%s_%s_%s_v%02d.glb"

## {"name", "side", "race", "sex", "class", "level", "city"}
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


## The newest rigged model for a race, sex and class: the class's own outfit if the race has
## one, otherwise the race's model (null if it doesn't have one yet).
func model_scene(race_id: String, sex: String, cls_id: String = "") -> PackedScene:
	var race: Dictionary = GameData.races.get(race_id, {})
	var slug: String = race.get("slug", "")
	var side: String = race.get("side", "good")
	if cls_id != "":
		for v in range(9, 0, -1):
			var path := CLASS_MODEL_PATH % [side, slug, slug, sex, cls_id, v]
			if ResourceLoader.exists(path):
				return load(path)
	for v in range(9, 0, -1):
		var path := MODEL_PATH % [side, slug, slug, sex, v]
		if ResourceLoader.exists(path):
			return load(path)
	return null


## A body for the character: the real model when there is one, otherwise the stand-in.
func build_body(c: Dictionary) -> Node3D:
	var scene := model_scene(c.get("race", ""), c.get("sex", "male"), c.get("class", ""))
	if scene:
		return scene.instantiate()
	return PlaceholderHumanoid.build(GameData.races.get(c.get("race", ""), {}), c.get("class", "warrior"))
