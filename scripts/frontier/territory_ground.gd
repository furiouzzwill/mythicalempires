extends Node3D
## Loads a fixed grid around the traveler. The same world-space height and road
## functions are used on both sides of every chunk seam.
const River = preload("res://scripts/frontier/coast_river.gd")
const CHUNK := River.CHUNK_SIZE
const RADIUS := 2
const CELLS := 16
const KEEP_RING := RADIUS + 1
const APPROACH := [Vector2(18, -67), Vector2(28, -53), Vector2(36, -41),
	Vector2(53, -37), Vector2(73, -30), Vector2(87, -25), Vector2(106, -15),
	Vector2(124, -8.1), Vector2(157, -7)]
# peak x/z, east-west and north-south falloff, then rise in meters.
const PEAKS := [
	[Vector2(76, -75), Vector2(38, 36), 31.0],
	[Vector2(111, -87), Vector2(45, 39), 49.0],
	[Vector2(162, -78), Vector2(47, 40), 43.0],
	[Vector2(205, -89), Vector2(50, 42), 56.0],
	[Vector2(74, 22), Vector2(41, 42), 32.0],
	[Vector2(112, 52), Vector2(52, 45), 49.0],
	[Vector2(168, 60), Vector2(62, 49), 59.0],
	[Vector2(218, 66), Vector2(53, 44), 47.0],
]

var landmark_requested: Callable
var route: PackedVector2Array
var ridge_route: PackedVector3Array # x, target elevation, z
var settlement_bounds: Rect2
var settlement_height := 5.4
var pads: Array[Vector4] = [] # x, z, radius, elevation
var chunks: Dictionary[Vector2i, Node3D] = {}
var pending: Array[Vector2i] = []
var center := Vector2i(1000000, 1000000)
var terrain_mat := ShaderMaterial.new()


func _init() -> void:
	var ground_shader := Shader.new()
	ground_shader.code = """shader_type spatial;
	varying vec3 world_p;
	varying vec3 world_n;
	void vertex() {
		world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	}
	uniform sampler2D meadow : source_color, filter_linear_mipmap, repeat_enable;
	uniform sampler2D shale : source_color, filter_linear_mipmap, repeat_enable;
	void fragment() {
		float rock = smoothstep(0.19, 0.61, 1.0 - world_n.y);
		// Triplanar rock mapping avoids stretched textures on the mountain faces.
		vec3 w = pow(abs(normalize(world_n)), vec3(4.0));
		w /= max(dot(w, vec3(1.0)), 0.0001);
		vec3 r = texture(shale, world_p.yz * 0.17).rgb * w.x
			+ texture(shale, world_p.xz * 0.17).rgb * w.y
			+ texture(shale, world_p.xy * 0.17).rgb * w.z;
		vec3 g = texture(meadow, world_p.xz * 0.23).rgb;
		float detail = mix(dot(g, vec3(0.24, 0.67, 0.09)), dot(r, vec3(0.3, 0.58, 0.12)), rock);
		ALBEDO = COLOR.rgb * mix(0.72, 1.27, detail);
		ROUGHNESS = 0.97;
	}"""
	terrain_mat.shader = ground_shader
	terrain_mat.set_shader_parameter("meadow", load("res://assets/textures/valoria/grass_meadow_albedo.jpg"))
	terrain_mat.set_shader_parameter("shale", load("res://assets/textures/valoria/rock_albedo.jpg"))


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


