extends RefCounted
## Terrain-following settlement walls and foot lanes. All dimensions are fictional
## Godot scene units, and both gates stay open for story/service traversal.
const Ground = preload("res://scripts/frontier/territory_ground.gd")
const Kit = preload("res://scripts/frontier/coast_landmarks.gd")
const Hall = preload("res://scripts/frontier/coast_town_hall.gd")
const STONE := Color("#878779")
const TIMBER := Color("#6e5840")
const TRIM := Color("#514138")
const ROOF := Color("#3b515a")
const GLOW := Color("#e8ad63")
const HEIGHT := 3.72

var kit: Kit
var lower: Vector2
var upper: Vector2
var west: Vector2 # center Z, clear width
var east: Vector2
var runs: Array[PackedVector2Array] = []
var stone: StandardMaterial3D
var pave: StandardMaterial3D


func _init(art: Kit) -> void:
	kit = art
	stone = Hall.make_texture("stone_block", Vector3(2.35, 1.5, 1), Color("#a49886"))
	pave = Hall.make_texture("cobblestone_street", Vector3.ONE, Color("#ada596"))


func configure(data: Dictionary) -> void:
	lower = _point(data.min)
	upper = _point(data.max)
	west = _point(data.west_gate)
	east = _point(data.east_gate)
	runs = [
		PackedVector2Array([lower, Vector2(upper.x, lower.y)]),
		PackedVector2Array([Vector2(lower.x, upper.y), upper]),
		PackedVector2Array([lower, Vector2(lower.x, west.x - west.y * 0.5)]),
		PackedVector2Array([Vector2(lower.x, west.x + west.y * 0.5), Vector2(lower.x, upper.y)]),
		PackedVector2Array([Vector2(upper.x, lower.y), Vector2(upper.x, east.x - east.y * 0.5)]),
		PackedVector2Array([Vector2(upper.x, east.x + east.y * 0.5), upper]),
	]


func contains(at: Vector2, margin := 0.0) -> bool:
	return at.x > lower.x - margin and at.x < upper.x + margin and at.y > lower.y - margin and at.y < upper.y + margin


func build_chunk(key: Vector2i, parent: Node3D, ground: Ground) -> void:
	for run in runs:
		var count := ceili(run[0].distance_to(run[1]) / 3.15)
		for j in range(count):
			var a := run[0].lerp(run[1], float(j) / count)
			var b := run[0].lerp(run[1], float(j + 1) / count)
			var middle := (a + b) * 0.5
			if Ground.key_at(middle) == key:
				_wall(parent, ground, a, b)
	var w := Vector2(lower.x, west.x)
	var e := Vector2(upper.x, east.x)
	if Ground.key_at(w) == key:
		_gate(parent, ground, w, west.y, true)
	if Ground.key_at(e) == key:
		_gate(parent, ground, e, east.y, false)


func _wall(parent: Node3D, ground: Ground, a: Vector2, b: Vector2) -> void:
	var d := b - a
	var mid := (a + b) * 0.5
	var node := Node3D.new()
	node.name = "Palisade"
	parent.add_child(node, true)
	var ya := ground.surface_height(a)
	var yb := ground.surface_height(b)
	var y0 := minf(ya, yb)
	var y1 := maxf(ya, yb)
	node.global_position = Vector3(mid.x, (ya + yb) / 2.0, mid.y)
	node.rotation.y = atan2(-d.y, d.x)
	var length := d.length()
	var slope := atan2(yb - ya, length)
	var plinth := kit.box(node, Vector3(0, 0.19, 0), Vector3(length + 0.15, 1.05, 0.82), STONE,
		false, Vector3(0, 0, slope))
	plinth.material_override = stone
	var panels := ceili(length / 0.37)
	for j in range(panels):
		var u := (float(j) + 0.5) / panels
		var x := (u - 0.5) * length
		var sample := a.lerp(b, u)
		var h := ground.surface_height(sample) - node.global_position.y
		var rise := HEIGHT - float((j + int(mid.x)) % 3) * 0.11
		var tint := TIMBER.lightened(float(j % 3) * 0.026)
		kit.box(node, Vector3(x, h + rise / 2.0 + 0.12, 0), Vector3(length / panels + 0.012, rise - 0.15, 0.38), tint)
		kit.box(node, Vector3(x, h + rise + 0.04, 0), Vector3(0.25, 0.31, 0.35), tint,
			false, Vector3(0, 0, PI * 0.25))
	for y in [1.25, 2.65]:
		kit.box(node, Vector3(0, y, 0), Vector3(length + 0.12, 0.15, 0.50), TRIM,
			false, Vector3(0, 0, slope))
	var body := StaticBody3D.new()
	var coll := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(length + 0.16, HEIGHT + 0.50 + y1 - y0, 0.62)
	coll.position.y = 1.75
	coll.shape = bounds
	body.add_child(coll)
	node.add_child(body)


