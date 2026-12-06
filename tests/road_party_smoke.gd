extends SceneTree
## Start twice: -- --party-test=host [--port=24680], then -- --party-test=guest.
const PARTY := "res://scenes/playtest/road_party.tscn"
var _root: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var mode := _arg("party-test")
	var port_arg := _arg("port")
	var port := 24680 if port_arg.is_empty() else int(port_arg)
	if mode not in ["host", "guest"]:
		quit(2)
		return
	var state := root.get_node("GameState")
	state.character = {"name": "Amber" if mode == "host" else "Rowan", "race": "valoria",
		"side": "good", "sex": "male" if mode == "host" else "female", "class": "warrior",
		"playtest_palette": "moss" if mode == "host" else "ember"}
	change_scene_to_file(PARTY)
	await scene_changed
	_root = current_scene
	var up: bool
	if mode == "host":
		up = _root.host_party(port, "127.0.0.1")
	else:
		up = _root.join_party("127.0.0.1", port)
	if not up:
		push_error("Could not open party: " + mode)
		quit(1)
		return
	print("READY: " + mode)
	if not await _until(func(): return _root._profiles.size() == 2 and _root._remotes.size() == 1):
		push_error("A second real peer never appeared")
		quit(1)
		return
	var user := _root.get("_local") as CharacterBody3D
	var other = _root._remotes.values()[0]
	if not await _until(func(): return other.visible):
		push_error("Remote player never appeared on the road")
		quit(1)
		return
	var old_z: float = other.position.z
	user.set("use_autopilot", true)
	user.set("autopilot", Vector3(0, 0, 1))
	user.set("auto_mode", "walk")
	while user.global_position.z < 67.6:
		await physics_frame
	user.set("autopilot", Vector3.ZERO)
	if not await _until(func(): return _root._complete and other.position.z > old_z + 3.0):
		push_error("Remote motion or the shared checkpoint did not replicate")
		quit(1)
		return
	print("PASS: %s sees the other player move; the road checkpoint is shared" % mode)
	if mode == "guest":
		await create_timer(0.8).timeout
		_root._reset_peer()
		await create_timer(0.25).timeout
	else:
		if not await _until(func(): return _root._profiles.size() == 1 and _root._remotes.is_empty()):
			push_error("Guest departure was not removed from the host")
			quit(1)
			return
		print("PASS: Host stays on the road after the guest leaves")
	quit(0)


func _until(predicate: Callable, seconds: float = 25.0) -> bool:
	var limit := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < limit:
		if predicate.call():
			return true
		await process_frame
	return false


static func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return ""
