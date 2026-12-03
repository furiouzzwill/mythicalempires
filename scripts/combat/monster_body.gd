class_name MonsterBody
extends Node3D
## A monster's look. Uses the creature's Meshy model when there is one,
## assets/creatures/<slug>/<slug>_base_v01.glb (the highest version wins), and otherwise a
## stand-in built from boxes, cones and balls (the same shapes as the browser build), so a
## Meshy creature drops straight in without code changes.
##
## Faces +Z. animate() walks the legs, lunges on attacks, flaps wings and rolls over on death.

const MODEL_PATH := "res://assets/creatures/%s/%s_base_v%02d.glb"

## Metres from the ground to the top of the head, after the monster's size.
var height := 1.6
var kind := ""
## 1 right after an attack starts, falling to 0.
var atk := 0.0

var _body: Node3D
var _legs: Array[Node3D] = []
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _wings: Array[Node3D] = []
var _tail: Array[Node3D] = []
var _walk := 0.0
var _t := 0.0
var _fall := 0.0
## A rigged Meshy model's player and its clips, when the creature has one.
var _anim: AnimationPlayer
var _clips := {}
var _clip := ""
var _mats := {}
## How fast each walk/run clip's feet move over the ground at 1x, in the game (m/s), so the clip
## is sped up or slowed to the creature's real speed and the feet don't slide.
var _clip_speed := {}
## Half the model's width: how high its middle sits when it lies on its side.
var _half_width := 0.4
var _last_pos := Vector3.INF
var _speed := 0.0


static func build(type: String) -> MonsterBody:
	var b := MonsterBody.new()
	b.kind = type
	var m: Dictionary = GameData.monsters.get(type, {})
	var size := float(m.get("size", 1.0))
	b._body = Node3D.new()
	b._body.name = "Body"
	b.add_child(b._body)
	if not b._load_model(str(m.get("slug", type))):
		b._build_standin(type)
	b._body.scale = Vector3.ONE * size
	b.height *= size
	b._half_width *= size
	for key in b._clip_speed:
		b._clip_speed[key] *= size
	return b


## Plays attack (lunge) and keeps legs, wings and tail moving. dead: lie on the side.
func animate(delta: float, moving: bool, dead: bool) -> void:
	_t += delta
	atk = maxf(0.0, atk - delta * 3.0)
	_fall = move_toward(_fall, 1.0 if dead else 0.0, delta * 4.0)
	# how fast it's really going over the ground
	var here := global_position if is_inside_tree() else Vector3.ZERO
	if _last_pos != Vector3.INF and delta > 0.0:
		var step := Vector2(here.x - _last_pos.x, here.z - _last_pos.z).length() / delta
		_speed = lerpf(_speed, step, clampf(delta * 10.0, 0.0, 1.0))
	_last_pos = here
	if _anim:
		_animate_rig(moving, dead)
		return
	_body.rotation.z = -PI / 2.0 * _fall
	_body.position.y = 0.1 * _fall
	if dead:
		return
	_walk += delta * (9.0 if moving else 0.0)
	var sw := sin(_walk) if moving else 0.0
	for i in _legs.size():
		var even := (i % 2 == 0) if i < 2 else (i % 2 == 1)
		_legs[i].rotation.x = (sw if even else -sw) * 0.6
	var lunge := sin((1.0 - atk) * PI) if atk > 0.0 else 0.0
	_body.position.z = lunge * 0.35
	if _head:
		_head.rotation.x = -lunge * 0.4
	if _arm_r:
		_arm_r.rotation.x = -lunge * 1.6 + sw * 0.3
		_arm_l.rotation.x = -sw * 0.3
	for i in _wings.size():
		_wings[i].rotation.z = (-1.0 if i else 1.0) * (0.25 + sin(_t * (9.0 if moving else 3.0)) * 0.35)
	for i in _tail.size():
		_tail[i].position.x = sin(_t * 3.0 + i * 0.7) * 0.08 * (i + 1)
	_body.position.y = sin(_t * 2.5) * 0.02


