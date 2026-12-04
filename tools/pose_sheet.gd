extends SceneTree
## Renders a character's animation clips as a contact sheet: one row per clip, a few frames
## across each, seen from the side, to check what a clip does before wiring it in.
##   godot --path . -s res://tools/pose_sheet.gd -- res://path/model.glb out.png [Clip,Clip,...] [frames] [from] [to]
## With no clip list every clip is drawn; "-" draws the rest pose. Clip names are the
## AnimationPlayer's. weapon=<class>|<item name> anywhere puts that weapon in the hand
## (weapon=ranger|Worn Bow), or on the back with |back on the end. from/to (seconds)
## draw only that stretch of each clip. with=res://clip.res adds a clip saved on its own
## (one made by tools/borrow_clip.gd), drawn by its file name.

const CELL := 220


func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	var weapon := ""
	var extra := ""
	for a in args.duplicate():
		if String(a).begins_with("weapon="):
			weapon = String(a).substr(7)
			args.erase(a)
		elif String(a).begins_with("with="):
			extra = String(a).substr(5)
			args.erase(a)
	var model: Node3D = load(args[0]).instantiate()
	var anim := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if extra != "":
		var res = load(extra)
		if res is AnimationLibrary:  # a <model>_moves.res: all its clips
			for n in res.get_animation_list():
				if not anim.get_animation_library("").has_animation(n):
					anim.get_animation_library("").add_animation(n, res.get_animation(n))
		else:
			anim.get_animation_library("").add_animation(StringName(extra.get_file().get_basename()), res)
	var clips: Array = Array(anim.get_animation_list())
	if args.size() > 2 and args[2] != "":
		clips = args[2].split(",")
	var frames := int(args[3]) if args.size() > 3 else 6
	var from := float(args[4]) if args.size() > 4 else 0.0
	var to := float(args[5]) if args.size() > 5 else -1.0

	var vp := SubViewport.new()
	vp.size = Vector2i(CELL, CELL)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.transparent_bg = false
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.82, 0.85, 0.88)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	vp.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(8, 8)
	floor_mesh.mesh = plane
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.55, 0.58, 0.6)
	floor_mesh.material_override = fm
	vp.add_child(floor_mesh)
	vp.add_child(model)
	# Meshy creatures are centred on their middle: stand them on the floor
	var low_y := 0.0
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		low_y = minf(low_y, (mi as MeshInstance3D).get_aabb().position.y)
	model.position.y = -low_y
	if weapon != "":
		await process_frame
		var wp = load("res://scripts/characters/weapons.gd")
		if weapon.get_slice("|", 2) == "back":
			wp.stow(model, weapon.get_slice("|", 0), {"name": weapon.get_slice("|", 1)})
		else:
			wp.attach(model, weapon.get_slice("|", 0), {"name": weapon.get_slice("|", 1)})
	var cam := Camera3D.new()
	vp.add_child(cam)
	await process_frame
	# three-quarter view from the model's right-front: the model faces +Z
	cam.fov = 40.0
	cam.look_at_from_position(Vector3(2.5, 1.35, 2.1), Vector3(0, 0.9, 0), Vector3.UP)
	await process_frame

	var sheet := Image.create(CELL * frames, CELL * clips.size(), false, Image.FORMAT_RGBA8)
	for row in clips.size():
		var clip := String(clips[row])
		if clip == "-":  # the rest pose, no clip playing
			anim.stop()
			if anim.has_animation("RESET"):
				anim.play("RESET")
			for sk in model.find_children("*", "Skeleton3D", true, false):
				(sk as Skeleton3D).reset_bone_poses()
			await process_frame
			await RenderingServer.frame_post_draw
			var rest_img := vp.get_texture().get_image()
			rest_img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(rest_img, Rect2i(0, 0, CELL, CELL), Vector2i(0, row * CELL))
			continue
		if not anim.has_animation(clip):
			push_error("no clip " + clip)
			continue
		var length := anim.get_animation(clip).length
		anim.play(clip)
		for col in frames:
			var end := length if to < 0.0 else minf(to, length)
			var t := from + (end - from) * col / maxf(frames - 1, 1)
			anim.seek(t, true)
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(img, Rect2i(0, 0, CELL, CELL), Vector2i(col * CELL, row * CELL))
		print("%-30s %.2fs" % [clip, length])
	sheet.save_png(args[1])
	print("wrote ", args[1])
	quit()
