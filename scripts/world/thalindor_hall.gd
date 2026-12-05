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
## Test hooks, after "--": --view=entrance|arch|hall|throne|chasm|forges|emberforge|market, --hideplayer,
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
## The Deep Forges: the step the forges stand on (FORGE_DEEP from the back wall), and the
## forges' scale (Will's model is 4 m tall).
const FORGE_STEP := 0.35
const FORGE_DEEP := 6.0
const FORGE_SCALE := 1.35
## Will's Emberforge Hall (the whole Deep Forges in one model: three forges, the anvil, racks,
## benches and stores in a rock-walled hall open at the front), sized so the anvil's face is
## at a dwarf's chest, with this much floor between the doorway and its open front.
const EMBERFORGE := "res://assets/world/thalindor/thalindor_emberforge_v01.glb"
const EMBERFORGE_SCALE := 0.8
const EMBERFORGE_ENTRY := 3.0
## The model's own measurements: its width, height and depth, its front's distance ahead of
## its middle, its floor's height, and the great anvil and the spot behind it, in its own
## metres (x across, z toward the open front).
const EMBERFORGE_SIZE := Vector3(15.65, 8.0, 12.52)
const EMBERFORGE_FRONT := 6.22
const EMBERFORGE_FLOOR := 0.38
const EMBERFORGE_ANVIL := Vector2(-0.3, 1.0)
const EMBERFORGE_FORGES := [-2.9, 0.0, 2.9]
## The same hall with its rock shell as a part of its own (tools/cut_emberforge_rock.py), so
## the shell can wear the hall's cavern rock and run on into its walls, everything built
## against it staying just where Meshy put it.
const EMBERFORGE_SPLIT := "res://assets/world/thalindor/thalindor_emberforge_split_v01.glb"
## Will's rooms on the west side: the Hearthstone Hall (the Stone Flagon), the Golden Hammer
## Armory (Hilda's shop) and his Artisan's Strongbox (her counter). The doorway opens into a
## short stone lane between their open fronts, the tavern on its right (north) and the shop
## on its left (south), each scaled so its tables stand at a dwarf's height.
const HEARTHSTONE := "res://assets/world/thalindor/thalindor_hearthstone_v01.glb"
const ARMORY := "res://assets/world/thalindor/thalindor_armory_v01.glb"
const STRONGBOX := "res://assets/world/thalindor/thalindor_strongbox_v01.glb"
const HEARTHSTONE_SCALE := 0.85
const ARMORY_SCALE := 0.8
const STRONGBOX_SCALE := 0.85
const LANE_WIDE := 4.5   # between the two open fronts
const LANE_INSET := 1.0  # from the doorway to the rooms' near sides
## Their own measurements, in their own metres (x across, z toward the open front): half
## their width, their front and back from the middle, and their floor's height.
const HEARTHSTONE_SIZE := [7.16, 6.19, 6.16, 0.3]
const ARMORY_SIZE := [6.29, 5.41, 5.38, 0.7]
## Where things are in them, in their own metres: Orrin at the open end of the bar beside
## the fire, the fire, the three tables; Hilda's counter across the middle and her place.
const HEARTHSTONE_ORRIN := Vector2(-0.6, -3.7)
const HEARTHSTONE_FIRE := Vector3(0.0, 0.9, -5.0)
const HEARTHSTONE_TABLES := [-3.6, 0.0, 3.9]
const ARMORY_COUNTER := Vector2(0.0, -0.4)
const ARMORY_HILDA := Vector2(0.0, -1.6)
## Will's Dwarven Long Wall along the chasm edges: 1 m tall at this scale.
const PARAPET_SCALE := 1.65
## How tall King Durin and his guards stand (Will's models, the crown and helms included).
const KING_HEIGHT := 1.5
const GUARD_HEIGHT := 1.45
## The two halls off the side walkway: SIDE_DEEP metres back through each side wall, SIDE_WIDE
## along it, SIDE_TALL to their ceilings; the doorway into each is DOOR_W by DOOR_H.
const SIDE_DEEP := 30.0
const SIDE_WIDE := 28.0
const SIDE_TALL := 11.0
const DOOR_W := 6.0
const DOOR_H := 9.0
## West of the walkway: Hilda's shop (SHOP metres square, SHOP_TALL to its ceiling) and the
## Stone Flagon beside it (TAVERN_DEEP by TAVERN_WIDE, TAVERN_TALL high).
const SHOP := 9.0
const SHOP_TALL := 6.5
const TAVERN_DEEP := 20.0
const TAVERN_WIDE := 17.0
const TAVERN_TALL := 8.0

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
	king.height = KING_HEIGHT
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
		_box(Vector3(2.0, -DEEP - 0.1, DOOR_W), Vector3(side * (HALL + 1.0), (DEEP - 0.1) * 0.5, WALKWAY_Z), rock)  # under the walkway's floor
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
## deep, wide and tall size it (the forges' room fits Will's Emberforge Hall); dressed adds
## the pilasters, sconces, banners, braziers and lights inside.
func _side_hall(side: int, deep := SIDE_DEEP, wide := SIDE_WIDE, tall := SIDE_TALL, dressed := true) -> float:
	var x0 := HALL + 2.0
	var mid := x0 + deep * 0.5
	var z := WALKWAY_Z
	_box(Vector3(deep, 2.0, wide), Vector3(side * mid, -1.0, z), _mat("t:ashlar/4"), true)
	_box(Vector3(deep + 2.0, 2.0, wide + 2.0), Vector3(side * mid, tall + 1.0, z), _mat("t:ceiling/10"))
	for zs in [-1, 1]:
		_box(Vector3(deep, tall, 2.0), Vector3(side * mid, tall * 0.5, z + zs * (wide * 0.5 + 1.0)), _mat("t:cavern_rock/10"), true)
		# the side wall's inside face round the doorway
		_box(Vector3(0.4, tall, (wide - DOOR_W) * 0.5), Vector3(side * (x0 + 0.2), tall * 0.5, z + zs * (DOOR_W + wide) * 0.25), _mat("t:brick/3"), true)
	_box(Vector3(0.4, tall - DOOR_H, DOOR_W), Vector3(side * (x0 + 0.2), (tall + DOOR_H) * 0.5, z), _mat("t:brick/3"))
	_box(Vector3(2.0, tall, wide), Vector3(side * (x0 + deep + 1.0), tall * 0.5, z), _mat("t:cavern_rock/10"), true)
	for zs in [-1, 1]:  # either side of the doorway, on the hall's side
		_sconce(Vector3(side * HALL, 4.0, z + zs * (DOOR_W * 0.5 + 2.2)), Vector3(-side, 0, 0), 1.8)
	if not dressed:
		return x0
	# pilasters down both long walls, gold-banded
	for u in [6.0, 14.0, 22.0]:
		for zs in [-1, 1]:
			_box(Vector3(2.0, SIDE_TALL, 1.2), Vector3(side * (x0 + u), SIDE_TALL * 0.5, z + zs * (SIDE_WIDE * 0.5 - 0.6)), _mat("t:brick/3"))
			_box(Vector3(2.1, 0.4, 1.3), Vector3(side * (x0 + u), SIDE_TALL - 2.0, z + zs * (SIDE_WIDE * 0.5 - 0.6)), _gold())
			_sconce(Vector3(side * (x0 + u), 3.6, z + zs * (SIDE_WIDE * 0.5 - 1.2)), Vector3(0, 0, -zs), 1.6)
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


