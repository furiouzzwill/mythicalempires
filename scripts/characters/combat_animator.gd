class_name CombatAnimator
extends AnimationTree
## Plays a rigged hero's clips for moving and fighting (the moves in data/game_data.json
## "animations"):
##  - standing, walking and running blend by speed, and the stance turns into the fighting
##    stance while in combat;
##  - an attack plays over the top with the whole body when standing still, and only from the
##    waist up while moving, so you can swing while running;
##  - a flinch on top when hit, and the death clip (held on the ground, or played backwards to
##    stand up again).
## Clips are trimmed so they stay where the hero stands: the drift some clips have (a combo
## that walks forward, a stance off to one side) is taken out.

const LOWER_BODY := ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "LeftToe_End",
	"RightUpLeg", "RightLeg", "RightFoot", "RightToeBase", "RightToe_End"]
## How fast the walk and run clips move along the ground at 1x (m/s); stance "walk_speed" and
## "run_speed" override these for the clips in use.
const CLIP_SPEED := {"run": 4.3, "walk": 1.45}
const FIRE := AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE
const FADE_OUT := AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT

## Moves this model can do: name -> {"clip", "from", "to", "hit", "speed", ...}.
var moves := {}
var _bt: AnimationNodeBlendTree
var _skel := ""
var _chan := 1
var _action_left := 0.0
## A leap in progress: the clip runs at the move's speed on the ground and is stretched to
## fit the flight while in the air ({"base", "air_speed", "t0", "t1", "elapsed"}).
var _leap := {}
## Seconds left of a planted move, when the legs play the move too (not the walk or run).
var _planted_left := 0.0
var _move_w := 0.0
var _walk_w := 0.0
var _run_w := 0.0
var _combat_w := 0.0
var _clip_speed := CLIP_SPEED.duplicate()
var _dead := false
var _dead_w := 0.0
var _rise_left := -1.0
var _death_len := 1.0


## A ready animator for a rigged model, or null if it lacks the clips to walk and run. A class
## can stand differently (classes.<class>.stance in the data overrides the shared stance).
static func build(model: Node3D, ap: AnimationPlayer, cls: String = "") -> CombatAnimator:
	var data: Dictionary = GameData.animations.duplicate()
	var st: Dictionary = data.get("stance", {}).duplicate()
	var own: Dictionary = data.get("classes", {}).get(cls, {}).get("stance", {})
	for key in own:
		if ap.has_animation(str(own[key])):
			st[key] = own[key]
	data.stance = st
	for key in ["relaxed", "walk", "run"]:
		if not ap.has_animation(str(st.get(key, ""))):
			return null
	var t := CombatAnimator.new()
	t.name = "CombatAnimator"
	model.add_child(t)
	t._setup(ap, data)
	return t


func has_move(name: String) -> bool:
	return moves.has(name)


## True while an attack or other move is playing.
func is_acting() -> bool:
	return _action_left > 0.0


