extends Node3D
## Playable first slice of the Crossing. Kept out of the existing race quests,
## saves, and economy until the coastal progression and ownership rules are agreed.

const Crafting = preload("res://scripts/frontier/coast_crafting.gd")
const Ground = preload("res://scripts/frontier/territory_ground.gd")
const Vegetation = preload("res://scripts/frontier/coast_vegetation.gd")
const TownHall = preload("res://scripts/frontier/coast_town_hall.gd")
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
	"camp": "Bootprints head inland from the cold fire. A narrower track climbs the ridge.",
}
const SAIL_MARKS := [Vector2(25, -58), Vector2(30, -48), Vector2(55, -37), Vector2(70, -31)]
const PRINT_GROUPS := [Vector2(90, -24), Vector2(98, -20), Vector2(108, -14), Vector2(118, -7)]
const ACTION := ["Check in at the settlement", "Attune the waystone", "Survey the fort banner"]

var ground: Ground
var art := Landmarks.new()
var hall := TownHall.new(art)
var hall_site: Vector2
var housing_sites: Array[Vector2] = []
var hall_referred := false
var settlement_quest: Dictionary
const HALL_YAW := -PI * 0.5
var vegetation := Vegetation.new()
var points: Dictionary[String, Vector2] = {}
var clue_points: Dictionary[String, Vector2] = {}
var player: Player
var stage := 0
var settlement_found := false
var ridge_site := Vector2.ZERO
var cache_looted := false
var cache_lid: Node3D
var crafting := Crafting.new()
var gather_props: Dictionary[String, Node3D] = {}
var forge_menu: Control
var recipe_buttons: Dictionary[String, Button] = {}
var recipe_costs: Dictionary[String, Label] = {}
var forge_feedback: Label
var loot_label: Label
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
	for waypoint: Array in data.ridge_trail:
		ground.ridge_route.append(Vector3(float(waypoint[0]), float(waypoint[2]), float(waypoint[1])))
	var summit := ground.ridge_route[-1]
	ridge_site = Vector2(summit.x, summit.z)
	ground.pads.append(Vector4(summit.x, summit.z, 8.5, summit.y))
	var settlement := JSON.parse_string(FileAccess.get_file_as_string("res://data/frontier/settlement.json")) as Dictionary
	hall_site = _xz(settlement.town_hall)
	settlement_quest = settlement.quest
	ground.pads.append(Vector4(hall_site.x, hall_site.y, 12.4, PAD.town.y))
	for plot: Array in settlement.housing_row:
		var at := _xz(plot)
		housing_sites.append(at)
		ground.pads.append(Vector4(at.x, at.y, 4.3, PAD.town.y))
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
		if view == "hall" or view == "hall-inside":
			hall_referred = true
			var entrance := hall_point(Vector3(2.8, 0, 12.6) if view == "hall" else Vector3(0.0, 0, 1.9))
			ground.update_center(Vector2(entrance.x, entrance.z))
			ground.step()
			player.global_position = entrance + Vector3.UP * 0.65
			player.cam_distance = 7.5 if view == "hall" else 4.5
			player.cam_pitch = -0.11
			player.face(-1.32 if view == "hall" else -PI * 0.5)
			_message_time = 0.0
		elif view == "forge":
			var at := crafting.forge + Vector2(-3, -5)
			ground.update_center(at)
			ground.step()
			player.global_position = Vector3(at.x, ground.surface_height(at) + 0.65, at.y)
			player.cam_distance = 6.4
			player.cam_pitch = -0.21
			player.face(-2.10)
			_message_time = 0.0
		elif view == "ridge":
			var at := ridge_site + Vector2(2.2, 3.7)
			ground.update_center(at)
			ground.step()
			player.global_position = Vector3(at.x, ground.surface_height(at) + 0.9, at.y)
			player.cam_distance = 5.6
			player.cam_pitch = -0.30
			player.face(0.54)
			_message_time = 0.0
		elif view == "pass" or view == "approach":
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
	player.max_distance = 5.2 if inside_hall(at) else 16.0
	for id: String in crafting.advance(delta):
		if is_instance_valid(gather_props.get(id)):
			gather_props[id].visible = true
	_message_time = maxf(0.0, _message_time - delta)
	if not settlement_found and at.distance_to(points.town) < 23.0:
		settlement_found = true
		header.text = "THE CROSSING   /   " + territory_name.to_upper()
		tracker.show()
		_say("A settlement. Someone here might know where you landed.")
	if stage == 0:
		if settlement_found:
			tracker.text = "Meet the steward in Town Hall" if hall_referred else "Speak with the settlement watch"
	elif stage < ACTION.size():
		var id: String = ORDER[stage + 1]
		tracker.text = "%s · %s   ·   %d m" % [str(settlement_quest.label), ACTION[stage], roundi(at.distance_to(points[id]))]
	else:
		tracker.text = str(settlement_quest.label) + "  ·  Complete"
	var near := nearby_id()
	if _message_time > 0.0:
		prompt.text = _message
	elif near != "":
		var label := str(CLUE_PROMPTS.get(near, LABELS.get(near, "")))
		if near == "ridge_cache":
			label = "Inspect empty cache" if cache_looted else "Search the ridge cache"
		elif near == "steward":
			label = "Speak with the Town Steward"
		elif near == "forge":
			label = "Use the forge"
		elif crafting.nodes.has(near):
			label = "Gather " + crafting.item_name(str(crafting.nodes[near].item))
		prompt.text = "F  •  %s" % label
	else:
		prompt.text = ""
	notice.visible = not prompt.text.is_empty()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(forge_menu) or not forge_menu.visible:
		return
	var key := event as InputEventKey
	var escape: bool = key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE
	if escape or event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		_close_forge()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if forge_menu.visible:
		return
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
	var clerk := hall_point(TownHall.STEWARD)
	if inside_hall(at) and _within(at, p.y, Vector2(clerk.x, clerk.z), 2.5):
		return "steward"
	if _within(at, p.y, crafting.forge, 3.0):
		return "forge"
	if at.distance_to(ridge_site) <= 3.2 and absf(p.y - ground.surface_height(ridge_site)) <= 2.0:
		return "ridge_cache"
	for id: String in clue_points:
		var c := clue_points[id]
		if at.distance_to(c) <= 3.2 and absf(p.y - ground.height(c)) <= 2.5:
			return id
	for id: String in crafting.nodes:
		if not crafting.cooldown.has(id) and _within(at, p.y, crafting.node_at(id), 2.8):
			return id
	return ""


