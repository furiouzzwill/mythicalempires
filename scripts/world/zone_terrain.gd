class_name ZoneTerrain
extends RefCounted
## The ground of a start zone, shaped from its zone file's "land": rolling ground with a
## flat clearing for the outpost, dirt paths between the places that matter, and a ring of
## mountains closing the zone off.
##
## Coordinates are metres, centred on the outpost. +Z is south, -Z is north.

const STEP := 3.0

var size := 170.0          # half the width of the zone
var hills := 5.0           # how tall the rolling ground gets
var crags := 0.0           # sharp ridges between the paths (mountains, badlands)
var edge := 45.0           # how tall the mountains round the edge are
var flats: Array = []      # [x, z, r]: kept level (the outpost, camps)
var paths: Array = []      # each a PackedVector2Array: dirt tracks, kept fairly level
var path_width := 3.2
## Lines the ground keeps fairly level along without a path (where a border wall runs).
var level_lines: Array = []
## Frozen streams cut across the land: {a, b (Vector2 ends), width (the flat icy bed),
## bank (how far the sides slope up) and depth (below the ground along its middle)}.
var streams: Array = []

var _rolling := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _patches := FastNoiseLite.new()
var _cols := 0
var _heights := PackedFloat32Array()


func _init(land: Dictionary) -> void:
	var seed := int(land.get("seed", 1))
	size = float(land.get("size", size))
	hills = float(land.get("hills", hills))
	crags = float(land.get("crags", crags))
	edge = float(land.get("edge", edge))
	path_width = float(land.get("path_width", path_width))
	_rolling.seed = seed
	_rolling.frequency = 0.008
	_rolling.fractal_octaves = 3
	_detail.seed = seed + 1
	_detail.frequency = 0.06
	_ridge.seed = seed + 2
	_ridge.frequency = 0.018
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 3
	_patches.seed = seed + 3
	_patches.frequency = 0.025
	_patches.fractal_octaves = 2
	for st in land.get("streams", []):
		streams.append({"a": Vector2(float(st.from[0]), float(st.from[1])), "b": Vector2(float(st.to[0]), float(st.to[1])),
			"width": float(st.get("width", 8.0)), "bank": float(st.get("bank", 5.0)), "depth": float(st.get("depth", 2.0))})


## Fill in the heights once the flats and paths are known.
func bake() -> void:
	_cols = int(size * 2.0 / STEP) + 1
	_heights.resize(_cols * _cols)
	for r in _cols:
		for c in _cols:
			_heights[r * _cols + c] = shape(-size + c * STEP, -size + r * STEP)


## Distance from a point to the nearest path's centre line.
func path_distance(x: float, z: float) -> float:
	var best := INF
	var q := Vector2(x, z)
	for line in paths:
		var pts: PackedVector2Array = line
		for i in pts.size() - 1:
			best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])))
	return best


func _line_distance(x: float, z: float) -> float:
	var best := INF
	var q := Vector2(x, z)
	for line in level_lines:
		var pts: PackedVector2Array = line
		for i in pts.size() - 1:
			best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])))
	return best


## How far inside the nearest flat spot a point is (1 = in the middle, 0 = outside it).
func flatness(x: float, z: float) -> float:
	var f := 0.0
	for fl in flats:
		var d := Vector2(x - float(fl[0]), z - float(fl[1])).length()
		f = maxf(f, 1.0 - smoothstep(float(fl[2]), float(fl[2]) + 14.0, d))
	return f


func shape(x: float, z: float) -> float:
	var h := _land(x, z)
	for st in streams:
		var q := Geometry2D.get_closest_point_to_segment(Vector2(x, z), st.a, st.b)
		var d := q.distance_to(Vector2(x, z))
		var half: float = st.width * 0.5
		if d < half + st.bank:
			# the bed follows the lie of the land (not its ridges) along the stream's middle
			var bed: float = _land(q.x, q.y, false) - st.depth
			h = lerpf(h, bed, 1.0 - smoothstep(half, half + st.bank, d))
	return h


