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
var streets: Array
var runs: Array[PackedVector2Array] = []
var stone: StandardMaterial3D
var pave: StandardMaterial3D
var lane_count := 0


func _init(art: Kit) -> void:
	kit = art
	stone = Hall.make_texture("stone_block", Vector3(2.35, 1.5, 1), Color("#a49886"))
	pave = Hall.make_texture("cobblestone_street", Vector3.ONE, Color("#ada596"))


func configure(data: Dictionary, lanes: Array) -> void:
	streets = lanes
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

	for corner: Vector2 in [lower, Vector2(upper.x, lower.y), upper, Vector2(lower.x, upper.y)]:
		if Ground.key_at(corner) == key:
			_watchtower(parent, ground, corner)


func _watchtower(parent: Node3D, ground: Ground, at: Vector2) -> void:
	var p := Node3D.new()
	p.name = "CornerWatch"
	parent.add_child(p, true)
	p.global_position = Vector3(at.x, ground.surface_height(at), at.y)
	kit.box(p, Vector3(0, 0.58, 0), Vector3(2.85, 2.20, 2.85), STONE, true).material_override = stone
	kit.box(p, Vector3(0, 2.68, 0), Vector3(2.47, 3.03, 2.47), TIMBER, true)
	kit.box(p, Vector3(0, 4.30, 0), Vector3(3.0, 0.35, 3.0), TRIM)
	for x: float in [-1.33, 1.33]:
		for z: float in [-1.33, 1.33]:
			kit.box(p, Vector3(x, 5.07, z), Vector3(0.18, 1.63, 0.18), TRIM)
	for side: float in [-1.0, 1.0]:
		kit.box(p, Vector3(side * 0.88, 6.08, 0), Vector3(1.95, 0.20, 3.37), ROOF,
			false, Vector3(0, 0, -side * 0.45))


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
	if front:
		kit.box(p, Vector3(0, 5.25, 0), Vector3(2.6, 0.62, width + 3.7), TIMBER)
		for side: float in [-1.0, 1.0]:
			kit.box(p, Vector3(side * 1.12, 6.1, 0), Vector3(2.57, 0.25, width + 4.25), ROOF,
				false, Vector3(0, 0, -side * 0.38))
			for z: float in [-width * 0.32, 0.0, width * 0.32]:
				kit.box(p, Vector3(side * 1.32, 5.34, z), Vector3(0.06, 0.37, 0.25), TRIM)
	if front:
		kit.box(p, Vector3(-1.55, 4.67, 0), Vector3(0.16, 0.76, width * 0.82), TRIM)
		var gate_sign := Label3D.new()
		gate_sign.text = "WESTERN LANDING"
		gate_sign.font = UIKit.display(700)
		gate_sign.font_size = 47
		gate_sign.pixel_size = 0.009
		gate_sign.outline_size = 4
		gate_sign.modulate = Color("#ffdf93")
		gate_sign.position = Vector3(-1.65, 4.67, 0)
		gate_sign.rotation.y = -PI * 0.5
		p.add_child(gate_sign)
	else:
		kit.title(p, Vector3(0.74, head + 0.73, 0), "Waystone Gate", 34)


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
	for street: Dictionary in streets:
		var points: Array[Vector2] = []
		for at: Array in street.points:
			points.append(_point(at))
		_lane(parent, ground, points, float(street.width))
	for p: Vector2 in [Vector2(130, -11.7), Vector2(144, -10.6), Vector2(154, -3.5),
		Vector2(169, -4.5), Vector2(159, -18), Vector2(179.7, -20),
		Vector2(143.9, 16.0), Vector2(156, 21.4), Vector2(174, 14.0),
		Vector2(186, 17.3), Vector2(197.5, 12.5), Vector2(198, -8.3), Vector2(205, -17.4)]:
		var local := Vector3(p.x, ground.surface_height(p), p.y) - parent.global_position
		kit.box(parent, local + Vector3.UP * 1.36, Vector3(0.18, 2.73, 0.18), TIMBER)
		_lamp(parent, local + Vector3.UP * 2.77)


func doorstep(parent: Node3D, ground: Ground, house: Vector2, toward_lane: Vector2, length: float) -> void:
	_lane(parent, ground, [house + toward_lane * 2.1, house + toward_lane * length], 1.35)


func _lane(parent: Node3D, ground: Ground, points: Array, width: float) -> void:
	var surface := SurfaceTool.new()
	lane_count = (lane_count + 1) % 32
	var lift := 0.062 + float(lane_count) * 0.001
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
					surface.add_vertex(Vector3(at.x, ground.surface_height(at) + lift, at.y)
						- parent.global_position)
	for i in range(1, points.size() - 1):
		var center: Vector2 = points[i]
		for j in range(12):
			var a := center + Vector2.from_angle(float(j) * TAU / 12.0) * width * 0.5
			var b := center + Vector2.from_angle(float(j + 1) * TAU / 12.0) * width * 0.5
			for at: Vector2 in [center, a, b]:
				surface.set_normal(Vector3.UP)
				surface.set_uv(at * 0.34)
				surface.add_vertex(Vector3(at.x, ground.surface_height(at) + lift, at.y) - parent.global_position)
	var lane := MeshInstance3D.new()
	lane.mesh = surface.commit()
	lane.material_override = pave
	lane.name = "StoneLane"
	parent.add_child(lane, true)


static func _point(v: Array) -> Vector2:
	return Vector2(float(v[0]), float(v[1]))
