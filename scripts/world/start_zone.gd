class_name StartZone
extends Node3D
## A race's start zone (every race but the Valorians, who start in Valoria), built from its
## zone file in data/zones/: the land and sky from "land", and the people, monsters, camps
## and quests from the rest, run by the same gameplay layer as Valoria.
##
## Everything here is a stand-in to build on: the ground, sky and scatter (trees, rocks,
## spires...) give each zone its own feel, and the outpost huts, fence and the capital's gate
## are simple shapes until the real buildings are made. Each zone has its own scene in
## scenes/zones/ that only says which zone file to use, so hand-placed art can go in there.
##
## Test hooks, after "--" on the command line:
##   --view=outpost|gate|over|camp:<camp id>   start at a viewpoint
##   --shot=/tmp/zone.png                       save a screenshot and quit
##   --class=mage                               play as another class
##   --nogameplay / --nohud                     just the place

@export_file("*.json") var zone_file := ""

var terrain: ZoneTerrain
var player: Player
var hud: WorldHud
var interactor: Interactor
var gameplay: Gameplay
var zone: Dictionary = {}
var land: Dictionary = {}
var outpost: Dictionary = {}
var gate: Dictionary = {}

var _rng := RandomNumberGenerator.new()
var _mats := {}
var _shapes := {}
var _title := ""
var _name_tag: Label3D


func _ready() -> void:
	FieldsData.use(zone_file)
	zone = FieldsData.data()
	land = zone.get("land", {})
	outpost = land.get("outpost", {})
	gate = land.get("gate", {})
	_rng.seed = int(land.get("seed", 1))
	_ensure_character()
	_build_environment()
	_build_terrain()
	_build_outpost()
	_build_gate()
	_scatter()
	_build_bounds()
	_build_weather()
	if _arg("class") != "":
		GameState.current()["class"] = _arg("class")
	_spawn_player()
	hud = WorldHud.new()
	add_child(hud)
	hud.setup(GameState.current())
	interactor = Interactor.new(player, hud)
	add_child(interactor)
	if _arg("nogameplay") == "":
		gameplay = Gameplay.new()
		add_child(gameplay)
		gameplay.attach(self)
	_apply_test_args()


## Opened straight from the editor (or with someone else's hero), play as a new hero of this
## zone's race so the right quests and spawn are used.
func _ensure_character() -> void:
	var c := GameState.character
	if not c.is_empty() and GameData.start_for(str(c.get("race", ""))).get("data", "") == zone_file:
		return
	var race_id: String = zone.get("race", "valoria")
	var r: Dictionary = GameData.races.get(race_id, {})
	var names: Array = r.get("names", {}).get("male", ["Hero"])
	GameState.character = {"name": str(names[0]), "side": r.get("side", "good"), "race": race_id,
		"sex": "male", "class": str(c.get("class", "warrior")), "level": 1, "city": r.get("city", "")}


# ---------------------------------------------------------------- the land

func _build_environment() -> void:
	var sky: Dictionary = land.get("sky", {})
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(sky.get("top", "#4d80cc"))
	sky_mat.sky_horizon_color = Color(sky.get("horizon", "#f0d4a8"))
	sky_mat.ground_horizon_color = Color(sky.get("ground", "#d1bd9e"))
	sky_mat.ground_bottom_color = Color(sky.get("ground", "#d1bd9e")).darkened(0.7)
	sky_mat.sun_angle_max = 25.0
	var s := Sky.new()
	s.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = s
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(sky.get("ambient_energy", 0.6))
	env.ambient_light_color = Color(sky.get("ambient", "#dbcbb8"))
	env.ambient_light_sky_contribution = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = float(sky.get("exposure", 1.05))
	env.glow_enabled = true
	env.glow_intensity = float(sky.get("glow", 0.45))
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_light_color = Color(sky.get("fog", "#dbcbb3"))
	env.fog_density = float(sky.get("fog_density", 0.003))
	env.fog_sky_affect = 0.3
	env.fog_aerial_perspective = 0.4
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.4
	env.adjustment_enabled = true
	env.adjustment_saturation = float(sky.get("saturation", 1.05))
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	var rot: Array = sky.get("sun_angle", [-34, -42])
	sun.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), 0)
	sun.light_color = Color(sky.get("sun", "#ffe3b8"))
	sun.light_energy = float(sky.get("sun_energy", 1.3))
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)


