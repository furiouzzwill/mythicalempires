extends SceneTree
## Run with an empty XDG_DATA_HOME; refuses to touch existing adventurer saves.
const CREATOR := "res://scenes/playtest/adventurer_creator.tscn"
const OLD_CREATOR := "res://scenes/character_creator.tscn"
const START := "res://scenes/valoria.tscn"
var _ok := true

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if FileAccess.file_exists("user://adventurers.json") or FileAccess.file_exists("user://characters.json") or DirAccess.dir_exists_absolute("user://progress"):
		push_error("Run the shared-start smoke test with an empty XDG_DATA_HOME.")
		quit(2)
		return
	_expect(str(ProjectSettings.get_setting("application/run/main_scene")) == CREATOR, "F5 opens the shared-start creator")
	_expect(ResourceLoader.exists(OLD_CREATOR), "The legacy creator scene is still available")
	change_scene_to_file(CREATOR)
	await scene_changed
	var creator = current_scene
	_expect(creator._page == "archetype" and creator._kit_cards.visible, "Creator starts with the illustrated archetype cards")
	creator._next.pressed.emit()
	_expect(creator._page == "appearance" and creator._face_stage.visible and creator._face_preview.preview_model() != null,
		"Continue opens Appearance with live body and face previews")
	_expect(creator._preview.preview_model() != null, "3D human preview loads")
	var old_cam: Vector3 = creator._preview._cam.position
	creator._view_button.pressed.emit()
	_expect(creator._preview._cam.position.distance_to(old_cam) > 1.0, "Face view moves the live camera")
	creator._body_buttons["female"].pressed.emit()
	creator._palette_buttons["moss"].pressed.emit()
	var mesh: Array[Node] = creator._preview.preview_model().find_children("*", "MeshInstance3D", true, false)
	var dyed := false
	for part in mesh:
		var mat := (part as MeshInstance3D).get_surface_override_material(0)
		if mat != null and mat.next_pass is ShaderMaterial:
			dyed = true
	_expect(dyed, "Appearance choices apply a real dye pass to the selected model")
	creator._show_category("hair")
	creator._look_buttons["hair"]["copper"].pressed.emit()
	creator._look_buttons["skin"]["olive"].pressed.emit()
	creator._look_buttons["face"]["broad"].pressed.emit()
	creator._look_buttons["mark"]["cheek"].pressed.emit()
	var fashioned := false
	for part in creator._preview.preview_model().find_children("*", "MeshInstance3D", true, false):
		var finish = (part as MeshInstance3D).get_surface_override_material(0)
		if finish != null and finish.next_pass is ShaderMaterial:
			var layer := finish.next_pass as ShaderMaterial
			fashioned = layer.get_shader_parameter("dye_hair") == true and layer.get_shader_parameter("tint_skin") == true and layer.get_shader_parameter("show_scar") == true
	_expect(fashioned and creator._preview.preview_model().find_child("FaceProportions", true, false) != null,
		"Saved look options drive masked face materials and the live head modifier")
	_expect(creator._look_panel.visible and not creator._identity_panel.visible, "Appearance and identity are separate screens")
	creator._identity_tab.pressed.emit()
	_expect(creator._identity_panel.visible and not creator._look_panel.visible, "Identity opens without losing the chosen look")
	creator._name.text = "1"
	creator._submit.pressed.emit()
	_expect(not creator._error.text.is_empty() and not FileAccess.file_exists("user://adventurers.json"), "Invalid names do not save or enter the world")
	creator._name.text = "Tamsin"
	creator._submit.pressed.emit()
	await _open_solo()
	_expect(current_scene.scene_file_path == START, "Enter Valoria opens the playable scene")
	var player := current_scene.get("player") as CharacterBody3D
	for i in range(25):
		await physics_frame
	_expect(is_instance_valid(player) and absf(player.global_position.z - 56.0) < 1.0 and player.is_on_floor(),
		"New hero is grounded on the South Road")
	var game_state := root.get_node("GameState")
	var hero := root.get_node("Hero")
	_expect(game_state.character.race == "valoria" and game_state.character.sex == "female"
		and game_state.character.playtest_palette == "moss" and game_state.character.playtest_look.hair == "copper"
		and game_state.character.playtest_look.face == "broad" and hero.equip.weapon.name == "Worn Sword",
		"Human body, dye and actual starter sword survive entry")
	_expect(FileAccess.file_exists("user://adventurers.json") and not FileAccess.file_exists("user://characters.json"),
		"The original character list is never written")
	current_scene.hud._to_creator()
	await scene_changed
	var returned = current_scene
	returned._existing.item_selected.emit(1)
	_expect(returned._body == "female" and returned._palette == "moss" and returned._name.text == "Tamsin"
		and returned._look == {"skin": "olive", "hair": "copper", "face": "broad", "mark": "cheek"},
		"Character Select returns to the new creator and reloads the appearance")
	returned._load_draft(-1)
	returned._name.text = "tamsin"
	returned._submit.pressed.emit()
	_expect(returned._error.text.contains("already exists"), "Duplicate names do not overwrite an adventurer")
	quit(0 if _ok else 1)

func _open_solo() -> void:
	await scene_changed
	_expect(current_scene.scene_file_path == "res://scenes/playtest/adventure_atlas.tscn",
		"Identity opens the campaign atlas")
	var state := root.get_node("GameState")
	while state.is_travelling():
		await process_frame
	current_scene.start_solo()
	await scene_changed


func _expect(condition: bool, description: String) -> void:
	print(("PASS: " if condition else "FAIL: ") + description)
	_ok = _ok and condition