func _within(at: Vector2, y: float, target: Vector2, reach: float) -> bool:
	return at.distance_squared_to(target) <= reach * reach and absf(y - ground.surface_height(target)) <= 2.25


func interact_nearest() -> bool:
	var id := nearby_id()
	if id == "":
		return false
	if id == "forge":
		_open_forge()
		return true
	if crafting.nodes.has(id):
		_say(crafting.gather(id))
		if is_instance_valid(gather_props.get(id)):
			gather_props[id].visible = false
		_refresh_pack()
		return true
	if id == "ridge_cache":
		if cache_looted:
			_say("Only dust remains in the cache.")
			return true
		cache_looted = true
		crafting.grant("rations", 2)
		crafting.grant("ridge_quartz", 1)
		if is_instance_valid(cache_lid):
			cache_lid.rotation.x = 1.18
		_refresh_pack()
		_say("Something survived in the cache: 2 Travel Rations and 1 Ridge Quartz.")
		return true
	if CLUE_TEXT.has(id):
		_say(str(CLUE_TEXT[id]), 7.5)
		return true
	match id:
		"town":
			if stage == 0:
				hall_referred = true
				_say("Settlement Watch: " + str(settlement_quest.watch), 8.0)
			else:
				_say("Settlement Watch: The waystone is up the north road.")
		"steward":
			if stage == 0:
				hall_referred = true
				stage = 1
				_say("Town Steward: " + str(settlement_quest.steward), 10.0)
			elif stage == 3:
				_say(str(settlement_quest.complete))
			else:
				_say("Town Steward: Follow the road out of town. Look for the waystone and the old fort.")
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
				_say(str(settlement_quest.complete), 8.0)
			else:
				_say("The waystone is lit. Survivors can follow the road back to town.")
	return true


func spot(id: String) -> Vector3:
	var p := points[id]
	return Vector3(p.x, ground.height(p), p.y)


func hall_point(local: Vector3) -> Vector3:
	return Vector3(hall_site.x, ground.height(hall_site), hall_site.y) + local.rotated(Vector3.UP, HALL_YAW)


func inside_hall(at: Vector2) -> bool:
	var local := Vector3(at.x - hall_site.x, 0, at.y - hall_site.y).rotated(Vector3.UP, -HALL_YAW)
	return absf(local.x) < TownHall.HALF.x - 0.2 and absf(local.z) < TownHall.HALF.y - 0.15