# ---------------------------------------------------------------- a Meshy creature

func _load_model(slug: String) -> bool:
	for v in range(9, 0, -1):
		var path := MODEL_PATH % [slug, slug, v]
		if not ResourceLoader.exists(path):
			continue
		var inst: Node3D = load(path).instantiate()
		_body.add_child(inst)
		# Meshy exports come in at any scale: stand it on the ground at the stand-in's height
		var box := _bounds(inst)
		var want := {"wolf": 1.5, "boar": 1.5, "lurker": 1.4, "golem": 3.2, "wyrmling": 2.0, "ashmaw": 2.2}.get(kind, 1.6) as float
		if box.size.y > 0.01:
			var s := want / box.size.y
			inst.scale = Vector3.ONE * s
			inst.position.y = -box.position.y * s
		height = want
		_half_width = maxf(box.size.x, 0.1) * inst.scale.x / 2.0
		_anim = inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim:
			for n in _anim.get_animation_list():
				var low := String(n).to_lower()
				for key in ["run", "walk", "idle", "attack", "death"]:
					var hit: bool = key in low or (key == "idle" and ("alert" in low or "breath" in low)) \
						or (key == "attack" and ("bite" in low or "hit" in low or "punch" in low)) or (key == "death" and "die" in low)
					if hit and not _clips.has(key):
						_clips[key] = n
			for key in ["run", "walk", "idle"]:
				if _clips.has(key):
					_anim.get_animation(_clips[key]).loop_mode = Animation.LOOP_LINEAR
			var sk := inst.find_children("*", "Skeleton3D", true, false)
			if not sk.is_empty():
				for key in ["walk", "run"]:
					if _clips.has(key):
						var pace := foot_speed(_anim.get_animation(_clips[key]), sk[0], _local_xform(sk[0], inst))
						if pace > 0.05:
							_clip_speed[key] = pace * inst.scale.x
		return true
	return false


