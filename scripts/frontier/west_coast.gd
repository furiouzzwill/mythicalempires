extends Node3D
## Playable first slice of the Crossing. Kept out of the existing race quests,
## saves, and economy until the coastal progression and ownership rules are agreed.

const Ground = preload("res://scripts/frontier/territory_ground.gd")
const Vegetation = preload("res://scripts/frontier/coast_vegetation.gd")
const Landmarks = preload("res://scripts/frontier/coast_landmarks.gd")
const TERRITORY := "res://data/frontier/west_coast.json"
const ORDER := ["wreck", "town", "shrine", "fort"]
const LABELS := {"wreck": "Shipwreck Beach", "town": "Coastal Settlement", "shrine": "Waystone Shrine", "fort": "Coastal Fort"}
const PAD := {"wreck": Vector2(11, 3.25), "town": Vector2(29, 5.4), "shrine": Vector2(8, 7.75), "fort": Vector2(21, 9.2)}
const CLUE_PROMPTS := {
	"sailcloth": "Inspect the red sailcloth",
	"cairn": "Inspect the stone cairn",
	"camp": "Inspect the cold campsite",
}
const CLUE_TEXT := {
	"sailcloth": "The cloth is knotted around a post. More red scraps lead uphill, away from the wreck.",
	"cairn": "Someone stacked these stones by the gap. On the far side, a fire ring sits among the trees.",
	"camp": "The fire is cold. Bootprints head inland from here, toward a worn track.",
}
const SAIL_MARKS := [Vector2(25, -58), Vector2(30, -48), Vector2(55, -37), Vector2(70, -31)]
const PRINT_GROUPS := [Vector2(90, -24), Vector2(98, -20), Vector2(108, -14), Vector2(118, -7)]
const ACTION := ["Check in at the settlement", "Attune the waystone", "Survey the fort banner"]

var ground: Ground
var art := Landmarks.new()
var vegetation := Vegetation.new()
var points: Dictionary[String, Vector2] = {}
var clue_points: Dictionary[String, Vector2] = {}
var player: Player
var stage := 0
var settlement_found := false
var territory_name := ""
var header: Label
var checkpoint := "wreck"
var tracker: Label
var prompt: Label
var notice: PanelContainer
var _message := ""
var _message_time := 0.0


func _ready() -> void:
	var data := JSON.parse_string(FileAccess.get_file_as_string(TERRITORY)) as Dictionary
	ground = Ground.new()
	ground.name = "StreamedCoast"
	for key: String in ORDER:
		var p := _xz(data.landmarks[key])
		var dimensions: Vector2 = PAD[key]
		points[key] = p
		ground.pads.append(Vector4(p.x, p.y, dimensions.x, dimensions.y))
	for id: String in CLUE_PROMPTS:
		clue_points[id] = _xz(data.clues[id])
	for at: Array in data.trail:
		ground.route.append(_xz(at))
	ground.landmark_requested = _detail_chunk
	add_child(ground)
	_light_and_water()
	ground.update_center(points.wreck)
	# Make the feet chunk plus its immediate neighbors available before physics.
	for i in range(9):
		ground.step()
	player = Player.new()
	player.name = "Traveler"
	player.ability_keys = false
	player.cam_pitch = -0.22
	player.cam_distance = 7.3
	player.position = spot("wreck") + Vector3.UP * 0.55
	add_child(player)
	player.set_model(GameState.build_body(GameState.current()))
	player.face(0.67)
	territory_name = str(data.label)
	_hud()
	_say("You wake on an unfamiliar shore. A scrap of red sailcloth catches your eye.")
	var shot := _arg("coast-shot")
	if shot != "":
		var view := _arg("coast-view")
		if view == "pass" or view == "approach":
			var at := Vector2(59, -35) if view == "pass" else Vector2(118, -11)
			ground.update_center(at)
			ground.step()
			player.global_position = Vector3(at.x, ground.surface_height(at) + 0.9, at.y)
			player.cam_distance = 9.3
			player.cam_pitch = -0.13
			player.face(-1.74)
			_message_time = 0.0
		elif view != "wreck" and points.has(view):
			player.global_position = spot(view) + Vector3(-16.0, 1.0, 0)
		_screenshot(shot)


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var p := player.global_position
	var at := Vector2(p.x, p.z)
	if p.y < -2.0 or p.x < Ground.shore(p.z) - 6.0:
		_return_to_checkpoint("The surf pushed you back to shore.")
		at = points[checkpoint]
	elif p.x > 340.0 or absf(p.z) > 103.0:
		_return_to_checkpoint("That trail continues beyond this prototype.")
		at = points[checkpoint]
	ground.update_center(at)
	ground.step()
	_message_time = maxf(0.0, _message_time - delta)
	if not settlement_found and at.distance_to(points.town) < 23.0:
		settlement_found = true
		header.text = "THE CROSSING   /   " + territory_name.to_upper()
		tracker.show()
		_say("A settlement. Someone here might know where you landed.")
	if stage == 0:
		if settlement_found:
			tracker.text = "Speak with the settlement watch"
	elif stage < ACTION.size():
		var id: String = ORDER[stage + 1]
		tracker.text = "%s   ·   %d m" % [ACTION[stage], roundi(at.distance_to(points[id]))]
	else:
		tracker.text = "Crossing route complete   ·   Fort surveyed"
	var near := nearby_id()
	if _message_time > 0.0:
		prompt.text = _message
	elif near != "":
		prompt.text = "F  •  %s" % str(CLUE_PROMPTS.get(near, LABELS.get(near, "")))
	else:
		prompt.text = ""
	notice.visible = not prompt.text.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if interact_nearest():
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		if checkpoint == "shrine":
			_return_to_checkpoint("Returned to your attuned waystone.")
		else:
			_say("Attune a waystone before recalling.")
		get_viewport().set_input_as_handled()