## Play a move. Returns {"impact": seconds until the blow lands, "length": seconds,
## "hand": which hand a spell or shot leaves ("right", "left" or "both"), "air": [lift-off,
## landing] seconds for leaps}, or {} if this model doesn't have it.
## flight: for a leap, how many seconds to stay in the air (the clip's air is stretched to it).
## lead: play it at whatever pace lands the blow this many seconds from now (a spell's wind-up
## filling its cast bar).
func play(name: String, flight: float = -1.0, lead: float = -1.0) -> Dictionary:
	if not moves.has(name) or _dead:
		return {}
	var m: Dictionary = moves[name]
	var other := _chan
	_chan = 1 - _chan
	var node: AnimationNodeAnimation = _bt.get_node("act%d" % _chan)
	node.animation = m.clip
	node.start_offset = float(m.from)
	node.timeline_length = float(m.to) - float(m.from)
	var speed := float(m.speed)
	if lead > 0.0 and float(m.hit) > float(m.from):
		speed = (float(m.hit) - float(m.from)) / lead
	set("parameters/act%d_ts/scale" % _chan, speed)
	set("parameters/shot%d/request" % _chan, FIRE)
	if get("parameters/shot%d/active" % other):
		set("parameters/shot%d/request" % other, FADE_OUT)
	var length := (float(m.to) - float(m.from)) / speed
	_action_left = length
	_leap = {}
	_planted_left = 0.0
	var out := {"impact": maxf(0.0, (float(m.hit) - float(m.from)) / speed), "length": length,
		"hand": str(m.get("hand", "right"))}
	if m.has("air"):
		var t0 := (float(m.air[0]) - float(m.from)) / speed
		var air := (float(m.air[1]) - float(m.air[0])) / speed
		if flight > 0.0:
			# hold the jump for the whole flight: slower in the air, normal on the ground
			_leap = {"base": speed, "air_speed": (float(m.air[1]) - float(m.air[0])) / flight, "t0": t0, "t1": t0 + flight, "elapsed": 0.0}
			length += flight - air
			_action_left = length
			out.length = length
			out.impact += flight - air
			air = flight
		out.air = [t0, t0 + air]
	if m.has("planted"):
		# rooted until a moment after landing (or after the blow, for a move without a leap)
		var until: float = (float(out.air[1]) if out.has("air") else float(out.impact)) + float(m.planted)
		out.planted = until
		_planted_left = until
		_move_w = 0.0
	return out


## Stop the move playing (a cast that was interrupted), easing back to standing.
func cancel() -> void:
	for c in 2:
		if get("parameters/shot%d/active" % c):
			set("parameters/shot%d/request" % c, FADE_OUT)
	_action_left = 0.0
	_leap = {}
	_planted_left = 0.0


## A flinch from the waist up when hit (skipped while attacking, so swings aren't cut).
func flinch(big: bool = false) -> void:
	if _dead or is_acting():
		return
	var m: Dictionary = moves.get("stagger" if big else "flinch", {})
	if m.is_empty():
		return
	var node: AnimationNodeAnimation = _bt.get_node("hit_anim")
	node.animation = m.clip
	node.start_offset = float(m.from)
	node.timeline_length = float(m.to) - float(m.from)
	set("parameters/hit_ts/scale", float(m.speed))
	set("parameters/hit/request", FIRE)


func die() -> void:
	_dead = true
	_rise_left = -1.0
	set("parameters/death_seek/seek_request", 0.0)
	set("parameters/death_ts/scale", 1.0)
	for c in 2:
		set("parameters/shot%d/request" % c, FADE_OUT)


## Get back up: the fall played backwards. Returns how long it takes.
func rise() -> float:
	_dead = false
	set("parameters/death_seek/seek_request", _death_len - 0.02)
	set("parameters/death_ts/scale", -1.8)
	_rise_left = (_death_len - 0.45) / 1.8
	return _rise_left


## Call every frame with the hero's ground speed.
func tick(delta: float, speed: float, walking: bool, in_combat: bool) -> void:
	_action_left = maxf(0.0, _action_left - delta)
	if not _leap.is_empty():
		_leap.elapsed = float(_leap.elapsed) + delta
		var e := float(_leap.elapsed)
		var airborne := e >= float(_leap.t0) and e < float(_leap.t1)
		set("parameters/act%d_ts/scale" % _chan, float(_leap.air_speed) if airborne else float(_leap.base))
		if e >= float(_leap.t1):
			_leap = {}
	var k := clampf(delta * 8.0, 0.0, 1.0)
	var moving := speed > 0.3
	_planted_left = maxf(0.0, _planted_left - delta)
	_move_w = 0.0 if _planted_left > 0.0 else lerpf(_move_w, 1.0 if moving else 0.0, k)
	_walk_w = lerpf(_walk_w, 1.0 if moving else 0.0, k)
	_run_w = lerpf(_run_w, 1.0 if moving and not walking else 0.0, k)
	_combat_w = move_toward(_combat_w, 1.0 if in_combat else 0.0, delta * 2.5)
	if _rise_left >= 0.0:
		_rise_left -= delta
	var dead_target := 1.0 if _dead or _rise_left > 0.0 else 0.0
	_dead_w = move_toward(_dead_w, dead_target, delta * (8.0 if dead_target > 0.5 else 4.0))
	for s in ["1", "2"]:
		set("parameters/idle%s/blend_amount" % s, _combat_w)
		set("parameters/mv1_%s/blend_amount" % s, _walk_w)
		set("parameters/mv2_%s/blend_amount" % s, _run_w)
		set("parameters/walk_ts%s/scale" % s, clampf(speed / float(_clip_speed.walk), 0.6, 1.8) if moving else 1.0)
		set("parameters/run_ts%s/scale" % s, clampf(speed / float(_clip_speed.run), 0.6, 1.8) if moving else 1.0)
	set("parameters/legs/blend_amount", _move_w)
	set("parameters/dead/blend_amount", _dead_w)


