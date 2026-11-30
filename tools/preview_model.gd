extends SceneTree
## Renders a model from the front (+Z, the way kit pieces face), the right side and above,
## to check which way a new model faces before it goes in the game.
##   godot --path . -s res://tools/preview_model.gd -- res://path/model.glb out.png

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var model: Node3D = load(args[0]).instantiate()
	var box := AABB()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		box = box.merge((mi as MeshInstance3D).mesh.get_aabb()) if box.size != Vector3.ZERO else (mi as MeshInstance3D).mesh.get_aabb()
	var shots: Array[Image] = []
	var center := box.get_center()
	var r := box.size.length()
	for dir in [Vector3(0, 0.25, 1), Vector3(1, 0.25, 0), Vector3(0, 1, 0.001), Vector3(0, 0.25, -1)]:
		var vp := SubViewport.new()
		vp.size = Vector2i(480, 480)
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.own_world_3d = true
		root.add_child(vp)
		var env := WorldEnvironment.new()
		env.environment = Environment.new()
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.85, 0.87, 0.9)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color.WHITE
		env.environment.ambient_light_energy = 0.6
		vp.add_child(env)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-50, 30, 0)
		vp.add_child(sun)
		vp.add_child(model.duplicate())
		var cam := Camera3D.new()
		vp.add_child(cam)
		cam.position = center + dir.normalized() * r * 1.1
		cam.look_at(center, Vector3.UP if absf(dir.y) < 0.9 else Vector3(0, 0, -1))
		shots.append(null)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		shots[-1] = vp.get_texture().get_image()
	var sheet := Image.create(1920, 480, false, Image.FORMAT_RGBA8)
	for i in shots.size():
		shots[i].convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(shots[i], Rect2i(0, 0, 480, 480), Vector2i(i * 480, 0))
	sheet.save_png(args[1])
	print("front (+Z) | right (+X) | top | back: ", args[1])
	quit()
