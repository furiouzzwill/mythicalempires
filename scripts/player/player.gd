class_name Player
extends CharacterBody3D
## Third-person hero: WASD to move (relative to the camera), S on its own walks backward,
## Shift to walk, Ctrl or C to crouch, Space to jump, hold the right (or left) mouse button and
## drag to turn the camera, scroll to zoom.
##
## The body is the class's rigged model when there is one, animated by a HeroAnimator (every
## class moves with the same clips; spells and shots are the class's own), otherwise the
## stand-in body with a simple swing of arms and legs. Until combat is wired in, 1-4 play the
## class's four ability animations and Z draws or puts away your weapon (the combat stance).

const RUN_SPEED := 5.6
const WALK_SPEED := 1.7
const BACK_SPEED := 2.2
const CROUCH_SPEED := 1.7
const JUMP_SPEED := 5.0
const TURN_SPEED := 12.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var model: Node3D
var anim: AnimationPlayer
## Plays the rigged model's clips (null for the stand-in body).
var animator: HeroAnimator
## The weapon in hand or on the back (null for none), and the item it shows.
var weapon: Node3D
var _weapon_key := ""
var _weapon_item := {}
## Weapon out (in a fight): it comes off the back into the hand.
var _drawn := false
## Which way the hero faces to fight (towards the target), set by face_point. A shot whose clip
## shoots across the body (HeroAnimator's aim) turns him that far away from it while it plays,
## so the arrow flies at the target: the whole body standing, the upper body (_twist) on the move.
var _face_yaw := 0.0
var _faced_on := -1  # the physics frame face_point was last called on
var _aim_now := 0.0
var _twist: AimTwist
## Where each hand is (skeleton space) in the final pose, twist and fists included: bone poses
## read at other times are from before the skeleton's modifiers.
var _hands := {}
## 1-4 and Z preview the class's moves. Turn off where real combat owns those keys.
var ability_keys := true
var cam_yaw := 0.0
var cam_pitch := -0.32
var cam_distance := 6.5
## Caps the camera distance; buildings lower it while you're indoors.
var max_distance := 16.0
## Set by a demo or test to steer the hero instead of the keyboard: a world-space direction
## (length 0..1, 1 = run) on the ground plane.
var autopilot := Vector3.ZERO
var use_autopilot := false
## How the autopilot moves: "" (run, or walk below 0.6), "walk", "back" or "crouch".
var auto_mode := ""

var _pivot: Node3D
var _arm: SpringArm3D
var _camera: Camera3D
var _dragging := false
var _swing := 0.0
var _want_jump := false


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
	animator = null
	weapon = null
	_weapon_key = ""
	if anim:
		animator = HeroAnimator.new()
		if not animator.setup(anim):
			animator = null
		_twist = null
		var sks := model.find_children("*", "Skeleton3D", true, false)
		_hands = {}
		if animator and not sks.is_empty():
			_twist = AimTwist.make(sks[0])
			if _twist:
				sks[0].add_child(_twist)
			var sk: Skeleton3D = sks[0]
			sk.skeleton_updated.connect(func() -> void:
				for side in ["Left", "Right"]:
					var b := sk.find_bone("mixamorig_%sHand" % side)
					if b >= 0:
						_hands[side] = sk.get_bone_global_pose(b).origin)
		set_weapon({})


## Show an item as the hero's weapon: its own model (a Worn Mace shows a worn mace), or the
## class's usual weapon for none. In hand, except a bow or staff out of a fight, which rides on
## the back. Does nothing when that item is already where it should be.
func set_weapon(item) -> void:
	if model == null or anim == null:
		return
	var it: Dictionary = item if item is Dictionary else {}
	var c := GameState.current()
	var cls := str(c.get("class", ""))
	# a race's own take on the class can carry another weapon (a dwarf Crossbowman's crossbow,
	# a Runesmith's hammer, borrowed from the warrior's models): shown in the item's material
	var shown := it
	var from := Hero.combat_style() if Hero.uses_shared_weapons() and c.has("playtest_palette") else cls
	var kit: Dictionary = GameData.class_for(str(c.get("race", "")), cls).get("weapon", {})
	if not kit.is_empty():
		shown = it.duplicate()
		shown["base"] = str(kit.get("type", ""))
		if not shown.has("mat"):
			shown["mat"] = Weapons.look_of(it).mat
		from = str(kit.get("models", cls))
	var on_back := not _drawn and Weapons.stows(Weapons.type_for(from, shown))
	var key := str(it.get("id", it.get("name", "none"))) + ("/back" if on_back else "/hand")
	if weapon and is_instance_valid(weapon) and key == _weapon_key:
		return
	_weapon_key = key
	_weapon_item = it
	weapon = Weapons.stow(model, from, shown) if on_back else Weapons.attach(model, from, shown)


