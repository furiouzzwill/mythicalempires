extends Node3D
## Isolated full-resolution material study. No changes to any game scene.
const SURFACE_SHADER := preload("res://surfaces/fortress_surfaces.gdshader")
var draws: Array[MeshInstance3D] = []
var materials: Array[Material] = []
var patched := true
var caption: Label
func _ready() -> void:
	var scene := load("res://assets/world/frontier/fortress_source.glb") as PackedScene
	if scene == null:
		push_error("Put the original exported GLB at assets/world/frontier/fortress_source.glb and let Godot import it.")
		get_tree().quit(2)
		return
	var model := scene.instantiate() as Node3D
	model.scale = Vector3.ONE * 4
	model.position.y = -3.2
	add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var source := mesh.get_active_material(0) as BaseMaterial3D
		if source == null or source.albedo_texture == null or mesh.mesh.get_surface_count() != 1:
			continue
		var base := source.duplicate() as BaseMaterial3D
		if "--albedo-map" in OS.get_cmdline_user_args():
			base.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mesh.set_surface_override_material(0, base)
			continue
		var finish := ShaderMaterial.new()
		finish.shader = SURFACE_SHADER
		finish.set_shader_parameter("cobble", load("res://surfaces/cobblestone_street_albedo.jpg"))
		finish.set_shader_parameter("earth", load("res://surfaces/dirt_earth_albedo.jpg"))
		finish.set_shader_parameter("cobble_coverage", load("res://surfaces/meshy_fortress_cobble_coverage.png"))
		finish.set_shader_parameter("edge_mask", load("res://surfaces/meshy_fortress_stone_lip_mask.png"))
		finish.set_shader_parameter("curb_join", load("res://surfaces/meshy_fortress_curb_join.png"))
		finish.set_shader_parameter("pave_trim", "--stone-trim" not in OS.get_cmdline_user_args())
		finish.set_shader_parameter("close_curb_seam", "--previous-edge" not in OS.get_cmdline_user_args())
		finish.set_shader_parameter("original_color", source.albedo_texture)
		finish.set_shader_parameter("use_stone_lip", "--roads-only" not in OS.get_cmdline_user_args())
		base.next_pass = finish
		draws.append(mesh)
		materials.append(base)
	patched = "--original-finish" not in OS.get_cmdline_user_args()
	_apply_finish()
	var m := MeshInstance3D.new()
	var floor_geo := PlaneMesh.new()
	floor_geo.size = Vector2(320, 320)
	m.mesh = floor_geo
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("#75876a")
	grass.roughness = 0.96
	m.material_override = grass
	add_child(m)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -32, 0)
	sun.light_color = Color("#fff0d1")
	sun.light_energy = 0.98
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color("#517db4")
	mat.sky_horizon_color = Color("#c2d3df")
	sky.sky_material = mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d9e6f4")
	env.ambient_light_energy = 0.57
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	add_child(cam)
	match _arg("view"):
		"plan":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = 64
			cam.position = Vector3(0, 86, 0)
			cam.look_at(Vector3.ZERO, Vector3.FORWARD)
		"curb":
			cam.fov = 58.0
			cam.position = Vector3(2.65, 6.45, 15.70)
			cam.look_at(Vector3(0.65, 4.65, 9.1))
		"court", "":
			cam.fov = 67.0
			cam.position = Vector3(1.9, 7.2, 16.0)
			cam.look_at(Vector3(0, 6.5, -0.8))
		"gate":
			cam.fov = 63.0
			cam.position = Vector3(-6.5, 2.05, 43)
			cam.look_at(Vector3(0, 6, 12))
		_:
			cam.fov = 47.0
			cam.position = Vector3(-33, 75, 45)
			cam.look_at(Vector3(0, 4, 0))
	cam.current = true
	if _arg("shot") == "":
		var hud := CanvasLayer.new()
		add_child(hud)
		caption = Label.new()
		caption.position = Vector2(20, 18)
		hud.add_child(caption)
		_apply_finish()
		if "--self-test" in OS.get_cmdline_user_args():
			var ok := draws.size() == 1 and materials[0].next_pass != null
			if ok:
				var overlay := materials[0].next_pass as ShaderMaterial
				ok = overlay != null and overlay.get_shader_parameter("curb_join") != null \
					and overlay.get_shader_parameter("pave_trim") == true
			if ok:
				var original_mesh := draws[0].mesh
				patched = false
				_apply_finish()
				ok = draws[0].mesh == original_mesh and draws[0].get_surface_override_material(0) == null
				patched = true
				_apply_finish()
				ok = ok and draws[0].mesh == original_mesh and draws[0].get_surface_override_material(0) == materials[0]
			print("Finish toggle preserves original model: ", ok)
			get_tree().quit(0 if ok else 1)
		return
	await get_tree().create_timer(0.55).timeout
	await RenderingServer.frame_post_draw
	if _arg("shot") != "":
		var err := get_viewport().get_texture().get_image().save_png(_arg("shot"))
		get_tree().quit(0 if err == OK else 1)

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_P:
		patched = not patched
		_apply_finish()
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_V:
		var cam := get_viewport().get_camera_3d()
		if cam != null and cam.position.y < 20:
			cam.position = Vector3(-33, 75, 45)
			cam.look_at(Vector3(0, 4, 0))
		elif cam != null:
			cam.position = Vector3(1.9, 7.2, 16.0)
			cam.look_at(Vector3(0, 6.5, -0.8))

func _apply_finish() -> void:
	for i in range(draws.size()):
		draws[i].set_surface_override_material(0, materials[i] if patched else null)
	if is_instance_valid(caption):
		caption.text = "%s  |  P: compare  •  V: change view" % (
			"CONTINUOUS WORN COBBLE" if patched else "ORIGINAL MESHY FINISH")

static func _arg(key: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--" + key + "="):
			return arg.split("=", true, 1)[1]
	return ""
