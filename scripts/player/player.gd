class_name Player
extends CharacterBody3D
## Third-person hero: WASD to move (relative to the camera), Shift to walk, Space to jump,
## hold the right (or left) mouse button and drag to turn the camera, scroll to zoom.
##
## The body is the race's rigged model when there is one, otherwise the stand-in body with a
## simple swing of arms and legs. A rigged model with the clips in data/game_data.json
## "animations" gets a CombatAnimator (fighting stance, attacks over the run, flinches, death)
## and its class's weapon in hand; one without them just walks, runs and swings an arm.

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
## Racial speed and the like (1 = normal).
var speed_mult := 1.0
## No moving by keys (dead).
var frozen := false
## Set by the fight code: stand in the fighting stance.
var in_combat := false
## The rigged model's fight animations (null for stand-ins and models without the clips).
var animator: CombatAnimator
var weapon: Node3D

var _pivot: Node3D
var _arm_swing: ArmSwing
## 1 right after an attack starts, falling to 0 (drives the swing).
var _atk := 0.0
var _casting := false
var _dead := 0.0
var _is_dead := false
## A charge, leap or other quick move: {"from", "to", "t", "dur", "hop", "then"}.
var _dash := {}
var _rise_lock := 0.0
## Seconds left planted in place (a leap's crouch and landing).
var _planted := 0.0
var _shake := 0.0
var _shake_power := 0.0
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


var _cls := ""
var _weapon_key := ""


## Put a body on the hero: a scene with an AnimationPlayer (rigged model) or a stand-in.
## cls picks the weapon in hand (defaults to the hero in play).
func set_model(node: Node3D, cls: String = "") -> void:
	if model:
		model.queue_free()
	model = node
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	animator = null
	weapon = null
	_weapon_key = ""
	_arm_swing = null
	var sk: Skeleton3D = null
	for s in model.find_children("*", "Skeleton3D", true, false):
		sk = s
		break
	if sk and ArmSwing.fits(sk):
		_arm_swing = ArmSwing.new()
		sk.add_child(_arm_swing)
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
	if cls == "":
		cls = str(GameState.current().get("class", ""))
	_cls = cls
	if anim:
		animator = CombatAnimator.build(model, anim, cls)
	if anim:
		var item: Dictionary = {}
		if cls == str(GameState.current().get("class", "")):
			var equip = GameState.current().get("equip", {})
			if typeof(equip) == TYPE_DICTIONARY and typeof(equip.get("weapon")) == TYPE_DICTIONARY:
				item = equip.weapon
		set_weapon(item)


## Show this item in the hand (the class's usual weapon for none); does nothing when that item
## is already there.
func set_weapon(item: Dictionary) -> void:
	if model == null or anim == null:
		return
	var key := str(item.get("id", "none"))
	if weapon and is_instance_valid(weapon) and key == _weapon_key:
		return
	_weapon_key = key
	weapon = Weapons.attach(model, _cls, item)


func camera() -> Camera3D:
	return _camera


func face(yaw: float) -> void:
	cam_yaw = yaw
	if model:
		model.rotation.y = yaw + PI


## Turn the body (not the camera) toward a point, e.g. the monster being hit.
func face_point(p: Vector3) -> void:
	var d := p - global_position
	if model and Vector2(d.x, d.z).length() > 0.2:
		model.rotation.y = atan2(d.x, d.z)


## Which way the body faces, as a flat direction.
func facing() -> Vector3:
	var ry := model.rotation.y if model else cam_yaw + PI
	return Vector3(sin(ry), 0, cos(ry))


## Moving under its own steam (keys, autopilot or a dash), not just falling.
func is_moving() -> bool:
	return not _dash.is_empty() or Vector2(velocity.x, velocity.z).length() > 0.3


func is_dashing() -> bool:
	return not _dash.is_empty()


## Start an attack swing (melee hit or shot) with the simple arm swing.
func play_attack() -> void:
	_atk = 1.0


## Play one of the fight moves (data/game_data.json "animations"). Returns its timing,
## {"impact", "length", "air"?}, or {} when this body can't (then use play_attack()).
func play_move(move: String, flight: float = -1.0, lead: float = -1.0) -> Dictionary:
	if animator == null or move == "" or _is_dead:
		return {}
	return animator.play(move, flight, lead)


## Stop the move playing (an interrupted cast).
func cancel_move() -> void:
	if animator:
		animator.cancel()


## Where a hand is now (which: "right", "left" or "both" for between them), or null for a
## body without hand bones.
func hand_point(which: String = "right") -> Variant:
	if model == null:
		return null
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return null
	var sk: Skeleton3D = sks[0]
	var pts: Array[Vector3] = []
	for side in (["Right", "Left"] if which == "both" else (["Left"] if which == "left" else ["Right"])):
		var b := sk.find_bone("mixamorig_%sHand" % side)
		if b >= 0:
			pts.append(sk.global_transform * sk.get_bone_global_pose(b).origin)
	if pts.is_empty():
		return null
	var sum := Vector3.ZERO
	for p in pts:
		sum += p
	return sum / pts.size()


## Stand still (no walking or running) for a moment: a leap's crouch, flight and landing.
func plant(seconds: float) -> void:
	_planted = maxf(_planted, seconds)
	velocity.x = 0.0
	velocity.z = 0.0