# ---------------------------------------------------------------- building the tree

func _setup(ap: AnimationPlayer, data: Dictionary) -> void:
	anim_player = get_path_to(ap)
	ap.stop()
	ap.active = false
	var st: Dictionary = data.stance
	_clip_speed = {"walk": float(st.get("walk_speed", CLIP_SPEED.walk)), "run": float(st.get("run_speed", CLIP_SPEED.run))}
	for n in ap.get_animation_list():
		var a := ap.get_animation(n)
		if not a.has_meta("hips_track"):
			a.set_meta("hips_track", _hips_track(a))
	var hips_track: int = ap.get_animation(st.relaxed).get_meta("hips_track")
	_skel = String(ap.get_animation(st.relaxed).track_get_path(hips_track)).split(":")[0] if hips_track >= 0 else ""
	for m in data.get("moves", {}):
		var mv: Dictionary = data.moves[m]
		if ap.has_animation(str(mv.clip)):
			moves[m] = mv
	var sk: Skeleton3D = null
	for s in get_parent().find_children("*", "Skeleton3D", true, false):
		sk = s
		break
	for mv in moves.values():
		if mv.get("ground_feet", false) and sk:
			_ground_feet(ap.get_animation(mv.clip), sk)
	_fix_drift(ap, st)
	for key in ["relaxed", "combat", "walk", "run"]:
		if ap.has_animation(str(st.get(key, ""))):
			ap.get_animation(st[key]).loop_mode = Animation.LOOP_LINEAR
	var combat_clip: String = st.combat if ap.has_animation(str(st.get("combat", ""))) else st.relaxed
	var death_clip: String = st.death if ap.has_animation(str(st.get("death", ""))) else st.relaxed
	_death_len = ap.get_animation(death_clip).length

	_bt = AnimationNodeBlendTree.new()
	var base1 := _loco("1", st, combat_clip)
	var base2 := _loco("2", st, combat_clip)
	# two action channels taking turns, so a new move fades in over the last one
	var below := base1
	for c in 2:
		var a := AnimationNodeAnimation.new()
		a.animation = st.relaxed
		a.use_custom_timeline = true
		a.loop_mode = Animation.LOOP_NONE
		_bt.add_node("act%d" % c, a)
		_bt.add_node("act%d_ts" % c, AnimationNodeTimeScale.new())
		_bt.connect_node("act%d_ts" % c, 0, "act%d" % c)
		var shot := AnimationNodeOneShot.new()
		shot.fadein_time = 0.1
		shot.fadeout_time = 0.22
		_bt.add_node("shot%d" % c, shot)
		_bt.connect_node("shot%d" % c, 0, below)
		_bt.connect_node("shot%d" % c, 1, "act%d_ts" % c)
		below = "shot%d" % c
	# legs follow the walk or run while moving, whatever the arms are doing
	var legs := AnimationNodeBlend2.new()
	legs.sync = true
	legs.filter_enabled = true
	for b in LOWER_BODY:
		legs.set_filter_path(NodePath("%s:mixamorig_%s" % [_skel, b]), true)
	_bt.add_node("legs", legs)
	_bt.connect_node("legs", 0, below)
	_bt.connect_node("legs", 1, base2)
	# a flinch from the waist up
	var ha := AnimationNodeAnimation.new()
	ha.animation = st.relaxed
	ha.use_custom_timeline = true
	ha.loop_mode = Animation.LOOP_NONE
	_bt.add_node("hit_anim", ha)
	_bt.add_node("hit_ts", AnimationNodeTimeScale.new())
	_bt.connect_node("hit_ts", 0, "hit_anim")
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = 0.06
	hit.fadeout_time = 0.25
	hit.filter_enabled = true
	for path in _upper_body_paths(ap.get_animation(st.relaxed)):
		hit.set_filter_path(path, true)
	_bt.add_node("hit", hit)
	_bt.connect_node("hit", 0, "legs")
	_bt.connect_node("hit", 1, "hit_ts")
	# dying, and getting up again (the fall backwards)
	var da := AnimationNodeAnimation.new()
	da.animation = death_clip
	_bt.add_node("death", da)
	_bt.add_node("death_seek", AnimationNodeTimeSeek.new())
	_bt.connect_node("death_seek", 0, "death")
	_bt.add_node("death_ts", AnimationNodeTimeScale.new())
	_bt.connect_node("death_ts", 0, "death_seek")
	var dead := AnimationNodeBlend2.new()
	_bt.add_node("dead", dead)
	_bt.connect_node("dead", 0, "hit")
	_bt.connect_node("dead", 1, "death_ts")
	_bt.connect_node("output", 0, "dead")
	tree_root = _bt
	active = true
	for c in 2:
		set("parameters/act%d_ts/scale" % c, 1.0)
	set("parameters/hit_ts/scale", 1.0)
	set("parameters/death_ts/scale", 1.0)


