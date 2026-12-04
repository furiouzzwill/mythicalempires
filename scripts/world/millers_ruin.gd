class_name MillersRuin
extends RefCounted
## The Miller's Ruin in the Ashen Hollow, south-west of Brightmeadow: the mill that burned,
## where Malakar's Gloomspire acolytes have made camp (quest 12). Its stone walls stand broken
## off at different heights, with charred beams fallen across them and the millstones among
## the rubble, on scorched ground. Two dark tents, a violet fire and Vessa's altar, with a
## shard of Gloomspire glass on it, stand round the mill. ValoriaTerrain sinks the hollow and
## flattens its floor.
##
## Built from simple shapes and Valoria's stone and timber until there's a Meshy model of it.
## The acolytes' and Vessa's spots in valorian_fields.json are worked out from AT and YAW.

const AT := ValoriaTerrain.ASHEN_HOLLOW  # the middle of the mill, world x and z
const YAW := 25.0                   # degrees the mill is turned
const HALF := Vector2(5.5, 4.0)     # half the mill's length (local x) and width (local z)
const WALL := 0.75                  # wall thickness
const GLOOM := Color("#b070ff")

static var _rng: RandomNumberGenerator


## Builds the Ruin into Valoria: v is the Valoria scene (for place_on_ground) and terrain
## anything with height(x, z).
static func build(v: Node3D, terrain) -> Node3D:
	_rng = RandomNumberGenerator.new()
	_rng.seed = 1212  # the same ruin every time
	var root := Node3D.new()
	root.name = "MillersRuin"
	v.add_child(root)
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(YAW)), Vector3(AT.x, 0, AT.y))
	var stone := _tint(MaterialLibrary.get_material("stone_grey"), Color(0.62, 0.6, 0.57))
	var burnt := _tint(MaterialLibrary.get_material("timber"), Color(0.2, 0.18, 0.17))
	_ash(root, terrain, 21.0)
	_walls(root, terrain, xf, stone)
	_beams(root, terrain, xf, burnt)
	_millstones(root, terrain, xf, stone)
	_rubble(v, xf)
	_tent(root, terrain, xf, Vector2(-9.5, -3.0), 80.0)
	_tent(root, terrain, xf, Vector2(-9.0, 4.0), 100.0)
	_banner(root, terrain, xf, Vector2(-6.5, -5.5))
	_banner(root, terrain, xf, Vector2(6.5, 5.5))
	_fire(root, terrain, xf, Vector2(6.0, -6.5))
	_altar(root, terrain, xf, stone, Vector2(0.0, -10.2))
	return root


## A world point from the mill's own coordinates, on the ground.
static func _at(terrain, xf: Transform3D, local: Vector2, lift: float = 0.0) -> Vector3:
	var p := xf * Vector3(local.x, 0, local.y)
	p.y = terrain.height(p.x, p.z) + lift
	return p


static func _tint(m: Material, c: Color) -> Material:
	var d := m.duplicate()
	if d is StandardMaterial3D:
		(d as StandardMaterial3D).albedo_color = c
	return d


