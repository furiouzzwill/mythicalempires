extends Node3D
## The great hall of Thalindor, carved inside the mountain behind the Gates of Thalindor at
## the end of Frostpeak Pass. A causeway runs from the gate tunnel to King Durin
## Stoneheart's throne over chasms lit by the forges far below, between rows of giant square
## pillars that rise out of the deep into the dark. Walk back into the doors to go outside.
##
## Built here from simple shapes in carved stone and gold. Meshy models drop in when they
## exist: assets/world/thalindor/thalindor_statue_v01.glb (the guardian statues) and
## thalindor_throne_v01.glb, assets/characters/npcs/durin_v01.glb (the king) and
## thalindor_guard_v01.glb (his guards). The braziers and banners are already Meshy's.
##
## The side walkway leads through the walls into the Deep Forges (east: the blacksmith) and
## the Market Halls (west: a merchant and the Stone Flagon's innkeeper). The game's own
## gameplay layer runs here for the shopkeepers: the people of the zone file marked
## "in": "thalindor_hall" stand here (and only here); there are no monsters. Saving in here
## keeps you just outside the gate, so you log back in at the mountain's door.
##
## Test hooks, after "--": --view=entrance|arch|hall|throne|chasm|forges|market, --hideplayer,
## --nogameplay, --shot=<png>

const PASS := "res://scenes/zones/frostpeak_pass.tscn"
## Where you come out: in front of the gate, facing back down the pass.
const OUTSIDE := {"pos": Vector3(0, 0, -112.0), "yaw": PI}
const KIT := "res://assets/world/thalindor/thalindor_%s_v01.glb"
const THAL_TEX := "res://assets/textures/thalindor/%s_%s.jpg"

const HALL := 34.0     # from the middle to each side wall
const WALK := 7.0      # half the causeway's width
const FRONT := 20.0    # the entrance wall (the tunnel runs from here to the doors)
const DOORS := 44.0
const BACK := -114.0   # the back wall, behind the throne
const PLATFORM := -92.0  # where the causeway meets the throne platform
const TOP := 48.0
const DEEP := -45.0
const BAY := 16.0
const PILLARS := [13.0, 25.0]
const WALKWAY_Z := -28.0  # the side walkway to the forges and the market
## Will's open gate arch (Golden Mountain Gate) where the tunnel opens onto the hall, on a
## landing this deep; without it, a stepped gold frame round the tunnel's mouth.
const ARCH_SCALE := 1.1
const PILLAR_WIDE := 1.6
const PILLAR_STRETCH := 2.0
const LANDING := 10.5
## Will's throne pieces, scaled: the staircase (its top step 3.4 m up), the dais on the
## landing (9.8 m across) and the throne on the dais (4.9 m tall).
const STAIR_SCALE := 1.5
const DAIS_SCALE := 1.15
const THRONE_SCALE := 1.4
## The crest on the back wall: its bottom CREST_LOW up, CREST_TALL metres tall.
const CREST_LOW := 11.5
const CREST_TALL := 13.0
## The two halls off the side walkway: SIDE_DEEP metres back through each side wall, SIDE_WIDE
## along it, SIDE_TALL to their ceilings; the doorway into each is DOOR_W by DOOR_H.
const SIDE_DEEP := 30.0
const SIDE_WIDE := 28.0
const SIDE_TALL := 11.0
const DOOR_W := 6.0
const DOOR_H := 9.0

var player: Player
var hud: WorldHud
var interactor: Interactor
var gameplay: Gameplay
var terrain = null  # no ground here: the gameplay layer stands people at their own heights
var place_tag := "thalindor_hall"
var throne_floor := 3.0  # the height the king stands at
var king_spot := Vector3(0, 3.0, -106.5)
var king: ThroneKing
var spawn := Vector3(0, 0, 37)
var _mats := {}


func _ready() -> void:
	_build_environment()
	_build_tunnel()
	_build_hall()
	_build_throne()
	_build_forges()
	_build_market()
	_build_lights()
	_spawn_player()
	hud = WorldHud.new()
	add_child(hud)
	hud.setup(GameState.current())
	hud.show_zone("Thalindor", "The Hall of the Mountain King")
	king = ThroneKing.new()
	king.name = "KingDurin"
	king.id = "durin"
	king.title = "King Durin Stoneheart"
	king.height = 1.4
	king.race = GameData.races.get("thalindor", {})
	king.lines = [
		"So you are the one who cleared the pass, %s. Thalindor does not forget a debt.",
		"Stone remembers, and so do I. Keep your axe sharp: something stirs in the deep roads.",
		"When you are ready, the realm beyond the mountain needs dwarves who don't flinch.",
	]
	king.hud = hud
	add_child(king)
	king.position = king_spot
	for side in [-1, 1]:
		var g := _guard()
		g.position = Vector3(side * 3.6, 0, PLATFORM - 2.5)
		add_child(g)
	interactor = Interactor.new(player, hud)
	add_child(interactor)
	if _arg("nogameplay") == "":
		gameplay = Gameplay.new()
		add_child(gameplay)
		gameplay.attach(self)
	KitBuilding.trigger(self, Vector3(0, 2.5, DOORS - 1.2), Vector3(9, 5, 1.6), _on_exit)
	KitBuilding.trigger(self, Vector3(0, DEEP + 12.0, (FRONT + BACK) * 0.5), Vector3(HALL * 2, 4, FRONT - BACK), _on_fall)
	_apply_test_args()


func _on_exit(body: Node3D) -> void:
	if body == player and not GameState.is_travelling():
		GameState.travel(PASS, OUTSIDE)


## Off the edge: back on your feet at the tunnel.
func _on_fall(body: Node3D) -> void:
	if body == player:
		player.global_position = spawn + Vector3(0, 0.3, 0)
		player.velocity = Vector3.ZERO


# ---------------------------------------------------------------- the place

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.012, 0.01)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.56, 0.44)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.08
	env.fog_enabled = true
	# a warm haze, so the far pillars stand dark against it and their tops fade out
	env.fog_light_color = Color(0.17, 0.13, 0.09)
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


