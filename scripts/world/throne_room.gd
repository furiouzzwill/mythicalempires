extends Node3D
## King Aldric's throne room, through the castle gate on the hill above Valoria.
## Walk back out through the great doors to return outside the gate.
##
## Valoria's gameplay layer runs here too, for the King: he's the "aldric" person in
## data/valorian_fields.json (marked "in": "throne_room") and takes the last quest, An
## Audience with the King. In the castle demo, or with --nogameplay, he stands as before
## (KingAldric) and just greets you.

const VALORIA := "res://scenes/valoria.tscn"
## Where you come out: on the royal road just outside the castle gate, facing the city.
const OUTSIDE := {"pos": Vector3(0, 0, -169.5), "yaw": PI}

var player: Player
var hud: WorldHud
var points := {}
var doors: Array = []
var interactor: Interactor
var gameplay: Gameplay
var terrain = null  # a flat floor: the gameplay layer stands people at their own heights
var place_tag := "throne_room"


func _ready() -> void:
	_build_environment()
	var inst: Node3D = load("res://assets/world/valoria/throne_room.glb").instantiate()
	add_child(inst)
	MaterialLibrary.apply_to_scene(inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = (mi as MeshInstance3D).mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	var m := KitBuilding.meta("throne_room")
	KitBuilding.add_lights(self, inst.transform, m)
	points = KitBuilding.points(inst.transform, m)
	doors = KitBuilding.add_doors(self, inst.transform, m)
	KitBuilding.trigger(self, points.exit + Vector3(0, 1.5, 0), Vector3(6, 4, 2.4), _on_exit)
	_spawn_player()
	hud = WorldHud.new()
	add_child(hud)
	hud.setup(GameState.current())
	hud.show_zone(m.get("title", ""), m.get("sub", ""))
	interactor = Interactor.new(player, hud)
	add_child(interactor)
	if GameState.demo == "" and _arg("nogameplay") == "":
		# King Aldric on the dais before his throne, with quests (scripts/gameplay)
		FieldsData.use(FieldsData.PATH)
		gameplay = Gameplay.new()
		add_child(gameplay)
		gameplay.attach(self)
	else:
		# King Aldric stands on the dais before his throne, facing the doors
		var king := KingAldric.new()
		king.name = "KingAldric"
		king.hud = hud
		add_child(king)
		king.position = Vector3(0, 0.9, -13.6)
	if GameState.demo == "castle":
		_start_demo()
	_apply_test_args()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.58, 0.52)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.06
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# soft daylight from the tall windows
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-38, 70, 0)
	fill.light_color = Color(0.82, 0.88, 1.0)
	fill.light_energy = 0.35
	add_child(fill)


func _spawn_player() -> void:
	player = Player.new()
	player.position = points.spawn + Vector3(0, 0.2, 0)
	player.max_distance = 7.0
	add_child(player)
	player.set_model(GameState.build_body(GameState.current()))
	var label := Label3D.new()
	label.text = GameState.current().get("name", "")
	label.font = UIKit.display(700)
	label.font_size = 40
	label.pixel_size = 0.0035
	label.modulate = UIKit.GOLD_LIGHT
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = player.tag_height()
	player.add_child(label)
	player.face(0.0)
	GameState.spawn = {}


## Logging out in here, you come back just outside the gate.
func save_spot() -> Dictionary:
	return OUTSIDE.duplicate()


## No monsters in the King's hall.
func is_safe_spot(_p: Vector3) -> bool:
	return true


func _on_exit(body: Node3D) -> void:
	if body == player and not GameState.is_travelling():
		GameState.travel(VALORIA, OUTSIDE)


func _start_demo() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	hud.hide_help()
	player.cam_distance = 5.2
	player.cam_pitch = -0.12
	add_child(DemoPilot.new(player, [
		["wait", 1.0], ["go", points.mid, 1.0], ["go", points.throne_view, 0.35],
		["face", points.throne_look, 1.5], ["look", 0.0, 2.5, 0.14, 6.5],
		["look", PI, 1.4, -0.15, 5.2], ["go", points.mid, 1.0], ["go", Vector3(0, 0, points.spawn.z + 1.9), 0.35, 0.2],
		["wait", 0.4], ["call", interactor.use], ["wait", 1.3], ["go", points.exit, 1.0], ["wait", 30.0],
	]))


# ---------------------------------------------------------------- test hooks

func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


## --view=<spot>:<look-at spot> (e.g. throne_view:throne_look), --hideplayer=1, --nohud,
## --nogameplay and --shot=<png path>
func _apply_test_args() -> void:
	var view := _arg("view").split(":")
	if view.size() == 2 and points.has(view[0]) and points.has(view[1]):
		var at: Vector3 = points[view[0]]
		var to: Vector3 = points[view[1]] - at
		player.global_position = at + Vector3(0, 0.2, 0)
		player.face(atan2(-to.x, -to.z))
		player.cam_pitch = -0.05
		player.cam_distance = 6.5
	if _arg("nohud") != "":  # for filming
		hud.visible = false
		if gameplay:
			gameplay.hud.visible = false
	if _arg("hideplayer") != "":  # for close-ups of the hall
		player.model.visible = false
		for n in player.get_children():
			if n is Label3D:
				n.visible = false
	var shot := _arg("shot")
	if shot != "":
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		print("saved screenshot: ", shot)
		get_tree().quit()