func _bounds(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		b = (mi as MeshInstance3D).global_transform * b if mi.is_inside_tree() else _local_xform(mi, n) * b
		out = b if first else out.merge(b)
		first = false
	return out


func _local_xform(node: Node3D, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p: Node = node
	while p and p != root:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


func _animate_rig(moving: bool, dead: bool) -> void:
	var want := "idle"
	if dead:
		want = "death"
	elif atk > 0.6 and _clips.has("attack"):
		want = "attack"
	elif moving:
		# walk while wandering, run when chasing: whichever clip's own pace is nearer
		want = "run" if _clips.has("run") else "walk"
		if _clips.has("walk") and _clip_speed.has("walk") and _clip_speed.has("run"):
			var mid: float = (float(_clip_speed.walk) + float(_clip_speed.run)) / 2.0
			want = "walk" if _speed < mid else "run"
	if not _clips.has(want):
		want = "walk" if moving and _clips.has("walk") else "idle"
	var clip: String = _clips.get(want, "")
	if clip != "" and clip != _clip:
		_anim.play(clip, 0.15)
		_clip = clip
	# play the walk and run at the pace it's really going, so the feet grip the ground
	_anim.speed_scale = 1.0
	if moving and _clip_speed.has(want):
		_anim.speed_scale = clampf(_speed / float(_clip_speed[want]), 0.5, 2.0)
	# no death clip: roll over onto its side like the stand-ins, and lie still
	var roll := _fall if not _clips.has("death") else 0.0
	_body.rotation.z = -PI / 2.0 * roll
	_body.position.y = _half_width * roll
	if roll >= 1.0:
		_anim.speed_scale = 0.0
	# no attack clip: lunge forward with the head down
	var lunge := sin((1.0 - atk) * PI) if atk > 0.0 and not dead and not _clips.has("attack") else 0.0
	_body.position.z = lunge * 0.35
	_body.rotation.x = lunge * 0.12


## How fast a walk or run clip's feet move over the ground at 1x (model units a second): the
## median speed of the lowest foot while it's down. 0 when there are no foot bones.
## to_root: the skeleton's place in the model.
static func foot_speed(a: Animation, sk: Skeleton3D, to_root: Transform3D) -> float:
	var feet: Array[int] = []
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i).to_lower()
		if "toe" in n and not "end" in n:
			feet.append(i)
	if feet.is_empty():
		for i in sk.get_bone_count():
			if "foot" in sk.get_bone_name(i).to_lower():
				feet.append(i)
	if feet.is_empty() or a.length <= 0.0:
		return 0.0
	var tracks := {}
	for t in a.get_track_count():
		var bone := String(a.track_get_path(t)).get_slice(":", 1)
		if bone != "":
			tracks["%s|%d" % [bone, a.track_get_type(t)]] = t
	var n := 40
	var paths := []
	for f in feet:
		var chain: Array[int] = []
		var b := f
		while b >= 0:
			chain.push_front(b)
			b = sk.get_bone_parent(b)
		var pts: Array[Vector3] = []
		for i in n + 1:
			var time := a.length * i / n
			var xf := Transform3D.IDENTITY
			for bone in chain:
				var name := sk.get_bone_name(bone)
				var rest := sk.get_bone_rest(bone)
				var pos := rest.origin
				var rot := rest.basis.get_rotation_quaternion()
				var pk := "%s|%d" % [name, Animation.TYPE_POSITION_3D]
				var rk := "%s|%d" % [name, Animation.TYPE_ROTATION_3D]
				if tracks.has(pk):
					pos = a.position_track_interpolate(tracks[pk], time)
				if tracks.has(rk):
					rot = a.rotation_track_interpolate(tracks[rk], time)
				xf = xf * Transform3D(Basis(rot).scaled(rest.basis.get_scale()), pos)
			pts.append(to_root * xf.origin)
		paths.append(pts)
	var low := INF
	for pts in paths:
		for p in pts:
			low = minf(low, p.y)
	var speeds: Array[float] = []
	var dt := a.length / n
	for pts in paths:
		for i in n:
			if pts[i].y < low + 0.03 and pts[i + 1].y < low + 0.03:
				speeds.append(Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).length() / dt)
	if speeds.is_empty():
		return 0.0
	speeds.sort()
	return speeds[speeds.size() / 2]


# ---------------------------------------------------------------- stand-ins

