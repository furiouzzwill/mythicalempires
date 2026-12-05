extends RefCounted
## Brook and bridge on the west approach. The terrain, water and banks use the
## same centerline, so the channel matches at streamed chunk boundaries.
const Kit = preload("res://scripts/frontier/coast_landmarks.gd")
const Hall = preload("res://scripts/frontier/coast_town_hall.gd")
const CHUNK_SIZE := 48
const MIN_Z := -53.0
const MAX_Z := 13.0
const BRIDGE := Vector2(116.7, -8.1)
const DECK_WIDTH := 5.25
const DECK_LENGTH := 14.7
const DECK_Y := 5.48
const RAMP_REACH := 10.2
const LINE := [Vector2(112, MIN_Z), Vector2(114, -42), Vector2(118, -31),
	Vector2(115.5, -21), Vector2(116.8, -10), Vector2(117, -3), Vector2(117.3, 4), Vector2(120, MAX_Z)]
const STONE := Color("#736a59")
const OAK := Color("#755138")
const IRON := Color("#3f403d")
var kit: Kit
var water := ShaderMaterial.new()
var stone: StandardMaterial3D
var timber: StandardMaterial3D


func _init(art: Kit) -> void:
	kit = art
	stone = Hall.make_texture("stone_block", Vector3(2.1, 1.1, 1), Color("#a39d8b"))
	timber = Hall.make_texture("planks", Vector3(1.0, 2.5, 1), Color("#978066"))
	var shader := Shader.new()
	shader.code = """shader_type spatial;
	render_mode cull_disabled;
	void fragment() {
		float t = TIME;
		float x = UV.x;
		float z = UV.y;
		float p = sin(z*2.9+t*2.25+sin(x*17.0-z*0.45)*1.2);
		float q = sin(z*7.6+t*4.75+x*22.0);
		float glint = pow(max(0.0, p*q), 6.0);
		float edge = smoothstep(0.28,0.49,abs(x-0.5));
		float foam = edge * smoothstep(0.40,0.87, p*0.62+q*0.38);
		vec3 base = mix(vec3(0.075,0.27,0.29),vec3(0.21,0.41,0.36),edge);
		ALBEDO = mix(base,vec3(0.61,0.75,0.66), foam*0.57+glint*0.21);
		NORMAL_MAP = vec3(0.5+q*0.042,0.5+p*0.043,1.0);
		ROUGHNESS = 0.25 + edge*0.16;
		SPECULAR = 0.86;
	}"""
	water.shader = shader


static func center(z: float) -> float:
	for i in range(1, LINE.size()):
		var b: Vector2 = LINE[i]
		if z <= b.y:
			var a: Vector2 = LINE[i - 1]
			return lerpf(a.x, b.x, clampf(inverse_lerp(a.y, b.y, z), 0.0, 1.0))
	return LINE[-1].x


static func water_y(z: float) -> float:
	return 3.35 + (z - BRIDGE.y) * 0.022


static func half_width(z: float) -> float:
	return 3.25 + sin(z * 0.29) * 0.39 + sin(z * 0.1) * 0.34


static func strength(z: float) -> float:
	return smoothstep(MIN_Z, MIN_Z + 5.5, z) * (1.0 - smoothstep(MAX_Z - 4.5, MAX_Z, z))


static func active(at: Vector2, margin := 0.0) -> bool:
	return at.y > MIN_Z and at.y < MAX_Z and absf(at.x - center(at.y)) < half_width(at.y) + margin


static func grade(at: Vector2, uncut: float) -> float:
	if at.x < 102.0 or at.x > 127.0 or at.y < MIN_Z or at.y > MAX_Z:
		return uncut
	var h := uncut
	var r := absf(at.x - BRIDGE.x)
	var along := absf(at.y - BRIDGE.y)
	# Graded shoulders meet both ends of the bridge; cut the bed last.
	var shoulder := (1.0 - smoothstep(7.6, 12.4, r)) * (1.0 - smoothstep(2.8, 6.0, along))
	h = lerpf(h, DECK_Y - 0.11, shoulder)
	var offset := absf(at.x - center(at.y))
	var width := half_width(at.y)
	var bed := water_y(at.y) - 1.15
	var bank := lerpf(bed, water_y(at.y) + 0.18, smoothstep(width - 1.45, width + 0.8, offset))
	return lerpf(h, bank, strength(at.y) * (1.0 - smoothstep(width + 0.8, width + 4.8, offset)))