func _build_terrain() -> void:
	terrain = ZoneTerrain.new(land)
	terrain.flats = [[float(outpost.get("x", 0)), float(outpost.get("z", 0)), float(outpost.get("r", 18)) + 4.0]]
	for camp in zone.get("camps", []):
		if camp.has("x"):
			terrain.flats.append([float(camp.x), float(camp.z), float(camp.get("r", 8)) * 0.6])
	if not gate.is_empty():
		terrain.flats.append([float(gate.x), float(gate.z), 12.0])
	for line in land.get("paths", []):
		var pts := PackedVector2Array()
		for p in line:
			pts.append(Vector2(float(p[0]), float(p[1])))
		terrain.paths.append(pts)
	terrain.bake()
	add_child(terrain.build(_ground_material()))


func _ground_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/zone_ground.gdshader")
	var g: Dictionary = land.get("ground", {})
	var defaults := {"base": {"tex": "grass_meadow"}, "path": {"tex": "dirt_earth"}, "rock": {"tex": "rock"}}
	for layer in defaults:
		var d: Dictionary = g.get(layer, defaults[layer])
		var tex: String = d.get("tex", defaults[layer].tex)
		m.set_shader_parameter("%s_albedo" % layer, load(MaterialLibrary.TEX % [tex, "albedo"]))
		m.set_shader_parameter("%s_normal" % layer, load(MaterialLibrary.TEX % [tex, "normal"]))
		var mul: Array = d.get("mul", [1, 1, 1])
		m.set_shader_parameter("%s_mul" % layer, Vector3(float(mul[0]), float(mul[1]), float(mul[2])))
		m.set_shader_parameter("%s_sat" % layer, float(d.get("sat", 1.0)))
		if d.has("tile"):
			m.set_shader_parameter("%s_tile" % layer, float(d.tile))
	var pm: Array = g.get("patch_mul", [0.85, 0.85, 0.85])
	m.set_shader_parameter("patch_mul", Vector3(float(pm[0]), float(pm[1]), float(pm[2])))
	if g.has("glow"):
		m.set_shader_parameter("glow", float(g.glow))
		m.set_shader_parameter("glow_color", Color(g.get("glow_color", "#ff5a14")))
	return m


