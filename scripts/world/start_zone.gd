class_name StartZone
extends Node3D
## A race's start zone (every race but the Valorians, who start in Valoria), built from its
## zone file in data/zones/: the land and sky from "land", and the people, monsters, camps
## and quests from the rest, run by the same gameplay layer as Valoria.
##
## Everything here is a stand-in to build on: the ground, sky and scatter (trees, rocks,
## spires...) give each zone its own feel, and the outpost huts, fence and the capital's gate
## are simple shapes until the real buildings are made. A zone with real buildings lists them
## as a "kit" (Meshy models) on its outpost and gate; see _build_kit_outpost and _build_kit_gate.
## "streams" cut frozen streams across the land, and "bridges" carry the road over them. Each zone has its own scene in
## scenes/zones/ that only says which zone file to use, so hand-placed art can go in there.
##
## Test hooks, after "--" on the command line:
##   --view=outpost|gate|over|bridge|camp:<camp id>   start at a viewpoint
##   --at=x,z --yaw=degrees [--dist=metres]     or anywhere (yaw 0 looks north, 90 west)
##   --opengate                                 the capital's gate already open
##   --shot=/tmp/zone.png                       save a screenshot and quit
##   --class=mage --sex=female                  play as another class or sex
##   --nogameplay / --nohud                     just the place
##   --hideplayer                               without the hero in the way
##   --front                                    with --at: the hero faces the camera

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

## True once the capital's gate stands open (gate.kit.opens_after handed in).
var gate_open := false
var _gate_leaves: Array[Node3D] = []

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
	_build_streams()
	_build_border()
	_build_outpost()
	_build_gate()
	_scatter()
	_build_bounds()
	_build_weather()
	if _arg("class") != "":
		GameState.current()["class"] = _arg("class")
	if _arg("sex") in ["male", "female"]:
		GameState.current()["sex"] = _arg("sex")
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
		terrain.flats.append([float(gate.x), float(gate.z), float(gate.get("flat", 12.0))])
	for line in land.get("paths", []):
		var pts := PackedVector2Array()
		for p in line:
			pts.append(Vector2(float(p[0]), float(p[1])))
		terrain.paths.append(pts)
	for run in land.get("border", {}).get("runs", []):  # level ground for the border walls
		terrain.level_lines.append(PackedVector2Array([Vector2(float(run[0]), float(run[1])), Vector2(float(run[2]), float(run[3]))]))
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
		m.set_shader_parameter("%s_albedo" % layer, load(MaterialLibrary.tex_path(tex, "albedo")))
		m.set_shader_parameter("%s_normal" % layer, load(MaterialLibrary.tex_path(tex, "normal")))
		var mul: Array = d.get("mul", [1, 1, 1])
		m.set_shader_parameter("%s_mul" % layer, Vector3(float(mul[0]), float(mul[1]), float(mul[2])))
		m.set_shader_parameter("%s_sat" % layer, float(d.get("sat", 1.0)))
		if d.has("tile"):
			m.set_shader_parameter("%s_tile" % layer, float(d.tile))
	if g.get("rock", {}).get("side", false):
		m.set_shader_parameter("rock_side", true)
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
	if outpost.has("kit"):
		_build_kit_outpost(root, c, r, exits)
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
	if outpost.has("banner") and not outpost.has("kit"):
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
	if gate.has("kit") and gate.kit.has("cliff"):
		_build_mountain_gate(g)
		return
	if gate.has("kit"):
		_build_kit_gate(g, w)
		return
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


# ---------------------------------------------------------------- Meshy buildings

## The outpost built from Meshy pieces (land.outpost.kit): a keep facing the fire, a ring of
## wall sections with gaps where the paths leave, a banner on each tower beside a gap and
## braziers by the keep's door and inside each gap. Every piece is optional:
##   keep:    {model, scale, angle (degrees round the fire, 90 = south), dist}
##   wall:    {model, scale, out (metres past the outpost's edge), gap (metres)}
##   banner:  {model, scale}       brazier: {model, scale}
##   props:   [[kit piece, x, z, yaw, size], ...] from Valoria's set, x and z from the fire
##   tents: [[x, z, size]], banner_poles: [[x, z]], braziers: [[x, z]] (a camp, from the fire)
func _build_kit_outpost(root: Node3D, c: Vector3, r: float, exits: Array) -> void:
	var kit: Dictionary = outpost.kit
	var brazier: Dictionary = kit.get("brazier", {})
	if kit.has("keep"):
		var k: Dictionary = kit.keep
		var a := deg_to_rad(float(k.get("angle", 90)))
		var at := c + Vector3(cos(a), 0, sin(a)) * float(k.get("dist", r * 0.6))
		at.y = terrain.height(at.x, at.z) - 0.15
		var ks := float(k.get("scale", 1.0))
		var keep := _meshy(root, k.model, Transform3D(Basis(Vector3.UP, atan2(c.x - at.x, c.z - at.z)) * Basis.from_scale(Vector3.ONE * ks), at), "mesh")
		keep.name = "Keep"
		if not brazier.is_empty():
			var front: float = _model_box(k.model).end.z * ks
			for side in [-1, 1]:
				_brazier(root, keep.transform * (Vector3(side * 3.6, 0, front / ks + 0.9)), brazier)
	if kit.has("wall"):
		_wall_ring(root, c, r, exits, kit)
	# a camp: tents facing the fire, banners on poles, braziers, all placed from the fire
	for t in kit.get("tents", []):
		_tent(root, c + Vector3(float(t[0]), 0, float(t[1])), c, float(t[2]) if t.size() > 2 else 1.0)
	for bp in kit.get("banner_poles", []):
		_banner_pole(root, c + Vector3(float(bp[0]), 0, float(bp[1])), c, kit.get("banner", {}))
	if not brazier.is_empty():
		for bz in kit.get("braziers", []):
			var p := c + Vector3(float(bz[0]), 0, float(bz[1]))
			p.y = terrain.height(p.x, p.z)
			_brazier(root, p, brazier)
	# Valoria's crates, barrels, stalls and the like: [asset, x, z, yaw, size], x and z from the fire
	for pr in kit.get("props", []):
		var n := place_on_ground(pr[0], c.x + float(pr[1]), c.z + float(pr[2]), float(pr[3]) if pr.size() > 3 else 0.0, float(pr[4]) if pr.size() > 4 else 1.0)
		n.reparent(root)


