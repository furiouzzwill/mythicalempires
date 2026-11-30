class_name Player
extends CharacterBody3D
## Third-person hero: WASD to move (relative to the camera), Shift to walk, Space to jump,
## hold the right (or left) mouse button and drag to turn the camera, scroll to zoom.
##
## The body is the race's rigged model when there is one (its Idle/Alert, Walking and
## Running clips play), otherwise the stand-in body with a simple swing of arms and legs.

const RUN_SPEED := 5.6
const WALK_SPEED := 1.7
const JUMP_SPEED := 5.0
const TURN_SPEED := 12.0
## How fast each Meshy clip moves when played at normal speed, to keep feet from sliding.
const CLIP_SPEED := {"run": 4.3, "walk": 1.45}

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var model: Node3D
var anim: AnimationPlayer
var clips := {"idle": "", "walk": "", "run": ""}
var cam_yaw := 0.0
var cam_pitch := -0.32
var cam_distance := 6.5
## Caps the camera distance; buildings lower it while you're indoors.
var max_distance := 16.0
## Set by a demo or test to steer the hero instead of the keyboard: a world-space direction
## (length 0..1, 1 = run) on the ground plane.
var autopilot := Vector3.ZERO
var use_autopilot := false

var _pivot: Node3D
var _arm: SpringArm3D
var _camera: Camera3D
var _dragging := false
var _swing := 0.0
var _current := ""


func _ready() -> void:
	_register_keys()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(50)

	_pivot = Node3D.new()
	_pivot.position.y = 1.55
	add_child(_pivot)
	_arm = SpringArm3D.new()
	_arm.spring_length = cam_distance
	_arm.margin = 0.3
	_arm.add_excluded_object(get_rid())
	_pivot.add_child(_arm)
	_camera = Camera3D.new()
	_camera.fov = 62.0
	_camera.far = 1600.0
	_arm.add_child(_camera)
	_camera.current = true


## Put a body on the hero: a scene with an AnimationPlayer (rigged model) or a stand-in.
func set_model(node: Node3D) -> void:
	if model:
		model.queue_free()
	model = node
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	clips = {"idle": "", "walk": "", "run": ""}
	if anim:
		for n in anim.get_animation_list():
			var low := String(n).to_lower()
			if clips.run == "" and "run" in low:
				clips.run = n
			elif clips.walk == "" and "walk" in low:
				clips.walk = n
			elif clips.idle == "" and ("idle" in low or "alert" in low or "breath" in low or "stand" in low):
				clips.idle = n
		for key in clips:
			if clips[key] != "":
				anim.get_animation(clips[key]).loop_mode = Animation.LOOP_LINEAR
		if clips.walk == "":
			clips.walk = clips.run
		_play("idle", 1.0)


func camera() -> Camera3D:
	return _camera


func face(yaw: float) -> void:
	cam_yaw = yaw
	if model:
		model.rotation.y = yaw + PI


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT]:
			_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_distance = maxf(2.5, cam_distance - 0.6)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_distance = minf(16.0, cam_distance + 0.6)
	elif event is InputEventMouseMotion and _dragging:
		cam_yaw -= event.relative.x * 0.006
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.004, -1.2, 0.35)


func _physics_process(delta: float) -> void:
	var wish := Vector3.ZERO
	var walking := false
	if use_autopilot:
		wish = autopilot
		walking = autopilot.length() < 0.6
	else:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		wish = (right * input.x - forward * input.y)
		if wish.length() > 1.0:
			wish = wish.normalized()
		walking = Input.is_action_pressed("walk")
		if Input.is_action_pressed("turn_left"):
			cam_yaw += 2.0 * delta
		if Input.is_action_pressed("turn_right"):
			cam_yaw -= 2.0 * delta

	var speed := WALK_SPEED if walking else RUN_SPEED
	var flat := wish.normalized() * speed if wish.length() > 0.05 else Vector3.ZERO
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		if not use_autopilot and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_SPEED
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if model and flat.length() > 0.1:
		var target := atan2(flat.x, flat.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, clampf(TURN_SPEED * delta, 0.0, 1.0))
	_animate(flat.length(), walking, delta)


func _process(_delta: float) -> void:
	_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	_arm.spring_length = lerpf(_arm.spring_length, minf(cam_distance, max_distance), 0.15)


func _animate(speed: float, walking: bool, delta: float) -> void:
	if anim:
		if speed < 0.1:
			_play("idle", 1.0)
		elif walking:
			_play("walk", speed / CLIP_SPEED.walk)
		else:
			_play("run", speed / CLIP_SPEED.run)
		return
	# stand-in body: swing arms and legs
	if model == null:
		return
	_swing += delta * speed * 1.8
	var amount := clampf(speed / RUN_SPEED, 0.0, 1.0) * 0.7
	var s := sin(_swing) * amount
	for pair in [["LegL", s], ["LegR", -s], ["ArmL", -s * 0.8], ["ArmR", s * 0.8]]:
		var limb := model.find_child(pair[0], true, false) as Node3D
		if limb:
			limb.rotation.x = pair[1]


func _play(which: String, speed_scale: float) -> void:
	var clip: String = clips.get(which, "")
	if clip == "":
		return
	anim.speed_scale = clampf(speed_scale, 0.5, 1.8)
	if _current != clip:
		anim.play(clip, 0.2)
		_current = clip


static func _register_keys() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A], "move_right": [KEY_D],
		"turn_left": [KEY_Q, KEY_LEFT], "turn_right": [KEY_E, KEY_RIGHT],
		"walk": [KEY_SHIFT], "jump": [KEY_SPACE], "interact": [KEY_F],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