## From the inside of the gate's doors to the hall: a straight tunnel ribbed in gold.
func _build_tunnel() -> void:
	var length := DOORS - FRONT
	var mid := (DOORS + FRONT) * 0.5
	_box(Vector3(10.0, 1.0, length + 2.0), Vector3(0, -0.5, mid), _mat("t:ashlar/4"), true)
	_carpet(Vector3(0, 0, mid), 4.0, length)
	for side in [-1, 1]:
		_box(Vector3(1.6, 14.0, length), Vector3(side * 5.8, 7.0, mid), _mat("t:brick/3"), true)
	_box(Vector3(12.0, 1.6, length), Vector3(0, 14.8, mid), _mat("t:ceiling/10"))
	# gold-edged ribs every 6 m
	var z := FRONT + 3.0
	while z < DOORS - 1.0:
		for side in [-1, 1]:
			_box(Vector3(0.7, 14.0, 1.0), Vector3(side * 4.7, 7.0, z), _mat("t:brick/2"))
			_box(Vector3(0.12, 14.0, 1.04), Vector3(side * 4.34, 7.0, z), _gold())
		_box(Vector3(10.0, 0.9, 1.0), Vector3(0, 13.6, z), _mat("t:brick/2"))
		if z + 3.0 < DOORS - 2.0:
			for side in [-1, 1]:
				_sconce(Vector3(side * 5.0, 2.6, z + 3.0), Vector3(-side, 0, 0), 1.5)
		z += 6.0
	# the great doors, shut on this side: walk into them to go out
	for side in [-1, 1]:
		_box(Vector3(4.9, 13.0, 0.8), Vector3(side * 2.5, 6.5, DOORS), _mat("t:iron_plate/3"), true)
		for y in [2.5, 6.5, 10.5]:
			_box(Vector3(3.6, 0.18, 0.1), Vector3(side * 2.5, y, DOORS - 0.45), _gold())
		_box(Vector3(0.18, 12.0, 0.1), Vector3(side * 0.3, 6.5, DOORS - 0.45), _gold())


func _build_hall() -> void:
	var floor_ := _mat("t:ashlar/4")
	var stone := _mat("t:cavern_rock/10")
	var dark := _mat("t:brick/3")
	var rock := _mat("t:cavern_rock/10")
	var length := FRONT - PLATFORM
	var mid := (FRONT + PLATFORM) * 0.5
	var height := TOP - DEEP
	var arch := ResourceLoader.exists(KIT % "arch")
	var start := FRONT - LANDING if arch else FRONT  # where the causeway's low walls begin
	# the causeway, its carpet and its low walls (a gap for the side walkway)
	_box(Vector3(WALK * 2.0, 3.0, length), Vector3(0, -1.5, mid), floor_, true)
	_carpet(Vector3(0, 0, mid - 2.0), 4.0, length + 4.0)
	for side in [-1, 1]:
		for run in [[start, WALKWAY_Z + 3.0], [WALKWAY_Z - 3.0, PLATFORM]]:
			_parapet(Vector3(side * (WALK + 0.3), 0, run[0]), Vector3(side * (WALK + 0.3), 0, run[1]))
		# piers under the causeway's edges, down into the deep
		var z := FRONT - BAY * 0.5
		while z > PLATFORM:
			_box(Vector3(2.4, -3.0 - DEEP, 2.4), Vector3(side * (WALK - 1.0), (DEEP - 3.0) * 0.5, z), dark)
			z -= BAY
	# the walls, ceiling and the glow far below
	for side in [-1, 1]:  # each with a doorway onto the side walkway
		var a := WALKWAY_Z + DOOR_W * 0.5
		var b := WALKWAY_Z - DOOR_W * 0.5
		_box(Vector3(2.0, height, FRONT - a), Vector3(side * (HALL + 1.0), (TOP + DEEP) * 0.5, (FRONT + a) * 0.5), rock, true)
		_box(Vector3(2.0, height, b - BACK), Vector3(side * (HALL + 1.0), (TOP + DEEP) * 0.5, (b + BACK) * 0.5), rock, true)
		_box(Vector3(2.0, TOP - DOOR_H, DOOR_W), Vector3(side * (HALL + 1.0), (TOP + DOOR_H) * 0.5, WALKWAY_Z), rock)
		_box(Vector3(2.0, -DEEP, DOOR_W), Vector3(side * (HALL + 1.0), DEEP * 0.5, WALKWAY_Z), rock)
	_box(Vector3(HALL * 2.0 + 4.0, 2.0, FRONT - BACK + 4.0), Vector3(0, TOP + 1.0, (FRONT + BACK) * 0.5), _mat("t:ceiling/10"))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.2, 0.06, 0.02)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.36, 0.08)
	glow.emission_energy_multiplier = 3.0
	_box(Vector3(HALL * 2.0, 1.0, FRONT - BACK), Vector3(0, DEEP, (FRONT + BACK) * 0.5), glow)
	# the forges' heat hanging in the chasms: layers of glow you look down through
	for layer in [[-12.0, 0.12], [-24.0, 0.2], [-34.0, 0.3]]:
		var haze := StandardMaterial3D.new()
		haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		haze.cull_mode = BaseMaterial3D.CULL_DISABLED
		haze.albedo_color = Color(1.0, 0.42, 0.12, layer[1])
		haze.disable_receive_shadows = true
		for side in [-1, 1]:
			var plane := _box(Vector3(HALL - WALK - 0.5, 0.02, FRONT - BACK), Vector3(side * (WALK + HALL) * 0.5, layer[0], (FRONT + BACK) * 0.5), haze)
			plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the entrance wall, with the tunnel's mouth in a stepped gold frame
	for side in [-1, 1]:
		var w := HALL - 5.0
		_box(Vector3(w, height, 2.0), Vector3(side * (5.0 + w * 0.5), (TOP + DEEP) * 0.5, FRONT + 1.0), stone, true)
	_box(Vector3(10.0, TOP - 14.0, 2.0), Vector3(0, (TOP + 14.0) * 0.5, FRONT + 1.0), stone)
	_box(Vector3(10.0, -DEEP, 2.0), Vector3(0, DEEP * 0.5 - 1.0, FRONT + 1.0), stone)
	if arch:
		_build_arch()
	else:
		_stepped_frame(Vector3(0, 0, FRONT - 0.2), 10.0, 14.0, 0.0)
	# the back wall and the mountain crest of Thalindor above the throne
	_box(Vector3(HALL * 2.0, height, 2.0), Vector3(0, (TOP + DEEP) * 0.5, BACK - 1.0), stone)
	if ResourceLoader.exists(KIT % "crest"):
		# Will's Dwarven Crest Emblem, its back flat to the wall above the throne (the model
		# is 5.5 m tall and 0.42 m deep behind its middle)
		var k := CREST_TALL / 5.5
		var crest := _fit(KIT % "crest", Vector3(0, CREST_LOW, BACK + 0.42 * k), CREST_TALL, 0.0)
		crest.name = "Crest"
		var crest_light := OmniLight3D.new()
		crest_light.light_color = Color(1.0, 0.84, 0.58)
		crest_light.light_energy = 1.4
		crest_light.omni_range = CREST_TALL * 1.2
		crest_light.position = Vector3(0, CREST_LOW + CREST_TALL * 0.55, BACK + 6.0)
		add_child(crest_light)
	else:
		for p in [[0.0, 16.0, 15.0, 24.0], [-9.5, 10.0, 10.0, 20.0], [9.5, 10.0, 10.0, 20.0]]:
			var peak := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(p[2], p[1], 0.8)
			peak.mesh = pm
			peak.material_override = _gold()
			peak.position = Vector3(p[0], p[3] + p[1] * 0.5, BACK + 0.4)
			add_child(peak)
		_box(Vector3(30.0, 1.2, 0.9), Vector3(0, 19.4, BACK + 0.45), _gold())
		_box(Vector3(26.0, 0.5, 0.9), Vector3(0, 17.9, BACK + 0.45), _gold())
	# carved bays down both side walls: pilasters and stepped frames
	for side in [-1, 1]:
		var z := FRONT - BAY * 0.5 + 4.0
		while z > BACK + 6.0:
			if absf(z + BAY * 0.5 - WALKWAY_Z) > DOOR_W * 0.5 + 2.0:
				_box(Vector3(3.0, height, 3.0), Vector3(side * (HALL - 1.4), (TOP + DEEP) * 0.5, z + BAY * 0.5), dark)
				_box(Vector3(3.1, 0.6, 3.1), Vector3(side * (HALL - 1.4), 2.0, z + BAY * 0.5), _gold())
				_box(Vector3(3.1, 0.6, 3.1), Vector3(side * (HALL - 1.4), 26.0, z + BAY * 0.5), _gold())
				_sconce(Vector3(side * (HALL - 2.9), 4.2, z + BAY * 0.5), Vector3(-side, 0, 0), 2.2)
			if absf(z - WALKWAY_Z) > 8.0:
				_stepped_frame(Vector3(side * (HALL - 0.3), 2.0, z), 7.0, 18.0, -side * PI / 2.0)
			z -= BAY
	# the giant pillars, rising out of the deep into the dark
	for x in PILLARS:
		for side in [-1, 1]:
			var z := FRONT - 8.0
			while z > PLATFORM + 4.0:
				if not (arch and x < 20.0 and z > start):  # the arch's landing takes the first
					_pillar(Vector3(side * x, 0, z), 5.0 if x < 20.0 else 4.0)
				z -= BAY
	# the side walkway to the forges (east) and the market (west), each to a shut door
	for side in [-1, 1]:
		var x0 := WALK
		var x1 := HALL - 3.0
		_box(Vector3(HALL + 2.0 - x0, 2.0, 6.0), Vector3(side * (x0 + HALL + 2.0) * 0.5, -1.0, WALKWAY_Z), floor_, true)
		for zs in [-1, 1]:
			_parapet(Vector3(side * x0, 0, WALKWAY_Z + zs * 3.3), Vector3(side * x1, 0, WALKWAY_Z + zs * 3.3))
		_stepped_frame(Vector3(side * (HALL - 0.3), 0, WALKWAY_Z), DOOR_W, DOOR_H, -side * PI / 2.0)
		var sign_ := Label3D.new()
		sign_.text = "The Deep Forges" if side > 0 else "The Market Halls"
		sign_.font = UIKit.display(700)
		sign_.font_size = 64
		sign_.pixel_size = 0.012
		sign_.modulate = UIKit.GOLD_LIGHT
		sign_.outline_size = 8
		sign_.position = Vector3(side * (HALL - 0.8), DOOR_H + 2.2, WALKWAY_Z)
		sign_.rotation.y = -side * PI / 2.0
		add_child(sign_)
	# braziers down the causeway, and the dwarves' banners on the inner pillars
	var z := FRONT - 4.0
	while z > PLATFORM:
		if absf(z - WALKWAY_Z) > 4.0 and z < start:
			for side in [-1, 1]:
				_brazier(Vector3(side * (WALK - 1.3), 0, z))
		z -= BAY
	for side in [-1, 1]:
		var pz := FRONT - 8.0
		while pz > PLATFORM + 4.0:
			if pz < start and not ResourceLoader.exists(KIT % "pillar"):
				_banner(Vector3(side * (PILLARS[0] - 2.7 - 0.55), 4.0, pz), -side * PI / 2.0, 2.4)
			pz -= BAY * 2.0


