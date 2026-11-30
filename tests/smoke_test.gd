extends SceneTree
## Quick end-to-end check: the character creator's choices and save, then Valoria with WASD.
##   godot --headless --path . -s res://tests/smoke_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


func _initialize() -> void:
	await _creator()
	await _world()
	print("RESULT: %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	quit(fails)


func _creator() -> void:
	var data := root.get_node("GameData")
	var save := ProjectSettings.globalize_path("user://characters.json")
	DirAccess.remove_absolute(save)
	var scene: Control = load("res://scenes/character_creator.tscn").instantiate()
	scene.entering_world = false  # stay on the creator so we can keep checking
	root.add_child(scene)
	await process_frame
	scene._pick_side("dark")
	check(scene.side == "dark" and scene.race_id == "grimgrove", "side switch picks the first Dark race")
	scene._pick_race("drakefang")
	scene._pick_class("ranger")
	scene._pick_sex("female")
	var n: String = scene._name_edit.text
	check(n != "" and data.races["drakefang"].names.female.has(n), "random name fits race and sex: " + n)
	check(scene._enter_title.text == "Enter Drakefang", "enter button names the race")
	scene._name_edit.text = "x1"
	scene._enter_world()
	check(scene._name_error.text != "", "bad name is refused")
	scene._name_edit.text = "vexa"
	scene._enter_world()
	var saved = JSON.parse_string(FileAccess.get_file_as_string("user://characters.json"))
	var c: Dictionary = saved.characters[0] if saved else {}
	check(c.get("name") == "Vexa" and c.get("race") == "drakefang" and c.get("class") == "ranger" and c.get("sex") == "female", "character saved: %s" % c)
	check(root.get_node("GameState").character.get("name") == "Vexa", "GameState holds the new hero")
	scene._name_edit.text = "Vexa"
	scene._enter_world()
	saved = JSON.parse_string(FileAccess.get_file_as_string("user://characters.json"))
	check(saved.characters.size() == 1, "same name replaces the old save")
	scene._randomize_all()
	check(data.races.has(scene.race_id), "randomize picks a real race")
	scene.queue_free()
	DirAccess.remove_absolute(save)
	await process_frame


func _world() -> void:
	root.get_node("GameState").character = {}  # use the default Valorian
	var world: Node3D = load("res://scenes/valoria.tscn").instantiate()
	root.add_child(world)
	for i in 30:
		await physics_frame
	var player: CharacterBody3D = world.player
	check(player.is_on_floor(), "player stands on the ground")
	var start := player.global_position
	player.cam_yaw = 0.0
	Input.action_press("move_forward")
	for i in 60:
		await physics_frame
	Input.action_release("move_forward")
	var moved := player.global_position - start
	check(moved.z < -3.0 and absf(moved.x) < 0.5, "W runs forward (moved %s)" % moved)
	start = player.global_position
	Input.action_press("move_right")
	for i in 60:
		await physics_frame
	Input.action_release("move_right")
	moved = player.global_position - start
	check(moved.x > 3.0, "D strafes right (moved %s)" % moved)
	# standing on the field road and the royal road, feet should be on the road surface
	for spot in [Vector2(ValoriaTerrain.road_x(98), 98), Vector2(0, -140)]:
		player.global_position = Vector3(spot.x, world.terrain.height(spot.x, spot.y) + 1.5, spot.y)
		player.velocity = Vector3.ZERO
		for i in 40:
			await physics_frame
		var gap: float = player.global_position.y - (world.terrain.height(spot.x, spot.y) + 0.05)
		check(player.is_on_floor() and absf(gap) < 0.03, "feet on the road at %s (gap %.3f m)" % [spot, gap])
	# walk in through the tavern door: indoors kicks in, then walk back out
	var tav: Dictionary = world.buildings.tavern
	player.global_position = tav.door_out + Vector3(0, 0.3, 0)
	player.use_autopilot = true
	for target in [tav.door_in, tav.door_out]:
		for i in 150:
			var to: Vector3 = target - player.global_position
			to.y = 0
			if to.length() < 0.5:
				break
			player.autopilot = to.normalized() * 0.6
			await physics_frame
		player.autopilot = Vector3.ZERO
		for i in 5:
			await physics_frame
		var inside: bool = target == tav.door_in
		check(world.is_indoors() == inside, "tavern %s (indoors=%s)" % ["entered" if inside else "left", world.is_indoors()])
		check(Vector2(player.global_position.x - target.x, player.global_position.z - target.z).length() < 0.8,
			"reached the tavern's %s (at %s)" % ["door_in" if inside else "door_out", player.global_position])
	player.use_autopilot = false
	world.queue_free()
	await process_frame
	# the throne room loads with the hero standing on its floor
	var hall: Node3D = load("res://scenes/throne_room.tscn").instantiate()
	root.add_child(hall)
	for i in 30:
		await physics_frame
	check(hall.player.is_on_floor(), "standing in the throne room")
	check(hall.points.has("exit") and hall.points.has("throne_view"), "throne room spots loaded")
	hall.queue_free()
	await process_frame