## A canvas tent in the race's colour, its open front facing look_at.
func _tent(root: Node3D, at: Vector3, look_at: Vector3, k: float) -> void:
	at.y = terrain.height(at.x, at.z) - 0.05
	var t := Node3D.new()
	t.name = "Tent%d" % root.get_child_count()
	t.position = at
	t.rotation.y = atan2(look_at.x - at.x, look_at.z - at.z)
	t.scale = Vector3.ONE * k
	root.add_child(t)
	var canvas := _mat(outpost.kit.get("tent_cloth", "cloth_blue/#9fb4d8"))
	var body := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(3.2, 2.3, 3.8)
	body.mesh = pm
	body.material_override = canvas
	body.position.y = 1.15
	t.add_child(body)
	var door := MeshInstance3D.new()
	var dm := PrismMesh.new()
	dm.size = Vector3(1.3, 1.6, 0.05)
	door.mesh = dm
	door.material_override = _mat("#1a1512")
	door.position = Vector3(0, 0.8, 1.91)
	t.add_child(door)
	var wood := _mat("planks/#5a4030")
	for z in [-1.95, 1.95]:
		_cyl(t, 0.05, 0.05, 2.7, Vector3(0, 1.35, z), wood, 6)
	_cyl(t, 0.04, 0.04, 4.2, Vector3(0, 2.32, 0), wood, 6).rotation.x = PI / 2.0
	_box(t, Vector3(2.6, 2.0, 3.4), Vector3(0, 0.9, 0), _mat("#000000"), true).visible = false


## A banner hung from a tall pole with a crossbar, facing look_at.
func _banner_pole(root: Node3D, at: Vector3, look_at: Vector3, spec: Dictionary) -> void:
	at.y = terrain.height(at.x, at.z)
	var p := Node3D.new()
	p.position = at
	p.rotation.y = atan2(look_at.x - at.x, look_at.z - at.z)
	root.add_child(p)
	var wood := _mat("planks/#4a3426")
	_cyl(p, 0.12, 0.16, 6.5, Vector3(0, 3.25, 0), wood, 8, true)
	_box(p, Vector3(2.4, 0.16, 0.16), Vector3(0, 6.2, 0.2), wood)
	if spec.has("model"):
		var size := _model_box(spec.model).size
		var bs := 2.0 / size.x
		_meshy(p, spec.model, Transform3D(Basis.from_scale(Vector3.ONE * bs), Vector3(0, 6.25 - size.y * bs, 0.3)))


## The pass's border: runs of wall sections end to end along its sides (land.border), each
## stretched a little to fill its run exactly, the decorated face turned in.
##   {model, scale, runs: [[x1, z1, x2, z2], ...]}  (the inside is on the left going from 1 to 2)
func _build_border() -> void:
	var b: Dictionary = land.get("border", {})
	if b.is_empty() or not ResourceLoader.exists(b.get("model", "")):
		return
	var root := Node3D.new()
	root.name = "Border"
	add_child(root)
	var ws := float(b.get("scale", 1.0))
	var box := _model_box(b.model)
	var length := box.size.x * ws
	for run in b.get("runs", []):
		var a := Vector3(float(run[0]), 0, float(run[1]))
		var e := Vector3(float(run[2]), 0, float(run[3]))
		var dir := (e - a).normalized()
		var n := maxi(1, roundi(a.distance_to(e) / length))
		var each := a.distance_to(e) / n
		var inward := Vector3(dir.z, 0, -dir.x)  # left of the way the run goes
		var basis := Basis(Vector3.UP, atan2(inward.x, inward.z))
		for i in n:
			var at := a + dir * each * (i + 0.5)
			var half := dir * each * 0.5
			at.y = minf(terrain.height(at.x, at.z), minf(_ground_at(at + half), _ground_at(at - half))) - 0.4
			var seg := _meshy(root, b.model, Transform3D(basis * Basis.from_scale(Vector3(ws * each / length, ws, ws)), at), "box")
			seg.name = "BorderWall%d" % root.get_child_count()


