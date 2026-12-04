class_name HeroAnimator
extends RefCounted
## Plays a rigged hero's Meshy clips through an AnimationTree, in two layers:
##   moving: idle (or the combat stance), walk, run, walk backward, crouch, jump, in the air,
##           falling and death, cross-fading from one to the next;
##   moves:  spells, shots and hit reactions on top. Standing still they use the whole body;
##           while moving or in the air only the upper body, so the legs keep going under a cast.
## All the classes share the moving clips, so they move the same; each class has its own moves.
## A model that's missing a clip falls back (the warrior has no crouch or falling clip, so he
## crouches with his walk and falls in the air pose).

## Which clip plays each part, best first (names as Meshy exports them). Walking backward is
## the walk played in reverse, so it moves in the same style as walking forward (Meshy's own
## Walk Backward clip comes from a different mover and looks like someone else).
const IDLE_CLIPS := ["Idle_02", "Idle", "Idle_6", "Idle_4", "Alert"]
const ROLES := {
	"idle": IDLE_CLIPS,
	"combat": ["Axe_Stance", "Combat_Stance", "Idle_02", "Idle", "Alert"],
	"walk": ["Walking_Woman", "Walking"],
	"run": ["Running"],
	"crouch": ["Cautious_Crouch_Walk_Forward"],
	"jump": ["Basic_Jump", "Regular_Jump"],
	"fall": ["Fall1"],
	"hit": ["Hit_Reaction"],
	"die": ["dying_backwards"],
}

## How fast each moving clip travels at normal speed (m/s), to keep the feet from sliding, for
## a hero whose hips stand REF_HIPS m up. Shorter legs take shorter steps, so a shorter hero
## (the female, hips at 0.91 m) plays the same clip a little faster to cover the same ground.
const CLIP_SPEED := {"walk": 1.45, "run": 4.3, "crouch": 1.65}
const REF_HIPS := 1.0