func _return_to_checkpoint(reason: String) -> void:
	ground.update_center(points[checkpoint])
	ground.step()
	player.global_position = spot(checkpoint) + Vector3.UP * 0.55
	player.velocity = Vector3.ZERO
	_say(reason)


func _detail_chunk(key: Vector2i, parent: Node3D) -> void:
	_clue_detail(key, parent)
	if Ground.key_at(hall_site) == key:
		var hall_root := _ground_prop(parent, hall_site, "TownHall")
		hall_root.rotation.y = HALL_YAW
		hall.build(hall_root)
	for n in range(housing_sites.size()):
		var plot := housing_sites[n]
		if Ground.key_at(plot) == key:
			art.housing_plot(_ground_prop(parent, plot, "Plot%d" % [n + 1]), n == 0)
	if Ground.key_at(crafting.forge) == key:
		art.forge(_ground_prop(parent, crafting.forge, "CraftingForge"))
	for id: String in crafting.nodes:
		var at := crafting.node_at(id)
		if Ground.key_at(at) == key:
			var prop := _ground_prop(parent, at, id)
			art.gathering_prop(prop, str(crafting.nodes[id].item))
			prop.visible = not crafting.cooldown.has(id)
			gather_props[id] = prop
	if Ground.key_at(ridge_site) == key:
		cache_lid = art.ridge_camp(_ground_prop(parent, ridge_site, "RidgeCamp"), cache_looted)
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
	if at.distance_to(hall_site) < 9.2:
		return true
	for plot: Vector2 in housing_sites:
		if at.distance_to(plot) < 3.4:
			return true
	if at.distance_to(points.town) < 22.5 or _near_landmark(at, 10.0) or at.distance_to(ridge_site) < 8.2 or ground.ridge_profile(at).x < 4.6:
		return true
	for id: String in crafting.nodes:
		if at.distance_to(crafting.node_at(id)) < 3.5:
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
	loot_label = UIKit.label("", 18, UIKit.GOLD_LIGHT)
	labels.add_child(loot_label)
	loot_label.hide()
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
	_build_forge(root)


func _build_forge(root: Control) -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.035, 0.027, 0.022, 0.65)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	forge_menu = backdrop
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)
	var panel := UIKit.panel(26)
	panel.custom_minimum_size = Vector2(590, 0)
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	body.add_child(UIKit.label("WESTERN LANDING FORGE", 30, UIKit.GOLD, UIKit.display(700)))
	body.add_child(UIKit.label("Work with materials carried in your expedition pack.", 19, UIKit.MUTED))
	for id: String in crafting.recipes:
		var item := str(crafting.recipes[id].item)
		var btn := Button.new()
		btn.text = "Craft " + crafting.item_name(item)
		btn.pressed.connect(_at_forge_craft.bind(id))
		body.add_child(btn)
		recipe_buttons[id] = btn
		var cost := UIKit.label("", 18, UIKit.TEXT)
		body.add_child(cost)
		recipe_costs[id] = cost
	forge_feedback = UIKit.label("", 20, UIKit.GOLD_LIGHT)
	body.add_child(forge_feedback)
	var close := Button.new()
	close.text = "Leave forge   ·   Esc"
	close.pressed.connect(_close_forge)
	body.add_child(close)
	forge_menu.hide()


func _open_forge() -> void:
	if not is_instance_valid(player):
		return
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	player.velocity = Vector3.ZERO
	forge_feedback.text = ""
	_refresh_recipes()
	forge_menu.show()


func _close_forge() -> void:
	forge_menu.hide()
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)


func _at_forge_craft(id: String) -> void:
	var p := player.global_position
	if not forge_menu.visible or not _within(Vector2(p.x, p.z), p.y, crafting.forge, 3.3):
		return
	if crafting.craft(id):
		forge_feedback.text = "Added to pack: " + crafting.item_name(str(crafting.recipes[id].item))
		_refresh_pack()
	else:
		forge_feedback.text = "You don't have all of the materials."
	_refresh_recipes()


func _refresh_recipes() -> void:
	for id: String in recipe_buttons:
		recipe_buttons[id].disabled = not crafting.can_craft(id)
		recipe_costs[id].text = crafting.costs_text(id)


func _refresh_pack() -> void:
	var contents := crafting.owned_text()
	loot_label.text = "Pack  •  " + contents
	loot_label.visible = not contents.is_empty()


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
