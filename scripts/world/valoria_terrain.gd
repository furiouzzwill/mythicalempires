class_name ValoriaTerrain
extends RefCounted
## The land around Valoria: a flat city floor inside the walls, gentle rolling Valorian Fields
## to the south, the castle hill to the north, and a ring of high hills closing off the map.
##
## Coordinates are metres. +Z is south (toward the fields), -Z is north (toward the castle).

const CITY_MIN := Vector2(-62.0, -82.0)   # x, z
const CITY_MAX := Vector2(62.0, 32.0)
const HILL_CENTER := Vector2(0.0, -205.0)
const HILL_HEIGHT := 26.0
## The middle of the Ashen Hollow, where the Miller's Ruin stands (MillersRuin builds it).
const ASHEN_HOLLOW := Vector2(-130.0, 215.0)
const SIZE_MIN := Vector2(-420.0, -430.0)
const SIZE_MAX := Vector2(420.0, 460.0)
const STEP := 4.0

var _rolling := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _patches := FastNoiseLite.new()
var _cols := 0
var _rows := 0
var _heights := PackedFloat32Array()


func _init() -> void:
	_rolling.seed = 7
	_rolling.frequency = 0.006
	_rolling.fractal_octaves = 3
	_detail.seed = 11
	_detail.frequency = 0.05
	_patches.seed = 23
	_patches.frequency = 0.02
	_patches.fractal_octaves = 2
	_cols = int((SIZE_MAX.x - SIZE_MIN.x) / STEP) + 1
	_rows = int((SIZE_MAX.y - SIZE_MIN.y) / STEP) + 1
	_heights.resize(_cols * _rows)
	for r in _rows:
		for c in _cols:
			_heights[r * _cols + c] = shape(SIZE_MIN.x + c * STEP, SIZE_MIN.y + r * STEP)


## The road out of the south gate wanders a little as it heads into the fields.
static func road_x(z: float) -> float:
	return sin(z * 0.012) * 18.0 * smoothstep(40.0, 130.0, z)


## Distance from a point to the outside of the city walls (0 inside).
static func outside_city(x: float, z: float) -> float:
	var dx := maxf(maxf(CITY_MIN.x - x, 0.0), x - CITY_MAX.x)
	var dz := maxf(maxf(CITY_MIN.y - z, 0.0), z - CITY_MAX.y)
	return sqrt(dx * dx + dz * dz)


## Distance into the castle hill's footprint (stretched wider east to west).
static func hill_distance(x: float, z: float) -> float:
	var hx := x * 0.75
	var hz := z - HILL_CENTER.y
	return sqrt(hx * hx + hz * hz)


## The terrain's shape, before it's turned into a grid.
func shape(x: float, z: float) -> float:
	var fade := smoothstep(0.0, 45.0, outside_city(x, z))
	var hill := 1.0 - smoothstep(55.0, 125.0, hill_distance(x, z))
	var h := (_rolling.get_noise_2d(x, z) * 7.0 + _detail.get_noise_2d(x, z) * 0.6) * fade * (1.0 - hill * 0.92)
	if z > CITY_MAX.y:  # keep the field road nearly level
		h *= lerpf(0.2, 1.0, smoothstep(5.0, 22.0, absf(x - road_x(z))))
	if absf(x) < 14.0 and z < CITY_MIN.y and z > HILL_CENTER.y:  # and the road up to the castle smooth
		h *= lerpf(0.15, 1.0, smoothstep(4.0, 14.0, absf(x)))
	h += HILL_HEIGHT * hill
	# the Ashen Hollow: a shallow bowl round the Miller's Ruin, its floor flat for the mill
	var ruin := Vector2(x, z).distance_to(ASHEN_HOLLOW)
	h *= lerpf(0.12, 1.0, smoothstep(9.0, 26.0, ruin))
	h -= 3.2 * (1.0 - smoothstep(14.0, 52.0, ruin))
	var edge := maxf(absf(x), absf(z - 15.0))
	h += smoothstep(280.0, 410.0, edge) * (38.0 + _rolling.get_noise_2d(x * 2.0, z * 2.0) * 18.0)
	return h


## Height of the ground as built (matches the mesh between grid points).
func height(x: float, z: float) -> float:
	var fx := clampf((x - SIZE_MIN.x) / STEP, 0.0, _cols - 1.001)
	var fz := clampf((z - SIZE_MIN.y) / STEP, 0.0, _rows - 1.001)
	var c := int(fx)
	var r := int(fz)
	var tx := fx - c
	var tz := fz - r
	var h00 := _heights[r * _cols + c]
	var h10 := _heights[r * _cols + c + 1]
	var h01 := _heights[(r + 1) * _cols + c]
	var h11 := _heights[(r + 1) * _cols + c + 1]
	# same split as the mesh's triangles
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func build(material: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in _rows:
		for c in _cols:
			var x := SIZE_MIN.x + c * STEP
			var z := SIZE_MIN.y + r * STEP
			var h := _heights[r * _cols + c]
			var n := _normal_at(c, r)
			var dirt := 0.0
			if outside_city(x, z) < 0.5:
				dirt = 0.85 + 0.15 * _patches.get_noise_2d(x, z)
			else:
				dirt = clampf((_patches.get_noise_2d(x, z) - 0.35) * 2.0, 0.0, 0.7)
				dirt = maxf(dirt, 1.0 - smoothstep(0.0, 9.0, outside_city(x, z)))
			var rock := clampf((0.86 - n.y) * 5.0, 0.0, 1.0)
			var patch := clampf(_patches.get_noise_2d(x * 0.45 + 300.0, z * 0.45) * 0.9 + 0.5, 0.0, 1.0)
			st.set_color(Color(dirt, rock, patch))
			st.set_normal(n)
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, h, z))
	for r in _rows - 1:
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
	var hu := _heights[mini(r + 1, _rows - 1) * _cols + c]
	return Vector3(hl - hr, 2.0 * STEP, hd - hu).normalized()


## A flat-topped strip that follows the ground, for roads and lanes.
## points: centre line as Vector2(x, z); width in metres.
func ribbon(points: PackedVector2Array, width: float, material: Material, lift: float = 0.05) -> MeshInstance3D:
	# Resample to about 1 m along and across, so the strip hugs the ground instead of
	# bridging over dips and bumps, then give it collision so feet land on the road itself.
	var path := PackedVector2Array()
	for i in points.size() - 1:
		var n := maxi(1, ceili(points[i].distance_to(points[i + 1])))
		for k in n:
			path.append(points[i].lerp(points[i + 1], float(k) / n))
	path.append(points[points.size() - 1])
	var across := maxi(2, ceili(width) + 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size():
		var p := path[i]
		var dir := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-dir.y, dir.x) * width
		for j in across:
			var q: Vector2 = p + side * (float(j) / (across - 1) - 0.5)
			st.set_normal(Vector3.UP)
			st.set_uv(q)
			st.add_vertex(Vector3(q.x, height(q.x, q.y) + lift, q.y))
	for i in path.size() - 1:
		for j in across - 1:
			var k := i * across + j
			st.add_index(k)
			st.add_index(k + across)
			st.add_index(k + 1)
			st.add_index(k + 1)
			st.add_index(k + across)
			st.add_index(k + across + 1)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.create_trimesh_collision()
	return mi