## The Deep Forges (east), after Will's picture of the Grand Dwarven Forge: three of his
## forges side by side on a raised step along the back wall, their stone chimneys running up
## into the rock with a gold-framed panel on each and the Thalindor banner on the middle one,
## tool racks between them, his bellows at either end and a molten
## channel glowing along the step's edge. His great anvil stands in the middle of the floor
## (Dorrin Emberhand works it: fp_dorrin in the zone file) with a smaller one before each side
## forge; his workbench, a grindstone and a coal chest down the left wall, his ingot
## store, another coal chest and an ore cart down the right, lanterns hanging on chains and a glowing slot in the floor by the door.
## Without Will's forge model the forges are Valoria's kit pieces. With his Emberforge Hall,
## the whole room is that one model instead (_build_emberforge).
func _build_forges() -> void:
	if ResourceLoader.exists(EMBERFORGE):
		_build_emberforge()
		return
	var x0 := _side_hall(1)
	var z := WALKWAY_Z
	var back := x0 + SIDE_DEEP
	var half := SIDE_WIDE * 0.5
	var step := FORGE_STEP
	var molten := StandardMaterial3D.new()
	molten.albedo_color = Color(0.3, 0.08, 0.02)
	molten.emission_enabled = true
	molten.emission = Color(1.0, 0.42, 0.1)
	molten.emission_energy_multiplier = 2.6
	var iron := _mat("#3a3634")
	# the raised step along the back, gold-edged, a molten channel before it
	var lip := back - FORGE_DEEP
	_box(Vector3(FORGE_DEEP, step, SIDE_WIDE - 0.4), Vector3(back - FORGE_DEEP * 0.5, step * 0.5, z), _mat("t:ashlar/2"), true)
	_box(Vector3(0.14, 0.08, SIDE_WIDE - 0.36), Vector3(lip, step - 0.02, z), _gold())
	_ramp(Vector3(lip - 1.4, 0, z), Vector3(lip + 0.05, step, z), SIDE_WIDE - 0.4)
	_box(Vector3(0.8, 0.06, SIDE_WIDE - 2.0), Vector3(lip - 0.7, 0.03, z), molten)
	for e in [-1, 1]:
		_box(Vector3(0.14, 0.1, SIDE_WIDE - 2.0), Vector3(lip - 0.7 + e * 0.47, 0.05, z), iron)
	for zs in [-1, 1]:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.45, 0.15)
		glow.light_energy = 1.2
		glow.omni_range = 7.0
		glow.position = Vector3(lip - 0.7, 0.6, z + zs * 7.0)
		add_child(glow)
	# the three forges, their chimneys up into the rock
	var k := FORGE_SCALE
	var fx := back - 0.15 - 1.36 * k  # the model's back is 1.36 m behind its middle
	for zv in [-7.8, 0.0, 7.8]:
		var fz: float = z + zv
		if ResourceLoader.exists(KIT % "forge"):
			var f := _piece("forge", Vector3(fx, step, fz), -PI / 2.0, k)
			f.name = "Forge"
			# the model's chimney (1.35 x 1.1 m, 0.3 m behind its middle) carried up to the rock
			var cx := fx + 0.3 * k
			var top := step + 4.0 * k - 0.15
			var w := 1.35 * k
			var d := 1.1 * k
			_box(Vector3(d, SIDE_TALL - top, w), Vector3(cx, (SIDE_TALL + top) * 0.5, fz), _mat("t:brick/2"))
			for y in [top + 0.25, SIDE_TALL - 1.2]:
				_box(Vector3(d + 0.24, 0.3, w + 0.24), Vector3(cx, y, fz), _gold())
			if zv != 0.0:  # a gold-framed panel on the side chimneys (the banner hangs on the middle one)
				_box(Vector3(0.06, 2.6, 0.8), Vector3(cx - d * 0.5 - 0.03, top + 2.2, fz), _gold())
				_box(Vector3(0.08, 2.3, 0.56), Vector3(cx - d * 0.5 - 0.05, top + 2.2, fz), _mat("t:brick/2"))
				_box(Vector3(0.1, 0.5, 0.18), Vector3(cx - d * 0.5 - 0.06, top + 2.2, fz), _gold())
			# fire in the hearth (its mouth is 1 m in front of the middle, 0.35 m to its left)
			var flame: Material = CombatFx.glow_mat(Color("#ff6a18"), 2.2, 0.85)
			var core: Material = CombatFx.glow_mat(Color("#ffb040"), 2.6, 0.9)
			for i in 3:
				for layer in 2:
					var cone := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.0
					cm.bottom_radius = (0.26 - absi(i - 1) * 0.06) * (1.0 - layer * 0.45)
					cm.height = (0.85 - absi(i - 1) * 0.25) * (1.0 - layer * 0.35)
					cm.radial_segments = 7
					cone.mesh = cm
					cone.material_override = flame if layer == 0 else core
					cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					cone.position = Vector3(fx - 0.55 * k - layer * 0.08, step + 0.6 * k + cm.height * 0.5, fz - 0.35 * k + (i - 1) * 0.28 * k)
					add_child(cone)
			_sparks(Vector3(fx - 0.55 * k, step + 0.62 * k, fz - 0.35 * k), Vector3(0.25, 0.05, 0.42) * k)
			var fire := FlickerLight.new()
			fire.light_color = Color(1.0, 0.5, 0.18)
			fire.base_energy = 3.0
			fire.omni_range = 10.0
			fire.flicker = 0.7
			fire.position = Vector3(fx - 1.6 * k, step + 1.2 * k, fz - 0.35 * k)
			add_child(fire)
		else:
			_kit("forge", Vector3(back - 1.6, step, fz), -PI / 2.0, 1.5)
			_kit("forge_hood", Vector3(back - 1.6, step + 1.7, fz), -PI / 2.0, 1.5, false)
	# between the forges: a tool rack against the wall
	for zv in [-3.9, 3.9]:
		_tool_rack(Vector3(back - 0.15, step, z + zv), Vector3(-1, 0, 0), 2.5)
	_banner(Vector3(fx + 0.3 * k - 0.55 * k - 0.1, step + 4.0 * k + 0.2, z), -PI / 2.0, 2.6)
	# the bellows at either end, blowing toward the forges
	for zs in [-1, 1]:
		if ResourceLoader.exists(KIT % "bellows"):
			_piece("bellows", Vector3(fx - 0.2, step, z + zs * (half - 1.55)), -zs * PI / 2.0, 0.85)
		else:
			_kit("bellows", Vector3(back - 3.2, step, z + zs * (half - 1.5)), -PI / 2.0, 1.2)
	# the great anvil in the middle of the floor and a smaller one before each side forge
	var anvil_x := x0 + 14.0
	if ResourceLoader.exists(KIT % "anvil"):
		# sized to a dwarf: the great anvil's face at his belt (the model is 1.1 m tall)
		var great := _piece("anvil", Vector3(anvil_x, 0, z), -PI / 2.0, 0.8)
		great.name = "GreatAnvil"
		_hammer(Vector3(anvil_x - 0.62, 0, z + 0.4), 0.45)
		for zv in [-7.8, 7.8]:
			_piece("anvil", Vector3(lip - 3.2, 0, z + zv), -PI / 2.0, 0.65)
	else:
		_kit("anvil", Vector3(anvil_x, 0, z), PI / 2.0, 1.6)
	# down the left wall: the workbench, a grindstone, the racks and a coal chest
	var north := z - half
	if ResourceLoader.exists(KIT % "workbench"):
		_piece("workbench", Vector3(x0 + 17.6, 0, north + 0.62 * 0.88 + 0.15), 0.0, 0.88)  # top at 0.8 m
	else:
		_kit("workbench", Vector3(x0 + 17.6, 0, north + 1.4), 0.0, 1.0)
	_grindstone(Vector3(x0 + 20.0, 0, north + 1.0), 0.0)
	_tool_rack(Vector3(x0 + 10.0, 0, north), Vector3(0, 0, 1), 2.8)
	_weapon_rack(Vector3(x0 + 3.2, 1.1, north), Vector3(0, 0, 1))
	_coal(Vector3(x0 + 12.0, 0, north), Vector3(0, 0, 1), 0.85)
	# down the right wall: the weapon racks, an ore cart, the ingot store and a coal chest
	var south := z + half
	_weapon_rack(Vector3(x0 + 10.0, 1.1, south), Vector3(0, 0, -1))
	_weapon_rack(Vector3(x0 + 3.2, 1.1, south), Vector3(0, 0, -1))
	var cart := _kit("cart", Vector3(x0 + 12.0, 0, south - 2.0), PI * 0.5, 1.0)
	_ore(Vector3(x0 + 12.0, KitBuilding.model_aabb(cart).end.y * 0.75, south - 2.0), 0.6, 14)
	if ResourceLoader.exists(KIT % "ingot_store"):  # Will's ingot store: iron, copper and gold
		var store := _piece("ingot_store", Vector3(x0 + 16.5, 0, south - 0.9 * 0.95 - 0.1), PI, 0.95)
		store.name = "IngotStore"
	else:
		var table := _kit("crate", Vector3(x0 + 16.4, 0, south - 1.0), 0.0, 1.2)
		var ty := KitBuilding.model_aabb(table).end.y * 1.2
		for i in 10:  # bars of iron and gold stacked on it
			var row := i / 4
			var bar_mat: Material = _gold() if i % 3 == 1 else _mat("#7a7774")
			_box(Vector3(0.6, 0.14, 0.2), Vector3(x0 + 16.4 + ((i % 4) - 1.5) * 0.24 * (1.0 if row % 2 == 0 else 0.0), ty + 0.07 + row * 0.14, south - 1.0 + ((i % 4) - 1.5) * 0.24 * (0.0 if row % 2 == 0 else 1.0)), bar_mat)
	_coal(Vector3(x0 + 19.2, 0, south), Vector3(0, 0, -1), 0.85)
	# lanterns on chains, and a glowing slot in the floor by the door
	for u in [8.0, 20.0]:
		for zs in [-1, 1]:
			_lantern(Vector3(x0 + u, SIDE_TALL, z + zs * 6.0), 4.6)
	var fill := OmniLight3D.new()  # the forges' warmth across the floor
	fill.light_color = Color(1.0, 0.62, 0.32)
	fill.light_energy = 1.1
	fill.omni_range = 16.0
	fill.position = Vector3(x0 + 13.0, 5.0, z)
	add_child(fill)
	_box(Vector3(0.36, 0.05, 9.0), Vector3(x0 + 5.0, 0.025, z), molten)
	for e in [-1, 1]:
		_box(Vector3(0.12, 0.08, 9.2), Vector3(x0 + 5.0 + e * 0.24, 0.04, z), iron)
	for e in [-1, 1]:
		_box(Vector3(0.6, 0.08, 0.12), Vector3(x0 + 5.0, 0.04, z + e * 4.6), iron)


