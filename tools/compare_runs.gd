extends SceneTree
## Four run cycles side by side, each played by the game's own animator with the warrior's axe:
## the hero moves at the run speed and the clip is sped up or slowed to match, so you see any
## foot sliding on the checkered ground. For picking a run clip; record it with --write-movie.
##
##   godot --path . -s res://tools/compare_runs.gd -- model.glb [--labels=A,B] clip:natural_speed ...
##
## natural_speed is how fast the clip's feet move along the ground (m/s) at 1x (stance
## "run_speed").

const RUN_SPEED := 5.6

var _runners := []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var model_path: String = args[0] if args.size() > 0 else "res://assets/characters/good/valorian/valorian_male_v04.glb"
	var clips := []
	# --labels=Before,After names the views
	var labels: PackedStringArray = []
	for a in args.slice(1):
		if a.begins_with("--labels="):
			labels = a.trim_prefix("--labels=").split(",")
			continue
		var p: PackedStringArray = a.split(":")
		clips.append([p[0], float(p[1])])
	# the project draws the UI at its design size (canvas_items stretch), whatever the window is
	var screen := Vector2(root.content_scale_size)
	if screen == Vector2.ZERO:
		screen = Vector2(1280, 720)

	# the shared world: ground, sun, sky
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#6f9fd8")
	sm.sky_horizon_color = Color("#c9dcef")
	sm.ground_horizon_color = Color("#c9dcef")
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.8
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 40, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 2000)
	ground.mesh = pm
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, Color("#55683c") if ((x / 32) + (y / 32)) % 2 == 0 else Color("#647a48"))
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = ImageTexture.create_from_image(img)
	gm.uv1_scale = Vector3(200, 1000, 1)  # 2 m squares
	gm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	ground.material_override = gm
	ground.position = Vector3(0, 0, 500)
	world.add_child(ground)

	# a 2x2 grid of views, one runner each, all in the same world, 300 m apart so no view shows
	# another runner
	var weapons = load("res://scripts/characters/weapons.gd")
	var animator_script = load("res://scripts/characters/combat_animator.gd")
	var stance: Dictionary = root.get_node("GameData").animations.stance
	var saved := stance.duplicate(true)
	for i in clips.size():
		var lane := Vector3(0, 0, i * 300.0)
		var m: Node3D = load(model_path).instantiate()
		world.add_child(m)
		m.position = lane
		await process_frame
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var rate: float = RUN_SPEED / float(clips[i][1])
		stance.run = clips[i][0]
		stance.run_speed = float(clips[i][1])
		var anim = animator_script.build(m, ap)
		stance.clear()
		stance.merge(saved)
		weapons.attach(m, "warrior")
		# two runners side by side at full height, or up to four in a 2x2 grid
		var cell := Vector2(screen.x / 2.0, screen.y) if clips.size() <= 2 else screen / 2.0
		var corner := Vector2((i % 2) * cell.x, (i / 2) * cell.y)
		var box := SubViewportContainer.new()
		box.stretch = true
		box.position = corner
		box.size = cell
		root.add_child(box)
		var vp := SubViewport.new()
		vp.size = Vector2i(cell)
		box.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 40
		vp.add_child(cam)
		var label := Label.new()
		label.text = "%s   (played at %.2fx)" % [clips[i][0], rate]
		if i < labels.size():
			label.text = labels[i] + ":  " + label.text
		label.add_theme_font_size_override("font_size", int(screen.y / 32.0))
		label.add_theme_color_override("font_color", Color.WHITE)
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 6)
		label.position = corner + Vector2(14, 8)
		root.add_child(label)
		_runners.append({"model": m, "cam": cam, "lane": lane, "anim": anim})


func _process(delta: float) -> bool:
	for r in _runners:
		var m: Node3D = r.model
		m.position.z += RUN_SPEED * delta
		r.anim.tick(delta, RUN_SPEED, false, false)
		var cam: Camera3D = r.cam
		var at := m.position + Vector3(0, 1.0, 0)
		cam.look_at_from_position(m.position + Vector3(4.2, 1.5, 1.6), at)
	return false