func build_chunk(parent: Node3D, key: Vector2i) -> void:
	# The whole channel lies in x chunk 2, but water is divided at each z seam.
	if key.x != 2:
		return
	var from := maxf(MIN_Z, key.y * CHUNK_SIZE)
	var to := minf(MAX_Z, (key.y + 1) * CHUNK_SIZE)
	if to <= from:
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := ceili((to - from) / 0.7)
	for i in range(count):
		var a := lerpf(from, to, float(i) / count)
		var b := lerpf(from, to, float(i + 1) / count)
		for uv: Vector2 in [Vector2(0,a),Vector2(1,a),Vector2(0,b),Vector2(1,a),Vector2(1,b),Vector2(0,b)]:
			var z := uv.y
			var span := (half_width(z) + 0.95) * lerpf(0.36, 1.0, strength(z))
			var at := Vector3(center(z) + lerpf(-span, span, uv.x), water_y(z), z)
			surface.set_uv(uv)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(at - parent.global_position)
	var run := MeshInstance3D.new()
	run.name = "RiverSurface"
	run.mesh = surface.commit()
	run.material_override = water
	run.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(run)


func build_bridge(p: Node3D, west_ground: float, east_ground: float) -> void:
	p.global_position = Vector3(BRIDGE.x, DECK_Y, BRIDGE.y)
	var half := DECK_LENGTH * 0.5
	for x: float in [-6.3, 6.3]:
		kit.box(p, Vector3(x, -1.25, 0), Vector3(2.05, 2.45, DECK_WIDTH + 0.8), STONE, true).material_override = stone
		kit.box(p, Vector3(x, -0.22, 0), Vector3(2.0, 0.30, DECK_WIDTH + 0.74), STONE).material_override = stone
	# Ramps overlap the terrain at the low end and the deck at the high end.
	# This keeps even a controller without step-up from catching a plank lip.
	_ramp(p, -1.0, west_ground)
	_ramp(p, 1.0, east_ground)
	# The deck uses one smooth collider with individual painted planks above it.
	kit.box(p, Vector3(0, -0.13, 0), Vector3(DECK_LENGTH, 0.26, DECK_WIDTH), OAK, true).material_override = timber
	for i in range(32):
		var x := lerpf(-half + 0.23, half - 0.23, float(i) / 31.0)
		var board := kit.box(p, Vector3(x, 0.016, 0), Vector3(0.443, 0.047, DECK_WIDTH - 0.02),
			OAK.lightened(float(i % 4) * 0.04))
		board.material_override = timber if i % 4 != 0 else kit.mat(OAK)
	for z: float in [-DECK_WIDTH / 2.0, DECK_WIDTH / 2.0]:
		for y: float in [0.41, 0.91]:
			kit.box(p, Vector3(0, y, z), Vector3(DECK_LENGTH, 0.18, 0.18), OAK, y > 0.8)
		kit.box(p, Vector3(0, -0.37, z * 0.87), Vector3(DECK_LENGTH, 0.42, 0.33), OAK)
		for i in range(7):
			var x := lerpf(-half + 0.34, half - 0.34, float(i) / 6.0)
			kit.box(p, Vector3(x, 0.53, z), Vector3(0.28, 1.24, 0.31), OAK)
			kit.box(p, Vector3(x, 1.18, z), Vector3(0.35, 0.12, 0.37), IRON)
			if i == 0 or i == 6:
				_lantern(p, Vector3(x, 1.39, z))


func _ramp(p: Node3D, side: float, ground_level: float) -> void:
	var inner := Vector2(side * (DECK_LENGTH * 0.5 - 0.54), 0.0)
	var outer := Vector2(side * RAMP_REACH, ground_level - DECK_Y - 0.12)
	var low_x := inner if inner.x < outer.x else outer
	var high_x := outer if inner.x < outer.x else inner
	var stretch := high_x - low_x
	var slope := stretch.angle()
	var mid := (inner + outer) * 0.5
	var normal := Vector2(-sin(slope), cos(slope))
	var box_center := mid - normal * 0.12
	kit.box(p, Vector3(box_center.x, box_center.y, 0),
		Vector3(stretch.length(), 0.24, DECK_WIDTH), OAK, true, Vector3(0, 0, slope)).material_override = timber


func _lantern(p: Node3D, at: Vector3) -> void:
	kit.box(p, at + Vector3.UP * 0.19, Vector3(0.35, 0.11, 0.35), IRON)
	var glass := kit.box(p, at, Vector3(0.21, 0.26, 0.21), Color("#f1b267"))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#f1b267")
	glow.emission_enabled = true
	glow.emission = Color("#ffad58")
	glow.emission_energy_multiplier = 1.25
	glass.material_override = glow
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_color = Color("#ffc083")
	bulb.light_energy = 1.1
	bulb.omni_range = 5.8
	p.add_child(bulb)