func _build_bounds() -> void:
	var e := terrain.size - 10.0
	for wall in [[Vector3(1, 0, 0), Vector3(-e, 0, 0)], [Vector3(-1, 0, 0), Vector3(e, 0, 0)],
			[Vector3(0, 0, 1), Vector3(0, 0, -e)], [Vector3(0, 0, -1), Vector3(0, 0, e)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var plane := WorldBoundaryShape3D.new()
		plane.plane = Plane(wall[0], 0)
		cs.shape = plane
		body.position = wall[1]
		body.add_child(cs)
		add_child(body)


# ---------------------------------------------------------------- the outpost

## Huts in a ring round a cookfire, facing in, with a fence or wall that leaves gaps where
## the paths leave.
func _build_outpost() -> void:
	var c := Vector3(float(outpost.get("x", 0)), 0, float(outpost.get("z", 0)))
	c.y = terrain.height(c.x, c.z)
	var r := float(outpost.get("r", 18))
	var exits: Array = []
	for line in terrain.paths:
		var pts: PackedVector2Array = line
		if pts.size() > 1 and pts[0].distance_to(Vector2(c.x, c.z)) < r:
			exits.append(atan2(pts[1].y - c.z, pts[1].x - c.x))
	var root := Node3D.new()
	root.name = "Outpost"
	add_child(root)
	var fire := Npc.cookfire()
	root.add_child(fire)
	fire.position = c
	# huts
	var want := int(outpost.get("huts", 5))
	var slots := 10
	var placed := 0
	for i in slots:
		if placed >= want:
			break
		var a := TAU * (i + 0.5) / slots
		if _near_exit(a, exits, 0.42):
			continue
		var at := c + Vector3(cos(a), 0, sin(a)) * r * 0.74
		_hut(root, at, atan2(c.x - at.x, c.z - at.z))
		placed += 1
		# a crate or barrel beside the door
		var side := Vector3(cos(a + 0.28), 0, sin(a + 0.28)) * r * 0.62
		place(["crate", "barrel", "sacks"][i % 3], c + side, rad_to_deg(a) + 90.0, 1.0, "none")
	# fence
	var fence: String = outpost.get("fence", "posts")
	if fence != "none":
		var fr := r + 1.6
		var step := 2.2 / fr
		var a := 0.0
		while a < TAU:
			if not _near_exit(a + step * 0.5, exits, 2.6 / fr + step * 0.5):
				_fence_piece(root, c, fr, a, a + step, fence)
			a += step
	# banners either side of each exit
	if outpost.has("banner"):
		for ea in exits:
			for s in [-1, 1]:
				var ba: float = ea + s * 3.4 / (r + 1.6)
				_banner(root, c + Vector3(cos(ba), 0, sin(ba)) * (r + 1.6), ea)


func _near_exit(a: float, exits: Array, within: float) -> bool:
	for e in exits:
		if absf(angle_difference(a, float(e))) < within:
			return true
	return false


## One building facing yaw (its door on the side toward the fire).
func _hut(parent: Node3D, at: Vector3, yaw: float) -> void:
	var style: String = outpost.get("style", "house")
	var wall := _mat(outpost.get("wall", "planks"))
	var roof := _mat(outpost.get("roof", "thatch"))
	var door := _mat("#1c1612")
	var h := Node3D.new()
	parent.add_child(h)
	h.position = at
	h.rotation.y = yaw
	match style:
		"hut":  # round walls and a cone roof (goblins)
			_cyl(h, 2.6, 2.8, 2.6, Vector3(0, 1.3, 0), wall, 10, true)
			_cyl(h, 0.15, 3.4, 2.6, Vector3(0, 3.9, 0), roof, 10)
			_box(h, Vector3(1.2, 1.9, 0.3), Vector3(0, 0.95, 2.62), door)
		"tent":  # a tall cone of cloth or hide (elves, drakefang)
			_cyl(h, 0.08, 3.0, 4.4, Vector3(0, 2.2, 0), wall, 8, true)
			_cyl(h, 0.05, 0.12, 1.2, Vector3(0, 4.8, 0), roof, 6)
			var flap := _cyl(h, 0.0, 0.8, 1.8, Vector3(0, 0.9, 2.2), door, 3)
			flap.rotation.y = PI
		"spire":  # dark stone with a tall pointed roof (Gloomspire)
			_box(h, Vector3(4.2, 3.6, 4.2), Vector3(0, 1.8, 0), wall, true)
			var top := _cyl(h, 0.0, 3.3, 6.5, Vector3(0, 6.85, 0), roof, 4)
			top.rotation.y = PI / 4.0
			_box(h, Vector3(1.2, 2.3, 0.1), Vector3(0, 1.15, 2.12), door)
		_:  # "house": square walls and a pitched roof (dwarves' stone huts)
			_box(h, Vector3(5.0, 3.0, 5.0), Vector3(0, 1.5, 0), wall, true)
			var pr := PrismMesh.new()
			pr.size = Vector3(5.8, 2.2, 5.6)
			var mi := MeshInstance3D.new()
			mi.mesh = pr
			mi.material_override = roof
			mi.position = Vector3(0, 4.1, 0)
			mi.rotation.y = PI / 2.0
			h.add_child(mi)
			_box(h, Vector3(1.3, 2.2, 0.1), Vector3(0, 1.1, 2.52), door)


func _fence_piece(parent: Node3D, c: Vector3, fr: float, a0: float, a1: float, kind: String) -> void:
	var p0 := c + Vector3(cos(a0), 0, sin(a0)) * fr
	var p1 := c + Vector3(cos(a1), 0, sin(a1)) * fr
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(p1.x - p0.x, p1.z - p0.z)
	var length := p0.distance_to(p1)
	var mat := _mat(outpost.get("fence_mat", "planks"))
	var seg := Node3D.new()
	parent.add_child(seg)
	seg.position = mid
	seg.rotation.y = yaw
	match kind:
		"wall":
			_box(seg, Vector3(0.8, 1.4, length + 0.05), Vector3(0, 0.7, 0), mat)
		"spikes":
			for k in 3:
				var stake := _cyl(seg, 0.01, 0.16, 2.6, Vector3(0, 1.1, (k - 1) * length / 3.0), mat, 6)
				stake.rotation.x = 0.0
				stake.rotation.z = 0.25  # leaning outward
		_:
			_cyl(seg, 0.13, 0.15, 1.9, Vector3(0, 0.95, -length * 0.5), mat, 6)
			for y in [0.65, 1.35]:
				_box(seg, Vector3(0.1, 0.16, length), Vector3(0, y, 0), mat)
	# one collision box per piece
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.5, 1.8, length)
	cs.shape = bs
	cs.position.y = 0.9
	body.add_child(cs)
	seg.add_child(body)


func _banner(parent: Node3D, at: Vector3, facing: float) -> void:
	var b := Node3D.new()
	parent.add_child(b)
	b.position = at
	b.rotation.y = -facing + PI / 2.0
	_cyl(b, 0.07, 0.09, 4.6, Vector3(0, 2.3, 0), _mat("#3a2a1c"), 6)
	_box(b, Vector3(1.1, 0.08, 0.08), Vector3(0, 4.4, 0), _mat("#3a2a1c"))
	var cloth := _box(b, Vector3(1.0, 1.9, 0.04), Vector3(0, 3.4, 0), _mat(outpost.banner))
	cloth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## The road ends at the capital's gate: shut until the city is built.
func _build_gate() -> void:
	if gate.is_empty():
		return
	var at := Vector3(float(gate.x), 0, float(gate.z))
	at.y = terrain.height(at.x, at.z) - 0.2
	var g := Node3D.new()
	g.name = "CapitalGate"
	add_child(g)
	g.position = at
	g.rotation.y = deg_to_rad(float(gate.get("yaw", 0)))
	var w := float(gate.get("width", 12))
	var hgt := float(gate.get("height", 14))
	var stone := _mat(gate.get("mat", "stone_grey"))
	for s in [-1, 1]:
		_box(g, Vector3(3.4, hgt, 3.4), Vector3(s * (w * 0.5 + 1.7), hgt * 0.5, 0), stone, true)
		_cyl(g, 0.1, 2.4, 3.0, Vector3(s * (w * 0.5 + 1.7), hgt + 1.5, 0), stone, 4)
	_box(g, Vector3(w + 6.8, 2.6, 3.8), Vector3(0, hgt - 1.3, 0), stone, true)
	_box(g, Vector3(w, hgt - 2.6, 0.6), Vector3(0, (hgt - 2.6) * 0.5, 0), _mat(gate.get("doors", "planks/#6a4a30")), true)
	for s in [-1, 1]:
		var fire := Npc.cookfire()
		g.add_child(fire)
		fire.position = Vector3(s * (w * 0.5 + 1.7), 0.2, 3.0)


# ---------------------------------------------------------------- trees, rocks and the like

func _scatter() -> void:
	for spec in land.get("scatter", []):
		var n := int(spec.get("n", 20))
		var sz: Array = spec.get("size", [0.9, 1.3])
		var tries := 0
		var made := 0
		while made < n and tries < n * 12:
			tries += 1
			var lim := terrain.size - 14.0
			var x := _rng.randf_range(-lim, lim)
			var z := _rng.randf_range(-lim, lim)
			if not _clear_spot(x, z, float(spec.get("keep_off", 3.0))):
				continue
			if spec.get("edge_only", false) and maxf(absf(x), absf(z)) < terrain.size - 60.0:
				continue
			var k := _rng.randf_range(float(sz[0]), float(sz[1]))
			var yaw := _rng.randf_range(0.0, 360.0)
			if spec.has("asset"):
				var assets: Array = spec.asset if spec.asset is Array else [spec.asset]
				place_on_ground(assets[made % assets.size()], x, z, yaw, k, spec.get("collide", "trunk"), float(spec.get("sink", 0.1)))
			else:
				_shape_at(str(spec.get("shape", "spire")), spec, Vector3(x, terrain.height(x, z), z), yaw, k)
			made += 1


## Somewhere to put a tree or rock: off the paths, out of the outpost and camps, clear of the gate.
func _clear_spot(x: float, z: float, keep_off: float) -> bool:
	if terrain.flatness(x, z) > 0.02:
		return false
	var o := Vector2(float(outpost.get("x", 0)), float(outpost.get("z", 0)))
	if Vector2(x, z).distance_to(o) < float(outpost.get("r", 18)) + float(land.get("clearing", 26)):
		return false  # an open clearing round the outpost
	if terrain.path_distance(x, z) < terrain.path_width + keep_off:
		return false
	if not gate.is_empty() and Vector2(x - float(gate.x), z - float(gate.z)).length() < 22.0:
		return false
	return true


func _shape_at(kind: String, spec: Dictionary, at: Vector3, yaw: float, k: float) -> void:
	var mat := _mat(spec.get("mat", "#3a3230"))
	var n := Node3D.new()
	add_child(n)
	n.position = at - Vector3(0, 0.2, 0)
	n.rotation_degrees.y = yaw
	n.scale = Vector3.ONE * k
	match kind:
		"spire":  # a leaning rock needle
			var h := _rng.randf_range(6.0, 16.0)
			var s := _cyl(n, 0.05, _rng.randf_range(1.0, 2.2), h, Vector3(0, h * 0.5, 0), mat, 5)
			s.rotation.z = _rng.randf_range(-0.12, 0.12)
			_solid(n, 1.2, h)
		"deadtree":  # a bare trunk with a few crooked branches
			var h := _rng.randf_range(3.5, 6.0)
			_cyl(n, 0.1, 0.28, h, Vector3(0, h * 0.5, 0), mat, 6)
			for b in 3:
				var br := _cyl(n, 0.03, 0.1, h * 0.45, Vector3(0, h * (0.55 + b * 0.13), 0), mat, 5)
				br.rotation = Vector3(0.9, TAU * b / 3.0 + 0.4, 0)
				br.translate_object_local(Vector3(0, h * 0.2, 0))
			_solid(n, 0.3, h)
		"crystal":  # a cluster of glowing shards
			var glow := _glow_mat(spec.get("glow", "#9a5cff"))
			for c in 4:
				var h := _rng.randf_range(0.8, 2.6)
				var s := _cyl(n, 0.0, _rng.randf_range(0.18, 0.4), h, Vector3(_rng.randf_range(-0.5, 0.5), h * 0.45, _rng.randf_range(-0.5, 0.5)), glow, 5)
				s.rotation = Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4))
		"mushroom":  # a giant toadstool
			var h := _rng.randf_range(1.6, 3.6)
			_cyl(n, 0.22, 0.32, h, Vector3(0, h * 0.5, 0), _mat(spec.get("stalk", "#d8cdb0")), 8)
			var cap := _cyl(n, 0.2, _rng.randf_range(1.0, 1.8), 0.7, Vector3(0, h + 0.2, 0), mat, 10)
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_solid(n, 0.35, h)
		"boulder":
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 1.4
			sm.radial_segments = 7
			sm.rings = 4
			b.mesh = sm
			b.material_override = mat
			b.scale = Vector3(_rng.randf_range(1.0, 1.8), _rng.randf_range(0.7, 1.2), _rng.randf_range(1.0, 1.6))
			n.add_child(b)
			_solid(n, 1.1, 1.2)