## How far a point is from the nearest stream's middle (INF with none).
func stream_distance(x: float, z: float) -> float:
	var best := INF
	for st in streams:
		best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(x, z), st.a, st.b).distance_to(Vector2(x, z)))
	return best


## The ground before any stream cuts it; rough = false leaves out the bumps and ridges.
func _land(x: float, z: float, rough := true) -> float:
	var keep := 1.0 - flatness(x, z)
	var on_path := 1.0 - smoothstep(path_width, path_width + 10.0, path_distance(x, z))
	if not level_lines.is_empty():
		on_path = maxf(on_path, 1.0 - smoothstep(6.0, 16.0, _line_distance(x, z)))
	var h := _rolling.get_noise_2d(x, z) * hills + (_detail.get_noise_2d(x, z) * 0.5 if rough else 0.0)
	if crags > 0.0 and rough:
		h += maxf(0.0, _ridge.get_noise_2d(x, z) + 0.15) * crags * (1.0 - on_path)
	h *= keep * lerpf(1.0, 0.3, on_path)
	var e := maxf(absf(x), absf(z))
	# the mountains round the edge (level ground still wins: a gate near the edge stands
	# in a notch, on the flat, not on the mountain's slope)
	h += smoothstep(size - 55.0, size - 5.0, e) * (edge + _rolling.get_noise_2d(x * 2.5, z * 2.5) * edge * 0.45) * keep
	return h


## Height of the ground as built (matches the mesh between grid points).
func height(x: float, z: float) -> float:
	if _cols == 0:
		return 0.0
	var fx := clampf((x + size) / STEP, 0.0, _cols - 1.001)
	var fz := clampf((z + size) / STEP, 0.0, _cols - 1.001)
	var c := int(fx)
	var r := int(fz)
	var tx := fx - c
	var tz := fz - r
	var h00 := _heights[r * _cols + c]
	var h10 := _heights[r * _cols + c + 1]
	var h01 := _heights[(r + 1) * _cols + c]
	var h11 := _heights[(r + 1) * _cols + c + 1]
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


## The ground mesh with collision. Vertex colours tell the shader where the paths (red),
## bare rock (green) and big soft patches (blue) are.
func build(material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in _cols:
		for c in _cols:
			var x := -size + c * STEP
			var z := -size + r * STEP
			var n := _normal_at(c, r)
			var dirt := 1.0 - smoothstep(path_width * 0.5, path_width + 1.5, path_distance(x, z))
			dirt = maxf(dirt, flatness(x, z) * 0.55 * clampf(_patches.get_noise_2d(x, z) + 0.8, 0.0, 1.0))
			var rock := clampf((0.84 - n.y) * 5.0, 0.0, 1.0)
			var patch := clampf(_patches.get_noise_2d(x * 0.45 + 300.0, z * 0.45) * 0.9 + 0.5, 0.0, 1.0)
			st.set_color(Color(dirt, rock, patch))
			st.set_normal(n)
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, _heights[r * _cols + c], z))
	for r in _cols - 1:
		for c in _cols - 1:
			var i := r * _cols + c
			st.add_index(i)
			st.add_index(i + 1)
			st.add_index(i + _cols)
			st.add_index(i + 1)
			st.add_index(i + _cols + 1)
			st.add_index(i + _cols)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = st.commit()
	mi.material_override = material
	var body := StaticBody3D.new()
	var shape_node := CollisionShape3D.new()
	shape_node.shape = mi.mesh.create_trimesh_shape()
	body.add_child(shape_node)
	mi.add_child(body)
	return mi


func _normal_at(c: int, r: int) -> Vector3:
	var hl := _heights[r * _cols + maxi(c - 1, 0)]
	var hr := _heights[r * _cols + mini(c + 1, _cols - 1)]
	var hd := _heights[maxi(r - 1, 0) * _cols + c]
	var hu := _heights[mini(r + 1, _cols - 1) * _cols + c]
	return Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()
