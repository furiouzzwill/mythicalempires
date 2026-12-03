class_name DemoPilot
extends Node
## Walks the hero along a list of steps for the walkthrough videos (--demo=... on the command
## line). Steps:
##   ["wait", seconds]
##   ["go", Vector3 target, speed 0..1, stop]  speed 1 runs, about 0.35 walks; stops within
##                                             `stop` metres of the target (default 0.6)
##   ["face", Vector3 target, seconds]         turn the hero and camera toward a spot
##   ["look", yaw, seconds, pitch, distance]   swing the camera
##   ["call", Callable]                       run something (open a door, jump, cast...)
##   ["end"]                                   quit (ends the recording)

var player: Player
var steps: Array = []
## The "go" step turns the camera to follow; off for a fixed side-on view.
var steer_camera := true
var _i := 0
var _t := 0.0


func _init(p: Player, s: Array) -> void:
	player = p
	steps = s
	player.use_autopilot = true


func _process(delta: float) -> void:
	if _i >= steps.size() or player == null:
		return
	var step: Array = steps[_i]
	var p := player.global_position
	match step[0]:
		"go":
			var target: Vector3 = step[1]
			var to := Vector3(target.x - p.x, 0, target.z - p.z)
			if to.length() < (float(step[3]) if step.size() > 3 else 0.6):
				_next()
				return
			var dir := to.normalized()
			player.autopilot = dir * float(step[2])
			# walking backward, the camera keeps looking the way the hero faces
			var yaw := atan2(dir.x, dir.z) if player.auto_mode == "back" else atan2(-dir.x, -dir.z)
			if steer_camera:
				player.cam_yaw = lerp_angle(player.cam_yaw, yaw, 0.05)
		"wait":
			player.autopilot = Vector3.ZERO
			_tick(delta, float(step[1]))
		"face":
			player.autopilot = Vector3.ZERO
			var target: Vector3 = step[1]
			var dir := Vector3(target.x - p.x, 0, target.z - p.z).normalized()
			player.cam_yaw = lerp_angle(player.cam_yaw, atan2(-dir.x, -dir.z), 0.06)
			if player.model:
				player.model.rotation.y = lerp_angle(player.model.rotation.y, atan2(dir.x, dir.z), 0.1)
			_tick(delta, float(step[2]))
		"look":
			player.autopilot = Vector3.ZERO
			player.cam_yaw = lerp_angle(player.cam_yaw, float(step[1]), 0.035)
			if step.size() > 3:
				player.cam_pitch = lerpf(player.cam_pitch, float(step[3]), 0.03)
			if step.size() > 4:
				player.cam_distance = lerpf(player.cam_distance, float(step[4]), 0.03)
			_tick(delta, float(step[2]))
		"call":
			(step[1] as Callable).call()
			_next()
		"end":
			player.autopilot = Vector3.ZERO
			get_tree().quit()
			_i = steps.size()


func _tick(delta: float, length: float) -> void:
	_t += delta
	if _t >= length:
		_next()


func _next() -> void:
	_t = 0.0
	_i += 1
