extends Node3D
## Valoria, capital of the Good Realms, with Valorian Fields beyond its south gate and the
## royal castle on its hill to the north: the starting area for Valorians.
##
## Everything is placed from the Blender kit in assets/world/valoria/ (built by
## tools/blender/build_valoria_kit.py) with a fixed random seed, so the town is the same
## every time. +Z is south (the fields), -Z is north (the castle).
##
## Test hooks, after "--" on the command line:
##   --view=street|square|gate|fields|castle   start at a viewpoint
##   --shot=/tmp/valoria.png                   save a screenshot and quit
##   --demo                                    walk a set route (for recording with --write-movie)

const KIT := "res://assets/world/valoria/%s.glb"
const HOUSES := ["house_a", "house_b", "house_c", "house_a", "house_b", "house_c", "house_shop"]
const VIEWS := {
	"street": [Vector3(0, 0, 18), 0.0, -0.18, 6.0],
	"square": [Vector3(-9, 0, -4), -0.5, -0.22, 7.5],
	"gate": [Vector3(4, 0, 58), 0.05, -0.12, 7.0],
	"fields": [Vector3(30, 0, 120), -0.45, -0.1, 7.0],
	"castle": [Vector3(12, 0, -132), 0.17, 0.2, 8.0],
	"road": [Vector3(11.8, 0, 98), 0.0, -0.04, 8.5],  # where the walkthrough ends
	"feet": [Vector3(11.8, 0, 98), 0.6, -0.08, 3.2],
}

var terrain: ValoriaTerrain
var player: Player
var hud: WorldHud
var _scenes := {}
var _shapes := {}
var _rng := RandomNumberGenerator.new()
var _zone := ""
var _demo: Array = []
var _demo_i := 0
var _demo_t := 0.0


func _ready() -> void:
	_rng.seed = 2026
	_build_environment()
	terrain = ValoriaTerrain.new()
	add_child(terrain.build(_ground_material()))
	_build_roads()
	_build_walls()
	_build_town()
	_build_square()
	_build_castle_hill()
	_build_fields()
	_build_grass()
	_build_bounds()
	_spawn_player()
	hud = WorldHud.new()
	add_child(hud)
	hud.setup(GameState.current())
	_apply_test_args()


# ---------------------------------------------------------------- placing kit pieces

func _scene(asset: String) -> PackedScene:
	if not _scenes.has(asset):
		_scenes[asset] = load(KIT % asset)
	return _scenes[asset]


## Put a kit piece in the world. collide: "mesh" (exact), "trunk" (a tree trunk) or "none".
func place(asset: String, pos: Vector3, yaw_deg: float = 0.0, size: float = 1.0, collide: String = "mesh") -> Node3D:
	var inst: Node3D = _scene(asset).instantiate()
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	if size != 1.0:
		inst.scale = Vector3.ONE * size
	add_child(inst)
	MaterialLibrary.apply_to_scene(inst)
	if collide == "mesh":
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var key := "%s/%s" % [asset, mi.name]
			if not _shapes.has(key):
				_shapes[key] = (mi as MeshInstance3D).mesh.create_trimesh_shape()
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = _shapes[key]
			body.add_child(cs)
			mi.add_child(body)
	elif collide == "trunk":
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.5
		cyl.height = 5.0
		cs.shape = cyl
		cs.position.y = 2.5
		body.add_child(cs)
		inst.add_child(body)
	return inst


## Same as place() but standing on the ground wherever it is.
func place_on_ground(asset: String, x: float, z: float, yaw_deg: float = 0.0, size: float = 1.0, collide: String = "mesh", sink: float = 0.1) -> Node3D:
	return place(asset, Vector3(x, terrain.height(x, z) - sink, z), yaw_deg, size, collide)