func _gate(parent: Node3D, ground: Ground, at: Vector2, width: float, front: bool) -> void:
	var p := Node3D.new()
	p.name = "WestGate" if front else "EastGate"
	parent.add_child(p)
	p.global_position = Vector3(at.x, ground.surface_height(at), at.y)
	# Leave a full, visible ground-level opening through the wall.
	for side: float in [-1.0, 1.0]:
		var z := side * (width * 0.5 + 0.77)
		var seat := ground.surface_height(at + Vector2(0, z)) - p.global_position.y
		kit.box(p, Vector3(0, seat + 0.22, z), Vector3(2.14, 1.34, 1.96), STONE, true).material_override = stone
		kit.box(p, Vector3(0, seat + 2.76, z), Vector3(1.99, 4.67, 1.73), TIMBER, true)
		kit.box(p, Vector3(0, seat + 5.08, z), Vector3(2.32, 0.37, 2.13), TRIM)
		kit.box(p, Vector3(0, seat + 5.49, z), Vector3(2.62, 0.23, 2.43), ROOF)
		kit.box(p, Vector3(-0.99, seat + 3.36, z), Vector3(0.09, 1.27, 0.66), Color("#294b65"))
		kit.box(p, Vector3(-1.04, seat + 3.48, z), Vector3(0.06, 0.31, 0.31), GLOW,
			false, Vector3(PI / 4.0, 0, 0))
		_lamp(p, Vector3(-1.16, seat + 2.12, z - side * 0.57))
		_lamp(p, Vector3(1.08, seat + 2.12, z - side * 0.57))
	var head := 4.65
	kit.box(p, Vector3(0, head, 0), Vector3(1.23, 0.56, width + 0.25), TRIM)
	kit.box(p, Vector3(0, head + 0.35, 0), Vector3(1.5, 0.17, width + 0.39), ROOF)
	kit.title(p, Vector3(-0.74 if front else 0.74, head + 0.73, 0),
		"Western Landing" if front else "Waystone Gate", 43 if front else 34)


func _lamp(p: Node3D, at: Vector3) -> void:
	kit.box(p, at + Vector3.UP * 0.16, Vector3(0.31, 0.14, 0.29), TRIM)
	var lamp := kit.box(p, at, Vector3(0.19, 0.29, 0.18), GLOW)
	var material := StandardMaterial3D.new()
	material.albedo_color = GLOW
	material.emission_enabled = true
	material.emission = GLOW
	material.emission_energy_multiplier = 0.8
	lamp.material_override = material
	var light := OmniLight3D.new()
	light.position = at
	light.light_energy = 0.67
	light.light_color = Color("#ffc993")
	light.omni_range = 4.6
	p.add_child(light)


func build_streets(parent: Node3D, ground: Ground) -> void:
	_lane(parent, ground, [Vector2(123, -8.1), Vector2(132.7, -7.8)], 4.8)
	_lane(parent, ground, [Vector2(148.7, -6.15), Vector2(162, -6.0), Vector2(175, -4.0), Vector2(182, -10.6)], 4.4)
	_lane(parent, ground, [Vector2(149.2, -3.2), Vector2(150.1, 1.1), Vector2(154, 3.55), Vector2(173.5, 3.6)], 2.78)
	for x: float in [154, 160, 166, 172]:
		_lane(parent, ground, [Vector2(x, 4.55), Vector2(x, 6.03)], 1.13)
	for p: Vector2 in [Vector2(129, -11.8), Vector2(151, 0), Vector2(156, 4.65),
		Vector2(163, 4.65), Vector2(169, 4.65), Vector2(177.65, -7.0)]:
		var local := Vector3(p.x, ground.surface_height(p), p.y) - parent.global_position
		kit.box(parent, local + Vector3.UP * 1.36, Vector3(0.18, 2.73, 0.18), TIMBER)
		_lamp(parent, local + Vector3.UP * 2.77)


func _lane(parent: Node3D, ground: Ground, points: Array, width: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var forward := (b - a).normalized()
		var side := Vector2(-forward.y, forward.x) * width / 2.0
		var slices := ceili(a.distance_to(b) / 0.95)
		for j in range(slices):
			var u := a.lerp(b, float(j) / slices)
			var v := a.lerp(b, float(j + 1) / slices)
			# Two bands across each step so the road follows the collision ground.
			for piece in range(2):
				var r0 := side * (float(piece) - 1.0)
				var r1 := r0 + side
				for at: Vector2 in [u + r0, v + r0, u + r1, v + r0, v + r1, u + r1]:
					surface.set_normal(Vector3.UP)
					surface.set_uv(at * 0.34)
					surface.add_vertex(Vector3(at.x, ground.surface_height(at) + 0.064, at.y)
						- parent.global_position)
	var lane := MeshInstance3D.new()
	lane.mesh = surface.commit()
	lane.material_override = pave
	lane.name = "StoneLane"
	parent.add_child(lane, true)


static func _point(v: Array) -> Vector2:
	return Vector2(float(v[0]), float(v[1]))