func camera() -> Camera3D:
	return _camera


## How high the name tag floats: just over the hero's head, so a dwarf's sits lower than a
## Valorian's.
func tag_height() -> float:
	if model == null:
		return 2.0
	var top := model.position.y + KitBuilding.model_aabb(model).end.y * model.scale.y
	return clampf(top + 0.35, 1.2, 2.0)


func face(yaw: float) -> void:
	cam_yaw = yaw
	if model:
		model.rotation.y = yaw + PI


func _unhandled_input(event: InputEvent) -> void:
	if ability_keys and animator and event is InputEventKey and event.pressed and not event.echo:
		_preview_key(event.physical_keycode)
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
	var mode := "run"
	if use_autopilot:
		wish = autopilot
		mode = auto_mode if auto_mode != "" else ("walk" if autopilot.length() < 0.6 else "run")
	else:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var forward := Vector3(-sin(cam_yaw), 0, -cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		wish = (right * input.x - forward * input.y)
		if wish.length() > 1.0:
			wish = wish.normalized()
		if input.y > 0.3:
			mode = "back"
		elif Input.is_action_pressed("crouch"):
			mode = "crouch"
		elif Input.is_action_pressed("walk"):
			mode = "walk"
		if Input.is_action_pressed("turn_left"):
			cam_yaw += 2.0 * delta
		if Input.is_action_pressed("turn_right"):
			cam_yaw -= 2.0 * delta
		if Input.is_action_just_pressed("jump"):
			_want_jump = true

	var speed: float = {"walk": WALK_SPEED, "back": BACK_SPEED, "crouch": CROUCH_SPEED}.get(mode, RUN_SPEED)
	var flat := wish.normalized() * speed if wish.length() > 0.05 else Vector3.ZERO
	velocity.x = flat.x
	velocity.z = flat.z
	var jumped := false
	if is_on_floor():
		if _want_jump and not (animator and animator.is_dead()):
			velocity.y = JUMP_SPEED
			jumped = true
	else:
		velocity.y -= gravity * delta
	_want_jump = false
	move_and_slide()

	if model and flat.length() > 0.1:
		# walking backward keeps facing ahead, with the back to the way it's going
		var target := atan2(-flat.x, -flat.z) if mode == "back" else atan2(flat.x, flat.z)
		model.rotation.y = lerp_angle(model.rotation.y, target, clampf(TURN_SPEED * delta, 0.0, 1.0))
	if animator:
		animator.tick(delta, is_on_floor() and not jumped, flat.length(), mode, jumped)
	else:
		_swing_limbs(flat.length(), delta)


## Jump on the next physics frame (for the autopilot; the keyboard uses Space).
func jump() -> void:
	_want_jump = true


func _process(delta: float) -> void:
	_pivot.rotation = Vector3(cam_pitch, cam_yaw, 0)
	_arm.spring_length = lerpf(_arm.spring_length, minf(cam_distance, max_distance), 0.15)
	_aim_shot(delta)


## Face a point to fight it (the target): straight at it, or turned away by the shot's aim
## while one plays. On the move the legs keep their way and the shot twists the upper body.
func face_point(at: Vector3) -> void:
	var d := at - global_position
	if Vector2(d.x, d.z).length() < 0.1:
		return
	_face_yaw = atan2(d.x, d.z)
	_faced_on = Engine.get_physics_frames()
	if model and not _is_moving():
		model.rotation.y = _face_yaw - _aim_now


func _aim_shot(delta: float) -> void:
	if model == null or animator == null:
		return
	var goal := animator.aim()
	if goal == 0.0 and absf(_aim_now) < 0.001:
		_aim_now = 0.0
		if _twist:
			_twist.angle = 0.0
		return
	_aim_now = lerpf(_aim_now, goal, clampf(delta * 9.0, 0.0, 1.0))
	if absf(_aim_now - goal) < 0.002:
		_aim_now = goal
	var twist := 0.0
	if _is_moving():
		# the legs face the way he's going: turn the shoulders the rest of the way
		twist = clampf(wrapf(_face_yaw - goal - model.rotation.y, -PI, PI), -1.7, 1.7) if goal != 0.0 else 0.0
	else:
		model.rotation.y = _face_yaw - _aim_now
	if _twist:
		_twist.angle = lerpf(_twist.angle, twist, clampf(delta * 9.0, 0.0, 1.0))


## Where a hand is now, in the world ("Left" holds the bow), or the chest's height in front of
## the hero for a body without hand bones.
func hand_point(side: String = "Right") -> Vector3:
	if model:
		for sk: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
			if _hands.has(side):
				return sk.global_transform * (_hands[side] as Vector3)
			var b := sk.find_bone("mixamorig_%sHand" % side)
			if b >= 0:
				return sk.global_transform * sk.get_bone_global_pose(b).origin
	var y := model.rotation.y if model else 0.0
	return global_position + Vector3(0, 1.45, 0) + Vector3(sin(y), 0, cos(y)) * 0.4


## The stand-in body: swing arms and legs.
func _swing_limbs(speed: float, delta: float) -> void:
	if model == null:
		return
	_swing += delta * speed * 1.8
	var amount := clampf(speed / RUN_SPEED, 0.0, 1.0) * 0.7
	var s := sin(_swing) * amount
	for pair in [["LegL", s], ["LegR", -s], ["ArmL", -s * 0.8], ["ArmR", s * 0.8]]:
		var limb := model.find_child(pair[0], true, false) as Node3D
		if limb:
			limb.rotation.x = pair[1]


# ---------------------------------------------------------------- moves, for combat to call

## In a fight: standing still shows the combat stance instead of the relaxed idle, and a bow
## or staff comes off the back into the hand.
func set_combat_ready(on: bool) -> void:
	if animator:
		animator.combat = on
	_drawn = on
	set_weapon(_weapon_item)


## An ability's animation (an instant one, or the release of one with a cast bar). Returns
## the seconds until its arrow or spell leaves the hand (0 for now).
func play_ability(id: String) -> float:
	_draw_weapon()
	_keep_facing()
	if animator and animator.play_move(id, _is_moving()):
		return animator.release_in()
	return 0.0


## The auto attack's animation: "bolt" for a mage, "arrow" for a ranger. Returns the seconds
## until the arrow or bolt leaves the hand.
func play_attack(kind: String) -> float:
	_draw_weapon()
	_keep_facing()
	if animator and animator.play_move(kind, _is_moving()):
		return animator.release_in()
	return 0.0


## A move with nothing to face (no target): it's aimed the way he's facing now.
func _keep_facing() -> void:
	if model and _faced_on != Engine.get_physics_frames():
		_face_yaw = model.rotation.y + _aim_now


## Start a spell with a cast bar: the wind-up lasts cast_time and lets go as the bar fills.
func start_cast(id: String, cast_time: float) -> void:
	_draw_weapon()
	_keep_facing()
	if animator:
		animator.start_cast(id, cast_time)


func stop_cast() -> void:
	if animator:
		animator.stop_cast()


func play_hit() -> void:
	if animator:
		animator.play_hit(_is_moving())


func play_death() -> void:
	if animator:
		animator.die()


func revive() -> void:
	if animator:
		animator.revive()


## A move out of a fight (no target yet) still takes the weapon off the back; it goes back
## when the fight's over.
func _draw_weapon() -> void:
	if not _drawn:
		_drawn = true
		set_weapon(_weapon_item)


func _is_moving() -> bool:
	return Vector2(velocity.x, velocity.z).length() > 0.3 or not is_on_floor()


## 1-4: the class's abilities (casting ones wind up for their cast time); Z: weapon out.
func _preview_key(key: Key) -> void:
	var cls: Dictionary = GameData.class_for(str(GameState.current().get("race", "")), str(GameState.current().get("class", "")))
	var ids: Array = cls.get("abilities", [])
	var i := int(key) - KEY_1
	if i >= 0 and i < ids.size():
		var cast := float(GameData.abilities.get(ids[i], {}).get("cast", 0.0))
		if cast > 0.0 and not _is_moving():
			start_cast(ids[i], cast)
		else:
			play_ability(ids[i])
	elif key == KEY_Z and animator:
		set_combat_ready(not animator.combat)


## (C isn't crouch: it opens the character window.)
static func _register_keys() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A], "move_right": [KEY_D],
		"turn_left": [KEY_Q, KEY_LEFT], "turn_right": [KEY_E, KEY_RIGHT],
		"walk": [KEY_SHIFT], "crouch": [KEY_CTRL], "jump": [KEY_SPACE], "interact": [KEY_F],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(action, e)