## Wall sections round the outpost on a circle, chords end to end, stretched a little so
## each stretch between two exits fills exactly.
func _wall_ring(root: Node3D, c: Vector3, r: float, exits: Array, kit: Dictionary) -> void:
	var w: Dictionary = kit.wall
	var ws := float(w.get("scale", 1.0))
	var box := _model_box(w.model)
	var length := box.size.x * ws
	var depth := box.size.z * ws
	var big_r := r + float(w.get("out", 2.0))
	var half_gap := asin(minf(1.0, float(w.get("gap", 7.0)) * 0.5 / big_r))
	var ends: Array = []
	for e in exits:
		ends.append(fposmod(float(e), TAU))
	ends.sort()
	var runs: Array = []  # [from, to] angles of each stretch of wall
	if ends.is_empty():
		runs.append([0.0, TAU])
	for i in ends.size():
		var from: float = ends[i] + half_gap
		var to: float = (ends[(i + 1) % ends.size()] + (TAU if i == ends.size() - 1 else 0.0)) - half_gap
		if to > from:
			runs.append([from, to])
	var seg_angle := 2.0 * asin(minf(1.0, length * 0.5 / big_r))
	for run in runs:
		var arc: float = run[1] - run[0]
		var n := maxi(1, roundi(arc / seg_angle))
		var each: float = arc / n
		var stretch := 2.0 * big_r * sin(each * 0.5) / length
		for k in n:
			var m: float = run[0] + each * (k + 0.5)
			var out := Vector3(cos(m), 0, sin(m))
			var at := c + out * big_r * cos(each * 0.5)
			var tangent := Vector3(-out.z, 0, out.x) * length * stretch * 0.5
			at.y = minf(terrain.height(at.x, at.z), minf(_ground_at(at + tangent), _ground_at(at - tangent))) - 0.3
			var basis := Basis(Vector3.UP, atan2(out.x, out.z))  # its front (+Z) faces out
			var seg := _meshy(root, w.model, Transform3D(basis * Basis.from_scale(Vector3(ws * stretch, ws, ws)), at), "box")
			seg.name = "Wall%d" % root.get_child_count()
			# a banner on the tower beside a gap, facing the way in
			if kit.has("banner"):
				var tower := length * stretch * 0.5 - 1.1 * ws
				if k == 0 and not ends.is_empty():
					_hang_banner(root, Transform3D(basis, at), Vector3(-tower, 0, depth * 0.5 + 0.15), kit.banner, box.size.y * ws)
				if k == n - 1 and not ends.is_empty():
					_hang_banner(root, Transform3D(basis, at), Vector3(tower, 0, depth * 0.5 + 0.15), kit.banner, box.size.y * ws)
	# braziers just inside each gap, either side of the path
	if kit.has("brazier"):
		for e in ends:
			var out := Vector3(cos(e), 0, sin(e))
			var side := Vector3(-out.z, 0, out.x)
			for sgn in [-1, 1]:
				var p: Vector3 = c + out * (big_r - depth - 1.2) + side * sgn * 3.0
				p.y = terrain.height(p.x, p.z)
				_brazier(root, p, kit.brazier)


## The capital's gate from Meshy wall sections (gate.kit): runs of wall either side of the
## shut doors, banners on the towers beside the doors and braziers in front.
##   wall: {model, scale, sections (each side)}   banner / brazier: {model, scale}
##   door: a door model, fitted twice side by side
func _build_kit_gate(g: Node3D, w: float) -> void:
	var kit: Dictionary = gate.kit
	var wd: Dictionary = kit.wall
	var ws := float(wd.get("scale", 1.0))
	var box := _model_box(wd.model)
	var length := box.size.x * ws
	var depth := box.size.z * ws
	var hgt := box.size.y * ws
	for side in [-1, 1]:
		for k in int(wd.get("sections", 2)):
			var x: float = side * (w * 0.5 + length * (k + 0.5) - 0.9 * ws)
			var local := Vector3(x, 0, 0)
			var world := g.transform * local
			var low := minf(_ground_at(world), minf(_ground_at(g.transform * (local + Vector3(length * 0.5, 0, 0))), _ground_at(g.transform * (local - Vector3(length * 0.5, 0, 0)))))
			local.y = low - g.position.y - 0.3
			var seg := _meshy(g, wd.model, Transform3D(Basis.from_scale(Vector3.ONE * ws), local), "box")
			seg.name = "GateWall%d" % g.get_child_count()
			if k == 0 and kit.has("banner"):
				_hang_banner(g, Transform3D(Basis.IDENTITY, local), Vector3(-side * (length * 0.5 - 1.1 * ws), 0, depth * 0.5 + 0.15), kit.banner, hgt)
	# the doors, shut, between the two towers: two leaves of a door model when the kit names
	# one, a plain slab otherwise; the slab always blocks the way
	var door_h := hgt * 0.8
	var doors := _box(g, Vector3(w + 0.6, door_h, 0.7), Vector3(0, door_h * 0.5 - 0.3, 0), _mat(gate.get("doors", "planks/#6a4a30")), true)
	doors.name = "Doors"
	if kit.has("door"):
		doors.visible = false
		var db := _model_box(kit.door)
		for side in [-1, 1]:
			var k := Vector3((w * 0.5 + 0.3) / db.size.x, door_h / db.size.y, 0.5 / db.size.z)
			var centre := Vector3(side * (w * 0.25 + 0.15), -0.3, 0)
			var leaf := _meshy(g, kit.door, Transform3D(Basis.from_scale(k), centre - Vector3(db.get_center().x, db.position.y, db.get_center().z) * k))
			leaf.name = "DoorLeaf"
	if kit.has("brazier"):
		for side in [-1, 1]:
			var p := Vector3(side * (w * 0.5 + 1.6), 0, depth * 0.5 + 2.2)
			p.y = _ground_at(g.transform * p) - g.position.y
			_brazier(g, p, kit.brazier)