## The Deep Forges as Will's Emberforge Hall: the model stands with its open front to the
## doorway, a short stretch of floor before it, in a room cut to its size and roofed over its
## open top. It's solid where it's drawn (its floor, walls, benches and barrels), so you walk
## in up its front step. Fire burns in its three forges and its lanterns glow; Dorrin works
## the great anvil in the middle (fp_dorrin in the zone file stands behind it).
func _build_emberforge() -> void:
	var k := EMBERFORGE_SCALE
	var size: Vector3 = EMBERFORGE_SIZE * k
	var tall := maxf(DOOR_H + 0.6, size.y + 1.2)
	var x0 := _side_hall(1, EMBERFORGE_ENTRY + size.z, size.x + 0.4, tall, false)
	var z := WALKWAY_Z
	var front := x0 + EMBERFORGE_ENTRY
	var cx := front + EMBERFORGE_FRONT * k
	var split := ResourceLoader.exists(EMBERFORGE_SPLIT)
	var hall: Node3D = load(EMBERFORGE_SPLIT if split else EMBERFORGE).instantiate()
	hall.name = "Emberforge"
	hall.position = Vector3(cx, 0, z)
	hall.rotation.y = -PI / 2.0  # its open front toward the doorway
	hall.scale = Vector3.ONE * k
	add_child(hall)
	_paint_room(hall)  # its rock shell, floor and pillars in the hall's own stone
	for mi in hall.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = (mi as MeshInstance3D).mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	# its front step: a gentle slope up onto its floor
	var floor_y := EMBERFORGE_FLOOR * k
	_ramp(Vector3(front - 1.2, 0, z), Vector3(front + 0.2, floor_y, z), size.x - 1.0)
	# where things stand in it, from its own metres
	var at := func(local: Vector2, y: float) -> Vector3:
		return Vector3(cx - local.y * k, y, z + local.x * k)
	var anvil := Node3D.new()  # a marker where the great anvil stands, for Dorrin and the views
	anvil.name = "GreatAnvil"
	add_child(anvil)
	anvil.position = at.call(EMBERFORGE_ANVIL, floor_y)
	# fire in the three forges, sparks rising, and the warmth across the floor
	for fx in EMBERFORGE_FORGES:
		var mouth: Vector3 = at.call(Vector2(fx, -2.0), floor_y + 0.7 * k)
		_sparks(mouth, Vector3(0.15, 0.04, 0.25) * k, 0.4)
		var fire := FlickerLight.new()
		fire.light_color = Color(1.0, 0.5, 0.18)
		fire.base_energy = 1.3
		fire.omni_range = 6.0
		fire.flicker = 0.6
		fire.position = at.call(Vector2(fx, -0.2), floor_y + 1.1 * k)
		add_child(fire)
	for lx in [-2.9, 2.9]:  # its hanging lanterns
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.38)
		l.light_energy = 1.2
		l.omni_range = 6.0
		l.position = at.call(Vector2(lx, -0.3), floor_y + 3.4 * k)
		add_child(l)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.64, 0.36)
	fill.light_energy = 1.3
	fill.omni_range = 14.0
	fill.position = at.call(Vector2(0, 3.0), floor_y + 4.5 * k)
	add_child(fill)
	var door_light := OmniLight3D.new()  # the stretch before it, from the walkway
	door_light.light_color = Color(1.0, 0.72, 0.42)
	door_light.light_energy = 1.0
	door_light.omni_range = 8.0
	door_light.position = Vector3(x0 + EMBERFORGE_ENTRY * 0.5, 5.0, z)
	add_child(door_light)


