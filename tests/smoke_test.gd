extends SceneTree
## Quick end-to-end check: the character creator's choices and save, then Valoria with WASD.
##   godot --headless --path . -s res://tests/smoke_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


func _initialize() -> void:
	_models()
	_class_models()
	await _creator()
	await _world()
	print("RESULT: %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	quit(fails)


## Every kit piece and every Meshy swap-in loads (a missing texture file makes a model load as null).
func _models() -> void:
	for dir in ["res://assets/world/valoria/", "res://assets/world/valoria/meshy/"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".glb"):
				check(load(dir + f) != null, "model loads: " + dir + f)


## Each class gets its own Valorian model, male and female, with the moving clips every class
## shares and its abilities' moves.
func _class_models() -> void:
	var gs := root.get_node("GameState")
	for sex in ["male", "female"]:
		for cls in ["warrior", "mage", "ranger"]:
			var who := "%s %s" % [sex, cls]
			var scene: PackedScene = gs.model_scene("valoria", sex, cls)
			check(scene != null and scene.resource_path.contains("_%s_%s_" % [sex, cls]), "the Valorian %s has their own model" % who)
			if scene == null:
				continue
			var body := scene.instantiate()
			root.add_child(body)
			var a := HeroAnimator.new()
			check(a.setup(body.find_child("AnimationPlayer", true, false)), "%s animator builds" % who)
			for role in ["idle", "combat", "walk", "run", "jump", "hit", "die"]:
				check(a.has_clip(role), "%s has a %s clip" % [who, role])
			for id in root.get_node("GameData").classes[cls].abilities:
				check(a.play_move(id, false), "%s plays %s" % [who, id])
			if sex == "female":
				check(a._clips.get("walk") == "Walking_Woman", "the female %s walks with her own walk" % cls)
				check(a._stride > 0.8 and a._stride < 0.97, "the female %s takes shorter steps (stride %.2f)" % [cls, a._stride])
			body.free()
	# dwarves play their own kits (the Warrior's hammer and shield, the Crossbowman, the
	# Runesmith): every one of their abilities has a move on both dwarf bodies
	var gd := root.get_node("GameData")
	for sex in ["male", "female"]:
		for cls in ["warrior", "ranger", "mage"]:
			var body: Node3D = gs.build_body({"race": "thalindor", "sex": sex, "class": cls})
			root.add_child(body)
			var a := HeroAnimator.new()
			check(a.setup(body.find_child("AnimationPlayer", true, false)), "the %s dwarf %s animates" % [sex, cls])
			for id in gd.class_for("thalindor", cls).abilities:
				check(a.play_move(id, false), "the %s dwarf %s plays %s" % [sex, gd.class_for("thalindor", cls).name, id])
			body.free()
	# the warrior holds his weapon: the one worn, else his usual axe
	var gs2 := root.get_node("GameState")
	var keep: Dictionary = gs2.character.duplicate()
	gs2.character = {"name": "Grip", "race": "valoria", "sex": "male", "class": "warrior"}
	var hero = load("res://scripts/player/player.gd").new()
	root.add_child(hero)
	hero.set_model(gs2.model_scene("valoria", "male", "warrior").instantiate())
	check(hero.weapon != null and String(hero.weapon.name) == "warrior_axe_worn_v01", "a warrior with nothing equipped holds the Worn Axe")
	for want in [["Worn Mace", "warrior_mace_worn_v01"], ["Worn Sword of the Hawk", "warrior_sword_worn_v01"], ["Runed Axe", "warrior_axe_worn_v01"]]:
		hero.set_weapon({"name": want[0]})
		check(hero.weapon != null and String(hero.weapon.name) == want[1], "equipping a %s shows %s" % want)
	hero.free()
	gs2.character = {"name": "Grip", "race": "valoria", "sex": "female", "class": "warrior"}
	var she = load("res://scripts/player/player.gd").new()
	root.add_child(she)
	she.set_model(gs2.model_scene("valoria", "female", "warrior").instantiate())
	she.set_weapon({"name": "Worn Mace"})
	check(she.weapon != null and String(she.weapon.name) == "warrior_mace_worn_v01", "a female warrior holds her mace")
	she.free()
	# the mage's staff and the ranger's bow ride on the back until a fight, then come to hand
	# (the bow to the left hand)
	for sex in ["male", "female"]:
		for cw in [["mage", "Worn Staff", "mage_staff_worn_v01", "RightHandWeapon"], ["mage", "Worn Wand", "mage_wand_worn_v01", "RightHandWeapon"],
				["ranger", "Worn Bow", "ranger_bow_worn_v01", "LeftHandWeapon"], ["ranger", "Worn Longbow", "ranger_bow_worn_v01", "LeftHandWeapon"]]:
			gs2.character = {"name": "Grip", "race": "valoria", "sex": sex, "class": cw[0]}
			var h = load("res://scripts/player/player.gd").new()
			root.add_child(h)
			h.set_model(gs2.model_scene("valoria", sex, cw[0]).instantiate())
			h.set_weapon({"name": cw[1]})
			var sk: Skeleton3D = h.model.find_children("*", "Skeleton3D", true, false)[0]
			var where := "back" if sk.get_node_or_null("BackWeapon") else ("hand" if sk.get_node_or_null(cw[3]) else "nowhere")
			var want := "hand" if cw[1] == "Worn Wand" else "back"
			check(h.weapon != null and String(h.weapon.name) == cw[2] and where == want, "a %s %s's %s shows %s on the %s (got %s on the %s)" % [sex, cw[0], cw[1], cw[2], want, h.weapon.name if h.weapon else "none", where])
			h.set_combat_ready(true)
			check(sk.get_node_or_null(cw[3]) != null and sk.get_node_or_null("BackWeapon") == null, "in a fight the %s %s's %s is in the %s" % [sex, cw[0], cw[1], cw[3]])
			h.free()
	gs2.character = keep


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
	start = player.global_position
	Input.action_press("move_back")
	for i in 60:
		await physics_frame
	Input.action_release("move_back")
	moved = player.global_position - start
	check(moved.z > 1.8 and moved.z < 3.0, "S walks backward, slower than running (moved %s)" % moved)
	check(absf(angle_difference(player.model.rotation.y, PI)) < 0.3, "walking backward still faces ahead")
	# standing on the field road and the royal road, feet should be on the road surface
	for spot in [Vector2(ValoriaTerrain.road_x(98), 98), Vector2(0, -140)]:
		player.global_position = Vector3(spot.x, world.terrain.height(spot.x, spot.y) + 1.5, spot.y)
		player.velocity = Vector3.ZERO
		for i in 40:
			await physics_frame
		var gap: float = player.global_position.y - (world.terrain.height(spot.x, spot.y) + 0.05)
		check(player.is_on_floor() and absf(gap) < 0.03, "feet on the road at %s (gap %.3f m)" % [spot, gap])
	# the tavern door: shut, it blocks the way; F opens both leaves; then in and back out
	var tav: Dictionary = world.buildings.tavern
	var step: Vector3 = tav.door_out.lerp(tav.door_in, 0.22)
	player.global_position = step + Vector3(0, 0.3, 0)
	player.use_autopilot = true
	for i in 90:
		var to: Vector3 = tav.door_in - player.global_position
		to.y = 0
		player.autopilot = to.normalized() * 0.6
		await physics_frame
	player.autopilot = Vector3.ZERO
	await process_frame
	await process_frame
	check(not world.is_indoors(), "a shut door blocks the way")
	check(world.interactor._current is Door, "the door's F prompt is in reach")
	world.interactor.use()
	for i in 70:
		await physics_frame
	var leaves: Array = world.doors.tavern
	check(leaves.size() == 2 and leaves[0].is_open and leaves[1].is_open and leaves[0].openness() > 0.95, "F swings both leaves open")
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
	# walk in under the smithy's beam (Will's Meshy shell, cut open) to the anvil
	var smith: Dictionary = world.buildings.blacksmith
	player.global_position = smith.door_out + Vector3(0, 0.3, 0)
	for target in [smith.door_in, smith.anvil]:
		for i in 240:
			var to: Vector3 = target - player.global_position
			to.y = 0
			if to.length() < 0.5:
				break
			player.autopilot = to.normalized() * 0.5
			await physics_frame
	player.autopilot = Vector3.ZERO
	var miss := Vector2(player.global_position.x - smith.anvil.x, player.global_position.z - smith.anvil.z).length()
	check(miss < 0.8, "walked into the smithy to the anvil (%.2f m short)" % miss)
	# up the royal road and in through the castle gate (the trigger that would take us to the
	# throne room is unhooked, so we just check the hero gets into it)
	var gate_area: Area3D = null
	for n in world.get_children():
		if n is Area3D and n.body_entered.is_connected(world._on_castle_door):
			gate_area = n
	check(gate_area != null, "the castle gate leads somewhere")
	if gate_area:
		gate_area.body_entered.disconnect(world._on_castle_door)
		var t: Vector3 = Vector3(0, world.terrain.height(0, -164) + 0.4, -164)
		player.global_position = t
		await physics_frame
		for i in 360:
			if gate_area.overlaps_body(player):
				break
			player.autopilot = Vector3(0, 0, -0.5)
			await physics_frame
		player.autopilot = Vector3.ZERO
		check(gate_area.overlaps_body(player), "walked up the road into the castle gate (stopped at z %.1f)" % player.global_position.z)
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
	hall.player.global_position = Vector3(0, 0.3, hall.points.spawn.z + 1.9)
	for i in 10:
		await physics_frame
	check(hall.interactor._current is Door, "the great doors' F prompt is in reach")
	hall.interactor.use()
	for i in 70:
		await physics_frame
	check(hall.doors.size() == 2 and hall.doors[0].openness() > 0.95 and hall.doors[1].openness() > 0.95, "the great doors swing open")
	hall.queue_free()
	await process_frame
