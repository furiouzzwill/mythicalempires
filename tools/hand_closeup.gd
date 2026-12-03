extends SceneTree
## Close-ups of the right hand holding the class's weapon, to check the grip: one picture per
## clip and moment, camera on the hand.
##   godot --path . --rendering-driver opengl3 -s res://tools/hand_closeup.gd -- out.png item clip@time ...
## item: e.g. Worn_Axe, or none for the fist alone. Writes a sheet of 320x320 cells, three views
## per moment, from the hand's own sides: the palm, the fingertips, and along the haft.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var item := {"name": args[1].replace("_", " ")}
	var shots := args.slice(2)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#c9d3dc")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#d0d6dc")
	e.ambient_light_energy = 1.0
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	world.add_child(sun)
	var m: Node3D = load("res://assets/characters/good/valorian/valorian_male_warrior_v01.glb").instantiate()
	world.add_child(m)
	await process_frame
	var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	if args[1] == "none":
		sk.add_child(load("res://scripts/characters/grip_fist.gd").make(sk))
	else:
		load("res://scripts/characters/weapons.gd").attach(m, "warrior", item)
	var hand := sk.find_bone("mixamorig_RightHand")
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 320)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.world_3d = root.world_3d
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 40
	vp.add_child(cam)
	var sheet := Image.create(320 * shots.size(), 960, false, Image.FORMAT_RGB8)
	for i in shots.size():
		var clip: String = shots[i].get_slice("@", 0)
		var t := float(shots[i].get_slice("@", 1))
		ap.play(clip)
		ap.seek(t, true)
		ap.pause()
		for view in 3:
			await process_frame
			var hx: Transform3D = sk.global_transform * sk.get_bone_global_pose(hand)
			var hp: Vector3 = hx * Vector3(0, 0.09, 0)
			var local: Vector3 = [Vector3(-1, 0.15, 0.1), Vector3(-0.2, 1, 0.1), Vector3(-0.3, 0.15, 1)][view]
			var dir: Vector3 = (hx.basis * local).normalized()
			var up: Vector3 = (hx.basis * (Vector3(0, 0, 1) if view == 1 else Vector3(0, 1, 0))).normalized()
			cam.look_at_from_position(hp + dir * 0.28, hp, up)
			await process_frame
			await process_frame
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(img, Rect2i(0, 0, 320, 320), Vector2i(i * 320, view * 320))
	sheet.save_png(out)
	print("wrote ", out)
	quit()