## One-shot moves: the stretch of a clip to play (seconds) and how fast. Spells with a cast bar
## give `release`, the moment the spell leaves the hand: the wind-up up to it is stretched to
## the cast time, so the spell flies when the bar fills. An instant move with a `release` lets
## its arrow go then (release_in() says how long after it starts). Auto attacks are "melee",
## "bolt" and "arrow".
## `aim` (degrees): which way the shot goes, measured from the body's forward. Meshy's archer
## stands side-on and shoots across his body, 93 degrees to his left, so for the arrow to fly
## at the target he turns that far away from it while he shoots (or twists from the waist when
## he's on the move); 0 or none for moves made facing the target.
const MOVES := {
	# warrior (the stretches the combat agent picked for each swing)
	"heroic_strike": {"clip": "Charged_Slash", "from": 0.55, "to": 1.9, "speed": 1.4},
	"charge": {"clip": "Charged_Slash", "from": 0.2, "to": 1.6, "speed": 1.2},
	"rend": {"clip": "Double_Combo_Attack", "from": 0.95, "to": 2.0, "speed": 1.25},
	"whirlwind": {"clip": "Axe_Spin_Attack", "from": 0.15, "to": 2.3, "speed": 1.35},
	"ground_slam": {"clip": "Charged_Ground_Slam", "from": 0.2, "to": 2.8, "speed": 1.8},
	"last_stand": {"clip": "Chest_Pound_Taunt", "from": 1.9, "to": 4.5, "speed": 1.6},
	"execute": {"clip": "Attack", "from": 0.1, "to": 2.3, "speed": 1.4},
	"battle_fury": {"clip": "Sword_Shout", "from": 0.3, "to": 2.6, "speed": 1.5},
	# his auto attack takes these swings in turn
	"melee": {"cycle": [
		{"clip": "Triple_Combo_Attack", "from": 0.1, "to": 1.05, "speed": 1.3},
		{"clip": "Triple_Combo_Attack", "from": 1.0, "to": 1.85, "speed": 1.3},
		{"clip": "Triple_Combo_Attack", "from": 1.85, "to": 2.9, "speed": 1.3},
		{"clip": "Double_Combo_Attack", "from": 0.0, "to": 1.0, "speed": 1.3},
	]},
	# mage
	"fireball": {"clip": "Charged_Spell_Cast", "from": 0.0, "to": 2.6, "release": 1.95},
	"ice_lance": {"clip": "mage_soell_cast", "from": 0.35, "to": 1.6, "speed": 1.25},
	"frost_nova": {"clip": "Charged_Ground_Slam", "from": 0.4, "to": 2.9, "speed": 1.6},
	"blink": {"clip": "mage_soell_cast_1", "from": 0.9, "to": 2.5, "speed": 1.6},
	"bolt": {"clip": "mage_soell_cast", "from": 0.5, "to": 1.6, "speed": 1.4},
	# ranger
	# (Archery_Shot raises the bow at 2.0 s, holds full draw from 3.3 s and lets go at 3.92 s;
	# Archery_Shot_1 is only a nock and half a draw, with no shot, so it isn't used)
	"aimed_shot": {"clip": "Archery_Shot", "from": 1.7, "to": 4.6, "release": 3.92, "aim": 93},
	"quick_shot": {"clip": "Archery_Shot", "from": 2.15, "to": 4.3, "speed": 2.0, "release": 3.92, "aim": 93},
	"disengage": {"clip": "Back_Jump", "from": 0.0, "to": 0.93, "speed": 1.15},
	"volley": {"clip": "Draw_and_Shoot_from_Back", "from": 3.4, "to": 6.5, "speed": 1.8, "release": 5.83, "aim": 52},
	"arrow": {"clip": "Archery_Shot", "from": 2.05, "to": 4.35, "speed": 1.7, "release": 3.92, "aim": 93},
	# the dwarf warrior (Ironbreaker's hammer and shield)
	"hammer_blow": {"clip": "Attack", "from": 0.3, "to": 2.0, "speed": 1.5},
	"shield_rush": {"clip": "Charged_Slash", "from": 0.2, "to": 1.6, "speed": 1.2},
	"shield_bash": {"clip": "Double_Combo_Attack", "from": 0.0, "to": 1.0, "speed": 1.4},
	"shockwave": {"clip": "Charged_Ground_Slam", "from": 0.2, "to": 2.8, "speed": 1.8},
	"stoneform": {"clip": "Chest_Pound_Taunt", "from": 1.9, "to": 4.5, "speed": 1.6},
	"hearty_ale": {"clip": "Chest_Pound_Taunt", "from": 0.3, "to": 2.2, "speed": 1.4},
	"avenging_blow": {"clip": "Triple_Combo_Attack", "from": 1.85, "to": 2.9, "speed": 1.2},
	"mountain_wrath": {"clip": "Sword_Shout", "from": 0.3, "to": 2.6, "speed": 1.5},
	# the dwarf Crossbowman: the archery clips, crossbow up to the shoulder
	"piercing_bolt": {"clip": "Archery_Shot", "from": 2.15, "to": 4.3, "speed": 2.0, "release": 3.92, "aim": 93},
	"explosive_bolt": {"clip": "Archery_Shot", "from": 2.15, "to": 4.3, "speed": 1.8, "release": 3.92, "aim": 93},
	"iron_trap": {"clip": "Charged_Ground_Slam", "from": 0.6, "to": 2.2, "speed": 1.6},
	"rapid_reload": {"clip": "Archery_Shot_1", "from": 0.25, "to": 1.0, "speed": 1.0},
	# the dwarf Runesmith
	"lightning_rune": {"clip": "mage_soell_cast", "from": 0.35, "to": 1.6, "speed": 1.25, "release": 0.58},
	"rune_of_fire": {"clip": "Charged_Spell_Cast", "from": 0.0, "to": 2.6, "release": 1.95},
	"rune_of_warding": {"clip": "mage_soell_cast_1", "from": 0.25, "to": 2.2, "speed": 1.4},
	"thunder_hammer": {"clip": "Attack", "from": 0.1, "to": 1.5, "speed": 1.5},
}

