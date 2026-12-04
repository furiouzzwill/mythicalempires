extends SceneTree
## Shows a hero's weapon from four sides (front, his right, back, his left), close on the
## upper body, to check how it sits: in the hand, or on the back out of a fight.
##   godot --path . -s res://tools/gear_check.gd -- out.png class=ranger [sex=male] [where=back|hand]
##         [item=Worn Bow] [clip=Idle] [at=0.5] [race=valoria] [near=1.6] [y=1.15]
## clip/at pose the body with a clip at that time (seconds); with no clip, its idle at 0.5 s.

const CELL := 420


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var opt := {"class": "warrior", "sex": "male", "where": "back", "item": "", "clip": "", "at": "0.5",
		"race": "valoria", "near": "1.6"}
	var out := "/tmp/gear_check.png"
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			opt[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
		else:
			out = a
	var gs = root.get_node("GameState")
	# the body as the game builds it (sized for its race, with any moves it borrows)
	var model: Node3D = gs.build_body({"race": opt.race, "sex": opt.sex, "class": opt["class"]})

	var vp := SubViewport.new()
	vp.size = Vector2i(CELL, CELL)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.8, 0.83, 0.86)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	vp.add_child(sun)
	vp.add_child(model)

	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip: String = opt.clip
	if clip == "":
		for c in HeroAnimator.IDLE_CLIPS:
			if anim.has_animation(c):
				clip = c
				break
	anim.play(clip)
	anim.seek(float(opt.at), true)
	anim.pause()
	await process_frame
	var wp = load("res://scripts/characters/weapons.gd")
	var item := {"name": opt.item} if opt.item != "" else {}
	# a race's own weapon for the class (a dwarf Runesmith's hammer), as the game shows it
	var kit: Dictionary = root.get_node("GameData").class_for(opt.race, opt["class"]).get("weapon", {})
	if not kit.is_empty():
		item["base"] = kit.type
		item["mat"] = wp.look_of(item).mat
		opt["class"] = kit.get("models", opt["class"])
	if opt.where == "back":
		wp.stow(model, opt["class"], item)
	else:
		wp.attach(model, opt["class"], item)
	await process_frame
	await process_frame

	var cam := Camera3D.new()
	cam.fov = 38.0
	vp.add_child(cam)
	var near := float(opt.near)
	var look := Vector3(0, float(opt.get("y", "1.15")), 0)
	var sheet := Image.create(CELL * 4, CELL, false, Image.FORMAT_RGBA8)
	# the model faces +Z: front, his right (-X), back, his left (+X)
	var dirs := [Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, 0, -1), Vector3(1, 0, 0)]
	for i in 4:
		cam.look_at_from_position(look + dirs[i] * near * 2.0 + Vector3(0, 0.15, 0), look, Vector3.UP)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(0, 0, CELL, CELL), Vector2i(i * CELL, 0))
	sheet.save_png(out)
	print("wrote ", out)
	quit()
