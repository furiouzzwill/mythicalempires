extends Node
## What carries over between screens: the character the player made or picked.
## Available everywhere as the GameState autoload.

const MODEL_PATH := "res://assets/characters/%s/%s/%s_%s_v%02d.glb"

## {"name", "side", "race", "sex", "class", "level", "city"}
var character: Dictionary = {}


func current() -> Dictionary:
	if character.is_empty():
		character = {"name": "Aldren", "side": "good", "race": "valoria", "sex": "male",
			"class": "warrior", "level": 1, "city": "Valoria"}
	return character


## The newest rigged model for a race and sex, or null if it doesn't have one yet.
func model_scene(race_id: String, sex: String) -> PackedScene:
	var race: Dictionary = GameData.races.get(race_id, {})
	var slug: String = race.get("slug", "")
	var side: String = race.get("side", "good")
	for v in range(9, 0, -1):
		var path := MODEL_PATH % [side, slug, slug, sex, v]
		if ResourceLoader.exists(path):
			return load(path)
	return null


## A body for the character: the real model when there is one, otherwise the stand-in.
func build_body(c: Dictionary) -> Node3D:
	var scene := model_scene(c.get("race", ""), c.get("sex", "male"))
	if scene:
		return scene.instantiate()
	return PlaceholderHumanoid.build(GameData.races.get(c.get("race", ""), {}), c.get("class", "warrior"))