## The capital's gate carved into a mountain (gate.kit with "cliff"): a sheer cliff across
## the end of the pass, a smooth carved face round a tall doorway in a stepped gold frame,
## giant guardian statues either side, banners and braziers, and stone doors that stand open,
## or open once "opens_after" is handed in when the zone names a task. Walk through them to
## go to "leads_to" (the hall inside).
##   cliff:  {height, face: [width, height] of the smooth carved part}
##   portal: [width, height] of the doorway    statue: {height}  (a Meshy model or a stand-in)
##   gate_model: {model, width}: a gate model set against the rock in place of the doorway
func _build_mountain_gate(g: Node3D) -> void:
	var kit: Dictionary = gate.kit
	var cliff: Dictionary = kit.cliff
	var pw := float(kit.get("portal", [10, 16])[0])
	var ph := float(kit.get("portal", [10, 16])[1])
	var face: Array = cliff.get("face", [40, 46])
	var front := g.position.z - 3.0  # the carved face
	var model: String = kit.get("gate_model", {}).get("model", "")
	var has_model := model != "" and ResourceLoader.exists(model)
	# a gate model set against the rock needs no hole in it; the built doorway does
	_cliff(Vector2(g.position.x, front), float(cliff.get("height", 80)), 0.0 if has_model else pw, ph, float(face[0]), float(face[1]))
	var base := g.position.y
	var stone := _mat("stone_block/#8d938c")
	var trim := _mat("stone_grey/#6a706b")
	if has_model:
		_gate_from_model(g, kit.gate_model)
	else:
		_built_doorway(g, pw, ph, stone, trim)
	# giant guardians either side of the doorway, on plinths
	var statue: Dictionary = kit.get("statue", {})
	var carved: bool = ResourceLoader.exists(statue.get("model", ""))  # the model stands on its own plinth
	for side in [-1, 1]:
		var at := Vector3(side * (pw * 0.5 + float(statue.get("offset", 11.0))), 0, 2.0)
		if not carved:
			_box(g, Vector3(9.0, 3.0, 9.0), at + Vector3(0, 1.0, 0), trim, true)
			_box(g, Vector3(9.2, 0.2, 9.2), at + Vector3(0, 2.6, 0), _mat("#d4a84a"))
			at.y = 2.5
		else:
			at.y = _ground_at(g.transform * at) - base - 0.15
		_guardian(g, at, float(statue.get("height", 26.0)), statue.get("model", ""))
	if kit.has("banner") and not has_model:  # the gate model has its own crest
		for side in [-1, 1]:
			_hang_banner(g, Transform3D(Basis.IDENTITY, Vector3(side * (pw * 0.5 + 4.7), 0, -2.6)), Vector3.ZERO, kit.banner, ph + 4.0)
	if kit.has("brazier"):
		for side in [-1, 1]:
			var p := Vector3(side * 7.6, 0, 3.0) if has_model else Vector3(side * (pw * 0.5 + 2.2), 0, 1.5)
			p.y = _ground_at(g.transform * p) - base
			_brazier(g, p, kit.brazier)
	# shut until "opens_after" is handed in, if the zone names a task; open from the start if not
	if kit.has("opens_after"):
		if Hero.quest_state(kit.opens_after) == "done":
			_open_gate(false)
		Hero.quest_event.connect(func(kind: String, id: String, _detail: String) -> void:
			if kind == "turned_in" and id == kit.opens_after:
				_open_gate(true))
	else:
		_open_gate(false)