## The gate arch standing over the tunnel's mouth, facing into the hall, on a landing wide
## enough for its feet, walled at the chasm's edge.
func _build_arch() -> void:
	var stone := _mat("t:ashlar/4")
	var probe: Node3D = load(KIT % "arch").instantiate()
	var box: AABB = KitBuilding.model_aabb(probe)
	probe.free()
	var depth := box.size.z * ARCH_SCALE
	var half := box.size.x * ARCH_SCALE * 0.5 + 1.0
	var mid := FRONT - LANDING * 0.5
	_box(Vector3(half * 2.0, 3.0 - DEEP, LANDING), Vector3(0, (DEEP - 3.0) * 0.5, mid), stone, true)
	for side in [-1, 1]:
		_parapet(Vector3(side * (WALK + 0.3), 0, FRONT - LANDING), Vector3(side * half, 0, FRONT - LANDING))
		_parapet(Vector3(side * half, 0, FRONT - LANDING), Vector3(side * half, 0, FRONT))
	var m := _fit(KIT % "arch", Vector3(0, 0, FRONT - depth * 0.5 - 0.05), box.size.y * ARCH_SCALE, PI)
	m.name = "Arch"
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = (mi as MeshInstance3D).mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)


## A hall cut back into the rock through the side wall: floor, walls, a ceiling and warm
## light. side is 1 for east (the forges), -1 for west (the market). Returns where its
## floor starts (the doorway's far side), x measured outward.
func _side_hall(side: int) -> float:
	var x0 := HALL + 2.0
	var mid := x0 + SIDE_DEEP * 0.5
	var z := WALKWAY_Z
	_box(Vector3(SIDE_DEEP, 2.0, SIDE_WIDE), Vector3(side * mid, -1.0, z), _mat("t:ashlar/4"), true)
	_box(Vector3(SIDE_DEEP + 2.0, 2.0, SIDE_WIDE + 2.0), Vector3(side * mid, SIDE_TALL + 1.0, z), _mat("t:ceiling/10"))
	for zs in [-1, 1]:
		_box(Vector3(SIDE_DEEP, SIDE_TALL, 2.0), Vector3(side * mid, SIDE_TALL * 0.5, z + zs * (SIDE_WIDE * 0.5 + 1.0)), _mat("t:cavern_rock/10"), true)
		# the side wall's inside face round the doorway
		_box(Vector3(0.4, SIDE_TALL, (SIDE_WIDE - DOOR_W) * 0.5), Vector3(side * (x0 + 0.2), SIDE_TALL * 0.5, z + zs * (DOOR_W + SIDE_WIDE) * 0.25), _mat("t:brick/3"), true)
	_box(Vector3(0.4, SIDE_TALL - DOOR_H, DOOR_W), Vector3(side * (x0 + 0.2), (SIDE_TALL + DOOR_H) * 0.5, z), _mat("t:brick/3"))
	_box(Vector3(2.0, SIDE_TALL, SIDE_WIDE), Vector3(side * (x0 + SIDE_DEEP + 1.0), SIDE_TALL * 0.5, z), _mat("t:cavern_rock/10"), true)
	# pilasters down both long walls, gold-banded
	for u in [6.0, 14.0, 22.0]:
		for zs in [-1, 1]:
			_box(Vector3(2.0, SIDE_TALL, 1.2), Vector3(side * (x0 + u), SIDE_TALL * 0.5, z + zs * (SIDE_WIDE * 0.5 - 0.6)), _mat("t:brick/3"))
			_box(Vector3(2.1, 0.4, 1.3), Vector3(side * (x0 + u), SIDE_TALL - 2.0, z + zs * (SIDE_WIDE * 0.5 - 0.6)), _gold())
			_sconce(Vector3(side * (x0 + u), 3.6, z + zs * (SIDE_WIDE * 0.5 - 1.2)), Vector3(0, 0, -zs), 1.6)
	for zs in [-1, 1]:  # either side of the doorway, on the hall's side
		_sconce(Vector3(side * HALL, 4.0, z + zs * (DOOR_W * 0.5 + 2.2)), Vector3(-side, 0, 0), 1.8)
	for u in [8.0, 22.0]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 1.6
		l.omni_range = 18.0
		l.position = Vector3(side * (x0 + u), SIDE_TALL - 3.0, z)
		add_child(l)
	for u in [10.0, 18.0]:
		for zs in [-1, 1]:
			_banner(Vector3(side * (x0 + u), 4.6, z + zs * (SIDE_WIDE * 0.5 - 0.3)), 0.0 if zs < 0 else PI, 1.6)
	_brazier(Vector3(side * (x0 + 2.0), 0, z - 4.0))
	_brazier(Vector3(side * (x0 + 2.0), 0, z + 4.0))
	return x0