## Flame licks and sparks rising from a fire: glowing specks born across a box of
## half-extents `spread` at `at`, drifting up and fading from gold to red.
func _sparks(at: Vector3, spread: Vector3, k := 1.0) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(8, int(36 * k))
	p.lifetime = 0.9
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = spread
	p.direction = Vector3.UP
	p.spread = 14.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.3
	p.gravity = Vector3(0, 0.9, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(1, 0.15))
	p.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 1.0))
	ramp.set_color(1, Color(1.0, 0.2, 0.05, 0.0))
	ramp.add_point(0.45, Color(1.0, 0.5, 0.12, 0.9))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.3) * k
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = m
	p.mesh = quad
	add_child(p)


## Will's Blacksmith Tool Rack standing with its back to a wall at `wall` (on the floor),
## facing `facing`, `wide` metres across (the model comes in 27.5 units wide, 20 tall and
## 5.9 deep). Valoria's weapon rack stands in without it.
func _tool_rack(wall: Vector3, facing: Vector3, wide: float) -> void:
	var yaw := atan2(facing.x, facing.z)
	if ResourceLoader.exists(KIT % "tool_rack"):
		var k := wide / 27.52
		var r := _piece("tool_rack", wall + facing * (2.98 * k + 0.05), yaw, k)
		r.name = "ToolRack"
	else:
		_kit("weapon_rack", wall + facing * 0.45, yaw, wide / 2.4 * 0.8)


## Will's Dwarven Weapon Rack hung on a wall: its back flat to the wall at `wall` (the
## rack's bottom edge), facing `facing`, 2.9 m wide with axes on it.
func _weapon_rack(wall: Vector3, facing: Vector3) -> void:
	var yaw := atan2(facing.x, facing.z)
	if ResourceLoader.exists(KIT % "weapon_rack"):
		var r := _piece("weapon_rack", wall + facing * 0.22, yaw, 1.0)
		r.name = "WeaponRack"
	else:
		_kit("weapon_rack", Vector3(wall.x, 0, wall.z) + facing * 0.45, yaw, 0.9)


## Will's Mining Coal Chest Set (a chest heaped with coal, a shovel and a sack) with its back
## to the wall at `wall`, facing `facing`; a crate heaped with ore without it.
func _coal(wall: Vector3, facing: Vector3, k: float) -> void:
	var yaw := atan2(facing.x, facing.z)
	if ResourceLoader.exists(KIT % "coal_chest"):
		var c := _piece("coal_chest", wall + facing * (0.64 * k + 0.1), yaw, k)
		c.name = "CoalChest"
	else:
		var at := wall + facing * 1.0
		var c := _kit("crate", at, yaw, 1.0)
		_ore(at + Vector3(0, KitBuilding.model_aabb(c).end.y, 0), 0.45, 9)