## In the middle of a fight move.
func is_acting() -> bool:
	return animator != null and animator.is_acting()


## Flinch when hit (a bigger stagger for heavy hits).
func hit_react(big: bool) -> void:
	if animator:
		animator.flinch(big)


## Shake the camera (hard landings, slams).
func shake(power: float, seconds: float) -> void:
	_shake_power = maxf(_shake_power, power)
	_shake = maxf(_shake, seconds)


## Hold the arms forward while casting or aiming.
func set_casting(on: bool) -> void:
	_casting = on


func set_dead(dead: bool) -> void:
	var was := _is_dead
	_is_dead = dead
	frozen = dead
	if dead:
		_dash = {}
		_casting = false
		if animator:
			animator.die()
	elif was and animator:
		# get up off the ground before moving again
		_rise_lock = animator.rise()
		frozen = true


## A quick move to a point over dur seconds (hop: metres of arc), then call then.
## track: optional, returns where to land each frame (to follow a moving target).
func dash(to: Vector3, dur: float, hop: float = 0.0, then: Callable = Callable(), track: Callable = Callable()) -> void:
	_dash = {"from": global_position, "to": to, "t": 0.0, "dur": maxf(dur, 0.01), "hop": hop, "then": then, "track": track}
	var d := to - global_position
	if model and Vector2(d.x, d.z).length() > 0.2 and hop <= 0.0:
		model.rotation.y = atan2(d.x, d.z)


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
	_planted = maxf(0.0, _planted - delta)
	if not _dash.is_empty():
		_dash.t += delta
		var k := clampf(_dash.t / _dash.dur, 0.0, 1.0)
		var track: Callable = _dash.track
		if track.is_valid():
			_dash.to = track.call()
			var d: Vector3 = _dash.to - global_position
			if model and Vector2(d.x, d.z).length() > 0.3:
				model.rotation.y = atan2(d.x, d.z)
		var p: Vector3 = (_dash.from as Vector3).lerp(_dash.to, k)
		p.y += sin(k * PI) * float(_dash.hop)
		global_position = p
		velocity = Vector3.ZERO
		# a leap's own clip moves the legs; otherwise run
		_animate(0.0 if is_acting() else RUN_SPEED, false, delta)
		if k >= 1.0:
			var then: Callable = _dash.then
			_dash = {}
			if then.is_valid():
				then.call()
		return
	var wish := Vector3.ZERO
	var walking := false
	if frozen or _planted > 0.0:
		pass
	elif use_autopilot:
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

	var speed := (WALK_SPEED if walking else RUN_SPEED) * speed_mult
	var flat := wish.normalized() * speed if wish.length() > 0.05 else Vector3.ZERO
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		if not use_autopilot and not frozen and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_SPEED
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	if model and flat.length() > 0.1:
		var target := atan2(flat.x, flat.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, clampf(TURN_SPEED * delta, 0.0, 1.0))
	_animate(flat.length(), walking, delta)


func _process(delta: float) -> void:
	_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	_arm.spring_length = lerpf(_arm.spring_length, minf(cam_distance, max_distance), 0.15)
	if _rise_lock > 0.0:
		_rise_lock -= delta
		if _rise_lock <= 0.0 and not _is_dead:
			frozen = false
	if _shake > 0.0:
		_shake -= delta
		var p := _shake_power * clampf(_shake * 4.0, 0.0, 1.0)
		_camera.h_offset = randf_range(-p, p)
		_camera.v_offset = randf_range(-p, p)
		if _shake <= 0.0:
			_camera.h_offset = 0.0
			_camera.v_offset = 0.0
			_shake_power = 0.0


func _animate(speed: float, walking: bool, delta: float) -> void:
	_atk = maxf(0.0, _atk - delta * 2.6)
	_dead = move_toward(_dead, 1.0 if _is_dead else 0.0, delta * 3.0)
	if animator:
		animator.tick(delta, speed, walking, in_combat or _is_dead)
		if _arm_swing:
			_arm_swing.swing = _atk
			_arm_swing.reach = move_toward(_arm_swing.reach, 1.0 if _casting else 0.0, delta * 6.0)
		return
	if model:
		# dead: fall back onto the ground
		model.rotation.x = -PI / 2.0 * ease(_dead, 0.5)
		model.position.y = 0.25 * _dead
	if anim:
		if _is_dead:
			anim.pause()
		elif speed < 0.1:
			_play("idle", 1.0)
		elif walking:
			_play("walk", speed / CLIP_SPEED.walk)
		else:
			_play("run", speed / CLIP_SPEED.run)
		if not _is_dead and not anim.is_playing() and _current != "":
			anim.play(_current)
		if _arm_swing:
			_arm_swing.swing = _atk
			_arm_swing.reach = move_toward(_arm_swing.reach, 1.0 if _casting else 0.0, delta * 6.0)
		return
	# stand-in body: swing arms and legs
	if model == null:
		return
	_swing += delta * speed * 1.8
	var amount := clampf(speed / RUN_SPEED, 0.0, 1.0) * 0.7
	var s := sin(_swing) * amount
	var strike := sin((1.0 - _atk) * PI) if _atk > 0.0 else 0.0
	var cast := 1.3 if _casting else 0.0
	for pair in [["LegL", s], ["LegR", -s], ["ArmL", -s * 0.8 - cast], ["ArmR", s * 0.8 - strike * 2.2 - cast]]:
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