## The Deep Forges (east): forges glowing along the back wall over a molten channel, anvils,
## bellows and quenching troughs before them, weapon racks down the walls. Dorrin Emberhand,
## the blacksmith, works the middle anvil (he's in the zone file: fp_dorrin).
func _build_forges() -> void:
	var x0 := _side_hall(1)
	var z := WALKWAY_Z
	var back := x0 + SIDE_DEEP
	# the molten channel along the back, and the forges' glow
	var molten := StandardMaterial3D.new()
	molten.albedo_color = Color(0.3, 0.08, 0.02)
	molten.emission_enabled = true
	molten.emission = Color(1.0, 0.42, 0.1)
	molten.emission_energy_multiplier = 2.6
	_box(Vector3(1.6, 0.06, SIDE_WIDE - 4.0), Vector3(back - 6.0, 0.03, z), molten)
	for zv in [-7.0, 0.0, 7.0]:
		_kit("forge", Vector3(back - 1.6, 0, z + zv), -PI / 2.0, 1.5)
		_kit("forge_hood", Vector3(back - 1.6, 1.7, z + zv), -PI / 2.0, 1.5, false)
		_box(Vector3(2.6, SIDE_TALL - 3.4, 2.4), Vector3(back - 1.4, 3.4 + (SIDE_TALL - 3.4) * 0.5, z + zv), _mat("t:brick/3"))
		var fire := OmniLight3D.new()
		fire.light_color = Color(1.0, 0.5, 0.18)
		fire.light_energy = 2.8
		fire.omni_range = 10.0
		fire.position = Vector3(back - 2.6, 1.6, z + zv)
		add_child(fire)
	for zv in [-4.0, 4.0]:
		_kit("anvil", Vector3(back - 9.0, 0, z + zv), PI / 2.0, 1.3)
	for zv in [-10.5, 10.5]:
		_kit("bellows", Vector3(back - 3.2, 0, z + zv), -PI / 2.0, 1.2)
		_kit("quench_trough", Vector3(back - 9.0, 0, z + zv * 0.8), PI / 2.0, 1.4)
	for u in [9.0, 17.0]:
		for zs in [-1, 1]:
			_kit("weapon_rack", Vector3(x0 + u, 0, z + zs * (SIDE_WIDE * 0.5 - 0.9)), 0.0 if zs < 0 else PI, 1.0)
	_kit("workbench", Vector3(x0 + 4.0, 0, z - SIDE_WIDE * 0.5 + 1.4), 0.0, 1.0)
	for p in [[x0 + 25.5, -12.5], [x0 + 26.5, -11.4], [x0 + 3.0, 12.5], [x0 + 25.0, 12.6]]:
		_kit("barrel", Vector3(p[0], 0, z + p[1]), 0.0, 1.0)
	_kit("crate", Vector3(x0 + 5.0, 0, z + 12.3), 0.3, 1.0)
	_kit("cart", Vector3(x0 + 6.0, 0, z + 9.0), PI * 0.35, 1.0)
	_kit("crate", Vector3(x0 + 4.6, 0, z + 10.8), 0.1, 1.0)
	# finished bars stacked by each anvil, gold and iron
	var iron := _mat("#6d6a66")
	for zv in [-4.0, 4.0]:
		for k in 4:
			var bar_mat: Material = _gold() if (k + int(zv)) % 3 == 0 else iron
			_box(Vector3(0.7, 0.14, 0.22), Vector3(back - 10.8, 0.07 + (k / 2) * 0.14, z + zv + 1.3 + (k % 2) * 0.26), bar_mat)
	# the master anvil on its stone step in the middle of the floor
	_box(Vector3(4.0, 0.4, 4.0), Vector3(x0 + 13.0, 0.2, z), _mat("t:ashlar/2"), true)
	_box(Vector3(4.1, 0.08, 4.1), Vector3(x0 + 13.0, 0.3, z), _gold())
	_kit("anvil", Vector3(x0 + 13.0, 0.4, z), 0.0, 1.6)
	var hot := OmniLight3D.new()
	hot.light_color = Color(1.0, 0.55, 0.2)
	hot.light_energy = 1.4
	hot.omni_range = 7.0
	hot.position = Vector3(x0 + 13.0, 2.2, z)
	add_child(hot)