## Each jump clip's take-off, landing and back-on-its-feet times (seconds), and how fast to
## play the landing (Basic_Jump lands in a deep crouch that's slow at its own pace).
const JUMPS := {"Regular_Jump": [0.45, 1.1, 1.75, 1.0], "Basic_Jump": [1.62, 2.36, 3.6, 1.7]}
## How long a jump from standing is in the air (Player.JUMP_SPEED and gravity).
const AIR_TIME := 1.02
## In the air this long without jumping (walked off a ledge) shows the airborne pose; this
## long shows the falling clip.
const DROP_AFTER := 0.25
const FALL_AFTER := 1.6

## Bones a move drives while the legs keep moving.
const UPPER := ["Spine1", "Spine2", "Neck", "Head", "Shoulder", "Arm", "Hand"]

const STATES := ["idle", "combat", "walk", "run", "back", "crouch", "crouch_idle", "jump", "air", "fall", "dead"]

## Idle shows the combat stance instead.
var combat := false
var tree: AnimationTree

var _player: AnimationPlayer
var _clips := {}
var _state := ""
var _dead := false
var _air_t := 0.0
var _jump_t := -1.0
var _was_floor := true
var _casting := ""
var _move := ""
var _swing := -1
var _stride := 1.0  # this hero's step length against REF_HIPS
var _aim := 0.0  # the move playing's aim (radians)
var _release_in := 0.0


## Build the tree for a model's AnimationPlayer. Returns false if the model has no clips.
func setup(player: AnimationPlayer) -> bool:
	_player = player
	var have := player.get_animation_list()
	if have.is_empty():
		return false
	for role in ROLES:
		for name in ROLES[role]:
			if name in have:
				_clips[role] = name
				break
	if not _clips.has("idle"):
		_clips.idle = have[0]
	_stride = _hips_height(player.get_parent()) / REF_HIPS
	_fix_clips()
	_make_poses()
	tree = AnimationTree.new()
	tree.name = "HeroAnimator"
	tree.tree_root = _build()
	player.get_parent().add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	player.stop()
	tree.active = true
	_go("idle")
	return true


## Moving layer, every physics frame. mode is "walk", "run", "back" or "crouch" and speed the
## hero's ground speed; jumped is true on the frame the hero leaves the ground by jumping.
func tick(delta: float, on_floor: bool, speed: float, mode: String, jumped: bool) -> void:
	if tree == null or _dead:
		return
	if jumped:  # standing or running, the same jump: take-off, tuck, land
		_air_t = 0.0
		if _clips.has("jump"):
			_jump_t = 0.0
			_scale("jump", (_jump_at(1) - _jump_at(0)) / AIR_TIME)
			_go("jump")
		else:
			_jump_t = -1.0
			_go("air")
		_was_floor = false
		return
	if not on_floor:
		_air_t += delta
		_was_floor = false
		if _jump_t >= 0.0:
			_jump_t += delta
			if _jump_t > AIR_TIME * 1.1:  # still going down: off something high
				_jump_t = -1.0
				_go("air")
		elif _air_t > FALL_AFTER and _clips.has("fall"):
			_go("fall")
		elif _air_t > DROP_AFTER and _state != "fall":
			_go("air")
		return
	if not _was_floor:  # just landed
		_was_floor = true
		_air_t = 0.0
		if _state == "jump" and speed < 0.1:
			_scale("jump", _jump_at(3))  # play out the landing
			_jump_t = 0.0
			return
		_jump_t = -1.0
	if _state == "jump" and _jump_t >= 0.0 and speed < 0.1:
		_jump_t += delta * _jump_at(3)
		if _jump_t < _jump_at(2) - _jump_at(1):
			return
	_jump_t = -1.0
	if speed < 0.1:
		_go("crouch_idle" if mode == "crouch" else ("combat" if combat else "idle"))
		return
	match mode:
		"back":
			_go("back")
			_scale("back", speed / (CLIP_SPEED.walk * _stride))
		"crouch":
			_go("crouch")
			_scale("crouch", speed / ((CLIP_SPEED.crouch if _clips.has("crouch") else CLIP_SPEED.walk) * _stride))
		"walk":
			_go("walk")
			_scale("walk", speed / (CLIP_SPEED.walk * _stride))
		_:
			_go("run")
			_scale("run", speed / (CLIP_SPEED.run * _stride))