static func _box(parent: Node3D, size: Vector3, mat: Material, at: Vector3, yaw: float, collide: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = at
	mi.rotation.y = yaw
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi


## The four walls in blocks broken off at different heights, a doorway on the south side
## and one end still standing tall where the gable was.
static func _walls(root: Node3D, terrain, xf: Transform3D, stone: Material) -> void:
	var yaw := deg_to_rad(YAW)
	var block := 1.1
	for side in 4:
		var along_x := side % 2 == 0
		var length := HALF.x * 2.0 if along_x else HALF.y * 2.0 + WALL
		var n := int(round(length / block))
		for i in n:
			var t := -length * 0.5 + (i + 0.5) * length / n
			var local := Vector2(t, HALF.y * (1.0 if side == 0 else -1.0)) if along_x else Vector2(HALF.x * (1.0 if side == 1 else -1.0), t)
			if side == 0 and absf(t) < 1.2:
				continue  # the doorway
			# how much of the wall still stands: low and ragged, the west gable end tall
			var h := 0.6 + _rng.randf() * 1.6
			if side == 3:
				h = 2.2 + (1.0 - absf(t) / (HALF.y + 0.5)) * 2.6 + _rng.randf() * 0.4
			elif side == 2 and t < -2.0:
				h += 1.0
			if _rng.randf() < 0.12 and side != 3:
				h = 0.25 + _rng.randf() * 0.2  # fallen right down
			var at := _at(terrain, xf, local)
			var size := Vector3(length / n + 0.02, h + 0.4, WALL) if along_x else Vector3(WALL, h + 0.4, length / n + 0.02)
			var b := _box(root, size, stone, at + Vector3(0, h * 0.5 - 0.2, 0), yaw)
			b.name = "Wall"
	# the doorway's stone posts
	for s in [-1.0, 1.0]:
		var at := _at(terrain, xf, Vector2(s * 1.45, HALF.y))
		_box(root, Vector3(0.5, 2.6, WALL + 0.12), stone, at + Vector3(0, 1.1, 0), yaw)


## Charred beams: two snapped posts inside, one leaning from the gable, the rest fallen.
static func _beams(root: Node3D, terrain, xf: Transform3D, burnt: Material) -> void:
	var yaw := deg_to_rad(YAW)
	for spot in [Vector2(-2.5, -1.5), Vector2(2.0, 1.2)]:
		var h := 1.6 + _rng.randf() * 1.4
		_box(root, Vector3(0.3, h, 0.3), burnt, _at(terrain, xf, spot) + Vector3(0, h * 0.5 - 0.1, 0), yaw + _rng.randf_range(-0.3, 0.3))
	# leaning from the top of the tall west end down to the floor
	var lean := _box(root, Vector3(0.28, 0.28, 6.4), burnt, _at(terrain, xf, Vector2(-3.2, 0.4), 2.0), yaw + 1.35, false)
	lean.rotation.x = 0.62
	for i in 5:
		var spot := Vector2(_rng.randf_range(-4.2, 4.2), _rng.randf_range(-3.0, 3.0))
		var long := _rng.randf_range(2.2, 4.6)
		var b := _box(root, Vector3(0.26, 0.26, long), burnt, _at(terrain, xf, spot, 0.12), _rng.randf_range(-PI, PI), false)
		b.rotation.x = _rng.randf_range(-0.12, 0.12)


## The two millstones: one lying in the rubble, one leaning on the east wall.
static func _millstones(root: Node3D, terrain, xf: Transform3D, stone: Material) -> void:
	var dark := PlaceholderHumanoid._mat("#2a2724")
	for k in 2:
		var mi := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.95
		m.bottom_radius = 0.95
		m.height = 0.34
		mi.mesh = m
		mi.material_override = stone
		root.add_child(mi)
		var hole := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.16
		hm.bottom_radius = 0.16
		hm.height = 0.36
		hole.mesh = hm
		hole.material_override = dark
		mi.add_child(hole)
		if k == 0:
			mi.global_position = _at(terrain, xf, Vector2(1.2, -1.6), 0.12)
			mi.rotation = Vector3(0.06, 0, 0.08)
		else:
			mi.global_position = _at(terrain, xf, Vector2(4.4, 0.8), 0.92)
			mi.rotation = Vector3(0, deg_to_rad(YAW), 1.25)


static func _rubble(v: Node3D, xf: Transform3D) -> void:
	if not v.has_method("place_on_ground"):
		return
	for i in 16:
		var a := _rng.randf_range(-PI, PI)
		var local := Vector2(cos(a) * (HALF.x + _rng.randf_range(0.2, 2.4)), sin(a) * (HALF.y + _rng.randf_range(0.2, 2.2)))
		var p := xf * Vector3(local.x, 0, local.y)
		v.place_on_ground("rock_%s" % ["a", "b", "c"][i % 3], p.x, p.z, _rng.randf_range(0, 360), _rng.randf_range(0.25, 0.55), "none", 0.1)


## Scorched ground: a dark patch that follows the ground, fading out at its edge.
static func _ash(root: Node3D, terrain, radius: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 14
	var segs := 40
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.18
	for r in rings + 1:
		for s in segs:
			var a := TAU * s / segs
			var d := radius * r / rings
			var x := AT.x + cos(a) * d
			var z := AT.y + sin(a) * d
			var fade := 1.0 - smoothstep(radius * 0.45, radius, d * (1.0 + noise.get_noise_2d(x, z) * 0.35))
			st.set_color(Color(0.11, 0.1, 0.095, clampf(fade, 0.0, 1.0) * 0.82))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, terrain.height(x, z) + 0.06, z))
	for r in rings:
		for s in segs:
			var a := r * segs + s
			var b := r * segs + (s + 1) % segs
			var c := (r + 1) * segs + s
			var d := (r + 1) * segs + (s + 1) % segs
			for i in [a, c, b, b, c, d]:
				st.add_index(i)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Ash"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## A dark Gloomspire tent: an A-frame of heavy cloth on two poles.