# ---------------------------------------------------------------- sky, light, ground

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.3, 0.5, 0.8)
	sky_mat.sky_horizon_color = Color(0.94, 0.83, 0.66)
	sky_mat.ground_horizon_color = Color(0.82, 0.74, 0.62)
	sky_mat.ground_bottom_color = Color(0.25, 0.24, 0.2)
	sky_mat.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.8, 0.7)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.4
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34, -42, 0)
	sun.light_color = Color(1.0, 0.89, 0.72)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 160.0
	if _arg("demo") != "":
		# lighter settings so the software renderer used for recording keeps up
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _ground_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/ground.gdshader")
	for t in ["grass", "dirt", "rock"]:
		m.set_shader_parameter("%s_albedo" % t, load(MaterialLibrary.TEX % [t, "albedo"]))
		m.set_shader_parameter("%s_normal" % t, load(MaterialLibrary.TEX % [t, "normal"]))
	return m


func _road_material(name: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m: StandardMaterial3D = MaterialLibrary.get_material(name).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = tint
	return m


# ---------------------------------------------------------------- roads

func _line(x0: float, z0: float, x1: float, z1: float, step: float = 3.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(1, int(Vector2(x1 - x0, z1 - z0).length() / step))
	for i in n + 1:
		var t := float(i) / n
		pts.append(Vector2(lerpf(x0, x1, t), lerpf(z0, z1, t)))
	return pts


func _build_roads() -> void:
	var cobble := _road_material("cobblestone")
	var dirt := _road_material("dirt", Color(0.92, 0.88, 0.82))
	add_child(terrain.ribbon(_line(0, -82, 0, 33), 16.5, cobble, 0.04))       # main street
	add_child(terrain.ribbon(_line(-24, -15, 24, -15, 4.0), 30.0, cobble, 0.05))  # town square
	for s in [-1.0, 1.0]:
		add_child(terrain.ribbon(_line(s * 27.5, -78, s * 27.5, 29), 5.0, cobble, 0.04))   # back lanes
		add_child(terrain.ribbon(_line(s * 52.0, -78, s * 52.0, 29), 7.0, dirt, 0.03))    # lanes by the wall
	for z in [16.0, -46.0]:  # cross streets
		add_child(terrain.ribbon(_line(-52, z, 52, z), 4.0, cobble, 0.035))
	var field := PackedVector2Array()
	var z := 30.0
	while z <= 440.0:
		field.append(Vector2(ValoriaTerrain.road_x(z), z))
		z += 3.0
	add_child(terrain.ribbon(field, 6.5, dirt, 0.05))
	add_child(terrain.ribbon(_line(ValoriaTerrain.road_x(112) + 3.0, 112, 38, 112), 3.5, dirt, 0.07))  # farm track
	add_child(terrain.ribbon(_line(0, -186, 0, -84, 2.0), 7.0, cobble, 0.05))  # royal road up the hill


# ---------------------------------------------------------------- walls and gates

func _build_walls() -> void:
	var xs := [-55, -45, -35, -25, -15, 15, 25, 35, 45, 55]
	for i in xs.size():
		place("wall_banner" if i % 3 == 1 else "wall", Vector3(xs[i], 0, 31), 0)
		place("wall", Vector3(xs[i], 0, -82), 180)
	place("gate", Vector3(0, 0, 31), 0)
	place("gate", Vector3(0, 0, -82), 180)
	for zz in range(-76, 25, 10):
		place("wall", Vector3(-61, 0, zz), -90)
		place("wall", Vector3(61, 0, zz), 90)
	for c in [Vector2(-61, 31), Vector2(61, 31), Vector2(-61, -82), Vector2(61, -82)]:
		place("tower", Vector3(c.x, 0, c.y), 0, 1.2)
	for c in [Vector2(-61, -26), Vector2(61, -26), Vector2(-31, 31), Vector2(31, 31), Vector2(-31, -82), Vector2(31, -82)]:
		place("tower", Vector3(c.x, 0, c.y), 0, 1.0)


# ---------------------------------------------------------------- houses

func _house(x: float, z: float, facing: float, shops: bool = false) -> void:
	var pool := HOUSES if shops else HOUSES.slice(0, 6)
	var asset: String = pool[_rng.randi() % pool.size()]
	place(asset, Vector3(x, 0, z), facing + _rng.randf_range(-1.5, 1.5))


func _build_town() -> void:
	var street_z := [24.0, 16.0, 8.0, -38.0, -46.0, -54.0, -62.0, -70.0]
	var full_z := [24.0, 16.0, 8.0, 0.0, -8.0, -16.0, -24.0, -32.0, -40.0, -48.0, -56.0, -64.0, -72.0]
	for s in [-1.0, 1.0]:
		var toward_street: float = -90.0 * s   # west side faces east (+X), east side faces west
		var away: float = 90.0 * s
		for z in street_z:
			if z == 16.0 or z == -46.0:
				continue  # cross streets
			_house(s * 12.0, z, toward_street, true)
			_house(s * 21.0, z, away)
		for z in [-6.0, -15.0, -24.0]:  # facing onto the square
			_house(s * 30.0, z, toward_street, true)
		for z in full_z:
			if z == 16.0 or z == -48.0:
				continue
			if z > -2.0 or z < -32.0:
				_house(s * 33.0, z, toward_street)
			_house(s * 42.0, z, away)
	# props in the lanes
	for s in [-1.0, 1.0]:
		for i in 9:
			var z := -74.0 + i * 12.0 + _rng.randf_range(-2, 2)
			var x: float = s * _rng.randf_range(50.5, 55.0)
			var roll := _rng.randf()
			if roll < 0.35:
				place("oak_%s" % ["a", "b", "c"][_rng.randi() % 3], Vector3(x, 0, z), _rng.randf_range(0, 360), _rng.randf_range(0.85, 1.1), "trunk")
			elif roll < 0.6:
				place("cart", Vector3(x, 0, z), _rng.randf_range(0, 360))
			else:
				for k in 3:
					place(["barrel", "crate", "sacks"][k], Vector3(x + _rng.randf_range(-1, 1), 0, z + k * 1.1), _rng.randf_range(0, 360))
	# lamp posts along the main street
	for z in [26.0, 14.0, 2.0, -34.0, -46.0, -58.0, -70.0]:
		for s in [-1.0, 1.0]:
			place("lamp_post", Vector3(s * 6.3, 0, z), 0)
	for s in [-1.0, 1.0]:
		place("banner_pole", Vector3(s * 6.5, 0, 28.0), 0)
		place("cart", Vector3(s * 8.0, 0, 21.0), 70.0 * s)
		place("barrel", Vector3(s * 7.8, 0, 11.5), 0)
		place("crate", Vector3(s * 8.2, 0, 12.6), 20)


func _build_square() -> void:
	place("well", Vector3(0, 0, -15), 0)
	for s in [-1.0, 1.0]:
		for z in [-8.0, -21.0]:
			place("market_stall", Vector3(s * 17.0, 0, z), -90.0 * s)
			place("barrel", Vector3(s * 19.6, 0, z + 2.0), 0)
			place("crate", Vector3(s * 19.4, 0, z - 2.1), 15)
			place("sacks", Vector3(s * 15.0, 0, z + 2.4), 30)
		place("market_stall", Vector3(s * 9.0, 0, -27.0), 0)
		place("banner_pole", Vector3(s * 6.5, 0, -1.0), 0)
		place("banner_pole", Vector3(s * 6.5, 0, -29.5), 180)
		place("lamp_post", Vector3(s * 23.0, 0, -1.0), 0)
		place("lamp_post", Vector3(s * 23.0, 0, -29.0), 0)
		for z in [-2.5, -27.5]:
			place("oak_%s" % ["a", "b", "c"][_rng.randi() % 3], Vector3(s * 21.0, 0, z), _rng.randf_range(0, 360), 0.8, "trunk")
	place("cart", Vector3(-5.0, 0, -24.0), 200)
	place("barrel", Vector3(3.2, 0, -12.0), 0)


# ---------------------------------------------------------------- the castle hill

func _build_castle_hill() -> void:
	var base := INF
	for p in [Vector2(-34, -230), Vector2(34, -230), Vector2(-34, -178), Vector2(34, -178), Vector2(0, -205)]:
		base = minf(base, terrain.height(p.x, p.y))
	place("castle", Vector3(0, base - 0.5, -207), 0)
	for i in 120:
		var x := _rng.randf_range(-170, 170)
		var z := _rng.randf_range(-320, -95)
		if absf(x) < 12.0 or ValoriaTerrain.hill_distance(x, z) < 60.0 or ValoriaTerrain.outside_city(x, z) < 12.0:
			continue
		var kind := "pine_%s" % ["a", "b"][_rng.randi() % 2] if _rng.randf() < 0.55 else "oak_%s" % ["a", "b", "c"][_rng.randi() % 3]
		place_on_ground(kind, x, z, _rng.randf_range(0, 360), _rng.randf_range(0.8, 1.25), "trunk", 0.3)


# ---------------------------------------------------------------- Valorian Fields

func _build_fields() -> void:
	# fences along the road out of the gate
	var z := 46.0
	while z < 200.0:
		if fmod(z, 36.0) > 8.0:
			var x := ValoriaTerrain.road_x(z)
			var ahead := ValoriaTerrain.road_x(z + 2.0)
			var yaw := rad_to_deg(atan2(ahead - x, 2.0)) + 90.0
			for s in [-1.0, 1.0]:
				place_on_ground("fence", x + s * 5.5, z, yaw, 1.0, "mesh", 0.05)
		z += 4.0
	# the farm
	place_on_ground("farmhouse", 46, 112, -90, 1.0, "mesh", 0.6)
	for p in [Vector2(56, 98), Vector2(60, 104), Vector2(57, 124)]:
		place_on_ground("haystack", p.x, p.y, _rng.randf_range(0, 360), _rng.randf_range(0.9, 1.2), "mesh", 0.2)
	for i in 22:
		var x := _rng.randf_range(30, 95)
		var zz := _rng.randf_range(135, 200)
		place_on_ground("hay_bale", x, zz, _rng.randf_range(0, 360), 1.0, "mesh", 0.25)
	place_on_ground("cart", 38, 104, 40)
	for k in 6:
		place_on_ground("fence", 34 + k * 4.0, 92, 0)
		place_on_ground("fence", 34 + k * 4.0, 132, 0)
	# trees, bushes and rocks across the fields
	var placed := 0
	var tries := 0
	while placed < 260 and tries < 3000:
		tries += 1
		var x := _rng.randf_range(-360, 360)
		var zz := _rng.randf_range(44, 420)
		if absf(x - ValoriaTerrain.road_x(zz)) < 11.0:
			continue
		if x > 25 and x < 100 and zz > 85 and zz < 205:
			continue  # the farm and its hay field
		var roll := _rng.randf()
		var edge := absf(x) > 170 or zz > 300
		if roll < (0.55 if edge else 0.2):
			place_on_ground("pine_%s" % ["a", "b"][_rng.randi() % 2], x, zz, _rng.randf_range(0, 360), _rng.randf_range(0.8, 1.3), "trunk", 0.3)
		elif roll < 0.62:
			place_on_ground("oak_%s" % ["a", "b", "c"][_rng.randi() % 3], x, zz, _rng.randf_range(0, 360), _rng.randf_range(0.8, 1.35), "trunk", 0.3)
		elif roll < 0.85:
			place_on_ground("bush_%s" % ["a", "b"][_rng.randi() % 2], x, zz, _rng.randf_range(0, 360), _rng.randf_range(0.8, 1.4), "none", 0.2)
		else:
			place_on_ground("rock_%s" % ["a", "b", "c"][_rng.randi() % 3], x, zz, _rng.randf_range(0, 360), _rng.randf_range(0.8, 1.6), "mesh", 0.4)
		placed += 1
	# a few trees by the walls on the west and east sides of the city too
	for i in 40:
		var x := _rng.randf_range(70, 200) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var zz := _rng.randf_range(-80, 40)
		place_on_ground("oak_%s" % ["a", "b", "c"][_rng.randi() % 3] if _rng.randf() < 0.6 else "pine_a", x, zz, _rng.randf_range(0, 360), _rng.randf_range(0.8, 1.3), "trunk", 0.3)


## Grass and wildflower tufts over the fields near the city, in chunks that fade out with
## distance so far-off fields cost nothing.
func _build_grass() -> void:
	var card := _tuft_mesh()
	var kinds := [["grass_tuft", 0.88, Vector3(0.78, 0.76, 0.55)], ["flower_tuft", 0.12, Vector3(0.9, 0.88, 0.8)]]
	for kind in kinds:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/grass_tuft.gdshader")
		mat.set_shader_parameter("tuft", load("res://assets/textures/valoria/%s.png" % kind[0]))
		mat.set_shader_parameter("tint", kind[2])
		kind.append(mat)
	var chunk := 32.0
	# the fields south of the city, and the castle hill to the north
	for area in [Rect2(-192, 36, 384, 256), Rect2(-96, -180, 192, 96)]:
		_grass_area(area, chunk, kinds, card)


func _grass_area(area: Rect2, chunk: float, kinds: Array, card: Mesh) -> void:
	var cx := area.position.x
	while cx < area.end.x:
		var cz := area.position.y
		while cz < area.end.y:
			for kind in kinds:
				var xforms: Array[Transform3D] = []
				var colors: Array[Color] = []
				var count := int(chunk * chunk / 3.2 * kind[1])
				for i in count:
					var x := cx + _rng.randf() * chunk
					var z := cz + _rng.randf() * chunk
					if z > 0 and (absf(x - ValoriaTerrain.road_x(z)) < 4.2 or (x > 36 and x < 56 and z > 104 and z < 120)):
						continue
					if z < 0 and (absf(x) < 4.6 or z > -86 or Vector2(x, z + 207).length() < 42):
						continue  # the royal road, the north wall and the castle grounds
					var y := terrain.height(x, z)
					var sc := _rng.randf_range(0.7, 1.35)
					var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.8, 1.25), sc))
					xforms.append(Transform3D(b, Vector3(x, y - 0.03, z)))
					var shade := _rng.randf_range(0.8, 1.1)
					colors.append(Color(shade, shade, shade * _rng.randf_range(0.85, 1.0)))
				if xforms.is_empty():
					continue
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = card
				mm.instance_count = xforms.size()
				for i in xforms.size():
					mm.set_instance_transform(i, xforms[i])
					mm.set_instance_color(i, colors[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.material_override = kind[3]
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.visibility_range_end = 95.0
				mmi.visibility_range_end_margin = 15.0
				mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				add_child(mmi)
			cz += chunk
		cx += chunk


## Two crossed cards, 0.9 m wide and 0.55 m tall, lit as if they were the ground.
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.0, PI / 2.0]:
		var dx := cos(a) * 0.45
		var dz := sin(a) * 0.45
		var quad := [Vector3(-dx, 0, -dz), Vector3(dx, 0, dz), Vector3(dx, 0.55, dz), Vector3(-dx, 0.55, -dz)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[idx])
			st.add_vertex(quad[idx])
	return st.commit()


func _build_bounds() -> void:
	for wall in [[Vector3(1, 0, 0), Vector3(-400, 0, 0)], [Vector3(-1, 0, 0), Vector3(400, 0, 0)],
			[Vector3(0, 0, 1), Vector3(0, 0, -410)], [Vector3(0, 0, -1), Vector3(0, 0, 440)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var plane := WorldBoundaryShape3D.new()
		plane.plane = Plane(wall[0], 0)
		cs.shape = plane
		body.position = wall[1]
		body.add_child(cs)
		add_child(body)


# ---------------------------------------------------------------- the hero

func _spawn_player() -> void:
	player = Player.new()
	player.position = Vector3(0, 0.1, 18)
	add_child(player)
	player.set_model(GameState.build_body(GameState.current()))
	var label := Label3D.new()
	label.text = GameState.current().get("name", "")
	label.font = UIKit.display(700)
	label.font_size = 40
	label.pixel_size = 0.0035
	label.modulate = UIKit.GOLD_LIGHT
	label.outline_size = 10
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.0
	label.no_depth_test = false
	player.add_child(label)
	player.face(0.0)


func _process(_delta: float) -> void:
	if player == null:
		return
	var p := player.global_position
	var zone := ""
	var sub := ""
	if ValoriaTerrain.outside_city(p.x, p.z) < 0.5:
		zone = "Valoria"
		sub = "Capital of the Good Realms"
	elif p.z > ValoriaTerrain.CITY_MAX.y:
		zone = "Valorian Fields"
		sub = "Levels 1–3"
	elif p.z < ValoriaTerrain.CITY_MIN.y:
		zone = "The Royal Road"
		sub = "To the castle of King Aldric the Brave"
	if zone != "" and zone != _zone:
		_zone = zone
		if hud:
			hud.show_zone(zone, sub)
	if p.y < -30.0:
		player.global_position = Vector3(0, 1, 18)
	if not _demo.is_empty():
		_run_demo()


# ---------------------------------------------------------------- test hooks and the demo walk

func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--%s" % key:
			return "yes"
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


func _apply_test_args() -> void:
	var view := _arg("view")
	if VIEWS.has(view):
		var v: Array = VIEWS[view]
		var pos: Vector3 = v[0]
		player.global_position = Vector3(pos.x, terrain.height(pos.x, pos.z) + 0.2, pos.z)
		player.face(v[1])
		player.cam_pitch = v[2]
		player.cam_distance = v[3]
	if _arg("demo") != "":
		_start_demo()
	var shot := _arg("shot")
	if shot != "":
		_screenshot(shot)


func _screenshot(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved screenshot: ", path)
	get_tree().quit()


## A tour for the walkthrough video: up the street to the well, back out of the gate, into
## the fields, then a look back at the city and the castle.
func _start_demo() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if hud:
		hud.hide_help()  # keep the video clean
	player.use_autopilot = true
	player.cam_distance = 5.2
	player.cam_pitch = -0.2
	_demo = [
		["wait", 2.0], ["go", Vector2(0, -2), 1.0], ["go", Vector2(-6, -12), 1.0], ["go", Vector2(0, -22), 0.35],
		["go", Vector2(8, -15), 1.0], ["go", Vector2(2, 4), 1.0], ["go", Vector2(0, 30), 1.0],
		["go", Vector2(0, 48), 1.0], ["go", Vector2(ValoriaTerrain.road_x(80), 80), 1.0],
		["go", Vector2(ValoriaTerrain.road_x(98), 98), 0.35], ["look", 0.0, 6.5], ["end"],
	]
	_demo_i = 0
	_demo_t = 0.0


func _run_demo() -> void:
	if _demo_i >= _demo.size():
		return
	var step: Array = _demo[_demo_i]
	var p := player.global_position
	match step[0]:
		"go":
			var target: Vector2 = step[1]
			var to := Vector3(target.x - p.x, 0, target.y - p.z)
			if to.length() < 1.2:
				_demo_i += 1
				return
			var dir := to.normalized()
			player.autopilot = dir * float(step[2])
			var want := atan2(-dir.x, -dir.z)
			player.cam_yaw = lerp_angle(player.cam_yaw, want, 0.03)
		"wait":
			player.autopilot = Vector3.ZERO
			_demo_t += get_process_delta_time()
			if _demo_t > float(step[1]):
				_demo_t = 0.0
				_demo_i += 1
		"look":
			player.autopilot = Vector3.ZERO
			_demo_t += get_process_delta_time()
			player.cam_yaw = lerp_angle(player.cam_yaw, float(step[1]), 0.035)
			player.cam_pitch = lerpf(player.cam_pitch, -0.04, 0.03)
			player.cam_distance = lerpf(player.cam_distance, 8.5, 0.03)
			if _demo_t > float(step[2]):
				_demo_i += 1
		"end":
			get_tree().quit()