## Will's gate model (gate.kit.gate_model: {model, width}) set flat against the carved face,
## its doors part of the stone: they don't swing, but once the gate is open, walking up to
## them takes you inside, and a warm light shows in the doorway.
func _gate_from_model(g: Node3D, spec: Dictionary) -> void:
	var box := _model_box(spec.model)
	var k := float(spec.get("width", 22.5)) / box.size.x
	var gm := _meshy(g, spec.model, Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(0, -0.15 - box.position.y * k, -3.0 - box.position.z * k)), "mesh")
	gm.name = "GateModel"
	var doors_z := -3.0 + (box.size.z * 0.35) * k  # the doors sit back between the buttresses
	if gate.kit.has("leads_to"):
		var way_in := KitBuilding.trigger(g, Vector3(0, 2.5, doors_z + 1.0), Vector3(box.size.x * 0.4 * k, 5.0, 2.6), _on_gate_entered)
		way_in.name = "IntoTheMountain"
	var glow := OmniLight3D.new()
	glow.name = "DoorGlow"
	glow.light_color = Color("#ffb060")
	glow.light_energy = 0.0
	glow.omni_range = 12.0
	glow.position = Vector3(0, 4.0, doors_z + 2.5)
	g.add_child(glow)
	_gate_leaves.append(glow)


## A doorway built here: a passage into the rock in a stepped gold frame, and two stone
## doors that swing in when the gate opens.
func _built_doorway(g: Node3D, pw: float, ph: float, stone: Material, trim: Material) -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#d4a84a")
	gold.metallic = 0.85
	gold.roughness = 0.32
	# the doorway goes 12 m into the rock, the doors 4 m in
	var depth := 12.0
	for side in [-1, 1]:
		_box(g, Vector3(2.0, ph + 2.0, depth), Vector3(side * (pw * 0.5 + 1.0), (ph + 2.0) * 0.5 - 1.0, -3.0 - depth * 0.5), trim, true)
	_box(g, Vector3(pw + 4.0, 2.0, depth), Vector3(0, ph + 1.0, -3.0 - depth * 0.5), trim)
	_box(g, Vector3(pw + 4.0, ph + 2.0, 1.0), Vector3(0, (ph + 2.0) * 0.5 - 1.0, -3.0 - depth), _mat("#0c0a08"), true)
	_box(g, Vector3(pw, 0.4, depth), Vector3(0, 0.0, -3.0 - depth * 0.5), stone, true)
	# a stepped frame round it, edged in gold
	for side in [-1, 1]:
		_box(g, Vector3(2.6, ph, 1.4), Vector3(side * (pw * 0.5 + 1.3), ph * 0.5, -2.6), stone, true)
		_box(g, Vector3(0.2, ph, 1.5), Vector3(side * (pw * 0.5 + 0.1), ph * 0.5, -2.6), gold)
		for k in 3:  # stepped feet
			var fh := 2.4 - k * 0.7
			_box(g, Vector3(1.2, fh, 1.6), Vector3(side * (pw * 0.5 + 3.2 + k * 1.2), fh * 0.5, -2.6), trim)
	for k in 4:
		var sw := pw + 5.2 - k * 3.0
		_box(g, Vector3(sw, 1.4, 1.4), Vector3(0, ph + 0.7 + k * 1.4, -2.6), stone)
		_box(g, Vector3(sw, 0.16, 1.5), Vector3(0, ph + 0.08 + k * 1.4, -2.6), gold)
	# the doors: two stone leaves hung from the doorway's sides, gold-lined
	var dz := -3.0 - 4.0
	for side in [-1, 1]:
		var hinge := Node3D.new()
		hinge.name = "GateLeafLeft" if side < 0 else "GateLeafRight"
		hinge.position = Vector3(side * pw * 0.5, 0, dz)
		g.add_child(hinge)
		_box(hinge, Vector3(pw * 0.5, ph - 0.2, 0.8), Vector3(-side * pw * 0.25, (ph - 0.2) * 0.5, 0), _mat("stone_grey/#4a504c"), true)
		for y in [ph * 0.2, ph * 0.5, ph * 0.8]:
			_box(hinge, Vector3(pw * 0.42, 0.22, 0.1), Vector3(-side * pw * 0.25, y, 0.45), gold)
		_box(hinge, Vector3(0.22, ph - 1.2, 0.1), Vector3(-side * 0.3, (ph - 0.2) * 0.5, 0.45), gold)
		_gate_leaves.append(hinge)
	# through the open doors: into the mountain
	if gate.kit.has("leads_to"):
		var way_in := KitBuilding.trigger(g, Vector3(0, 2.5, dz - 3.0), Vector3(pw, 5.0, 2.0), _on_gate_entered)
		way_in.name = "IntoTheMountain"


