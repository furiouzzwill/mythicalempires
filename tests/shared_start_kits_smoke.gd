extends SceneTree
## Run in an empty XDG_DATA_HOME. Tests the actual creator, world, and bag swap.
const CREATOR := "res://scenes/playtest/adventurer_creator.tscn"
const START := "res://scenes/valoria.tscn"
var _ok := true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if FileAccess.file_exists("user://adventurers.json") or DirAccess.dir_exists_absolute("user://progress"):
		push_error("Use an empty XDG_DATA_HOME for this smoke test.")
		quit(2)
		return
	change_scene_to_file(CREATOR)
	await scene_changed
	var c: Node = current_scene
	c._show_step(true)
	c._kit_buttons["guard"].pressed.emit()
	c._name.text = "Amara"
	c._submit.pressed.emit()
	await _open_solo()
	await _settle()
	var hero = root.get_node("Hero")
	var state = root.get_node("GameState")
	var world = current_scene
	var guard_pos: Vector3 = world.player.global_position
	_expect(world.scene_file_path == START and absf(guard_pos.z - 56.0) < 1.0, "Guard starts on South Road")
	_expect(state.character.starter_kit == "guard" and hero.equip.weapon.name == "Worn Sword"
		and hero.bag[0].name == "Worn Hatchet" and hero.count_item("brightmeadow_loaf") == 1, "Guard gets sword, hatchet, and bread")
	_expect(world.gameplay.combat.ability_ids().has("heroic_strike"), "Sword enables melee skills")
	var base_story: Dictionary = hero.quests.duplicate()
	world.hud._to_creator()
	await scene_changed
	c = current_scene
	c._show_step(true)
	c._kit_buttons["scout"].pressed.emit()
	c._name.text = "Tamsin"
	c._submit.pressed.emit()
	await _open_solo()
	await _settle()
	world = current_scene
	_expect(world.scene_file_path == START and world.player.global_position.distance_to(guard_pos) < 1.0
		and hero.quests == base_story, "Scout starts at the same spot with the same story")
	_expect(state.character.starter_kit == "scout" and hero.equip.weapon.name == "Worn Bow"
		and hero.count_item("minor_healing_potion") == 1, "Scout gets a bow and healing supplies")
	_expect(hero.cls == "warrior" and hero.combat_style() == "ranger"
		and world.gameplay.combat.ability_ids().has("aimed_shot"), "The equipped bow, not a permanent class, supplies the bow skills")
	_expect(world.player.anim.has_animation("Archery_Shot") and world.player.anim.has_animation("Draw_and_Shoot_from_Back"),
		"Bow animations are available on the same customizable body")
	_expect(is_instance_valid(world.player.weapon) and world.player.weapon.get_parent().name == "Back",
		"Scout carries an actual bow model")
	var dummy = load("res://scripts/gameplay/monster.gd").new()
	var target: Vector3 = guard_pos + Vector3(0, 0, 7)
	world.gameplay.world.add_child(dummy)
	dummy.setup("practice_dummy", target, target, 0.0, world.gameplay, world.gameplay.ground)
	world.gameplay.combat.select(dummy)
	for i in 145:
		await physics_frame
		if dummy._hit_flash > 0.0:
			break
	_expect(dummy._hit_flash > 0.0, "The equipped bow shoots a target beyond melee range")
	_expect(hero.weapon_swap_locked and not hero.equip_from_bag(0), "Weapon swap is blocked during the attack")
	world.gameplay.combat.clear_target()
	dummy.queue_free()
	for i in 210:
		await physics_frame
		if not hero.weapon_swap_locked:
			break
	_expect(hero.equip_from_bag(0), "The Scout can equip the backup sword after combat")
	await process_frame
	_expect(hero.equip.weapon.name == "Worn Sword" and hero.combat_style() == "warrior"
		and world.gameplay.combat.ability_ids().has("heroic_strike"), "Sword swap updates equipped mesh and combat actions")
	_expect(world.gameplay.hud._slots[0].title == root.get_node("GameData").abilities.heroic_strike.name,
		"Action bar updates to the equipped weapon")
	_expect(state.character.starter_kit == "scout" and hero.bag[0].name == "Worn Bow", "Kit stays a background and the old weapon returns to inventory")
	hero.save()
	world.hud._to_creator()
	await scene_changed
	c = current_scene
	c._load_draft(1)
	_expect(c._kit == "scout" and c._kit_buttons["scout"].disabled, "Returning characters show the origin but cannot re-grant kit gear")
	c._submit.pressed.emit()
	await _open_solo()
	await _settle()
	_expect(hero.equip.weapon.name == "Worn Sword" and hero.bag[0].name == "Worn Bow"
		and hero.count_item("minor_healing_potion") == 1, "Save and continue keeps equipment without duplicating supplies")
	quit(0 if _ok else 1)

func _settle() -> void:
	# Wait for GameState's entry fade as well as the spawn physics.
	for i in 50:
		await physics_frame

func _open_solo() -> void:
	await scene_changed
	_expect(current_scene.scene_file_path == "res://scenes/playtest/adventure_atlas.tscn",
		"Identity opens the campaign atlas")
	var state := root.get_node("GameState")
	while state.is_travelling():
		await process_frame
	current_scene.start_solo()
	await scene_changed


func _expect(condition: bool, label: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + label)
	_ok = _ok and condition
