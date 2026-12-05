extends SceneTree
## godot --headless --path . --fixed-fps 60 -s res://tests/west_coast_smoke.gd
const SCENE := "res://scenes/frontier/west_coast.tscn"

var world: Node3D
var ok := true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	world = (load(SCENE) as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for i in range(32):
		await physics_frame
	_expect(world.player.is_on_floor(), "Traveler spawned on solid beach")
	_expect(world.stage == 0 and world.checkpoint == "wreck", "Correct starting objective")
	_expect(world.player.model != null, "Existing hero controller and model")
	var start_chunk: Vector2i = world.ground.key_at(world.points.wreck)
	var targets := {"town": 1, "shrine": 2, "fort": 3}
	for i in range(1, world.ground.route.size()):
		var point: Vector2 = world.ground.route[i]
		if not await _walk(point):
			_expect(false, "Reached trail waypoint %d" % i)
			quit(1)
			return
		for id: String in targets:
			if point.is_equal_approx(world.points[id]):
				await _press(KEY_F)
				_expect(world.stage == targets[id], "%s responds to F in the right order" % id)
	_expect(not world.ground.chunks.has(start_chunk), "Beach chunk unloaded several sectors inland")
	_expect(world.ground.chunks.size() <= 49, "Streaming resident window stays bounded")
	_expect(world.checkpoint == "shrine", "Shrine became the session checkpoint")
	await _press(KEY_R)
	var here: Vector3 = world.player.global_position
	_expect(Vector2(here.x, here.z).distance_to(world.points.shrine) < 0.5, "R returns to the attuned shrine")
	_expect(world.stage == 3, "Recall retains route progress")
	print("Western Landing smoke: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _walk(to: Vector2) -> bool:
	world.player.use_autopilot = true
	for i in range(770):
		var p: Vector3 = world.player.global_position
		var delta := to - Vector2(p.x, p.z)
		if delta.length() < 0.65:
			world.player.autopilot = Vector3.ZERO
			await physics_frame
			return true
		world.player.autopilot = Vector3(delta.x, 0, delta.y).normalized()
		await physics_frame
	var p: Vector3 = world.player.global_position
	push_error("Stuck at %s going to %s" % [str(p), str(to)])
	return false


func _press(key: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	await process_frame
	var release := InputEventKey.new()
	release.physical_keycode = key
	Input.parse_input_event(release)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		ok = false
		push_error(label)
	else:
		print("OK: " + label)