## A lantern hanging from `top` on a chain `drop` metres long: iron cap and base round a glass
## that glows, with a flickering light.
func _lantern(top: Vector3, drop: float) -> void:
	var iron := _mat("#2e2a27")
	var chain := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = drop
	cm.radial_segments = 4
	chain.mesh = cm
	chain.material_override = iron
	chain.position = top - Vector3(0, drop * 0.5, 0)
	add_child(chain)
	var c := top - Vector3(0, drop + 0.6, 0)
	if not _mats.has("lantern_glass"):
		_mats["lantern_glass"] = CombatFx.glow_mat(Color("#ff8a2a"), 1.6, 0.95)
	var parts := [[0.08, 0.44, 0.36, 0.42, iron], [0.34, 0.34, 0.74, 0.0, _mats["lantern_glass"]], [0.42, 0.4, 0.12, -0.43, iron], [0.0, 0.18, 0.2, -0.59, iron]]
	for p in parts:
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = p[0]
		cy.bottom_radius = p[1]
		cy.height = p[2]
		cy.radial_segments = 6
		if p[0] == 0.0:  # the point underneath, upside down
			cy.top_radius = p[1]
			cy.bottom_radius = 0.0
		mi.mesh = cy
		mi.material_override = p[4]
		mi.position = c + Vector3(0, p[3], 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	for i in 6:  # the iron bars round the glass
		var a := i * TAU / 6.0 + TAU / 12.0
		_box(Vector3(0.06, 0.8, 0.06), c + Vector3(cos(a) * 0.35, 0, sin(a) * 0.35), iron)
	var light := FlickerLight.new()
	light.light_color = Color(1.0, 0.68, 0.32)
	light.base_energy = 1.6
	light.omni_range = 9.0
	light.flicker = 0.4
	light.position = c
	add_child(light)


## A smith's hammer leaning against something: iron head on the ground, handle up at `lean`.
func _hammer(at: Vector3, lean: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation = Vector3(0, PI * 0.25, lean)
	root.scale = Vector3.ONE * 0.7  # a dwarf's hammer
	add_child(root)
	_box(Vector3(0.5, 0.22, 0.22), Vector3(0, 0.11, 0), _mat("#4a4644"), false, root)
	var handle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.05
	cm.height = 0.95
	handle.mesh = cm
	handle.material_override = _mat("#6b4526")
	handle.position = Vector3(0, 0.22 + 0.47, 0)
	root.add_child(handle)


## A grindstone in a wooden frame with a crank, turned yaw.
func _grindstone(at: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = at
	root.rotation.y = yaw
	root.scale = Vector3.ONE * 0.75  # a dwarf's grindstone
	add_child(root)
	var wood := _mat("#7a5230")
	for zs in [-1, 1]:
		for xs in [-1, 1]:
			_box(Vector3(0.12, 0.9, 0.12), Vector3(xs * 0.55, 0.45, zs * 0.28), wood, false, root)
		_box(Vector3(1.3, 0.1, 0.1), Vector3(0, 0.62, zs * 0.28), wood, false, root)
	var wheel := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.48
	cm.bottom_radius = 0.48
	cm.height = 0.18
	cm.radial_segments = 20
	wheel.mesh = cm
	wheel.material_override = _mat("#b9b2a6")
	wheel.rotation.x = PI / 2.0
	wheel.position = Vector3(0, 0.95, 0)
	root.add_child(wheel)
	_box(Vector3(0.06, 0.06, 0.8), Vector3(0, 0.95, 0), _mat("#3a3634"), false, root)
	_box(Vector3(0.06, 0.3, 0.06), Vector3(0, 0.82, 0.42), _mat("#3a3634"), false, root)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.3, 1.4, 0.7)
	cs.shape = shape
	cs.position.y = 0.7
	body.add_child(cs)
	root.add_child(body)


## A heap of dark ore lumps, `n` of them within `r` of `at`.
func _ore(at: Vector3, r: float, n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	var mats := [_mat("#3b3836"), _mat("#55504b"), _mat("#2c2a29")]
	for i in n:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var sz := rng.randf_range(0.14, 0.26)
		var lump := _box(Vector3(sz, sz * 0.8, sz * 1.1), at + Vector3(cos(a) * d, sz * 0.4 + (r - d) * 0.35, sin(a) * d), mats[i % 3])
		lump.rotation = Vector3(rng.randf() * PI, rng.randf() * PI, rng.randf() * PI)


## West of the side walkway: Hilda's shop, a small room right off the walkway where you
## walk in, buy and go (a stone counter across it, Hilda Stonepurse behind it and her stall
## against the wall behind her), and through a door on its right the Stone Flagon, the
## tavern: a bar along its back wall kept by Orrin Deepcask, kegs, long tables and a fire.
## (fp_hilda and fp_orrin in the zone file.) Distances are u: metres west from the doorway
## (x = -(HALL + 2 + u)), and z.
func _build_market() -> void:
	if ResourceLoader.exists(HEARTHSTONE) and ResourceLoader.exists(ARMORY):
		_build_market_rooms()
		return
	var z := WALKWAY_Z
	var brick := _mat("t:brick/3")
	var rock := _mat("t:cavern_rock/10")
	var floor_ := _mat("t:ashlar/4")
	var ceiling := _mat("t:ceiling/10")
	var s0 := z - SHOP * 0.5  # the shop's north side (the tavern wall) ...
	var s1 := z + SHOP * 0.5  # ... and south side
	var t0 := s0 - 1.0 - TAVERN_WIDE  # the tavern's far (north) side
	var t1 := s0 - 1.0
	var door := [1.5, 4.5]  # the tavern door in the shop's north wall, u from and to
	# the shop: floor, ceiling, walls, the doorway's top filled where its ceiling is lower
	_wbox(0.0, SHOP, s0, s1, -2.0, 0.0, floor_, true)
	_wbox(-0.5, SHOP + 1.0, s0, s1 + 1.0, SHOP_TALL, SHOP_TALL + 2.0, ceiling, false)
	_wbox(SHOP, SHOP + 1.0, s0 - 1.0, s1 + 1.0, 0.0, SHOP_TALL, brick, true)
	_wbox(0.0, SHOP + 1.0, s1, s1 + 1.0, 0.0, SHOP_TALL, brick, true)
	for zs in [-1, 1]:  # the wall face either side of the doorway
		var a: float = z + zs * DOOR_W * 0.5
		var b: float = s1 if zs > 0 else s0
		_wbox(0.0, 0.4, minf(a, b), maxf(a, b), 0.0, SHOP_TALL, brick, true)
	_wbox(0.0, 0.4, z - DOOR_W * 0.5, z + DOOR_W * 0.5, SHOP_TALL, DOOR_H + 0.4, brick, false)
	# the wall between the shop and the tavern, with the door through it
	_wbox(0.0, door[0], s0 - 1.0, s0, 0.0, TAVERN_TALL, brick, true)
	_wbox(door[1], TAVERN_DEEP + 1.0, s0 - 1.0, s0, 0.0, TAVERN_TALL, brick, true)
	_wbox(door[0], door[1], s0 - 1.0, s0, 4.4, TAVERN_TALL, brick, false)
	_wbox(door[0], door[1], s0 - 1.0, s0, -2.0, 0.0, floor_, true)
	_stepped_frame(Vector3(-(HALL + 2.0 + (door[0] + door[1]) * 0.5), 0, s0 + 0.25), door[1] - door[0], 4.4, 0.0)
	_label("The Stone Flagon", Vector3(-(HALL + 2.0 + (door[0] + door[1]) * 0.5), 5.2, s0 + 0.3), 0.0, 40)
	# the counter across the shop, Hilda's place behind it, her stall against the back wall
	var cu := SHOP * 0.5  # the counter's middle, u: solid stone, a dwarf's belt high
	_wbox(cu - 0.45, cu + 0.45, z - 3.0, z + 3.0, 0.0, 0.8, _mat("t:ashlar/1"), true)
	_wbox(cu - 0.55, cu + 0.55, z - 3.12, z + 3.12, 0.8, 0.92, _mat("t:ashlar/2"), true)
	_wbox(cu - 0.57, cu - 0.53, z - 3.13, z + 3.13, 0.84, 0.9, _gold(), false)
	_wbox(cu - 0.5, cu - 0.44, z - 3.0, z + 3.0, 0.0, 0.1, _mat("t:ashlar/2"), false)
	for zz in [-3.0, 3.0]:  # gold-capped ends and a gold plate in the middle of its front
		_wbox(cu - 0.5, cu + 0.5, z + zz - 0.09, z + zz + 0.09, 0.0, 0.8, _gold(), false)
	_wbox(cu - 0.5, cu - 0.44, z - 0.4, z + 0.4, 0.22, 0.62, _gold(), false)
	_kit("market_stall", Vector3(-(HALL + 2.0 + SHOP - 1.1), 0, z), PI / 2.0, 0.85)
	_label("Stonepurse Goods", Vector3(-(HALL + 2.0 + SHOP - 0.05), 3.4, z), PI / 2.0, 44)
	for zs in [-1, 1]:
		_sconce(Vector3(-(HALL + 2.0 + 6.2), 2.6, z + zs * SHOP * 0.5), Vector3(0, 0, -zs), 1.4)
		_sconce(Vector3(-HALL, 4.0, z + zs * (DOOR_W * 0.5 + 2.2)), Vector3(1, 0, 0), 1.8)
	_lamp(Vector3(-(HALL + 2.0 + SHOP * 0.5), SHOP_TALL - 1.2, z), 1.4, 10.0)
	# the Stone Flagon
	_wbox(0.0, TAVERN_DEEP, t0, t1, -2.0, 0.0, floor_, true)
	_wbox(-0.5, TAVERN_DEEP + 1.0, t0 - 1.0, t1 + 1.0, TAVERN_TALL, TAVERN_TALL + 2.0, ceiling, false)
	_wbox(TAVERN_DEEP, TAVERN_DEEP + 1.0, t0 - 1.0, t1 + 1.0, 0.0, TAVERN_TALL, rock, true)
	_wbox(0.0, TAVERN_DEEP + 1.0, t0 - 1.0, t0, 0.0, TAVERN_TALL, rock, true)
	var tz := (t0 + t1) * 0.5
	var bar_u := TAVERN_DEEP - 4.0
	_kit("bar_counter", Vector3(-(HALL + 2.0 + bar_u), 0, tz - 1.0), PI / 2.0, 0.78)  # at a dwarf's height
	_kit("bar_shelf", Vector3(-(HALL + 2.0 + TAVERN_DEEP - 0.6), 0, tz - 1.0), PI / 2.0, 0.9)
	_kit("keg_rack", Vector3(-(HALL + 2.0 + TAVERN_DEEP - 1.0), 0, tz + 4.5), PI / 2.0, 1.0)
	_label("The Stone Flagon", Vector3(-(HALL + 2.0 + TAVERN_DEEP - 0.2), 4.6, tz - 1.0), PI / 2.0, 56)
	for zv in [-3.8, 3.2]:
		_kit("long_table", Vector3(-(HALL + 2.0 + 7.5), 0, tz + zv), 0.0, 1.2)
		_kit("food_platter", Vector3(-(HALL + 2.0 + 7.5), 0.96, tz + zv), 0.0, 1.0, false)
		for zs in [-1, 1]:
			_kit("tavern_bench", Vector3(-(HALL + 2.0 + 7.5), 0, tz + zv + zs * 1.0), 0.0, 1.2)
		_kit("chandelier", Vector3(-(HALL + 2.0 + 7.5), TAVERN_TALL - 3.6, tz + zv), 0.0, 1.2, false)
	_kit("fireplace", Vector3(-(HALL + 2.0 + 11.0), 0, t0 + 0.6), 0.0, 1.3)
	for p in [[10.2, 2.4], [11.8, 2.4]]:
		_kit("tavern_chair", Vector3(-(HALL + 2.0 + p[0]), 0, t0 + p[1]), PI, 1.0)
	for u in [4.0, 15.0]:
		_sconce(Vector3(-(HALL + 2.0 + u), 3.2, t0), Vector3(0, 0, 1), 1.5)
	_sconce(Vector3(-(HALL + 2.0 + 12.0), 3.2, t1), Vector3(0, 0, -1), 1.5)
	_lamp(Vector3(-(HALL + 2.0 + 11.0), 1.2, t0 + 1.6), 1.8, 9.0)
	_lamp(Vector3(-(HALL + 2.0 + TAVERN_DEEP - 3.0), 3.0, tz - 1.0), 1.8, 9.0)
	_lamp(Vector3(-(HALL + 2.0 + 8.0), TAVERN_TALL - 2.0, tz), 1.4, 16.0)


## A box in the west rooms' measures: u (metres west from the doorway) from u0 to u1, z
## from z0 to z1, y from y0 to y1.
## The west side as Will's rooms: the doorway into a stone lane, the Hearthstone Hall's open
## front on its north side (the Stone Flagon: Orrin Deepcask at the end of its bar by the
## fire) and the Golden Hammer Armory's on its south side, turned to face it (Hilda
## Stonepurse behind his Strongbox counter across its middle), all in a room of the hall's
## rock cut round them. Both are solid where they're drawn, with a gentle step up onto their
## floors; the fire burns and the lanterns glow. (fp_hilda and fp_orrin in the zone file.)
func _build_market_rooms() -> void:
	var z := WALKWAY_Z
	var kt := HEARTHSTONE_SCALE
	var ks := ARMORY_SCALE
	var half := LANE_WIDE * 0.5
	var tw: float = HEARTHSTONE_SIZE[0] * kt
	var sw: float = ARMORY_SIZE[0] * ks
	var u_mid := LANE_INSET + maxf(tw, sw)  # the rooms' middles, metres in from the doorway
	var north: float = half + (HEARTHSTONE_SIZE[1] + HEARTHSTONE_SIZE[2]) * kt + 0.5
	var south: float = half + (ARMORY_SIZE[1] + ARMORY_SIZE[2]) * ks + 0.5
	var deep := u_mid + maxf(tw, sw) + LANE_INSET
	var x0 := _side_hall(-1, deep, 2.0 * maxf(north, south), DOOR_H + 0.6, false)
	var cx := -(x0 + u_mid)
	for zs in [-1, 1]:  # sconces on the lane's far wall
		_sconce(Vector3(-(x0 + deep), 3.2, z + zs * 1.3), Vector3(1, 0, 0), 1.5)
	# the Stone Flagon, its open front on the lane's north side
	var tz: float = z - half - HEARTHSTONE_SIZE[1] * kt
	var tfloor: float = HEARTHSTONE_SIZE[3] * kt
	_room_model(HEARTHSTONE, "Hearthstone", Vector3(cx, 0, tz), 0.0, kt)
	_ramp(Vector3(cx, 0, z - half + 0.9), Vector3(cx, tfloor, z - half - 0.3), tw * 2.0 - 2.5)
	var tav := func(local: Vector3) -> Vector3:
		return Vector3(cx + local.x * kt, local.y, tz + local.z * kt)
	var fire: Vector3 = tav.call(Vector3(HEARTHSTONE_FIRE.x, tfloor + HEARTHSTONE_FIRE.y * kt, HEARTHSTONE_FIRE.z))
	var flame := FlickerLight.new()
	flame.light_color = Color(1.0, 0.52, 0.2)
	flame.base_energy = 2.2
	flame.omni_range = 9.0
	flame.flicker = 0.7
	flame.position = fire + Vector3(0, 0.1, 1.0 * kt)
	add_child(flame)
	_sparks(fire - Vector3(0, 0.3, 0), Vector3(0.35, 0.05, 0.15), 0.4)
	for tx in HEARTHSTONE_TABLES:  # the lanterns on the tables
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.light_energy = 0.7
		l.omni_range = 4.5
		l.position = tav.call(Vector3(tx, tfloor + 1.7 * kt, 1.6))
		add_child(l)
	for lx in [-3.0, 3.0]:  # and the two hanging from the beams
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 1.0
		l.omni_range = 7.0
		l.position = tav.call(Vector3(lx, tfloor + 4.4 * kt, -3.4))
		add_child(l)
	_lamp(tav.call(Vector3(0, 4.6, 1.0)), 1.1, 13.0)
	_label("The Stone Flagon", Vector3(cx, 5.4, z - half - 0.4), 0.0, 52)
	# Hilda's shop opposite, turned to face the lane
	var sz: float = z + half + ARMORY_SIZE[1] * ks
	var sfloor: float = ARMORY_SIZE[3] * ks
	_room_model(ARMORY, "Armory", Vector3(cx, 0, sz), PI, ks)
	_ramp(Vector3(cx, 0, z + half - 0.9), Vector3(cx, sfloor, z + half + 1.3), sw * 2.0 - 3.0)
	var shop := func(local: Vector3) -> Vector3:
		return Vector3(cx - local.x * ks, local.y, sz - local.z * ks)
	if ResourceLoader.exists(STRONGBOX):
		var counter := _place(load(STRONGBOX), shop.call(Vector3(ARMORY_COUNTER.x, sfloor, ARMORY_COUNTER.y)), PI, STRONGBOX_SCALE, true, false)
		counter.name = "Strongbox"
	for lx in [-1.9, 1.9]:  # its hanging lanterns
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 0.9
		l.omni_range = 6.0
		l.position = shop.call(Vector3(lx, sfloor + 4.3 * ks, -2.6))
		add_child(l)
	_lamp(shop.call(Vector3(0, 4.2, 0.5)), 1.1, 11.0)
	_label("Stonepurse Goods", Vector3(cx, 5.4, z + half + 0.4), PI, 44)
	_lamp(Vector3(cx, 6.0, z), 0.9, 12.0)  # the lane


## One of Will's whole-room models, solid where it's drawn, in the hall's own stone.
func _room_model(path: String, name_: String, pos: Vector3, yaw: float, k: float) -> Node3D:
	var room: Node3D = load(path).instantiate()
	room.name = name_
	room.position = pos
	room.rotation.y = yaw
	room.scale = Vector3.ONE * k
	add_child(room)
	_paint_room(room)
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = (mi as MeshInstance3D).mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	return room


## Paints a whole-room model's own floor, walls and rock (the parts tools/split_room_materials.py
## splits off) with the hall's ashlar, brick and cavern rock, laid on in the world like the
## hall's own, so its floor runs on from the hall's and its walls match the hall's. Its wood,
## gold, banners and props keep their own paint.
func _paint_room(room: Node3D) -> void:
	var paint := {"RoomFloor": "t:ashlar/4", "RoomWall": "t:brick/3", "RoomRock": "t:cavern_rock/10", "EmberforgeRock": "t:cavern_rock/10"}
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var sm := mesh.surface_get_material(i)
			if sm and paint.has(sm.resource_name):
				(mi as MeshInstance3D).set_surface_override_material(i, _mat(paint[sm.resource_name]))


func _wbox(u0: float, u1: float, z0: float, z1: float, y0: float, y1: float, mat: Material, collide: bool) -> MeshInstance3D:
	return _box(Vector3(u1 - u0, y1 - y0, z1 - z0), Vector3(-(HALL + 2.0 + (u0 + u1) * 0.5), (y0 + y1) * 0.5, (z0 + z1) * 0.5), mat, collide)


## A warm light.
func _lamp(at: Vector3, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.64, 0.34)
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	add_child(l)


## A gold sign in the hall's lettering, facing yaw.
func _label(text: String, at: Vector3, yaw: float, size: int) -> void:
	var sign_ := Label3D.new()
	sign_.text = text
	sign_.font = UIKit.display(700)
	sign_.font_size = size
	sign_.pixel_size = 0.01
	sign_.modulate = UIKit.GOLD_LIGHT
	sign_.outline_size = 8
	sign_.position = at
	sign_.rotation.y = yaw
	add_child(sign_)


## A piece of Valoria's interior set (forge, anvil, stall, bar...) at pos, turned yaw, scaled.
func _kit(asset: String, pos: Vector3, yaw: float, k: float, collide := true) -> Node3D:
	return _place(KitBuilding.scene(asset), pos, yaw, k, collide, true)


## One of Will's Thalindor pieces (KIT % name), placed like _kit.
func _piece(name_: String, pos: Vector3, yaw: float, k: float, collide := true) -> Node3D:
	return _place(load(KIT % name_), pos, yaw, k, collide, false)


func _place(scene: PackedScene, pos: Vector3, yaw: float, k: float, collide: bool, valoria: bool) -> Node3D:
	var inst: Node3D = scene.instantiate()
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * k
	add_child(inst)
	if valoria:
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
	if ResourceLoader.exists(KIT % "long_wall"):
		# Will's Dwarven Long Wall (2.82 m long, 0.6 m tall, 0.8 m deep in the model) laid end
		# to end along the line, each a touch longer or shorter so they fill it exactly
		var scene: PackedScene = load(KIT % "long_wall")
		var n := maxi(1, roundi(length / (2.82 * PARAPET_SCALE)))
		var each := length / n
		var d := (b - a) / length
		for i in n:
			var w: Node3D = scene.instantiate()
			w.name = "LowWall"
			w.rotation.y = atan2(-d.z, d.x)  # its length runs along the model's x
			w.scale = Vector3(each / 2.82, PARAPET_SCALE, PARAPET_SCALE)
			w.position = a + d * each * (i + 0.5)
			add_child(w, true)
		var block := _box(Vector3(0.7, 1.3, length), Vector3(mid.x, 0.65, mid.z), _gold(), true)
		block.rotation.y = yaw
		block.visible = false
		return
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
		g.scale = Vector3.ONE * GUARD_HEIGHT / maxf(0.1, size)
		var anim := g.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim:  # standing guard, out of step with the other one
			var idles := Npc.idle_clips(anim, path)
			if not idles.is_empty():
				anim.get_animation(idles[0]).loop_mode = Animation.LOOP_LINEAR
				anim.play(idles[0])
				anim.seek(randf() * anim.current_animation_length, true)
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
	label.position.y = player.tag_height()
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
		"forges": [Vector3(HALL + 16.0, 1.0, WALKWAY_Z), PI * 0.5 + PI, -0.2, 11.5],
		"emberforge": [Vector3(HALL + 5.4, 1.0, WALKWAY_Z + 1.4), PI * 1.5, -0.08, 4.6],    # Will's Emberforge Hall from the doorway
		"emberforge_anvil": [Vector3(HALL + 7.4, 1.0, WALKWAY_Z + 1.4), PI * 1.62, -0.04, 2.8],  # Dorrin at the anvil up close
		"emberforge_side": [Vector3(HALL + 8.6, 1.0, WALKWAY_Z + 2.6), PI * 1.25, -0.08, 4.5],
		"forges_tools": [Vector3(HALL + 9.0, 1.2, WALKWAY_Z - 9.5), 0.0, -0.12, 5.0],
		"forges_back": [Vector3(HALL + 2.0 + SIDE_DEEP - 7.0, 1.4, WALKWAY_Z - 3.9), PI * 1.5, -0.08, 4.0],
		"forges_stores": [Vector3(HALL + 20.0, 1.2, WALKWAY_Z + 8.5), PI, -0.12, 4.5],
		"tavern": [Vector3(-(HALL + 2.0 + 13.0), 1.0, WALKWAY_Z - SHOP * 0.5 - 1.0 - TAVERN_WIDE * 0.5 - 1.0), PI * 0.5, -0.05, 4.5],
		"lane": [Vector3(-(HALL + 3.5), 1.0, WALKWAY_Z), PI * 0.5, -0.06, 4.0],               # the lane between Will's tavern and shop
		"flagon": [Vector3(-(HALL + 9.1), 1.0, WALKWAY_Z - 1.0), 0.0, -0.1, 5.5],             # into the Hearthstone Hall
		"flagon_bar": [Vector3(-(HALL + 8.2), 1.0, WALKWAY_Z - 8.0), -0.45, -0.05, 2.8],     # Orrin at the bar
		"stonepurse": [Vector3(-(HALL + 9.1), 1.0, WALKWAY_Z + 0.6), PI, -0.05, 3.6],        # Hilda at her counter
		"smith": [Vector3(HALL + 2.0 + 14.0 - 2.0, 1.0, WALKWAY_Z - 1.0), PI * 1.5, -0.1, 4.0],
		"anvil": [Vector3(HALL + 2.0 + 14.0 - 1.2, 0.7, WALKWAY_Z), PI * 1.5, -0.05, 2.6],
		"king": [Vector3(0, 5.0, -104.6), 0.0, 0.06, 3.4],
		"guards": [Vector3(0, 0.0, -90.0), 0.0, 0.1, 6.0],
		"hilda": [Vector3(-(HALL + 2.0 + 3.0), 0.9, WALKWAY_Z), PI * 0.5, -0.05, 3.2],
		"forges_left": [Vector3(HALL + 19.0, 1.0, WALKWAY_Z - 4.0), 0.0, -0.2, 7.0],
		"forges_right": [Vector3(HALL + 19.0, 1.0, WALKWAY_Z + 4.0), PI, -0.2, 7.0],
		"market": [Vector3(-(HALL + 3.0), 1.0, WALKWAY_Z), PI * 0.5, -0.1, 6.0],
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