## Swing the gate's doors open, inward (or light up a gate model's doorway).
func _open_gate(slowly: bool) -> void:
	if gate_open:
		return
	gate_open = true
	for n in _gate_leaves:
		if n is OmniLight3D:
			(n as OmniLight3D).light_energy = 3.0
	for i in _gate_leaves.size():
		var leaf := _gate_leaves[i]
		if leaf is OmniLight3D:
			continue
		var to := deg_to_rad(82.0) * (1.0 if leaf.position.x < 0.0 else -1.0)
		if slowly and is_inside_tree():
			var t := create_tween()
			t.tween_property(leaf, "rotation:y", to, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		else:
			leaf.rotation.y = to
	if slowly and hud:
		hud.show_zone(gate.get("name", "The Gate"), "The doors open to you.")


func _on_gate_entered(body: Node3D) -> void:
	if body != player or GameState.is_travelling():
		return
	if gate_open:
		GameState.travel(gate.kit.leads_to)
	elif hud:
		hud.show_zone(gate.get("name", "The Gate"), "Shut. The gatewarden decides who passes.")


## A cliff across the end of the pass: rough rock, bending forward at the sides into the
## mountains, with a smooth carved face (fw by fh) round the doorway's hole (pw by ph).
func _cliff(at: Vector2, h: float, pw: float, ph: float, fw: float, fh: float) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(land.get("seed", 1)) + 7
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var xs: Array[float] = []
	var x := -terrain.size
	while x <= terrain.size:
		xs.append(x)
		x += 3.0
	for e in [-pw * 0.5, pw * 0.5]:
		xs.append(at.x + e)
	xs.sort()
	var ys: Array[float] = []
	var y := -8.0
	while y <= h:
		ys.append(y)
		y += 3.0
	ys.append(ph)
	ys.sort()
	var pos := func(px: float, py: float) -> Vector3:
		var dx := absf(px - at.x)
		# smooth where it's carved, rough and leaning back above and beyond
		var carved := (1.0 - smoothstep(fw * 0.5, fw * 0.5 + 8.0, dx)) * (1.0 - smoothstep(fh, fh + 8.0, py))
		# tall buttresses and gullies (noise stretched upward), leaning back as it climbs
		var rough := noise.get_noise_2d(px * 1.2, py * 0.3) * 13.0 + 7.0 + maxf(0.0, py - fh) * 0.18
		var bend := pow(dx / terrain.size, 2.0) * 34.0
		# and a ragged skyline: the upper rock stretched taller or shorter along the cliff
		var up := py
		if py > fh:
			up = fh + (py - fh) * (1.0 + 0.6 * noise.get_noise_2d(px * 0.25, 500.0))
		return Vector3(px, up, at.y - rough * (1.0 - carved) + bend)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ys.size() - 1:
		for i in xs.size() - 1:
			var cx := (xs[i] + xs[i + 1]) * 0.5
			var cy := (ys[j] + ys[j + 1]) * 0.5
			if absf(cx - at.x) < pw * 0.5 and cy < ph:
				continue  # the doorway
			var a: Vector3 = pos.call(xs[i], ys[j])
			var b: Vector3 = pos.call(xs[i + 1], ys[j])
			var c: Vector3 = pos.call(xs[i + 1], ys[j + 1])
			var d: Vector3 = pos.call(xs[i], ys[j + 1])
			for v in [a, c, b, a, d, c]:
				# darker the deeper the rock is set back (gullies), lighter on the buttresses
				var set_back: float = clampf((at.y - v.z + pow(absf(v.x - at.x) / terrain.size, 2.0) * 34.0) / 20.0, 0.0, 1.0)
				tool.set_color(Color.WHITE.darkened(set_back * 0.55))
				tool.add_vertex(v)
	tool.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Cliff"
	mi.mesh = tool.commit()
	mi.material_override = _cliff_mat()
	add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	body.add_child(cs)
	mi.add_child(body)


## The cliff's rock: plain grey rock, or the zone's own rock when its ground names a picture of
## a cliff face for it ("rock": {"tex": "thalindor/frost_cliff", "side": true, "tile": 16}), so
## the cliff and the mountains round the edge are the same stone. Darker in the gullies.
func _cliff_mat() -> StandardMaterial3D:
	var r: Dictionary = land.get("ground", {}).get("rock", {})
	var m: StandardMaterial3D
	if r.get("side", false):
		m = StandardMaterial3D.new()
		var tex: String = r.tex
		m.albedo_texture = load(MaterialLibrary.tex_path(tex, "albedo"))
		m.normal_enabled = true
		m.normal_texture = load(MaterialLibrary.tex_path(tex, "normal"))
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / float(r.get("tile", 16.0))
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 0.9
		m.albedo_color = Color(0.84, 0.85, 0.88)  # it faces the sun, so a shade darker to match the slopes
	else:
		m = _mat("rock/#6a6662").duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	return m


## A giant guardian statue: the Meshy model when there is one, otherwise a dwarf in stone.
func _guardian(parent: Node3D, at: Vector3, h: float, model: String) -> void:
	if model != "" and ResourceLoader.exists(model):
		var m: Node3D = load(model).instantiate()
		var box := _model_box(model)
		var k := h / maxf(0.01, box.size.y)
		m.scale = Vector3.ONE * k
		m.position = at - Vector3(0, box.position.y * k, 0)
		m.name = "Guardian"
		parent.add_child(m)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = box.size * k * Vector3(0.85, 1.0, 0.85)
		cs.shape = bs
		cs.position = at + Vector3(0, bs.size.y * 0.5, 0)
		body.add_child(cs)
		parent.add_child(body)
		return
	var body := PlaceholderHumanoid.build(GameData.races.get(zone.get("race", ""), {}), "warrior")
	var size := KitBuilding.model_aabb(body).size.y
	body.scale = Vector3.ONE * h / maxf(0.1, size)
	body.position = at
	var stone := _mat("stone_block/#9a9f98")
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = stone
	body.name = "Guardian"
	parent.add_child(body)
	_solid(body, 0.3, 1.0)


## A Meshy model under parent. collide: "mesh" (its own triangles), "box" (its bounds) or "none".
func _meshy(parent: Node3D, path: String, xform: Transform3D, collide: String = "none") -> Node3D:
	var inst: Node3D = load(path).instantiate()
	inst.transform = xform
	parent.add_child(inst)
	if collide == "mesh":
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var key := "%s/%s" % [path, mi.name]
			if not _shapes.has(key):
				_shapes[key] = (mi as MeshInstance3D).mesh.create_trimesh_shape()
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = _shapes[key]
			body.add_child(cs)
			mi.add_child(body)
	elif collide == "box":
		# its bounds (a little thinner front to back), on an unscaled body beside it
		var b := _model_box(path)
		var k := xform.basis.get_scale()
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b.size * k * Vector3(1.0, 1.0, 0.8)
		cs.shape = bs
		cs.position = b.get_center() * k
		body.add_child(cs)
		body.transform = Transform3D(xform.basis.orthonormalized(), xform.origin)
		parent.add_child(body)
	return inst


## A model's bounds in its own space (cached).
func _model_box(path: String) -> AABB:
	var key := "box:" + path
	if not _shapes.has(key):
		var inst: Node3D = load(path).instantiate()
		_shapes[key] = KitBuilding.model_aabb(inst)
		inst.free()
	return _shapes[key]


func _ground_at(p: Vector3) -> float:
	return terrain.height(p.x, p.z)


## A banner hung flat on a wall: at is the wall's place and facing, local where on it (its
## outer face), wall_h how tall the wall is.
func _hang_banner(parent: Node3D, at: Transform3D, local: Vector3, spec: Dictionary, wall_h: float) -> void:
	var bs := float(spec.get("scale", 1.0))
	var size := _model_box(spec.model).size * bs
	local.y = wall_h * 0.82 - size.y
	_meshy(parent, spec.model, Transform3D(at.basis * Basis.from_scale(Vector3.ONE * bs), at * local))


## A stone brazier with a fire in its bowl.
func _brazier(parent: Node3D, at: Vector3, spec: Dictionary) -> void:
	var bs := float(spec.get("scale", 1.0))
	var b := _meshy(parent, spec.model, Transform3D(Basis.from_scale(Vector3.ONE * bs), at), "none")
	b.name = "Brazier"
	var top := _model_box(spec.model).end.y
	var flame := CombatFx.glow_mat(Color("#ffa040"), 3.0, 0.9)
	for k in 3:
		var f := _cyl(b, 0.0, 0.2 - k * 0.04, 0.48 - k * 0.1, Vector3((k - 1) * 0.1, top - 0.15 + (0.24 - k * 0.05), 0), flame, 6)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := FlickerLight.new()
	light.light_color = Color("#ff9a40")
	light.base_energy = 2.0
	light.omni_range = 7.0
	light.flicker = 0.6
	light.position.y = top + 0.5
	b.add_child(light)
	_solid(b, 0.6, top)


# ---------------------------------------------------------------- streams and bridges

## Ice along each stream's bed, then the bridges over them.
func _build_streams() -> void:
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color("#9dbfd6")
	ice.roughness = 0.18
	ice.metallic_specular = 0.9
	ice.rim_enabled = true
	ice.rim = 0.3
	for st in terrain.streams:
		var a: Vector2 = st.a
		var b: Vector2 = st.b
		var dir := (b - a).normalized()
		var side: Vector2 = Vector2(-dir.y, dir.x) * (float(st.width) * 0.5 + 0.3)
		var steps := maxi(2, int(a.distance_to(b) / 1.5))
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in steps:
			var p0 := a.lerp(b, float(i) / steps)
			var p1 := a.lerp(b, float(i + 1) / steps)
			var q := [p0 - side, p0 + side, p1 + side, p1 - side]
			var v: Array[Vector3] = []
			for pt in q:
				v.append(Vector3(pt.x, maxf(terrain.height(pt.x, pt.y), terrain.height((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5)) + 0.1, pt.y))
			for t in [[0, 2, 1], [0, 3, 2]]:
				for j in t:
					tool.set_normal(Vector3.UP)
					tool.set_uv(Vector2(v[j].x, v[j].z) * 0.2)
					tool.add_vertex(v[j])
		var mi := MeshInstance3D.new()
		mi.name = "Ice"
		mi.mesh = tool.commit()
		mi.material_override = ice
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for br in land.get("bridges", []):
		_bridge(br)


## A bridge over a stream: at is its middle (on the stream), toward the point its +X end (the
## stairs on Meshy's bridge) faces. walk is the walkway along its length, [x, y] in the
## model's own metres; the hero walks on that (and on ramps down to the ground at each end),
## not on the model's steps, which a body can't climb.
func _bridge(br: Dictionary) -> void:
	var at := Vector3(float(br.at[0]), 0, float(br.at[1]))
	at.y = terrain.height(at.x, at.z) + float(br.get("lift", -0.15))
	var dir := (Vector2(float(br.toward[0]), float(br.toward[1])) - Vector2(at.x, at.z)).normalized()
	var bs := float(br.get("scale", 1.0))
	var basis := Basis(Vector3.UP, atan2(-dir.y, dir.x))
	var node := _meshy(self, br.model, Transform3D(basis * Basis.from_scale(Vector3.ONE * bs), at), "none")
	node.name = "Bridge"
	var pts: Array[Vector3] = []
	for p in br.get("walk", []):
		pts.append(Vector3(float(p[0]) * bs, float(p[1]) * bs, 0))
	if pts.size() < 2:
		return
	var xf := Transform3D(basis, at)
	var width := float(br.get("width", 3.4)) * bs
	# down to the ground past each end
	var ramps := [false, false]
	for end in [1, 0]:
		var p: Vector3 = pts[0] if end == 0 else pts[pts.size() - 1]
		var reach := p + Vector3(signf(p.x) * 3.0, 0, 0)
		reach.y = _ground_at(xf * reach) - at.y
		if p.y - reach.y > 0.15:
			ramps[end] = true
			if end == 0:
				pts.insert(0, reach)
			else:
				pts.append(reach)
	var body := StaticBody3D.new()
	body.name = "Walkway"
	node.add_child(body)
	body.transform = node.transform.affine_inverse() * xf
	for i in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var mid := (p0 + p1) * 0.5
		var run := p0.distance_to(p1)
		var tilt := atan2(p1.y - p0.y, p1.x - p0.x)
		for part in [[0.0, width, 0.3, -0.15], [width * 0.5 + 0.15, 0.3, 1.2, 0.6], [-width * 0.5 - 0.15, 0.3, 1.2, 0.6]]:
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(run + 0.05, part[2], part[1])
			cs.shape = shape
			var b := Basis(Vector3.BACK, tilt)
			cs.transform = Transform3D(b, mid + b * Vector3(0, part[3], 0) + Vector3(0, 0, part[0]))
			if part[0] != 0.0 and ((i == 0 and ramps[0]) or (i == pts.size() - 2 and ramps[1])):
				continue  # no rails on the ramps down to the ground
			body.add_child(cs)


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
	if not gate.is_empty() and Vector2(x - float(gate.x), z - float(gate.z)).length() < float(gate.get("clear", 22.0)):
		return false
	if terrain.stream_distance(x, z) < 12.0 + keep_off:
		return false  # the stream banks and the ice stay clear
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
	label.position.y = player.tag_height()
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
	elif view == "over":  # high over the outpost, looking in over its walls
		at = Vector3(float(outpost.get("x", 0)), 0, float(outpost.get("z", 0)) + (8.0 if outpost.has("kit") else 26.0))
		pitch = -0.7
		dist = 32.0
	elif view == "bridge" and not land.get("bridges", []).is_empty() and not terrain.streams.is_empty():
		# out on the ice downstream, looking back at the bridge
		var br: Dictionary = land.bridges[0]
		var st: Dictionary = terrain.streams[0]
		var along: Vector2 = (st.b - st.a).normalized()
		var p := Vector2(float(br.at[0]), float(br.at[1])) + along * 20.0
		at = Vector3(p.x, 0, p.y)
		look = atan2(along.x, along.y)
		dist = 9.0
		pitch = -0.1
	elif view == "gate" and not gate.is_empty():
		at = Vector3(float(gate.x), 0, float(gate.z) + 30.0)
		dist = 8.0
		pitch = -0.08
	elif view.begins_with("camp:"):
		for camp in zone.get("camps", []):
			if camp.id == view.substr(5) and camp.has("x"):
				at = Vector3(float(camp.x) + 4.0, 0, float(camp.z) + float(camp.get("r", 8)) + 10.0)
				dist = 8.0
	if _arg("at") != "":  # --at=x,z --yaw=degrees: anywhere, facing any way
		var xz := _arg("at").split(",")
		at = Vector3(float(xz[0]), 0, float(xz[1]))
		look = deg_to_rad(float(_arg("yaw")))
		dist = float(_arg("dist")) if _arg("dist") != "" else 9.0
	if at != Vector3.INF:
		player.global_position = Vector3(at.x, terrain.height(at.x, at.z) + 0.2, at.z)
		player.face(look)
		player.cam_pitch = pitch
		player.cam_distance = dist
		if _arg("front") != "" and player.model:  # the hero turned round to face the camera
			player.model.rotation.y = look
	if _arg("opengate") != "" and not _gate_leaves.is_empty():
		_open_gate(false)
	if _arg("nohud") != "" and hud:
		hud.visible = false
		if gameplay:
			gameplay.hud.visible = false
	if _arg("hideplayer") != "" and player:
		player.visible = false
	var shot := _arg("shot")
	if shot != "":
		_screenshot(shot)


func _screenshot(path: String) -> void:
	await get_tree().create_timer(2.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved screenshot: ", path)
	get_tree().quit()