## A one-shot move by ability id (or "bolt"/"arrow" for an auto attack). Returns false if
## this model hasn't got the clip. moving: true keeps the legs on the moving layer.
func play_move(id: String, moving: bool) -> bool:
	_release_in = 0.0
	if id == _casting:  # the cast finished: let the release play out
		_casting = ""
		return true
	var m: Dictionary = MOVES.get(id, {})
	if m.has("cycle"):
		_swing = (_swing + 1) % m.cycle.size()
		m = m.cycle[_swing]
	if m.is_empty() or not _player.has_animation(m.clip) or _dead:
		return false
	_casting = ""
	var speed := float(m.get("speed", 1.0))
	_fire_move(m, speed, moving)
	if m.has("release"):
		_release_in = maxf(0.0, (float(m.release) - float(m.from)) / speed)
	return true


## Seconds from the last play_move until its arrow or spell leaves the hand (0 when it already
## has: a cast that's finished, or a move with no release).
func release_in() -> float:
	return _release_in


## How far the move playing turns the shot from the body's forward (radians; 0 when no move
## is playing or it's made facing ahead).
func aim() -> float:
	if tree == null or _dead or not bool(tree.get("parameters/move/active")):
		return 0.0
	return _aim


## Start a spell with a cast bar: the wind-up is stretched so it lets go as the bar fills.
func start_cast(id: String, cast_time: float) -> bool:
	var m: Dictionary = MOVES.get(id, {})
	if m.is_empty() or not _player.has_animation(m.clip) or _dead:
		return false
	var release := float(m.get("release", m.to))
	_fire_move(m, (release - float(m.from)) / maxf(cast_time, 0.1), false)
	_casting = id
	return true