## Standing (relaxed and fighting), walking and running, blended; returns the output node.
func _loco(s: String, st: Dictionary, combat_clip: String) -> String:
	var parts := {"idle_r": st.relaxed, "idle_c": combat_clip, "walk": st.walk, "run": st.run}
	for p in parts:
		var a := AnimationNodeAnimation.new()
		a.animation = parts[p]
		_bt.add_node(p + s, a)
	_bt.add_node("walk_ts" + s, AnimationNodeTimeScale.new())
	_bt.connect_node("walk_ts" + s, 0, "walk" + s)
	_bt.add_node("run_ts" + s, AnimationNodeTimeScale.new())
	_bt.connect_node("run_ts" + s, 0, "run" + s)
	for pair in [["idle" + s, "idle_r" + s, "idle_c" + s], ["mv1_" + s, "idle" + s, "walk_ts" + s], ["mv2_" + s, "mv1_" + s, "run_ts" + s]]:
		var b := AnimationNodeBlend2.new()
		b.sync = true
		_bt.add_node(pair[0], b)
		_bt.connect_node(pair[0], 0, pair[1])
		_bt.connect_node(pair[0], 1, pair[2])
	return "mv2_" + s


func _upper_body_paths(a: Animation) -> Array[NodePath]:
	var out: Array[NodePath] = []
	for t in a.get_track_count():
		var path := String(a.track_get_path(t))
		var bone := path.get_slice(":", 1).trim_prefix("mixamorig_")
		if path.contains(":") and not (bone in LOWER_BODY):
			var np := NodePath(path)
			if not out.has(np):
				out.append(np)
	return out


static func _hips_track(a: Animation) -> int:
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and String(a.track_get_path(t)).ends_with("Hips"):
			return t
	return -1


