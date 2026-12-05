extends Node3D
## Loads a fixed grid around the traveler. The same world-space height and road
## functions are used on both sides of every chunk seam.
const CHUNK := 48
const RADIUS := 2
const CELLS := 16
const KEEP_RING := RADIUS + 1

var landmark_requested: Callable
var route: PackedVector2Array
var pads: Array[Vector4] = [] # x, z, radius, elevation
var chunks: Dictionary[Vector2i, Node3D] = {}
var pending: Array[Vector2i] = []
var center := Vector2i(1000000, 1000000)
var terrain_mat := StandardMaterial3D.new()


func _init() -> void:
	terrain_mat.vertex_color_use_as_albedo = true
	terrain_mat.roughness = 0.97


static func key_at(xz: Vector2) -> Vector2i:
	return Vector2i(floori(xz.x / CHUNK), floori(xz.y / CHUNK))


static func shore(z: float) -> float:
	return -5.0 + sin(z * 0.046) * 6.0 + sin(z * 0.103) * 2.6


func trail_distance(at: Vector2) -> float:
	var best := 10000.0
	for i in range(1, route.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(at, route[i - 1], route[i])
		best = minf(best, at.distance_to(nearest))
	return best


# The low ridge separates the cove from the inland country. Its two lowered
# saddles are traversable without a waypoint, sign, or painted quest road.
static func bluff(at: Vector2) -> float:
	var ridge_x := 43.0 + sin(at.y * 0.10) * 3.2
	var across := 1.0 - smoothstep(2.5, 20.0, absf(at.x - ridge_x))
	var gully := smoothstep(2.0, 16.0, absf(at.y + 38.0))
	var shoulder := smoothstep(3.0, 16.0, absf(at.y + 87.0))
	var span := 1.0 - smoothstep(38.0, 65.0, absf(at.y + 58.0))
	return across * lerpf(0.15, 1.0, minf(gully, shoulder)) * span


func height(at: Vector2) -> float:
	var coast := at.x - shore(at.y)
	var h := -3.0 + smoothstep(-12.0, 27.0, coast) * 6.4
	var inland := smoothstep(24.0, 108.0, coast)
	h += inland * (2.7 + sin(at.x * 0.042) * 1.55 + cos(at.y * 0.07) * 1.7)
	h += smoothstep(14.0, 53.0, trail_distance(at)) * inland * (2.4 + sin(at.x * 0.07 + at.y * 0.036) * 2.2)
	h += smoothstep(170.0, 310.0, at.x) * 2.9
	h += bluff(at) * 8.8
	for pad in pads:
		var d := at.distance_to(Vector2(pad.x, pad.y))
		h = lerpf(h, pad.w, 1.0 - smoothstep(pad.z * 0.70, pad.z, d))
	return h


func update_center(at: Vector2) -> void:
	var next := key_at(at)
	if next == center:
		return
	center = next
	pending.clear()
	for key in chunks.keys():
		if maxi(absi(key.x - center.x), absi(key.y - center.y)) > KEEP_RING:
			remove_child(chunks[key])
			chunks[key].queue_free()
			chunks.erase(key)
	for z in range(-RADIUS, RADIUS + 1):
		for x in range(-RADIUS, RADIUS + 1):
			var key := center + Vector2i(x, z)
			if not chunks.has(key):
				pending.append(key)
	pending.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - center).length_squared() < (b - center).length_squared())


func step() -> void:
	if not pending.is_empty():
		var key: Vector2i = pending.pop_front()
		_make_chunk(key)


func _make_chunk(key: Vector2i) -> void:
	var tile := Node3D.new()
	tile.name = "Chunk_%d_%d" % [key.x, key.y]
	tile.position = Vector3(key.x * CHUNK, 0, key.y * CHUNK)
	add_child(tile)
	chunks[key] = tile
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stride := float(CHUNK) / CELLS
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for z in range(CELLS + 1):
		for x in range(CELLS + 1):
			var at := Vector2(key * CHUNK) + Vector2(x, z) * stride
			var h := height(at)
			points.append(Vector3(x * stride, h, z * stride))
			colors.append(_color(at, h))
			var dx := height(at + Vector2(0.5, 0)) - height(at - Vector2(0.5, 0))
			var dz := height(at + Vector2(0, 0.5)) - height(at - Vector2(0, 0.5))
			normals.append(Vector3(-dx, 1, -dz).normalized())
	for z in range(CELLS):
		for x in range(CELLS):
			var a := z * (CELLS + 1) + x
			var b := a + 1
			var c := a + CELLS + 1
			var d := c + 1
			for i: int in [a, b, c, b, d, c]:
				st.set_normal(normals[i])
				st.set_color(colors[i])
				st.add_vertex(points[i])
	st.index()
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	ground.material_override = terrain_mat
	tile.add_child(ground)
	ground.create_trimesh_collision()
	var shape := ground.get_child(0).get_child(0) as CollisionShape3D
	(shape.shape as ConcavePolygonShape3D).backface_collision = true
	if landmark_requested.is_valid():
		landmark_requested.call(key, tile)


func _color(at: Vector2, h: float) -> Color:
	var variation := (sin(at.x * 0.61 + at.y * 1.21) + sin(at.x * 0.16 - at.y * 0.22)) * 0.043
	var sand := Color("#b09a70").lightened(variation)
	var heath := Color("#546a46").lightened(variation)
	var road := Color("#937750").lightened(variation)
	var c := sand.lerp(heath, smoothstep(11.0, 33.0, at.x - shore(at.y)))
	c = c.lerp(Color("#73776d").lightened(variation), smoothstep(0.28, 0.87, bluff(at)) * 0.86)
	c = c.lerp(road, (1.0 - smoothstep(2.1, 5.0, trail_distance(at))) * smoothstep(1.0, 3.6, h))
	return c