## The Market Halls (west): stalls down both sides with a merchant among them, and the Stone
## Flagon at the far end: a bar, kegs and long tables by a fire, kept by its innkeeper.
## (fp_hilda and fp_orla in the zone file.)
func _build_market() -> void:
	var x0 := _side_hall(-1)
	var z := WALKWAY_Z
	var back := x0 + SIDE_DEEP
	for u in [7.0, 15.0]:
		for zs in [-1, 1]:
			_kit("market_stall", Vector3(-(x0 + u), 0, z + zs * 9.5), 0.0 if zs < 0 else PI, 1.0)
	for p in [[11.0, -12.2], [11.8, -11.2], [19.0, 12.0], [3.0, -12.4]]:
		_kit("barrel", Vector3(-(x0 + p[0]), 0, z + p[1]), 0.0, 1.0)
	_kit("sacks", Vector3(-(x0 + 11.0), 0, z + 12.0), 0.5, 1.0)
	_kit("crate", Vector3(-(x0 + 19.5), 0, z - 12.2), 0.2, 1.0)
	_carpet(Vector3(-(x0 + 12.0), 0, z), 4.0, 22.0, PI / 2.0)
	for u in [7.0, 15.0]:
		_kit("chandelier", Vector3(-(x0 + u), SIDE_TALL - 4.5, z), 0.0, 1.3, false)
	_kit("cart", Vector3(-(x0 + 3.5), 0, z + 9.5), PI * 0.6, 1.0)
	for p in [[22.0, -11.0, 0.3], [22.8, -9.6, 1.1]]:
		_kit("crate", Vector3(-(x0 + p[0]), 0, z + p[1]), p[2], 1.0)
	for p in [[13.5, 4.0], [14.2, 4.0]]:
		_kit("tavern_chair", Vector3(-(back - p[0]), 0, z + p[1] + 1.6), PI, 1.0)
	# the Stone Flagon
	_kit("bar_counter", Vector3(-(back - 4.0), 0, z - 6.5), PI / 2.0, 1.0)
	_kit("bar_shelf", Vector3(-(back - 0.6), 0, z - 6.5), PI / 2.0, 1.0)
	_kit("keg_rack", Vector3(-(back - 1.0), 0, z - 1.0), PI / 2.0, 1.0)
	for zv in [4.5, 9.5]:
		_kit("long_table", Vector3(-(back - 9.0), 0, z + zv), 0.0, 1.2)
		_kit("food_platter", Vector3(-(back - 9.0), 0.96, z + zv), 0.0, 1.0, false)
		for zs in [-1, 1]:
			_kit("tavern_bench", Vector3(-(back - 9.0), 0, z + zv + zs * 1.0), 0.0, 1.2)
		_kit("chandelier", Vector3(-(back - 9.0), SIDE_TALL - 4.0, z + zv), 0.0, 1.2, false)
	_kit("fireplace", Vector3(-(back - 16.0), 0, z + SIDE_WIDE * 0.5 - 0.6), PI, 1.3)
	for at in [Vector3(-(back - 16.0), 1.2, z + SIDE_WIDE * 0.5 - 2.0), Vector3(-(back - 3.0), 3.0, z - 6.5)]:
		var warm := OmniLight3D.new()
		warm.light_color = Color(1.0, 0.6, 0.3)
		warm.light_energy = 1.8
		warm.omni_range = 9.0
		warm.position = at
		add_child(warm)
	var sign_ := Label3D.new()
	sign_.text = "The Stone Flagon"
	sign_.font = UIKit.display(700)
	sign_.font_size = 56
	sign_.pixel_size = 0.01
	sign_.modulate = UIKit.GOLD_LIGHT
	sign_.outline_size = 8
	sign_.position = Vector3(-(back - 0.2), 5.6, z - 6.5)
	sign_.rotation.y = PI / 2.0
	add_child(sign_)


## A piece of Valoria's interior set (forge, anvil, stall, bar...) at pos, turned yaw, scaled.
func _kit(asset: String, pos: Vector3, yaw: float, k: float, collide := true) -> Node3D:
	var inst: Node3D = KitBuilding.scene(asset).instantiate()
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * k
	add_child(inst)
	MaterialLibrary.apply_to_scene(inst)
	if collide:
		var box := KitBuilding.model_aabb(inst)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size * 0.9
		cs.shape = shape
		cs.position = box.get_center()
		body.add_child(cs)
		inst.add_child(body)
	return inst


## The throne platform at the end: steps up to the dais, the throne, a statue each side.
func _build_throne() -> void:
	var stone := _mat("t:ashlar/4")
	var depth := PLATFORM - BACK
	var mid := (PLATFORM + BACK) * 0.5
	_box(Vector3(36.0, 3.0, depth), Vector3(0, -1.5, mid), _mat("t:celtic_floor/6"), true)
	_box(Vector3(36.0, -DEEP - 3.0, 2.0), Vector3(0, (DEEP - 3.0) * 0.5, PLATFORM + 1.0), _mat("t:brick/3"))
	for side in [-1, 1]:
		_parapet(Vector3(side * WALK, 0, PLATFORM), Vector3(side * 18.0, 0, PLATFORM))
		_parapet(Vector3(side * 18.0, 0, PLATFORM), Vector3(side * 18.0, 0, BACK))
	if ResourceLoader.exists(KIT % "stairs") and ResourceLoader.exists(KIT % "dais"):
		_build_royal_stair()
	else:
		_build_built_steps()
	for side in [-1, 1]:  # a guardian statue each side, facing the hall
		_statue(Vector3(side * 14.0, 0, -105.0), 14.0)


## Will's pieces: the Stone Staircase climbs from the platform to a landing, the Gilded
## Stone Dais stands on the landing with its own carpeted steps, and the Dwarven Throne
## stands on the dais. Scales are picked so the staircase's top step meets the landing.
## (Measured in the models: the staircase's top tread is 2.27 of its 3.0 m, the dais's
## top 1.43 of 1.5 m with its steps in the front 1.35 m, the throne's seat 1.15 m up.)
func _build_royal_stair() -> void:
	var foot := -94.0  # where the staircase starts
	var land_y := 2.27 * STAIR_SCALE
	var stair_deep := 5.54 * STAIR_SCALE
	var land_front := foot - stair_deep + 0.7
	var stairs := _fit(KIT % "stairs", Vector3(0, 0, foot - stair_deep * 0.5), 3.0 * STAIR_SCALE, 0.0)
	stairs.name = "RoyalStair"
	_ramp(Vector3(0, 0, foot), Vector3(0, land_y, land_front), 4.6)
	for side in [-1, 1]:  # the railings, solid
		_box(Vector3(0.4, land_y + 1.2, stair_deep), Vector3(side * 2.55, (land_y + 1.2) * 0.5, foot - stair_deep * 0.5), _gold(), true).visible = false
	# the landing, ashlar with a gold edge, the Celtic floor on top
	var land_deep := land_front - BACK
	var land_mid := (land_front + BACK) * 0.5
	_box(Vector3(22.0, land_y - 0.1, land_deep), Vector3(0, (land_y - 0.1) * 0.5, land_mid), _mat("t:ashlar/3"), true)
	_box(Vector3(22.2, 0.1, land_deep + 0.2), Vector3(0, land_y - 0.05, land_mid), _mat("t:celtic_floor/6"), true)
	_box(Vector3(22.3, 0.16, 0.3), Vector3(0, land_y - 0.08, land_front + 0.12), _gold())
	for side in [-1, 1]:
		_box(Vector3(0.3, 0.16, land_deep), Vector3(side * 11.12, land_y - 0.08, land_mid), _gold())
	# the dais at the back of the landing, its steps toward the hall
	var dais_w := 8.5 * DAIS_SCALE
	var dais_z := BACK + 0.4 + dais_w * 0.5
	var dais := _fit(KIT % "dais", Vector3(0, land_y, dais_z), 1.5 * DAIS_SCALE, 0.0)
	dais.name = "Dais"
	throne_floor = land_y + 1.43 * DAIS_SCALE
	var body_front := dais_z + 2.9 * DAIS_SCALE
	_box(Vector3(dais_w - 0.8, 1.43 * DAIS_SCALE, body_front - (dais_z - dais_w * 0.5)), Vector3(0, land_y + 1.43 * DAIS_SCALE * 0.5, (body_front + dais_z - dais_w * 0.5) * 0.5), _gold(), true).visible = false
	_ramp(Vector3(0, land_y, dais_z + 4.25 * DAIS_SCALE + 0.6), Vector3(0, throne_floor, body_front - 0.2), 3.4)
	_carpet(Vector3(0, land_y, (land_front + dais_z + 4.25 * DAIS_SCALE) * 0.5), 2.6, land_front - dais_z - 4.25 * DAIS_SCALE)
	# the throne on the dais, and the king before it
	var throne_z := dais_z - 1.6
	var throne := _fit(KIT % "throne", Vector3(0, throne_floor, throne_z), 3.5 * THRONE_SCALE, 0.0)
	throne.name = "Throne"
	_box(Vector3(3.0 * THRONE_SCALE, 3.5 * THRONE_SCALE, 1.6 * THRONE_SCALE), Vector3(0, throne_floor + 1.75 * THRONE_SCALE, throne_z), _gold(), true).visible = false
	king_spot = Vector3(0, throne_floor, throne_z + 0.9 * THRONE_SCALE + 1.4)
	for side in [-1, 1]:
		for x in [5.0, 9.0]:
			_sconce(Vector3(side * x, 0.9, land_front), Vector3(0, 0, 1), 1.6)
		_brazier(Vector3(side * 5.0, 0, foot + 1.2))
		_brazier(Vector3(side * 7.2, land_y, land_front - 1.6))