func _build_standin(type: String) -> void:
	var b := _body
	match type:
		"wolf":
			var fur := _mat("#858a91")
			var dark := _mat("#5a5e64")
			_box(b, Vector3(0.5, 0.48, 1.25), fur, Vector3(0, 0.78, 0))
			_head = _pivot(b, Vector3(0, 1.0, 0.7))
			_box(_head, Vector3(0.38, 0.34, 0.4), fur, Vector3(0, 0, 0.1))
			_box(_head, Vector3(0.22, 0.18, 0.3), dark, Vector3(0, -0.06, 0.42))
			for s in [-1.0, 1.0]:
				_cone(_head, 0.07, 0.22, dark, Vector3(s * 0.13, 0.24, 0.02), 4)
				_box(_head, Vector3(0.05, 0.05, 0.02), _mat("#ffcf5a", "#aa6a10"), Vector3(s * 0.1, 0.06, 0.31))
			_cone(b, 0.1, 0.6, fur, Vector3(0, 0.95, -0.82), 5).rotation.x = -2.1
			_quad_legs(b, dark, 0.17, 0.42, 0.58, 0.13)
			height = 1.5
		"boar":
			var hide := _mat("#7a5236")
			var dark := _mat("#4a3020")
			_ball(b, 0.62, hide, Vector3(0, 0.78, 0), 7).scale = Vector3(0.95, 0.85, 1.35)
			_head = _pivot(b, Vector3(0, 0.8, 0.82))
			_box(_head, Vector3(0.44, 0.4, 0.42), hide, Vector3.ZERO)
			_box(_head, Vector3(0.26, 0.2, 0.18), _mat("#b08070"), Vector3(0, -0.06, 0.26))
			for s in [-1.0, 1.0]:
				var tusk := _cone(_head, 0.05, 0.3, _mat("#f0ead8"), Vector3(s * 0.17, -0.08, 0.25), 4)
				tusk.rotation = Vector3(-0.9, 0, s * 0.3)
			for i in 5:
				_cone(b, 0.06, 0.32, dark, Vector3(0, 1.28 - absf(i - 2) * 0.03, 0.45 - i * 0.22), 4)
			_quad_legs(b, dark, 0.26, 0.42, 0.45, 0.15)
			height = 1.5
		"lurker":
			var sk := _mat("#4f7a4a")
			_ball(b, 0.75, sk, Vector3(0, 0.62, 0), 7).scale = Vector3(1.0, 0.62, 1.1)
			_box(b, Vector3(0.9, 0.12, 0.7), _mat("#a8b878"), Vector3(0, 0.3, 0.15))
			for s in [-1.0, 1.0]:
				_ball(b, 0.16, sk, Vector3(s * 0.32, 1.0, 0.45), 5)
				_ball(b, 0.08, _mat("#f6ff6a", "#c0d020"), Vector3(s * 0.32, 1.05, 0.56), 5)
			for i in 6:
				_cone(b, 0.07, 0.4, _mat("#2f4a2c"), Vector3(0.2 if i % 2 else -0.2, 1.02, 0.2 - i * 0.14), 4).rotation.x = -0.6
			_quad_legs(b, sk, 0.48, 0.38, 0.4, 0.16)
			height = 1.4
		"golem":
			var st := _mat("#7d7a72")
			var rune := _mat("#7ff0ff", "#3fd0ff")
			_rock(b, 0.85, st, Vector3(0, 1.75, 0)).scale = Vector3(1.15, 1.05, 0.9)
			_head = _rock(b, 0.42, st, Vector3(0, 2.75, 0.12))
			_box(b, Vector3(0.3, 0.08, 0.05), rune, Vector3(0, 2.78, 0.5))
			_box(b, Vector3(0.1, 0.45, 0.05), rune, Vector3(0.2, 1.8, 0.78))
			_box(b, Vector3(0.35, 0.08, 0.05), rune, Vector3(-0.15, 1.55, 0.78))
			_arm_l = _pivot(b, Vector3(-1.05, 2.2, 0))
			_arm_r = _pivot(b, Vector3(1.05, 2.2, 0))
			for a in [_arm_l, _arm_r]:
				_rock(a, 0.42, st, Vector3(0, -0.5, 0))
				_rock(a, 0.5, st, Vector3(0, -1.15, 0.1))
			for s in [-1.0, 1.0]:
				var leg := _pivot(b, Vector3(s * 0.45, 1.0, 0))
				_rock(leg, 0.45, st, Vector3(0, -0.55, 0))
				_legs.append(leg)
			height = 3.2
		"wyrmling", "ashmaw":
			var boss := type == "ashmaw"
			var sc := _mat("#5a1a12" if boss else "#c2452b")
			var horn := _mat("#e9dcc0")
			_box(b, Vector3(0.7, 0.62, 1.5), sc, Vector3(0, 0.9, 0))
			_box(b, Vector3(0.5, 0.1, 1.2), _mat("#c9732a" if boss else "#f0a050"), Vector3(0, 0.58, 0.05))
			_box(b, Vector3(0.34, 0.34, 0.6), sc, Vector3(0, 1.25, 0.9)).rotation.x = -0.6
			_head = _pivot(b, Vector3(0, 1.55, 1.25))
			_box(_head, Vector3(0.42, 0.34, 0.6), sc, Vector3(0, 0, 0.1))
			_box(_head, Vector3(0.3, 0.14, 0.32), sc, Vector3(0, -0.12, 0.5))
			for s in [-1.0, 1.0]:
				_cone(_head, 0.06, 0.4, horn, Vector3(s * 0.16, 0.25, -0.12), 5).rotation.x = -1.0
				_box(_head, Vector3(0.06, 0.05, 0.02), _mat("#ffe07a", "#ffb020"), Vector3(s * 0.13, 0.06, 0.4))
			for i in 6:
				_cone(b, 0.07, 0.28, horn, Vector3(0, 1.25 - i * 0.02, 0.5 - i * 0.24), 4)
			var tz := -0.75
			for i in 4:
				var s := 0.28 - i * 0.05
				_tail.append(_box(b, Vector3(s, s, 0.45), sc, Vector3(0, 0.9 - i * 0.08, tz)))
				tz -= 0.42
			for s in [-1.0, 1.0]:
				var wing := _pivot(b, Vector3(s * 0.32, 1.2, 0.2))
				var pts := [Vector3(0, 0, 0.35), Vector3(s * 1.6, 0.3, -0.2), Vector3(0, 0, -0.6),
					Vector3(s * 1.6, 0.3, -0.2), Vector3(s * 1.1, -0.1, -0.9), Vector3(0, 0, -0.6)]
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				for p in pts:
					st.add_vertex(p)
				st.generate_normals()
				var wm := _mat("#3a0e0a" if boss else "#8a2a1a").duplicate() as StandardMaterial3D
				wm.cull_mode = BaseMaterial3D.CULL_DISABLED
				var mi := MeshInstance3D.new()
				mi.mesh = st.commit()
				mi.material_override = wm
				wing.add_child(mi)
				_wings.append(wing)
			_quad_legs(b, sc, 0.3, 0.45, 0.6, 0.16)
			if boss:
				var glow := OmniLight3D.new()
				glow.light_color = Color("#ff7a2a")
				glow.omni_range = 6.0
				glow.light_energy = 2.0
				glow.position = Vector3(0, 0.9, 0.6)
				b.add_child(glow)
			height = 2.2 if boss else 2.0
		_:
			_box(b, Vector3(0.8, 0.8, 0.8), _mat("#888888"), Vector3(0, 0.4, 0))
			height = 0.8