func nearby_id() -> String:
	if not is_instance_valid(player):
		return ""
	var p := player.global_position
	var at := Vector2(p.x, p.z)
	for id: String in ["town", "shrine", "fort"]:
		if at.distance_to(points[id]) <= 3.4 and absf(p.y - spot(id).y) <= 2.75:
			return id
	for id: String in clue_points:
		var c := clue_points[id]
		if at.distance_to(c) <= 3.2 and absf(p.y - ground.height(c)) <= 2.5:
			return id
	return ""


func interact_nearest() -> bool:
	var id := nearby_id()
	if id == "":
		return false
	if CLUE_TEXT.has(id):
		_say(str(CLUE_TEXT[id]), 7.5)
		return true
	match id:
		"town":
			if stage == 0:
				stage = 1
				_say("Settlement Watch: You made it. Attune the old waystone up the trail, then check the fort.")
			else:
				_say("Settlement Watch: The waystone is up the north road.")
		"shrine":
			if stage == 0:
				_say("An old waystone. You don't know how to use it yet.")
			elif stage == 1:
				checkpoint = "shrine"
				stage = 2
				_say("Waystone attuned. Press R to recall here. Follow the trail to the fort.")
			else:
				_say("This waystone is attuned. Press R to recall here.")
		"fort":
			if stage < 2:
				_say("This fort is quiet. The banner tells you nothing yet.")
			elif stage == 2:
				stage = 3
				_say("Fort surveyed. Territory ownership is not enabled in this prototype.")
			else:
				_say("Fort surveyed. Territory ownership is not enabled in this prototype.")
	return true


func spot(id: String) -> Vector3:
	var p := points[id]
	return Vector3(p.x, ground.height(p), p.y)


func _return_to_checkpoint(reason: String) -> void:
	ground.update_center(points[checkpoint])
	ground.step()
	player.global_position = spot(checkpoint) + Vector3.UP * 0.55
	player.velocity = Vector3.ZERO
	_say(reason)


func _detail_chunk(key: Vector2i, parent: Node3D) -> void:
	_clue_detail(key, parent)
	for id: String in ORDER:
		if Ground.key_at(points[id]) != key:
			continue
		var n := Node3D.new()
		n.name = id.capitalize()
		parent.add_child(n)
		n.global_position = spot(id)
		match id:
			"wreck":
				var keel := points.wreck + Vector2(-5.5, -9.0)
				art.wreck(n, Vector3(-5.5, ground.height(keel) - n.global_position.y + 0.18, -9.0))
			"town":
				art.town(n)
				var path := "res://assets/characters/npcs/tobin_v01.glb"
				if ResourceLoader.exists(path):
					var lookout := (load(path) as PackedScene).instantiate() as Node3D
					lookout.position = Vector3(0, 0, -1.7)
					n.add_child(lookout)
				art.title(n, Vector3(0, 2.9, -1.7), "Settlement Watch", 34)
			"shrine":
				art.shrine(n)
			"fort":
				art.fort(n)
	for i in range(2, ground.route.size() - 1):
		var p := ground.route[i] + Vector2(0, 5)
		if Ground.key_at(p) != key or _near_landmark(p, 13.0):
			continue
		var n := Node3D.new()
		parent.add_child(n)
		n.global_position = Vector3(p.x, ground.height(p), p.y)
		art.way_sign(n, Vector3.ZERO, "Coast Road")
	vegetation.grow(parent, ground, key, _clear_for_navigation)