## The cast was interrupted: drop the arms back.
func stop_cast() -> void:
	if _casting != "" and tree:
		_casting = ""
		tree.set("parameters/move/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func play_hit(moving: bool) -> void:
	if tree == null or _dead or not _clips.has("hit"):
		return
	var busy := moving or bool(tree.get("parameters/move/active"))
	(tree.tree_root as AnimationNodeBlendTree).get_node("hit").filter_enabled = busy
	tree.set("parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func die() -> void:
	if tree == null:
		return
	_casting = ""
	tree.set("parameters/move/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	tree.set("parameters/hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_go("dead")
	_dead = true


func revive() -> void:
	_dead = false
	_go("idle")


func is_dead() -> bool:
	return _dead


func state() -> String:
	return _state


func has_clip(role: String) -> bool:
	return _clips.has(role)


# ---------------------------------------------------------------- building

func _build() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeTransition.new()
	loco.xfade_time = 0.2
	loco.input_count = STATES.size()
	bt.add_node("loco", loco)
	for i in STATES.size():
		var s: String = STATES[i]
		loco.set_input_name(i, s)
		var node := AnimationNodeAnimation.new()
		node.animation = _clip_for(s)
		match s:
			"jump":
				node.use_custom_timeline = true
				node.start_offset = _jump_at(0)
				node.timeline_length = _length("jump") - _jump_at(0)
				node.stretch_time_scale = false
				node.loop_mode = Animation.LOOP_NONE
			"dead":
				loco.set_input_reset(i, true)
			"back":  # the walk in reverse
				node.play_mode = AnimationNodeAnimation.PLAY_MODE_BACKWARD
		var scale := AnimationNodeTimeScale.new()
		bt.add_node("a_" + s, node)
		bt.add_node("ts_" + s, scale)
		bt.connect_node("ts_" + s, 0, "a_" + s)
		bt.connect_node("loco", i, "ts_" + s)

	var act := AnimationNodeAnimation.new()
	act.animation = _clips.idle
	act.use_custom_timeline = true
	act.stretch_time_scale = false
	act.loop_mode = Animation.LOOP_NONE
	bt.add_node("act", act)
	bt.add_node("act_speed", AnimationNodeTimeScale.new())
	bt.connect_node("act_speed", 0, "act")
	var move := AnimationNodeOneShot.new()
	move.fadein_time = 0.15
	move.fadeout_time = 0.3
	bt.add_node("move", move)
	bt.connect_node("move", 0, "loco")
	bt.connect_node("move", 1, "act_speed")

	var hit_anim := AnimationNodeAnimation.new()
	hit_anim.animation = _clips.get("hit", _clips.idle)
	hit_anim.use_custom_timeline = true
	hit_anim.start_offset = 0.0
	hit_anim.timeline_length = minf(1.0, _length("hit"))
	hit_anim.stretch_time_scale = false
	hit_anim.loop_mode = Animation.LOOP_NONE
	bt.add_node("hit_anim", hit_anim)
	var hit_speed := AnimationNodeTimeScale.new()
	bt.add_node("hit_speed", hit_speed)
	bt.connect_node("hit_speed", 0, "hit_anim")
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = 0.1
	hit.fadeout_time = 0.3
	bt.add_node("hit", hit)
	bt.connect_node("hit", 0, "move")
	bt.connect_node("hit", 1, "hit_speed")
	bt.connect_node("output", 0, "hit")

	for path in _upper_paths():
		move.set_filter_path(path, true)
		hit.set_filter_path(path, true)
	return bt


func _clip_for(s: String) -> String:
	match s:
		"crouch_idle":
			return "hero_crouch_idle" if _player.has_animation("hero_crouch_idle") else _clips.idle
		"air":
			return "hero_air" if _player.has_animation("hero_air") else _clips.idle
		"dead":
			return _clips.get("die", _clips.idle)
		"crouch":
			return _clips.get("crouch", _clips.get("walk", _clips.idle))
		"back":
			return _clips.get("walk", _clips.idle)
		"walk":
			return _clips.get("walk", _clips.get("run", _clips.idle))
		"run":
			return _clips.get("run", _clips.get("walk", _clips.idle))
		"jump", "fall", "combat":
			return _clips.get(s, _clips.idle)
	return _clips.idle


## Tracks of the upper body's bones, for the moves' filters.
func _upper_paths() -> Array:
	var out := []
	var a := _player.get_animation(_clips.idle)
	for t in a.get_track_count():
		var path := a.track_get_path(t)
		if path.get_subname_count() == 0:
			continue
		var bone := String(path.get_subname(0))
		for part in UPPER:
			if part in bone:
				out.append(path)
				break
	return out


# ---------------------------------------------------------------- driving

func _go(s: String) -> void:
	if s == _state:
		return
	_state = s
	tree.set("parameters/loco/transition_request", s)


func _scale(s: String, value: float) -> void:
	tree.set("parameters/ts_%s/scale" % s, clampf(value, 0.3, 2.2))


## The jump clip's take-off (0), landing (1) or back-on-its-feet (2) time, or its landing
## speed (3).
func _jump_at(i: int) -> float:
	var times: Array = JUMPS.get(_clips.get("jump", ""), [0.0, 0.6, 1.0, 1.0])
	return float(times[i])


func _length(role: String) -> float:
	var clip: String = _clips.get(role, "")
	return _player.get_animation(clip).length if clip != "" else 1.0


func _fire_move(m: Dictionary, speed: float, moving: bool) -> void:
	var bt := tree.tree_root as AnimationNodeBlendTree
	var act := bt.get_node("act") as AnimationNodeAnimation
	act.animation = m.clip
	act.start_offset = float(m.from)
	act.timeline_length = float(m.to) - float(m.from)
	tree.set("parameters/act_speed/scale", speed)
	(bt.get_node("move") as AnimationNodeOneShot).filter_enabled = moving
	tree.set("parameters/move/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_move = m.clip
	_aim = deg_to_rad(float(m.get("aim", 0.0)))


# ---------------------------------------------------------------- tidying Meshy's clips

## Meshy's clips carry some travel in the hips that would fight the game's own movement:
## the crouch walk drifts a metre a loop, the combat stance stands 40 cm to one side, the
## jumps leap forward, the back jump leaps 2 m, combos step a metre on and the hit reaction
## staggers a metre. The game moves the
## hero itself, so those are taken out (the standing jump's leap too: the physics does the
## jumping). Only done once per imported clip.
func _fix_clips() -> void:
	var lib := _player.get_animation_library("")
	if lib == null:
		return
	for clip in lib.get_animation_list():
		var a := lib.get_animation(clip)
		if a.has_meta("hero_fixed"):
			continue
		a.set_meta("hero_fixed", true)
		var role := ""
		for r in ROLES:
			if ROLES[r].has(String(clip)):
				role = r
		if role == "":
			for id in MOVES:
				for mv in MOVES[id].get("cycle", [MOVES[id]]):
					if mv.clip == String(clip):
						role = "move"
		if role in ["idle", "combat", "walk", "run", "crouch", "fall"]:
			a.loop_mode = Animation.LOOP_LINEAR
		var hips := _hips_track(a)
		if hips < 0:
			continue
		var n := a.track_get_key_count(hips)
		if n < 2:
			continue
		var first: Vector3 = a.track_get_key_value(hips, 0)
		var last: Vector3 = a.track_get_key_value(hips, n - 1)
		var length := maxf(a.length, 0.001)
		var mean := Vector3.ZERO
		for k in n:
			mean += a.track_get_key_value(hips, k)
		mean /= n
		for k in n:
			var p: Vector3 = a.track_get_key_value(hips, k)
			var f := a.track_get_key_time(hips, k) / length
			match role:
				"crouch":  # in place, looping cleanly
					p.x -= (last.x - first.x) * f
					p.z -= (last.z - first.z) * f
				"combat":  # stand over the feet's spot, like the idle
					p.x -= mean.x
					p.z -= mean.z
				"hit":
					p.x = first.x
					p.z = first.z
				"jump":  # the physics does the leaping
					p.x = first.x
					p.z = first.z
					p.y = minf(p.y, first.y)
				"move":
					if String(clip) == "Back_Jump":
						p.x = first.x
						p.z = first.z
					else:  # steps within a swing stay; ending somewhere else doesn't
						p.x -= (last.x - first.x) * f
						p.z -= (last.z - first.z) * f
			a.track_set_key_value(hips, k, p)


## How high the hips stand in the rest pose (m), from the model's skeleton; REF_HIPS if unknown.
static func _hips_height(model: Node) -> float:
	for sk in model.find_children("*", "Skeleton3D", true, false):
		for b in (sk as Skeleton3D).get_bone_count():
			if sk.get_bone_name(b).ends_with("Hips"):
				var y: float = sk.get_bone_global_rest(b).origin.y
				var n: Node = sk
				while n != model and n is Node3D:  # the armature may be scaled
					y *= (n as Node3D).transform.basis.get_scale().y
					n = n.get_parent()
				return clampf(y, 0.6, 1.4) if y > 0.0 else REF_HIPS
	return REF_HIPS


func _hips_track(a: Animation) -> int:
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a.track_get_path(t)).ends_with("Hips"):
			return t
	return -1


## Held poses the clips don't have: crouched still (the crouch walk's first frame) and in the
## air: the run's long stride, legs apart like a leap (Meshy's running jump starts with the
## arms flung straight out, which looks like a T-pose held in the air).
const AIR_STRIDE := 0.67


func _make_poses() -> void:
	var lib := _player.get_animation_library("")
	if lib == null:
		return
	if _clips.has("crouch") and not lib.has_animation("hero_crouch_idle"):
		lib.add_animation("hero_crouch_idle", _pose(_player.get_animation(_clips.crouch), 0.0))
	if _clips.has("run") and not lib.has_animation("hero_air"):
		var run := _player.get_animation(_clips.run)
		lib.add_animation("hero_air", _pose(run, run.length * AIR_STRIDE))


## A one-frame looping clip holding a clip's pose at time t.
func _pose(src: Animation, t: float) -> Animation:
	var a := Animation.new()
	a.length = 1.0
	a.loop_mode = Animation.LOOP_LINEAR
	for i in src.get_track_count():
		var type := src.track_get_type(i)
		var j := a.add_track(type)
		a.track_set_path(j, src.track_get_path(i))
		match type:
			Animation.TYPE_POSITION_3D:
				a.position_track_insert_key(j, 0.0, src.position_track_interpolate(i, t))
			Animation.TYPE_ROTATION_3D:
				a.rotation_track_insert_key(j, 0.0, src.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D:
				a.scale_track_insert_key(j, 0.0, src.scale_track_interpolate(i, t))
			_:
				a.remove_track(j)
	return a