## Without Will's pieces: six built steps up to a raised dais and a built throne.
func _build_built_steps() -> void:
	var stone := _mat("t:ashlar/4")
	var dais_front := -102.0
	for i in 6:
		var h := 0.5 * (i + 1)
		var front := dais_front + 6.0 - i
		_box(Vector3(20.0 - i * 0.8, h, front - BACK), Vector3(0, h * 0.5, (front + BACK) * 0.5), stone, false)
		_box(Vector3(20.0 - i * 0.8, 0.06, 0.12), Vector3(0, h + 0.03, front - 0.06), _gold())
	_box(Vector3(12.0, 3.0, dais_front - BACK), Vector3(0, 1.5, (dais_front + BACK) * 0.5), _mat("t:celtic_floor/6"), true)
	_ramp(Vector3(0, 0, dais_front + 6.0), Vector3(0, 3.0, dais_front), 19.0)
	_carpet(Vector3(0, 3.0, dais_front - 4.0), 3.0, 12.0)
	var throne_at := Vector3(0, 3.0, -109.5)
	throne_floor = 3.0
	king_spot = Vector3(0, 3.0, -106.5)
	if ResourceLoader.exists(KIT % "throne"):
		_fit(KIT % "throne", throne_at, 5.0, 0.0)
	else:
		_box(Vector3(2.8, 1.0, 2.2), throne_at + Vector3(0, 0.5, 0), _mat("t:goldwork/2"), true)
		_box(Vector3(3.2, 0.25, 2.5), throne_at + Vector3(0, 1.1, 0), _gold())
		for k in 4:
			_box(Vector3(3.0 - k * 0.6, 1.4, 0.6), throne_at + Vector3(0, 1.9 + k * 1.3, -1.0), _mat("t:goldwork/2"))
			_box(Vector3(3.1 - k * 0.6, 0.12, 0.66), throne_at + Vector3(0, 2.6 + k * 1.3, -1.0), _gold())
		for side in [-1, 1]:
			_box(Vector3(0.5, 0.9, 2.0), throne_at + Vector3(side * 1.35, 1.6, 0), _mat("t:goldwork/2"))
	for side in [-1, 1]:
		_brazier(Vector3(side * 8.0, 0, dais_front + 7.5))
		_brazier(Vector3(side * 5.2, 3.0, -104.0))


func _build_lights() -> void:
	# the forges' glow from far below, lighting the pillars from underneath
	var z := FRONT - 10.0
	while z > BACK:
		for side in [-1, 1]:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.45, 0.16)
			l.light_energy = 2.4
			l.omni_range = 46.0
			l.omni_attenuation = 1.3
			l.position = Vector3(side * 20.0, DEEP + 14.0, z)
			add_child(l)
		z -= 32.0
	# a warm light from high above on the king
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.86, 0.6)
	spot.light_energy = 6.0
	spot.spot_range = 50.0
	spot.spot_angle = 24.0
	spot.position = Vector3(0, 32.0, -88.0)
	spot.look_at_from_position(spot.position, king_spot + Vector3(0, 0.5, -1.0))
	spot.shadow_enabled = true
	add_child(spot)
	# shafts of daylight falling from high openings onto the causeway and the throne
	var shaft := ShaderMaterial.new()
	shaft.shader = load("res://shaders/light_shaft.gdshader")
	shaft.set_shader_parameter("half_height", TOP * 0.5)
	shaft.set_shader_parameter("strength", 0.03)
	for sz in [4.0, -36.0, -70.0, -104.0]:
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 2.6
		cyl.bottom_radius = 5.0
		cyl.height = TOP
		cyl.cap_top = false
		cyl.cap_bottom = false
		beam.mesh = cyl
		beam.material_override = shaft
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(0, TOP * 0.5, sz)
		beam.rotation.x = 0.12
		add_child(beam)
	# and a cooler wash down the length of the hall
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-60, 20, 0)
	fill.light_color = Color(0.7, 0.78, 0.9)
	fill.light_energy = 0.18
	add_child(fill)


# ---------------------------------------------------------------- pieces

## A giant pillar from the deep to the ceiling. With Will's Dwarven Pillar model, that
## carved column stands from the causeway's height (PILLAR_WIDE times as wide as the shaft,
## PILLAR_STRETCH times taller than its own shape), on a plain brick shaft down into the deep
## and with one rising on into the dark above it. Without it: dark stone brick all the way,
## with gold rings and a stepped collar at the causeway's height.
func _pillar(at: Vector3, w: float) -> void:
	if ResourceLoader.exists(KIT % "pillar"):
		_model_pillar(at, w)
		return
	var stone := _mat("t:brick/3")
	var h := TOP - DEEP
	var y := (TOP + DEEP) * 0.5
	_box(Vector3(w, h, w), Vector3(at.x, y, at.z), stone)
	for ring in [-12.0, 1.6, 14.0, 28.0]:
		_box(Vector3(w + 0.6, 0.5, w + 0.6), Vector3(at.x, ring, at.z), _gold())
	for k in 3:
		var s := w + 1.6 - k * 0.5
		_box(Vector3(s, 0.6, s), Vector3(at.x, -1.0 + k * 0.6, at.z), stone)
	for k in 3:
		var s := w + 0.6 + k * 1.2
		_box(Vector3(s, 1.0, s), Vector3(at.x, TOP - 3.0 + k, at.z), stone)