func _quad_legs(parent: Node3D, m: Material, w: float, l: float, length: float, thick: float) -> void:
	for p in [Vector2(-w, l), Vector2(w, l), Vector2(-w, -l), Vector2(w, -l)]:
		var g := _pivot(parent, Vector3(p.x, length, p.y))
		_box(g, Vector3(thick, length, thick), m, Vector3(0, -length / 2.0, 0))
		_legs.append(g)


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _add(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, m: Material, pos: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add(parent, bm, m, pos)


func _cone(parent: Node3D, r: float, h: float, m: Material, pos: Vector3, sides: int = 6) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	return _add(parent, cm, m, pos)


func _ball(parent: Node3D, r: float, m: Material, pos: Vector3, segs: int = 8) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = segs
	sm.rings = maxi(3, segs / 2)
	return _add(parent, sm, m, pos)


## A faceted lump for stone creatures.
func _rock(parent: Node3D, r: float, m: Material, pos: Vector3) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.9
	sm.radial_segments = 6
	sm.rings = 3
	var mi := _add(parent, sm, m, pos)
	mi.rotation = Vector3(0.3, 0.7, 0.2)
	return mi


func _mat(hex: String, emissive: String = "") -> StandardMaterial3D:
	var key := hex + emissive
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.roughness = 0.85
		if emissive != "":
			m.emission_enabled = true
			m.emission = Color(emissive)
			m.emission_energy_multiplier = 2.5
		_mats[key] = m
	return _mats[key]
