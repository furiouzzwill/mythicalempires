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
##   --class=mage --sex=female                 play as another class or sex without making a character
##   --demo=moves --class=mage                 show off a class's moves: walk, run, walk backward,
##                                             crouch, jumps, its four abilities, a hit and a death
##   --demo=movement                           just idle, walk, run, walk backward and the jumps,
##                                             filmed side on

const KIT := "res://assets/world/valoria/%s.glb"
const HOUSES := ["house_a", "house_b", "house_c", "house_a", "house_b", "house_c", "house_shop"]
const VIEWS := {
	"street": [Vector3(0, 0, 18), 0.0, -0.18, 6.0],
	"square": [Vector3(-9, 0, -4), -0.5, -0.22, 7.5],
	"gate": [Vector3(4, 0, 58), 0.05, -0.12, 7.0],
	"fields": [Vector3(30, 0, 120), -0.45, -0.1, 7.0],
	"farm": [Vector3(35, 0, 104), -2.2, 0.02, 5.0],                # Brightmeadow farmhouse from the road side
	"farm_track": [Vector3(30, 0, 112), -1.5708, -0.12, 6.0],       # down the farm track to the farmhouse door
	"castle": [Vector3(12, 0, -132), 0.17, 0.2, 8.0],
	"castle_gate": [Vector3(0, 0, -158), 0.0, 0.1, 6.0],         # the castle gate from the royal road
	"road": [Vector3(11.8, 0, 98), 0.0, -0.04, 8.5],  # where the walkthrough ends
	"feet": [Vector3(11.8, 0, 98), 0.6, -0.08, 3.2],
	"props": [Vector3(6.0, 0, 13.6), -0.9, -0.3, 1.6],      # the barrel and crate by the store
	"stall": [Vector3(16.2, 0, -4.6), -0.92, -0.3, 1.6],     # barrels and crates by a market stall
	"well": [Vector3(3.6, 0, -9.8), 0.6, -0.12, 2.4],         # the well in the market square
	"cart": [Vector3(4.4, 0, 17.4), -2.36, -0.16, 2.2],      # the cart inside the south gate
	"sacks": [Vector3(12.2, 0, -3.2), -0.86, -0.34, 1.5],    # grain sacks in the market square
	"store_sacks": [Vector3(12.4, 0, 7.4), 0.45, -0.3, 1.6],  # sacks inside the general store
	"south_wall": [Vector3(-17.0, 0, 47.0), 0.12, 0.08, 3.0],  # a banner section of the south wall from the fields
	"walls_wide": [Vector3(-30.0, 0, 72.0), 0.38, 0.05, 4.0],   # the south wall and gate from further out
	"tower_close": [Vector3(-28.5, 0, 39.0), 0.3, 0.12, 2.0],   # a wall tower up close
	"wall_close": [Vector3(-24.0, 0, 38.0), 0.16, 0.1, 1.6],    # a plain wall section up close
	"gate_inside": [Vector3(0.0, 0, 17.0), 3.14, 0.05, 4.0],    # the south gate from inside the city
	"banner": [Vector3(-4.2, 0, 5.0), 0.34, 0.2, 2.6],          # a banner pole at the square's south edge
	"hill": [Vector3(-14.0, 0, -118.0), 1.25, 0.04, 6.0],         # woods west of the royal road
	"overlook": [Vector3(-60.0, 0, 70.0), -0.35, -0.12, 9.0],     # over the fields toward the farm
	"row": [Vector3(4.5, 0, -34.0), -0.3, 0.1, 3.0],               # a row of houses on the main street
	"lane": [Vector3(-27.5, 0, 26.0), 0.0, 0.08, 3.0],             # the back lane west of the main street
	"wall_lane": [Vector3(52.0, 0, 6.0), 0.0, -0.25, 3.5],          # the dirt lane inside the east wall
	"smithy": [Vector3(-3.5, 0, 24.0), 1.25, 0.05, 4.5],             # the smithy from the main street
	"smithy_door": [Vector3(-5.5, 0, 24.5), 1.57, 0.22, 2.4],        # the smithy's threshold up close
	"smithy_gate": [Vector3(3.0, 0, 12.0), 2.45, 0.08, 4.0],         # the smithy beside the south gate
	"short_a": [Vector3(0.0, 0, 8.0), 0.0, -0.08, 7.0],               # Shorts: up the main street to the castle
	"short_b": [Vector3(4.0, 0, 72.0), 0.06, -0.12, 10.0],            # Shorts: the gate from the field road
}