static func approach_distance(at: Vector2) -> float:
	var best := INF
	for i in range(1, APPROACH.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(at, APPROACH[i - 1], APPROACH[i])
		best = minf(best, at.distance_to(nearest))
	return best


static func mountains(at: Vector2) -> float:
	var result := 0.0
	for peak: Array in PEAKS:
		var summit: Vector2 = peak[0]
		var span: Vector2 = peak[1]
		var rise: float = peak[2]
		var v := (at - summit) / span
		var d := v.length()
		var spur := sin(atan2(v.y, v.x) * 4.0 + summit.x) * minf(d, 1.0) * 0.13
		result = maxf(result, rise * pow(maxf(0.0, 1.0 - d + spur), 1.12))
	var from_path := smoothstep(7.0, 24.0, approach_distance(at))
	return result * from_path * smoothstep(35.0, 67.0, at.x)


func surface_height(at: Vector2) -> float:
	# Interpolate exactly the same triangles the terrain mesh draws.
	var step_size := float(CHUNK) / CELLS
	var base := (at / step_size).floor() * step_size
	var uv := (at - base) / step_size
	var east := height(base + Vector2(step_size, 0.0))
	var south := height(base + Vector2(0.0, step_size))
	if uv.x + uv.y <= 1.0:
		return height(base) * (1.0 - uv.x - uv.y) + east * uv.x + south * uv.y
	return height(base + Vector2.ONE * step_size) * (uv.x + uv.y - 1.0) + east * (1.0 - uv.y) + south * (1.0 - uv.x)


# x = horizontal distance to the trail, y = interpolated grade at its center.
func ridge_profile(at: Vector2) -> Vector2:
	if ridge_route.size() < 2 or at.x < 76.0 or at.x > 145.0 or at.y < -36.0 or at.y > 50.0:
		return Vector2(INF, 0.0)
	var best := Vector2(INF, 0.0)
	for i in range(1, ridge_route.size()):
		var a := ridge_route[i - 1]
		var b := ridge_route[i]
		var start := Vector2(a.x, a.z)
		var run := Vector2(b.x, b.z) - start
		var t := clampf((at - start).dot(run) / run.length_squared(), 0.0, 1.0)
		var distance := at.distance_to(start + run * t)
		if distance < best.x:
			best = Vector2(distance, lerpf(a.y, b.y, t))
	return best


func height(at: Vector2) -> float:
	var coast := at.x - shore(at.y)
	var h := -3.0 + smoothstep(-12.0, 27.0, coast) * 6.4
	var inland := smoothstep(24.0, 108.0, coast)
	h += inland * (2.7 + sin(at.x * 0.042) * 1.55 + cos(at.y * 0.07) * 1.7)
	h += smoothstep(14.0, 53.0, trail_distance(at)) * inland * (2.4 + sin(at.x * 0.07 + at.y * 0.036) * 2.2)
	h += smoothstep(170.0, 310.0, at.x) * 2.9
	h += bluff(at) * 8.8 + mountains(at)
	var ridge := ridge_profile(at)
	if ridge.x < 10.0:
		h = lerpf(h, ridge.y, 1.0 - smoothstep(2.6, 10.0, ridge.x))
	for pad in pads:
		var d := at.distance_to(Vector2(pad.x, pad.y))
		h = lerpf(h, pad.w, 1.0 - smoothstep(pad.z * 0.70, pad.z, d))
	# The town sits on a graded shelf. Fade back into the hills outside the wall
	# so the existing ridge and wilderness route remain distinct.
	if settlement_bounds.has_area():
		var outside := (at - at.clamp(settlement_bounds.position, settlement_bounds.end)).length()
		h = lerpf(h, settlement_height, 1.0 - smoothstep(1.0, 7.5, outside))
	return River.grade(at, h)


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
	var heath := Color("#486344").lightened(variation)
	var road := Color("#937750").lightened(variation)
	var c := sand.lerp(heath, smoothstep(11.0, 33.0, at.x - shore(at.y)))
	c = c.lerp(Color("#73776d").lightened(variation), smoothstep(0.28, 0.87, bluff(at)) * 0.86)
	c = c.lerp(Color("#6b7069").lightened(variation), smoothstep(6.0, 22.0, mountains(at)) * 0.92)
	c = c.lerp(Color("#a4aaa1"), smoothstep(32.0, 62.0, h) * 0.57)
	var scuff := (1.0 - smoothstep(1.0, 5.0, approach_distance(at))) * smoothstep(49.0, 106.0, at.x)
	c = c.lerp(Color("#7f7951"), scuff * 0.35)
	c = c.lerp(road, (1.0 - smoothstep(2.1, 5.0, trail_distance(at))) * smoothstep(1.0, 3.6, h))
	var ridge := ridge_profile(at)
	if ridge.x < 4.5:
		c = c.lerp(Color("#93785b").lightened(variation), (1.0 - smoothstep(0.45, 4.5, ridge.x)) * 0.62)
	if River.active(at, 1.4):
		c = c.lerp(Color("#736b51"), 0.78 * River.strength(at.y))
	return c
