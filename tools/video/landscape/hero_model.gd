extends SceneTree
## One large three-quarter render of a model on a transparent background, for the video's how-it-works card.
##   godot --path . -s /tmp/yl/hero_model.gd -- res://path/model.glb out.png

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var model: Node3D = load(args[0]).instantiate()
	var box := AABB()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).mesh.get_aabb()
		box = box.merge(b) if box.size != Vector3.ZERO else b
	var vp := SubViewport.new()
	vp.size = Vector2i(900, 900)
	pass
	pass
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.105, 0.115, 0.15)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.55
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.15
	vp.add_child(sun)
	vp.add_child(model)
	var cam := Camera3D.new()
	cam.fov = 32
	vp.add_child(cam)
	var center := box.get_center()
	var dir := Vector3(-0.55, 0.32, -1.0).normalized()  # three-quarter view from the back left, where the bucket shows
	await process_frame
	cam.position = center + dir * box.size.length() * 1.75
	cam.look_at(center, Vector3.UP)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(args[1])
	quit()
