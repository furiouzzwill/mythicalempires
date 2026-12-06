extends Node
## What carries over between screens: the character the player made or picked.
## Available everywhere as the GameState autoload.

const PLAYTEST_WEAPON_MOVES := preload("res://scripts/playtest/weapon_moves.gd")
const VALORIAN_APPEARANCE := preload("res://scripts/playtest/valorian_appearance.gd")
const MODEL_PATH := "res://assets/characters/%s/%s/%s_%s_v%02d.glb"
## A class's own model for a race: valorian_male_mage_v01.glb next to valorian_male_v01.glb.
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
	var race: Dictionary = GameData.races.get(c.get("race", ""), {})
	var sex: String = c.get("sex", "male")
	var scene := model_scene(c.get("race", ""), sex, c.get("class", ""))
	if scene:
		var body: Node3D = scene.instantiate()
		fit_body(body, race, sex, scene.resource_path)
		if c.get("race") == "valoria" and c.has("playtest_palette"):
			VALORIAN_APPEARANCE.apply(body, str(c.playtest_palette), sex, c.get("playtest_look", {}))
			PLAYTEST_WEAPON_MOVES.install(body, sex)
		return body
	return PlaceholderHumanoid.build(race, c.get("class", "warrior"))


## Sizes a race's model and gives it the moves it borrows. A race with "model_height" (the
## dwarves: {"male": 1.42, "female": 1.34}) has its model brought down to that height, its
## armature scaled rather than its root, so the hero animator's stride (from the hips) shrinks
## with it and the feet don't slide. A <model>_moves.res beside the model (clips worked onto
## its skeleton from other rigs by tools/borrow_clip.gd: the dwarves borrow the Valorian
## warrior's, mage's and ranger's moves) adds any clip the model doesn't have of its own.
static func fit_body(body: Node3D, race: Dictionary, sex: String, path: String) -> void:
	var heights = race.get("model_height", {})
	if heights is Dictionary and heights.has(sex):
		var size := KitBuilding.model_aabb(body).size.y
		if size > 0.1:
			var k := float(heights[sex]) / size
			for child in body.get_children():
				if child is Node3D:
					(child as Node3D).scale *= k
					(child as Node3D).position *= k
	var moves := path.get_basename() + "_moves.res"
	if ResourceLoader.exists(moves):
		var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var lib := anim.get_animation_library("") if anim else null
		var extra = load(moves)
		if lib and extra is AnimationLibrary:
			for n in (extra as AnimationLibrary).get_animation_list():
				if not lib.has_animation(n):
					lib.add_animation(n, (extra as AnimationLibrary).get_animation(n))