## Keep the lowest foot on the ground all through a clip: its own jumping up and down comes
## out (a leap's height comes from the flight arc instead), and so does a clip that floats a
## little high on this skeleton. The poses, tucked knees and all, stay.
func _ground_feet(a: Animation, sk: Skeleton3D) -> void:
	if a.has_meta("feet_grounded"):
		return
	a.set_meta("feet_grounded", true)
	var tracks := {}
	for t in a.get_track_count():
		var bone := String(a.track_get_path(t)).get_slice(":", 1)
		if bone != "":
			tracks["%s|%d" % [bone, a.track_get_type(t)]] = t
	var chains := []
	for side in ["Left", "Right"]:
		var chain := []
		var b := sk.find_bone("mixamorig_%sToeBase" % side)
		while b >= 0:
			chain.push_front(b)
			b = sk.get_bone_parent(b)
		chains.append(chain)
	var hips_track: int = a.get_meta("hips_track")
	if hips_track < 0 or chains[0].is_empty():
		return
	# how far the lowest toe is off the floor, sampled through the clip
	var lift := {}
	var step := 1.0 / 30.0
	var t := 0.0
	while t <= a.length + 0.0001:
		var low := INF
		for chain in chains:
			var xf := Transform3D.IDENTITY
			for bone in chain:
				var name := sk.get_bone_name(bone)
				var rest := sk.get_bone_rest(bone)
				var pos := rest.origin
				var rot := rest.basis.get_rotation_quaternion()
				var scl := rest.basis.get_scale()
				var pk := "%s|%d" % [name, Animation.TYPE_POSITION_3D]
				var rk := "%s|%d" % [name, Animation.TYPE_ROTATION_3D]
				if tracks.has(pk):
					pos = a.position_track_interpolate(tracks[pk], t)
				if tracks.has(rk):
					rot = a.rotation_track_interpolate(tracks[rk], t)
				xf = xf * Transform3D(Basis(rot).scaled(scl), pos)
			low = minf(low, xf.origin.y)
		lift[t] = low - 0.02
		t += step
	var times := lift.keys()
	for i in a.track_get_key_count(hips_track):
		var kt := a.track_get_key_time(hips_track, i)
		var j := clampi(int(kt / step), 0, times.size() - 2)
		var u := clampf((kt - float(times[j])) / step, 0.0, 1.0)
		var off := lerpf(float(lift[times[j]]), float(lift[times[j + 1]]), u)
		var v: Vector3 = a.track_get_key_value(hips_track, i)
		a.track_set_key_value(hips_track, i, Vector3(v.x, v.y - off, v.z))


## Take out the drift: at the start and end of every move (and of the looping stances) the
## hips sit over the same spot as in the relaxed stance; the sway in between stays.
func _fix_drift(ap: AnimationPlayer, st: Dictionary) -> void:
	var ref_anim := ap.get_animation(st.relaxed)
	var rt: int = ref_anim.get_meta("hips_track")
	if rt < 0:
		return
	var ref: Vector3 = ref_anim.position_track_interpolate(rt, 0.0)
	var cuts := {}
	for m in moves.values():
		var list: Array = cuts.get(m.clip, [])
		list.append_array([float(m.from), float(m.to)])
		# a leap's forward travel comes out only while it's in the air (closely, every 1/20 s,
		# since a leap doesn't fly at an even speed), so the feet never slide
		if m.has("air"):
			var a0 := float(m.air[0])
			var a1 := float(m.air[1])
			var t := a0
			while t < a1:
				list.append(t)
				t += 0.05
			list.append(a1)
		cuts[m.clip] = list
	for key in ["combat", "walk", "run"]:
		if ap.has_animation(str(st.get(key, ""))):
			cuts[st[key]] = cuts.get(st[key], [])
	for clip in cuts:
		var a := ap.get_animation(clip)
		var tr: int = a.get_meta("hips_track")
		if tr < 0 or a.has_meta("drift_fixed"):
			continue
		a.set_meta("drift_fixed", true)
		var pts: Array = [0.0, a.length]
		pts.append_array(cuts[clip])
		pts.sort()
		var at := {}
		for p in pts:
			at[p] = a.position_track_interpolate(tr, p)
		for i in a.track_get_key_count(tr):
			var t := a.track_get_key_time(tr, i)
			var j := 0
			while j < pts.size() - 2 and t > pts[j + 1]:
				j += 1
			var t0: float = pts[j]
			var t1: float = pts[j + 1]
			var u := 0.0 if t1 - t0 < 0.0001 else clampf((t - t0) / (t1 - t0), 0.0, 1.0)
			var drift: Vector3 = (at[t0] as Vector3).lerp(at[t1], u) - ref
			var v: Vector3 = a.track_get_key_value(tr, i)
			a.track_set_key_value(tr, i, Vector3(v.x - drift.x, v.y, v.z - drift.z))
