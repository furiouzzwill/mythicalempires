extends SceneTree
## A contact sheet of a rigged model's animations: one row per clip, a few moments across
## each, so you can see what every clip is before wiring it into the game.
##   godot --path . --rendering-driver opengl3 -s res://tools/preview_clips.gd -- res://path/model.glb out.png [frames] [only,these,clips] [class]
## With a class (e.g. warrior) the class's weapon goes in the right hand and the view is closer;
## class:item shows that item's model instead (e.g. warrior:Worn_Mace).
## Writes out.png (and out_2.png, out_3.png... when there are many clips, 8 rows a sheet).

const CELL := Vector2i(240, 280)
const ROWS_PER_SHEET := 8


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var model: Node3D = load(args[0]).instantiate()
	var out: String = args[1]
	var frames := int(args[2]) if args.size() > 2 else 6
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clips: Array = Array(anim.get_animation_list())
	if args.size() > 3 and args[3] != "all":
		clips = Array(args[3].split(","))
	var close := false
	if args.size() > 4:
		var who: PackedStringArray = args[4].split(":")
		var item := {"name": who[1].replace("_", " ")} if who.size() > 1 else {}
		load("res://scripts/characters/weapons.gd").attach(model, who[0], item)
		close = true
	var vp := SubViewport.new()
	vp.size = CELL
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.82, 0.84, 0.87)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	vp.add_child(sun)
	vp.add_child(model)
	# a floor grid line so jumps and lunges read
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.62, 0.64, 0.6)
	floor_mi.material_override = fm
	vp.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.fov = 50
	vp.add_child(cam)
	if close:
		cam.look_at_from_position(Vector3(1.5, 1.45, 2.3), Vector3(0, 1.0, 0.2), Vector3.UP)
	else:
		cam.look_at_from_position(Vector3(2.2, 1.6, 3.6), Vector3(0, 0.95, 0), Vector3.UP)
	var label := Label.new()
	label.position = Vector2(6, 4)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.1, 0.1, 0.12))
	vp.add_child(label)
	var sheet_i := 0
	for start in range(0, clips.size(), ROWS_PER_SHEET):
		var rows := mini(ROWS_PER_SHEET, clips.size() - start)
		var sheet := Image.create(CELL.x * frames, CELL.y * rows, false, Image.FORMAT_RGBA8)
		for r in rows:
			var clip: String = clips[start + r]
			var a := anim.get_animation(clip)
			anim.play(clip)
			for f in frames:
				var t := a.length * (float(f) + 0.5) / float(frames)
				anim.seek(t, true)
				anim.pause()
				label.text = "%s  %.2f / %.2fs" % [clip, t, a.length] if f == 0 else "%.2fs" % t
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(f * CELL.x, r * CELL.y))
		var path := out if sheet_i == 0 else out.get_basename() + "_%d.png" % (sheet_i + 1)
		sheet.save_png(path)
		print("wrote ", path)
		sheet_i += 1
	quit()