func _solid(n: Node3D, radius: float, h: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = radius
	cyl.height = h
	cs.shape = cyl
	cs.position.y = h * 0.5
	body.add_child(cs)
	n.add_child(body)


## Falling snow, drifting ash or rising embers round the hero.
func _build_weather() -> void:
	var kind: String = land.get("weather", "")
	if kind == "" or DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	p.name = "Weather"
	p.amount = 500
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(28, 1, 28)
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	match kind:
		"snow":
			m.albedo_color = Color(1, 1, 1, 0.9)
			p.direction = Vector3(0.3, -1, 0.1)
			p.gravity = Vector3(0, -0.6, 0)
			p.initial_velocity_min = 1.2
			p.initial_velocity_max = 2.0
			p.position = Vector3(0, 12, 0)
		"ash":
			m.albedo_color = Color(0.5, 0.48, 0.5, 0.75)
			p.direction = Vector3(1, -0.4, 0.2)
			p.gravity = Vector3(0, -0.2, 0)
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.4
			p.position = Vector3(0, 10, 0)
		"embers":
			m.albedo_color = Color(1.0, 0.5, 0.15)
			m.emission_enabled = true
			p.amount = 160
			p.direction = Vector3(0.2, 1, 0)
			p.gravity = Vector3(0, 0.3, 0)
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 1.0
			p.position = Vector3(0, -1, 0)
		_:  # "motes": drifting specks of light in the woods
			m.albedo_color = Color(1.0, 0.95, 0.6, 0.8)
			p.amount = 120
			p.gravity = Vector3.ZERO
			p.direction = Vector3(0, 1, 0)
			p.spread = 180.0
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.3
			p.position = Vector3(0, 2, 0)
	set_meta("weather", p)


# ---------------------------------------------------------------- shapes and materials

## Put a kit piece from Valoria's set in the world. collide: "mesh", "trunk" or "none".
func place(asset: String, pos: Vector3, yaw_deg: float = 0.0, size: float = 1.0, collide: String = "mesh") -> Node3D:
	var inst: Node3D = KitBuilding.scene(asset).instantiate()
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
		_solid(inst, 0.5, 5.0)
	return inst


## Same as place() but standing on the ground wherever it is.
func place_on_ground(asset: String, x: float, z: float, yaw_deg: float = 0.0, size: float = 1.0, collide: String = "mesh", sink: float = 0.1) -> Node3D:
	return place(asset, Vector3(x, terrain.height(x, z) - sink, z), yaw_deg, size, collide)


## "planks" (a texture from assets/textures/valoria), "planks/#8a7060" (tinted) or "#8a7060".
func _mat(spec: String) -> StandardMaterial3D:
	if _mats.has(spec):
		return _mats[spec]
	var m := StandardMaterial3D.new()
	var bits := spec.split("/")
	if not bits[0].begins_with("#"):
		m.albedo_texture = load(MaterialLibrary.TEX % [bits[0], "albedo"])
		m.normal_enabled = true
		m.normal_texture = load(MaterialLibrary.TEX % [bits[0], "normal"])
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 2.5
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if bits[bits.size() - 1].begins_with("#"):
		m.albedo_color = Color(bits[bits.size() - 1])
	m.roughness = 0.9
	_mats[spec] = m
	return m


func _glow_mat(col: String) -> StandardMaterial3D:
	var key := "glow" + col
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(col)
		m.emission_enabled = true
		m.emission = Color(col)
		m.emission_energy_multiplier = 2.2
		m.roughness = 0.3
		_mats[key] = m
	return _mats[key]


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		body.add_child(cs)
		mi.add_child(body)
	return mi


func _cyl(parent: Node3D, top: float, bottom: float, h: float, pos: Vector3, mat: Material, sides: int = 8, collide: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top
	cm.bottom_radius = bottom
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = maxf(top, bottom)
		cyl.height = h
		cs.shape = cyl
		body.add_child(cs)
		mi.add_child(body)
	return mi


# ---------------------------------------------------------------- the hero

func _spawn_player() -> void:
	player = Player.new()
	var sp: Dictionary = zone.get("spawn", {})
	var pos := Vector3(float(sp.get("x", 0)), 0, float(sp.get("z", 10)))
	var yaw := float(sp.get("yaw", 0))
	if GameState.spawn.has("pos"):
		pos = GameState.spawn.pos
		yaw = float(GameState.spawn.get("yaw", yaw))
		GameState.spawn = {}
	player.position = Vector3(pos.x, terrain.height(pos.x, pos.z) + 0.3, pos.z)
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
	_name_tag = label
	player.face(yaw)
	if has_meta("weather"):
		player.add_child(get_meta("weather"))


## Inside the outpost's fence monsters give up the chase.
func is_safe_spot(p: Vector3) -> bool:
	var c := Vector2(float(outpost.get("x", 0)), float(outpost.get("z", 0)))
	return Vector2(p.x, p.z).distance_to(c) < float(outpost.get("r", 18)) + 1.0


func _process(_delta: float) -> void:
	if player == null:
		return
	var p := player.global_position
	var title := ""
	var sub := ""
	if is_safe_spot(p):
		title = outpost.get("name", "Outpost")
		sub = zone.get("zone", "")
	elif not gate.is_empty() and Vector2(p.x - float(gate.x), p.z - float(gate.z)).length() < 30.0:
		title = gate.get("name", "The Capital")
		sub = "The city isn't built yet"
	else:
		title = zone.get("zone", "")
		sub = "Levels %s" % GameData.level_range(str(zone.get("levels", "1-5")))
	if title != _title:
		_title = title
		if hud:
			hud.show_zone(title, sub)
	if p.y < terrain.height(p.x, p.z) - 20.0:
		var sp: Dictionary = zone.get("spawn", {})
		player.global_position = Vector3(float(sp.get("x", 0)), terrain.height(float(sp.get("x", 0)), float(sp.get("z", 10))) + 1.0, float(sp.get("z", 10)))


# ---------------------------------------------------------------- test hooks

func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--%s" % key:
			return "yes"
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


func _apply_test_args() -> void:
	var view := _arg("view")
	var at := Vector3.INF
	var look := 0.0
	var pitch := -0.2
	var dist := 7.0
	if view == "outpost":
		var sp: Dictionary = zone.get("spawn", {})
		at = Vector3(float(sp.get("x", 0)), 0, float(sp.get("z", 10)))
		look = float(sp.get("yaw", 0))
		dist = 9.0
	elif view == "over":  # high over the outpost
		at = Vector3(float(outpost.get("x", 0)), 0, float(outpost.get("z", 0)) + 26.0)
		pitch = -0.7
		dist = 32.0
	elif view == "gate" and not gate.is_empty():
		at = Vector3(float(gate.x), 0, float(gate.z) + 30.0)
		dist = 8.0
		pitch = -0.08
	elif view.begins_with("camp:"):
		for camp in zone.get("camps", []):
			if camp.id == view.substr(5) and camp.has("x"):
				at = Vector3(float(camp.x) + 4.0, 0, float(camp.z) + float(camp.get("r", 8)) + 10.0)
				dist = 8.0
	if at != Vector3.INF:
		player.global_position = Vector3(at.x, terrain.height(at.x, at.z) + 0.2, at.z)
		player.face(look)
		player.cam_pitch = pitch
		player.cam_distance = dist
	if _arg("nohud") != "" and hud:
		hud.visible = false
		if gameplay:
			gameplay.hud.visible = false
	var shot := _arg("shot")
	if shot != "":
		_screenshot(shot)


func _screenshot(path: String) -> void:
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved screenshot: ", path)
	get_tree().quit()