## The buildings you can walk into: where they stand and which way their door faces.
const ENTERABLE := {
	"blacksmith": [Vector3(-12.5, 0, 22.5), 90.0],      # just inside the south gate, clear of its tower
	"general_store": [Vector3(12.5, 0, 8.0), -90.0],    # across the main street
	"tavern": [Vector3(-30.7, 0, -16.5), 90.0],         # on the market square, its front where the old one stood
}
const THRONE_ROOM := "res://scenes/throne_room.tscn"

@export var party_preview := false

var terrain: ValoriaTerrain
var player: Player
var hud: WorldHud
## Each enterable building's named spots in world space (door_out, door_in, ...).
var buildings := {}
## Each enterable building's doors.
var doors := {}
var interactor: Interactor
var gameplay: Gameplay
var _scenes := {}
var _shapes := {}
var _rng := RandomNumberGenerator.new()
var _zone := ""
var _env: Environment
var _indoor := 0
var _returned := false
var _name_tag: Label3D


func _ready() -> void:
	_rng.seed = 2026
	KitBuilding.use_meshy = _arg("meshy") != "off"
	for a in _arg("meshy-only").split(",", false):  # build-progress videos: only these are Meshy
		KitBuilding.meshy_only[a] = true
	if _arg("oldcobble") != "":
		MaterialLibrary.swap["cobblestone_street"] = "cobblestone"
	if _arg("olddirt") != "":
		MaterialLibrary.swap["dirt_earth"] = "dirt"
	_build_environment()
	terrain = ValoriaTerrain.new()
	add_child(terrain.build(_ground_material()))
	_build_roads()
	_build_walls()
	_build_town()
	_build_enterables()
	_build_square()
	_build_castle_hill()
	_build_fields()
	_build_grass()
	_build_bounds()
	if _arg("class") != "":  # play as another class without making a character
		GameState.current()["class"] = _arg("class")
	if _arg("sex") in ["male", "female"]:  # or as the other sex
		GameState.current()["sex"] = _arg("sex")
	_spawn_player()
	if party_preview:
		player.ability_keys = false
		return
	hud = WorldHud.new()
	add_child(hud)
	hud.setup(GameState.current())
	interactor = Interactor.new(player, hud)
	add_child(interactor)
	if _arg("demo") == "" and _arg("nogameplay") == "":
		# people, quests, monsters and fighting (scripts/gameplay, data/valorian_fields.json)
		FieldsData.use(FieldsData.PATH)  # Valoria's own people and quests, whoever played last
		gameplay = Gameplay.new()
		add_child(gameplay)
		gameplay.attach(self)
	_apply_test_args()


# ---------------------------------------------------------------- placing kit pieces

func _scene(asset: String) -> PackedScene:
	return KitBuilding.scene(asset)  # Meshy's version when there is one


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
	# take some of the sky's blue out of the shadows so stone stays stone-coloured
	env.ambient_light_color = Color(0.86, 0.8, 0.72)
	env.ambient_light_sky_contribution = 0.6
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
	_env = env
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
	# which texture set each ground layer uses (grass_meadow is Will's ChatGPT meadow)
	var sets := {"grass": "grass_meadow", "dirt": "dirt_earth", "rock": "rock"}
	m.set_shader_parameter("patch_tex", load(MaterialLibrary.TEX % ["dirt", "albedo"]))
	if _arg("oldgrass") != "":
		sets.grass = "grass"
	if _arg("olddirt") != "":
		sets.dirt = "dirt"
	if sets.grass == "grass_meadow":
		m.set_shader_parameter("grass_tile", 4.5)  # smaller blades than the old grass
	for t in sets:
		m.set_shader_parameter("%s_albedo" % t, load(MaterialLibrary.TEX % [sets[t], "albedo"]))
		m.set_shader_parameter("%s_normal" % t, load(MaterialLibrary.TEX % [sets[t], "normal"]))
	return m