func _model_pillar(at: Vector3, w: float) -> void:
	var brick := _mat("t:brick/3")
	if not _mats.has("pillar_box"):
		var probe: Node3D = load(KIT % "pillar").instantiate()
		_mats["pillar_box"] = KitBuilding.model_aabb(probe)
		probe.free()
	var box: AABB = _mats["pillar_box"]
	var k := w * PILLAR_WIDE / box.size.x
	var ky := k * PILLAR_STRETCH
	var foot := -1.2
	var m: Node3D = load(KIT % "pillar").instantiate()
	m.scale = Vector3(k, ky, k)
	m.position = Vector3(at.x, foot - box.position.y * ky, at.z)
	m.name = "Pillar"
	add_child(m)
	var top := foot + box.size.y * ky
	var shaft := w * 0.95
	_box(Vector3(shaft, foot - DEEP, shaft), Vector3(at.x, (DEEP + foot) * 0.5, at.z), brick)
	_box(Vector3(shaft, TOP - top + 0.5, shaft), Vector3(at.x, (top - 0.5 + TOP) * 0.5, at.z), brick)
	_box(Vector3(shaft + 0.5, 0.5, shaft + 0.5), Vector3(at.x, top + 0.2, at.z), _gold())
	for k2 in 3:
		var s := shaft + 0.6 + k2 * 1.2
		_box(Vector3(s, 1.0, s), Vector3(at.x, TOP - 3.0 + k2, at.z), brick)