func _clear_for_navigation(at: Vector2) -> bool:
	if at.distance_to(points.town) < 22.5 or _near_landmark(at, 10.0):
		return true
	for id: String in clue_points:
		if at.distance_to(clue_points[id]) < 4.8:
			return true
	return false


func _clue_detail(key: Vector2i, parent: Node3D) -> void:
	for id: String in clue_points:
		var at := clue_points[id]
		if Ground.key_at(at) != key:
			continue
		var n := _ground_prop(parent, at, id.capitalize())
		if id == "camp":
			art.cold_camp(n)
		else:
			art.sail_marker(n, true)
	for at: Vector2 in SAIL_MARKS:
		if Ground.key_at(at) == key:
			art.sail_marker(_ground_prop(parent, at, "SailMarker"), false)
	var forward := Vector2(0.86, 0.51).normalized()
	var across := forward.orthogonal()
	var yaw := atan2(-forward.x, -forward.y)
	for group: Vector2 in PRINT_GROUPS:
		for i in range(7):
			var at := group + forward * (float(i) * 0.57) + across * (0.13 if i % 2 == 0 else -0.13)
			if Ground.key_at(at) == key:
				var pos := Vector3(at.x, ground.surface_height(at) + 0.03, at.y) - parent.global_position
				art.bootprint(parent, pos, yaw)


func _ground_prop(parent: Node3D, at: Vector2, id: String) -> Node3D:
	var n := Node3D.new()
	n.name = id
	parent.add_child(n, true)
	n.global_position = Vector3(at.x, ground.surface_height(at), at.y)
	return n


func _near_landmark(at: Vector2, distance: float) -> bool:
	for point: Vector2 in points.values():
		if at.distance_squared_to(point) < distance * distance:
			return true
	return false


func _light_and_water() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#657eaa")
	sky_mat.sky_horizon_color = Color("#c3ced2")
	sky_mat.ground_horizon_color = Color("#a8b3b4")
	sky_mat.ground_bottom_color = Color("#546e62")
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d7e2ef")
	env.ambient_light_energy = 0.55
	env.fog_enabled = true
	env.fog_light_color = Color("#b9c8cc")
	env.fog_density = 0.0042
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44, -32, 0)
	sun.light_energy = 0.98
	sun.light_color = Color("#f6ddac")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 98
	add_child(sun)
	var ocean := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(810, 900)
	ocean.mesh = plane
	ocean.position = Vector3(-385, -0.04, 0)
	var sea := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
	varying vec2 sea_pos;
	void vertex() { sea_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
	void fragment() {
		float wave = sin(sea_pos.x * 0.74 + sin(sea_pos.y * 0.18) + TIME * 0.8);
		float glint = sin(sea_pos.y * 0.56 - sea_pos.x * 0.24 + TIME * 0.32);
		ALBEDO = mix(vec3(0.12, 0.27, 0.33), vec3(0.35, 0.54, 0.56), (wave + glint + 2.0) * 0.25);
		ROUGHNESS = 0.55;
	}"""
	sea.shader = shader
	ocean.material_override = sea
	add_child(ocean)


func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = UIKit.make_theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var panel := UIKit.panel(15)
	panel.position = Vector2(28, 24)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var labels := VBoxContainer.new()
	panel.add_child(labels)
	header = UIKit.label("THE CROSSING   /   UNKNOWN SHORE", 25, UIKit.GOLD, UIKit.display(700))
	labels.add_child(header)
	tracker = UIKit.label("", 21, UIKit.TEXT)
	tracker.hide()
	labels.add_child(tracker)
	labels.add_child(UIKit.label("WASD  Move   ·   Drag  Camera   ·   F  Interact   ·   R  Recall", 17, UIKit.MUTED))
	notice = UIKit.panel(12)
	notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(notice)
	notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	notice.offset_bottom = -52
	notice.offset_top = -110
	notice.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt = UIKit.label("", 25, UIKit.GOLD_LIGHT)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice.add_child(prompt)
	notice.visible = false


func _say(message: String, seconds := 5.0) -> void:
	_message = message
	_message_time = seconds


static func _xz(value: Array) -> Vector2:
	return Vector2(float(value[0]), float(value[1]))


static func _arg(key: String) -> String:
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--" + key + "="):
			return value.split("=", true, 1)[1]
	return ""


func _screenshot(path: String) -> void:
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit(0 if error == OK else 1)