static func _tent(root: Node3D, terrain, xf: Transform3D, local: Vector2, yaw_deg: float) -> void:
	var cloth := PlaceholderHumanoid._mat("#2e2838")
	var at := _at(terrain, xf, local)
	var mi := MeshInstance3D.new()
	var m := PrismMesh.new()
	m.size = Vector3(2.6, 1.9, 3.2)
	mi.mesh = m
	mi.material_override = cloth
	root.add_child(mi)
	mi.global_position = at + Vector3(0, 0.9, 0)
	mi.rotation.y = deg_to_rad(YAW + yaw_deg)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.6, 3.0)
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


## A pole with a hanging violet-black banner.
static func _banner(root: Node3D, terrain, xf: Transform3D, local: Vector2) -> void:
	var at := _at(terrain, xf, local)
	var wood := PlaceholderHumanoid._mat("#2b2320")
	var pole := PlaceholderHumanoid._capsule(root, 0.06, 4.2, wood, Vector3.ZERO)
	pole.global_position = at + Vector3(0, 2.0, 0)
	var cloth := PlaceholderHumanoid._mat("#3a2458", 0.95, 0.0, GLOOM, 0.15)
	var flag := _box(root, Vector3(0.9, 1.7, 0.04), cloth, at + Vector3(0, 2.9, 0.08), deg_to_rad(YAW), false)
	flag.position += flag.global_transform.basis.x * 0.5
	# a pale spire stitched on it
	var spire := PlaceholderHumanoid._cone(flag, 0.0, 0.16, 0.9, PlaceholderHumanoid._mat("#d6c8ee"), Vector3(0, 0.05, 0.03))
	spire.scale.z = 0.1


## A campfire burning violet in a ring of stones.
static func _fire(root: Node3D, terrain, xf: Transform3D, local: Vector2) -> void:
	var fire := Node3D.new()
	fire.name = "GloomFire"
	root.add_child(fire)
	fire.global_position = _at(terrain, xf, local)
	var stone := PlaceholderHumanoid._mat("#5d5a56")
	for i in 9:
		var a := TAU * i / 9.0
		PlaceholderHumanoid._ball(fire, 0.13, stone, Vector3(cos(a) * 0.5, 0.06, sin(a) * 0.5)).scale = Vector3(1.2, 0.7, 1.0)
	var wood := PlaceholderHumanoid._mat("#2b2320")
	for k in 3:
		PlaceholderHumanoid._capsule(fire, 0.06, 0.8, wood, Vector3(0, 0.12, 0)).rotation = Vector3(PI / 2.0, k * PI / 3.0, 0)
	var flame := CombatFx.glow_mat(Color("#a060ff"), 3.0, 0.9)
	for k in 3:
		PlaceholderHumanoid._cone(fire, 0.0, 0.16 - k * 0.03, 0.5 - k * 0.08, flame, Vector3((k - 1) * 0.07, 0.35, 0))
	var light := FlickerLight.new()
	light.light_color = Color("#9a60ff")
	light.base_energy = 2.2
	light.omni_range = 6.0
	light.flicker = 0.6
	light.position.y = 0.6
	fire.add_child(light)


## Vessa's altar: a slab of the mill's stone with a shard of Gloomspire glass humming on it.
static func _altar(root: Node3D, terrain, xf: Transform3D, stone: Material, local: Vector2) -> void:
	var at := _at(terrain, xf, local)
	var yaw := deg_to_rad(YAW)
	_box(root, Vector3(2.0, 0.9, 1.1), stone, at + Vector3(0, 0.4, 0), yaw)
	_box(root, Vector3(2.4, 0.18, 1.4), stone, at + Vector3(0, 0.9, 0), yaw, false)
	var shard := MeshInstance3D.new()
	var m := PrismMesh.new()
	m.size = Vector3(0.36, 1.1, 0.3)
	shard.mesh = m
	shard.material_override = CombatFx.glow_mat(GLOOM, 3.2, 0.95)
	root.add_child(shard)
	shard.global_position = at + Vector3(0, 1.55, 0)
	shard.rotation = Vector3(0.12, yaw + 0.6, 0.08)
	var light := FlickerLight.new()
	light.light_color = GLOOM
	light.base_energy = 2.4
	light.omni_range = 7.0
	light.flicker = 0.25
	root.add_child(light)
	light.global_position = at + Vector3(0, 1.9, 0)
	# a ring of small dark stones round it
	var dark := PlaceholderHumanoid._mat("#3a3640")
	for i in 10:
		var a := TAU * i / 10.0
		var s := PlaceholderHumanoid._ball(root, 0.18, dark, Vector3.ZERO)
		s.global_position = at + Vector3(cos(a) * 2.3, 0.05, sin(a) * 2.3)
		s.global_position.y = terrain.height(s.global_position.x, s.global_position.z) + 0.05
		s.scale = Vector3(1.2, 0.6, 1.0)