func _road_material(name: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m: StandardMaterial3D = MaterialLibrary.get_material(name).duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if tint != Color.WHITE:  # otherwise keep the material's own tint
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
		add_child(terrain.ribbon(_line(s * 27.5, -78, s * 27.5, 29), 5.0, dirt, 0.04))     # back lanes: packed dirt, quieter than the main street
		add_child(terrain.ribbon(_line(s * 52.0, -78, s * 52.0, 29), 7.0, dirt, 0.03))    # lanes by the wall
	for z in [16.0, -46.0]:  # cross streets
		add_child(terrain.ribbon(_line(-52, z, 52, z), 4.0, cobble, 0.035))
	var field := PackedVector2Array()
	var z := 30.0
	while z <= 440.0:
		field.append(Vector2(ValoriaTerrain.road_x(z), z))
		z += 3.0
	add_child(terrain.ribbon(field, 6.5, dirt, 0.05))
	add_child(terrain.ribbon(_line(ValoriaTerrain.road_x(112) + 3.0, 112, 42.6, 111.8), 3.5, dirt, 0.07))  # farm track, up to the farmhouse's front step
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
	# towers turn their windows outward, away from the city's middle
	for c in [Vector2(-61, 31), Vector2(61, 31), Vector2(-61, -82), Vector2(61, -82)]:
		place("tower", Vector3(c.x, 0, c.y), _outward(c), 1.2)
	for c in [Vector2(-61, -26), Vector2(61, -26), Vector2(-31, 31), Vector2(31, 31), Vector2(-31, -82), Vector2(31, -82)]:
		place("tower", Vector3(c.x, 0, c.y), _outward(c), 1.0)


## The yaw (degrees) that turns a piece's front (+Z) to face away from the city's middle.
func _outward(c: Vector2) -> float:
	var away := Vector2(c.x / 61.0, (c.y + 25.5) / 56.5)  # roughly -1..1 across the walls
	if absf(away.x) < 0.6:
		away.x = 0.0
	if absf(away.y) < 0.6:
		away.y = 0.0
	return rad_to_deg(atan2(away.x, away.y))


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
			if not ((s < 0 and z == 24.0) or (s > 0 and z == 8.0)):  # the smithy and the store
				_house(s * 12.0, z, toward_street, true)
			_house(s * 21.0, z, away)
		# facing onto the square (the tavern takes the middle of the west side)
		for z in ([-6.0, -27.0] if s < 0 else [-6.0, -15.0, -24.0]):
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
			# the west lamp by the gate moves up the street, out of the smithy's bay
			var lz: float = 20.5 if (s < 0 and z == 26.0) else z
			place("lamp_post", Vector3(s * 6.3, 0, lz), 0)
	for s in [-1.0, 1.0]:
		place("banner_pole", Vector3(s * 6.5, 0, 28.0), 0)
		if s > 0:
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


# ---------------------------------------------------------------- buildings you can enter

func _build_enterables() -> void:
	for asset in ENTERABLE:
		var spec: Array = ENTERABLE[asset]
		var inst := place(asset, spec[0], spec[1])
		# A Meshy shell (cut open by tools/blender/cut_shell.py) gets the room built to fit it,
		# <asset>_inside; the room's data then drives the lights, doors and furniture.
		var data: String = asset
		if KitBuilding.is_meshy(asset) and ResourceLoader.exists(KIT % (asset + "_inside")):
			place(asset + "_inside", spec[0], spec[1])
			data = asset + "_inside"
		var m := KitBuilding.meta(data)
		KitBuilding.add_lights(self, inst.transform, m)
		KitBuilding.add_props(self, inst.transform, m)
		KitBuilding.add_indoor_areas(self, inst.transform, m, _on_indoor_enter.bind(m), _on_indoor_exit)
		buildings[asset] = KitBuilding.points(inst.transform, m)
		doors[asset] = KitBuilding.add_doors(self, inst.transform, m)


func _on_indoor_enter(body: Node3D, m: Dictionary) -> void:
	if body != player:
		return
	_indoor += 1
	if _indoor == 1:
		_set_indoor(true)
		if hud:
			hud.show_zone(m.get("title", ""), m.get("sub", ""))


func _on_indoor_exit(body: Node3D) -> void:
	if body != player:
		return
	_indoor = maxi(0, _indoor - 1)
	if _indoor == 0:
		_set_indoor(false)


## Indoors the sky's light dims and the camera stays close, so rooms are lit by their own
## fires and lanterns and the camera doesn't fight the walls.
func _set_indoor(inside: bool) -> void:
	player.max_distance = 3.6 if inside else 16.0
	var t := create_tween().set_parallel()
	t.tween_property(_env, "ambient_light_energy", 0.07 if inside else 0.6, 0.6)
	t.tween_property(_env, "tonemap_exposure", 1.12 if inside else 1.05, 0.6)
	if _name_tag:
		_name_tag.visible = not inside  # too big this close up


func is_indoors() -> bool:
	return _indoor > 0


# ---------------------------------------------------------------- the castle hill

func _build_castle_hill() -> void:
	var base := INF
	for p in [Vector2(-34, -230), Vector2(34, -230), Vector2(-34, -178), Vector2(34, -178), Vector2(0, -205)]:
		base = minf(base, terrain.height(p.x, p.y))
	place("castle", Vector3(0, base - 0.5, -207), 0)
	# walking into the castle gate takes you to the throne room (the trigger reaches out over
	# the Meshy castle's steps, which you can't climb, to the foot of the gate)
	var door_y := terrain.height(0, -175.0)
	KitBuilding.trigger(self, Vector3(0, door_y + 1.5, -175.0), Vector3(7, 6, 4.0), _on_castle_door)
	for i in 120:
		var x := _rng.randf_range(-170, 170)
		var z := _rng.randf_range(-320, -95)
		if absf(x) < 12.0 or ValoriaTerrain.hill_distance(x, z) < 60.0 or ValoriaTerrain.outside_city(x, z) < 12.0:
			continue
		var kind := "pine_%s" % ["a", "b"][_rng.randi() % 2] if _rng.randf() < 0.55 else "oak_%s" % ["a", "b", "c"][_rng.randi() % 3]
		place_on_ground(kind, x, z, _rng.randf_range(0, 360), _rng.randf_range(0.8, 1.25), "trunk", 0.3)


func _on_castle_door(body: Node3D) -> void:
	if body == player and not GameState.is_travelling():
		GameState.travel(THRONE_ROOM)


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
		if Vector2(x, zz).distance_to(MillersRuin.AT) < 30.0:
			continue  # the Ashen Hollow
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
	MillersRuin.build(self, terrain)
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
					if absf(z - 112.0) < 2.2 and x > ValoriaTerrain.road_x(112) and x < 43.0:
						continue  # the farm track
					if Vector2(x, z).distance_to(MillersRuin.AT) < 13.0 + _rng.randf() * 7.0:
						continue  # the scorched ground at the Miller's Ruin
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
	var yaw := 0.0
	if GameState.spawn.has("pos"):  # coming back out of somewhere, e.g. the castle
		var sp: Vector3 = GameState.spawn.pos
		player.position = Vector3(sp.x, terrain.height(sp.x, sp.z) + 0.3, sp.z)
		yaw = float(GameState.spawn.get("yaw", 0.0))
		GameState.spawn = {}
		_returned = true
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
	if view.begins_with("in:"):  # in:<building>:<spot>:<look-at spot>[:<camera distance>[:<pitch>]], e.g. in:tavern:fire:fire_look
		var bits := view.split(":")
		var spots: Dictionary = buildings.get(bits[1], {})
		if spots.has(bits[2]) and spots.has(bits[3]):
			var at: Vector3 = spots[bits[2]]
			var to: Vector3 = spots[bits[3]] - at
			player.global_position = at + Vector3(0, 0.2, 0)
			player.face(atan2(-to.x, -to.z))
			player.cam_pitch = float(bits[5]) if bits.size() > 5 else -0.22
			player.cam_distance = float(bits[4]) if bits.size() > 4 else 3.6
	if VIEWS.has(view):
		var v: Array = VIEWS[view]
		var pos: Vector3 = v[0]
		player.global_position = Vector3(pos.x, terrain.height(pos.x, pos.z) + 0.2, pos.z)
		player.face(v[1])
		player.cam_pitch = v[2]
		player.cam_distance = v[3]
	var demo := _arg("demo")
	if demo != "":
		if GameState.demo == "":
			GameState.demo = "fields" if demo == "yes" else demo
		_start_demo(GameState.demo + ("_back" if _returned else ""))
	if _arg("nohud") != "" and hud:  # for filming
		hud.visible = false
		if gameplay:
			gameplay.hud.visible = false
	if _arg("hideplayer") != "":  # for close-ups of the world
		player.model.visible = false
		_name_tag.visible = false
	var shot := _arg("shot")
	if shot != "":
		_screenshot(shot)


func _screenshot(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved screenshot: ", path)
	get_tree().quit()


## The walkthrough videos (--demo=fields|interiors|castle). The castle one carries on in the
## throne room and comes back here as "castle_back".
func _start_demo(kind: String) -> void:
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	if hud:
		hud.hide_help()  # keep the video clean
	player.cam_distance = 5.2
	player.cam_pitch = -0.2
	var steps: Array = []
	match kind:
		"interiors":
			steps = _interiors_tour()
		"smithy":
			var smith: Dictionary = buildings.blacksmith
			player.global_position = Vector3(2.0, 0.2, 18.0)
			player.face(PI / 2)
			steps = [["wait", 1.0], ["go", smith.door_out, 0.6], ["face", smith.door_in, 1.2],
				["go", smith.door_in, 0.35], ["go", smith.anvil, 0.35], ["face", smith.anvil_look, 2.5],
				["face", smith.bench_look, 2.2], ["face", smith.rack_look, 2.0],
				["face", smith.door_out, 2.0], ["go", smith.door_in, 0.35], ["go", smith.door_out, 0.6],
				["look", -PI / 2, 2.5, -0.06, 7.0], ["end"]]
		"castle":
			player.global_position = Vector3(0, terrain.height(0, -150) + 0.3, -150)
			player.face(0.0)
			steps = [["wait", 1.2], ["go", Vector3(0, 0, -178.6), 1.0], ["wait", 30.0]]
		"castle_back":
			steps = [["wait", 1.0], ["look", PI, 3.5, -0.12, 7.5], ["end"]]
		"moves":
			steps = _moves_demo()
		"movement":  # just the moving clips, side on
			steps = _movement_demo()
		"street":  # up the main street from the south gate, past the well, toward the castle
			player.global_position = Vector3(0, 0.2, 14.0)
			player.face(0.0)
			player.cam_distance = 6.0
			player.cam_pitch = -0.14
			steps = [["wait", 0.6], ["go", Vector3(0, 0, -2), 1.0], ["go", Vector3(-5, 0, -12), 1.0],
				["go", Vector3(-2, 0, -26), 1.0], ["end"]]
		_:
			steps = [
				["wait", 2.0], ["go", Vector3(0, 0, -2), 1.0], ["go", Vector3(-6, 0, -12), 1.0],
				["go", Vector3(0, 0, -22), 0.35], ["go", Vector3(8, 0, -15), 1.0], ["go", Vector3(2, 0, 4), 1.0],
				["go", Vector3(0, 0, 30), 1.0], ["go", Vector3(0, 0, 48), 1.0],
				["go", Vector3(ValoriaTerrain.road_x(80), 0, 80), 1.0],
				["go", Vector3(ValoriaTerrain.road_x(98), 0, 98), 0.35], ["look", 0.0, 6.5, -0.04, 8.5], ["end"],
			]
	var pilot := DemoPilot.new(player, steps)
	pilot.steer_camera = kind != "movement"
	add_child(pilot)


## A class's moves on the main street inside the south gate: standing, the combat stance,
## walking, running, walking backward, crouching, a standing and a running jump, then the
## class's four abilities, a hit, a death and back up.
func _moves_demo() -> Array:
	player.global_position = Vector3(0, 0.2, 16.0)
	player.face(0.0)
	player.cam_distance = 4.6
	player.cam_pitch = -0.16
	player.ability_keys = false
	var mode := func(m: String) -> Array: return ["call", func() -> void: player.auto_mode = m]
	var stance := func(on: bool) -> Array: return ["call", func() -> void: player.set_combat_ready(on)]
	var steps: Array = [
		["wait", 1.6], stance.call(true), ["wait", 1.8], stance.call(false),
		mode.call("walk"), ["go", Vector3(0, 0, 12.5), 0.35], mode.call(""),
		["go", Vector3(0, 0, 5.0), 1.0],
		mode.call("back"), ["go", Vector3(0, 0, 9.5), 1.0], mode.call(""),
		mode.call("crouch"), ["go", Vector3(0, 0, 6.5), 1.0], ["wait", 0.8], mode.call(""),
		["call", player.jump], ["wait", 1.9],
		["go", Vector3(0, 0, 10.0), 1.0, 0.8], ["call", player.jump], ["go", Vector3(0, 0, 15.5), 1.0], ["wait", 0.6],
		["look", 0.55, 1.4, -0.1, 4.4],
	]
	var cls: Dictionary = GameData.class_for(str(GameState.current().get("race", "")), str(GameState.current().get("class", "")))
	for id in cls.get("abilities", []):
		var cast := float(GameData.abilities.get(id, {}).get("cast", 0.0))
		if cast > 0.0:
			steps.append(["call", player.start_cast.bind(id, cast)])
			steps.append(["wait", cast + 1.3])
		else:
			steps.append(["call", player.play_ability.bind(id)])
			steps.append(["wait", 2.0])
	steps.append_array([["call", player.play_hit], ["wait", 1.5],
		["call", player.play_death], ["wait", 3.0], ["call", player.revive], ["wait", 1.5], ["end"]])
	return steps


## The moving clips side on, to check they flow into each other: standing, walking, running,
## walking backward, a standing jump and a running jump, then standing again.
func _movement_demo() -> Array:
	player.global_position = Vector3(0, 0.2, 16.0)
	player.face(0.0)
	player.cam_yaw = PI / 2.0
	player.cam_distance = 6.0
	player.cam_pitch = -0.1
	player.ability_keys = false
	var mode := func(m: String) -> Array: return ["call", func() -> void: player.auto_mode = m]
	return [
		["wait", 2.5], mode.call("walk"), ["go", Vector3(0, 0, 11.0), 0.35], mode.call(""),
		["go", Vector3(0, 0, 3.0), 1.0], ["wait", 0.8],
		mode.call("back"), ["go", Vector3(0, 0, 8.0), 1.0], mode.call(""), ["wait", 0.8],
		["call", player.jump], ["wait", 2.0],
		["go", Vector3(0, 0, 3.5), 1.0, 0.8], ["call", player.jump], ["go", Vector3(0, 0, -3.0), 1.0],
		["wait", 3.0], ["end"],
	]


## In through the smithy's open front, across to the general store, then over the square
## into the tavern to warm up by the fire.
func _interiors_tour() -> Array:
	var smith: Dictionary = buildings.blacksmith
	var store: Dictionary = buildings.general_store
	var tav: Dictionary = buildings.tavern
	var store_step: Vector3 = store.door_out.lerp(store.door_in, 0.25)  # in reach of the door
	var tav_step: Vector3 = tav.door_out.lerp(tav.door_in, 0.22)
	var press := ["call", interactor.use]  # what pressing F does
	player.global_position = Vector3(0, 0.2, 27.0)
	player.face(0.0)
	return [
		["wait", 1.2],
		["go", smith.door_out, 1.0], ["go", smith.door_in, 0.35], ["go", smith.anvil, 0.35],
		["face", smith.anvil_look, 2.5], ["go", smith.door_in, 0.35], ["go", smith.door_out, 1.0],
		["go", store.door_out, 1.0], ["go", store_step, 0.35, 0.2], ["face", store.door_in, 0.5], ["wait", 0.5],
		press, ["wait", 1.1], ["go", store.door_in, 0.35], ["go", store.counter, 0.35],
		["face", store.counter_look, 2.0], ["face", store.door_in, 0.6], ["face", store.door_out, 0.6],
		["go", store.door_in, 0.35], ["go", store_step, 0.35, 0.2], ["face", store.door_in, 0.9], press, ["wait", 1.2],
		["go", Vector3(4, 0, -2), 1.0], ["go", Vector3(-14, 0, -16.5), 1.0],
		["go", tav.door_out, 1.0], ["go", tav_step, 0.35, 0.2], ["face", tav.door_in, 0.5], ["wait", 0.5], press, ["wait", 1.2],
		["go", tav.door_in, 0.35], ["go", tav.fire, 0.35],
		["face", tav.fire_look, 2.5], ["go", tav.bar, 0.35], ["face", tav.bar_look, 1.5],
		["face", tav.door_in, 1.0], ["face", tav.door_out, 2.0], ["end"],
	]