## A low wall along a walkway's edge with a gold rail.
func _parapet(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	if length < 0.1:
		return
	var mid := (a + b) * 0.5
	var yaw := atan2(b.x - a.x, b.z - a.z)
	var wall := _box(Vector3(0.6, 1.0, length), Vector3(mid.x, 0.5, mid.z), _mat("t:brick/2"), true)
	wall.rotation.y = yaw
	var rail := _box(Vector3(0.72, 0.1, length), Vector3(mid.x, 1.05, mid.z), _gold())
	rail.rotation.y = yaw


## A stepped gold-edged frame round an opening or a blank bay, facing yaw (0 = +Z).
func _stepped_frame(at: Vector3, w: float, h: float, yaw: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	add_child(root)
	var stone := _mat("t:brick/2")
	for side in [-1, 1]:
		_box(Vector3(1.0, h, 0.6), Vector3(side * (w * 0.5 + 0.5), h * 0.5, 0), stone, false, root)
		_box(Vector3(0.12, h, 0.66), Vector3(side * (w * 0.5 + 0.06), h * 0.5, 0), _gold(), false, root)
	for k in 3:
		var sw := w + 2.0 - k * 2.4
		_box(Vector3(sw, 1.0, 0.6), Vector3(0, h + 0.5 + k, 0), stone, false, root)
		_box(Vector3(sw, 0.12, 0.66), Vector3(0, h + 0.06 + k, 0), _gold(), false, root)


## Will's Dwarven Wall Sconce, its back plate against the wall at `at` (its bottom), its
## dish facing `facing`, k times its 0.8 m, burning, with a flickering light.
func _sconce(at: Vector3, facing: Vector3, k: float) -> Node3D:
	if not ResourceLoader.exists(KIT % "sconce"):
		return null
	var m: Node3D = load(KIT % "sconce").instantiate()
	m.name = "Sconce"
	m.rotation.y = atan2(facing.x, facing.z)
	m.scale = Vector3.ONE * k
	m.position = at + facing * 0.37 * k
	add_child(m, true)
	if not _mats.has("sconce_flame"):
		_mats["sconce_flame"] = CombatFx.glow_mat(Color("#ffa040"), 3.0, 0.9)
	for i in 3:  # in the model's own metres: the dish is 0.61 up, centred 0.11 out
		var f := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.13 - i * 0.025
		cone.height = 0.34 - i * 0.07
		cone.radial_segments = 6
		f.mesh = cone
		f.material_override = _mats["sconce_flame"]
		f.position = Vector3((i - 1) * 0.06, 0.57 + cone.height * 0.5, 0.11 + (i % 2) * 0.04)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(f)
	var light := FlickerLight.new()
	light.light_color = Color("#ff9a40")
	light.base_energy = 1.6
	light.omni_range = 4.0 + 2.5 * k
	light.flicker = 0.5
	light.position = at + facing * (0.5 * k) + Vector3(0, 0.95 * k, 0)
	add_child(light)
	return m


func _brazier(at: Vector3) -> void:
	var b: Node3D = load(KIT % "brazier").instantiate()
	b.position = at
	add_child(b)
	var top := KitBuilding.model_aabb(b).end.y
	var flame := CombatFx.glow_mat(Color("#ffa040"), 3.0, 0.9)
	for k in 3:
		var f := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.0
		cyl.bottom_radius = 0.2 - k * 0.04
		cyl.height = 0.48 - k * 0.1
		cyl.radial_segments = 6
		f.mesh = cyl
		f.material_override = flame
		f.position = Vector3((k - 1) * 0.1, top - 0.15 + (0.24 - k * 0.05), 0)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(f)
	var light := FlickerLight.new()
	light.light_color = Color("#ff9a40")
	light.base_energy = 2.4
	light.omni_range = 9.0
	light.flicker = 0.6
	light.position.y = top + 0.6
	b.add_child(light)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.6
	cyl.height = top
	cs.shape = cyl
	cs.position.y = top * 0.5
	body.add_child(cs)
	b.add_child(body)


func _banner(at: Vector3, yaw: float, k: float) -> void:
	var b: Node3D = load(KIT % "banner").instantiate()
	b.position = at
	b.rotation.y = yaw
	b.scale = Vector3.ONE * k
	add_child(b)


## A giant guardian: Will's statue model when there is one, otherwise a dwarf carved in stone.
func _statue(at: Vector3, h: float) -> void:
	if ResourceLoader.exists(KIT % "statue"):  # Stonebeard the Mountain King, on his own plinth
		var m := _fit(KIT % "statue", at, h, 0.0)
		m.name = "Guardian"
		var box := KitBuilding.model_aabb(m)
		var s := _box(box.size * Vector3(0.85, 1.0, 0.85), at + Vector3(0, box.size.y * 0.5, 0), _gold(), true)
		s.visible = false
		return
	var body := PlaceholderHumanoid.build(GameData.races.get("thalindor", {}), "warrior")
	var size := KitBuilding.model_aabb(body).size.y
	body.scale = Vector3.ONE * h / maxf(0.1, size)
	body.position = at
	var stone := _mat("stone_block/#8a918a")
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = stone
	add_child(body)
	var plinth := _box(Vector3(6.0, 1.2, 6.0), at + Vector3(0, 0.6, 0), _mat("stone_grey/#5d645f"), true)
	plinth.name = "Plinth"
	body.position.y += 1.2


## A dwarf of the royal guard: their model when there is one, otherwise a stand-in.
func _guard() -> Node3D:
	var path := "res://assets/characters/npcs/thalindor_guard_v01.glb"
	if ResourceLoader.exists(path):
		var g: Node3D = load(path).instantiate()
		var size := KitBuilding.model_aabb(g).size.y
		g.scale = Vector3.ONE * 1.35 / maxf(0.1, size)
		return g
	return PlaceholderHumanoid.build(GameData.races.get("thalindor", {}), "warrior")


## A Meshy model standing at at, h metres tall, turned yaw.
func _fit(path: String, at: Vector3, h: float, yaw: float) -> Node3D:
	var m: Node3D = load(path).instantiate()
	var box := KitBuilding.model_aabb(m)
	var k := h / maxf(0.01, box.size.y)
	m.scale = Vector3.ONE * k
	m.rotation.y = yaw
	m.position = at - Vector3(0, box.position.y * k, 0)
	add_child(m)
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, collide := false, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	(parent if parent else self).add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
	return mi


## An unseen slope to walk up steps a body can't climb, width metres wide.
func _ramp(from: Vector3, to: Vector3, width: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var run := from.distance_to(to)
	shape.size = Vector3(width, 0.3, run)
	cs.shape = shape
	body.add_child(cs)
	var dir := (to - from).normalized()
	body.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), (from + to) * 0.5 - Vector3(0, 0.15, 0))
	add_child(body)


## "stone_block" (a texture from assets/textures/valoria, laid out in world space),
## "stone_block/#7d857e" (tinted), "#7d857e", or "t:brick/3" (one of Will's Thalindor
## textures, one tile every 3 m).
func _mat(spec: String) -> StandardMaterial3D:
	if _mats.has(spec):
		return _mats[spec]
	if spec.begins_with("t:"):
		return _thal(spec)
	var m := StandardMaterial3D.new()
	var bits := spec.split("/")
	if not bits[0].begins_with("#"):
		m.albedo_texture = load(MaterialLibrary.TEX % [bits[0], "albedo"])
		m.normal_enabled = true
		m.normal_texture = load(MaterialLibrary.TEX % [bits[0], "normal"])
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 3.0
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if bits[bits.size() - 1].begins_with("#"):
		m.albedo_color = Color(bits[bits.size() - 1])
	m.roughness = 0.85
	_mats[spec] = m
	return m


## One of Will's textures in assets/textures/thalindor, laid out in world space: "t:<name>/<metres a tile>".
func _thal(spec: String) -> StandardMaterial3D:
	var bits := spec.substr(2).split("/")
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(THAL_TEX % [bits[0], "albedo"])
	m.normal_enabled = true
	m.normal_texture = load(THAL_TEX % [bits[0], "normal"])
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / float(bits[1]) if bits.size() > 1 else Vector3.ONE / 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.85
	if bits[0] in ["iron_plate", "goldwork"]:
		m.metallic = 0.55
		m.roughness = 0.5
	_mats[spec] = m
	return m


## The royal carpet: a runner width wide and length long centred on at (on the floor), its
## gold borders down its sides and the pattern repeating along it.
func _carpet(at: Vector3, width: float, length: float, turn := 0.0) -> void:
	if not _mats.has("carpet"):
		var m := StandardMaterial3D.new()
		var tex: Texture2D = load(THAL_TEX % ["carpet", "albedo"])
		m.albedo_texture = tex
		m.normal_enabled = true
		m.normal_texture = load(THAL_TEX % ["carpet", "normal"])
		m.roughness = 0.95
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.set_meta("aspect", float(tex.get_height()) / float(tex.get_width()))
		_mats["carpet"] = m
	var mat: StandardMaterial3D = _mats["carpet"].duplicate()
	mat.uv1_scale = Vector3(1.0, length / (width * float(mat.get_meta("aspect"))), 1.0)
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(width, length)
	mi.mesh = pm
	mi.material_override = mat
	mi.position = at + Vector3(0, 0.025, 0)
	mi.rotation.y = turn
	add_child(mi)


func _gold() -> StandardMaterial3D:
	if not _mats.has("gold"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#d4a84a")
		m.metallic = 0.85
		m.roughness = 0.32
		m.emission_enabled = true
		m.emission = Color("#5a3a10")
		m.emission_energy_multiplier = 0.4
		_mats["gold"] = m
	return _mats["gold"]


# ---------------------------------------------------------------- the hero

func _spawn_player() -> void:
	if GameState.character.is_empty():  # opened on its own: a new dwarf
		GameState.character = {"name": "Borin", "side": "good", "race": "thalindor", "sex": "male", "class": "warrior", "level": 1, "city": "Thalindor"}
	player = Player.new()
	player.position = spawn + Vector3(0, 0.2, 0)
	player.max_distance = 10.0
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
	player.add_child(label)
	player.face(0.0)
	GameState.spawn = {}


## Logging out in here, you come back just outside the gate.
func save_spot() -> Dictionary:
	return OUTSIDE.duplicate()


func is_safe_spot(_p: Vector3) -> bool:
	return true


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--%s" % key:
			return "yes"
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


func _apply_test_args() -> void:
	var view := _arg("view")
	var spots := {
		"entrance": [Vector3(0, 0, 24), 0.0, -0.05, 8.0],
		"arch": [Vector3(0, 0, -14), PI, 0.12, 9.0],
		"hall": [Vector3(0, 0, 14), 0.0, 0.3, 3.0],
		"throne": [Vector3(0, 0, -80), 0.0, 0.12, 6.0],
		"dais": [Vector3(0, 3.4, -100), 0.0, 0.08, 9.0],
		"chasm": [Vector3(20, 0, -30.2), PI, -0.6, 7.0],
		"forges": [Vector3(HALL + 17.0, 0, WALKWAY_Z), PI * 0.5 + PI, -0.12, 11.0],
		"market": [Vector3(-(HALL + 17.0), 0, WALKWAY_Z), PI * 0.5, -0.12, 11.0],
	}
	if spots.has(view):
		var s: Array = spots[view]
		player.global_position = s[0] + Vector3(0, 0.3, 0)
		player.face(s[1])
		player.cam_pitch = s[2]
		player.cam_distance = s[3]
	if _arg("hideplayer") != "":
		player.model.visible = false
		for n in player.get_children():
			if n is Label3D:
				n.visible = false
	if _arg("nohud") != "" and hud:
		hud.visible = false
		if gameplay:
			gameplay.hud.visible = false
	var shot := _arg("shot")
	if shot != "":
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
