extends Node3D
## The great hall of Thalindor, carved inside the mountain behind the Gates of Thalindor at
## the end of Frostpeak Pass, laid out after Will's map of the dwarves' mountain city hall
## (assets/concept/thalindor_city_hall_map_v01.png): one great cave. The gate tunnel comes in
## at the bottom under Will's Golden Mountain Gate arch onto a wide plaza; a blue carpet runs
## up its middle past a great inlaid medallion of the crossed hammers, between braziers burning
## on stone pillars hung with banners, with a market stall either side. Across the far side,
## all facing down the plaza: the Deep Forges on the left (Will's Emberforge Hall, Dorrin
## Emberhand at its anvil), King Durin Stoneheart's throne in an alcove in the middle, up the
## stairs between two guardian statues, and the Stone Flagon on the right (his Hearthstone Hall,
## Orrin Deepcask at the bar). Stonepurse Goods opens in the west wall at the near end (his
## Golden Hammer Armory, Hilda Stonepurse behind his Strongbox counter); the east wall's near
## end is rock, kept for an alchemist. The rooms wear the hall's own stone: their
## floors and walls are painted in its ashlar and brick and the forge's rock in its cavern rock.
## Walk back into the doors to go outside.
##
## The game's own gameplay layer runs here for the shopkeepers: the people of the zone file
## marked "in": "thalindor_hall" stand here (and only here); there are no monsters. Saving in
## here keeps you just outside the gate, so you log back in at the mountain's door.
##
## Test hooks, after "--": --view=entrance|plaza|hall|gate|throne|dais|king|guards|emberforge|
## emberforge_anvil|emberforge_side|flagon|flagon_bar|stonepurse|stalls|map, --overhead (the plan
## from straight above), --hideplayer, --nohud, --nogameplay, --shot=<png>

const PASS := "res://scenes/zones/frostpeak_pass.tscn"
## Where you come out: in front of the gate, facing back down the pass.
const OUTSIDE := {"pos": Vector3(0, 0, -112.0), "yaw": PI}
const KIT := "res://assets/world/thalindor/thalindor_%s_v01.glb"
const THAL_TEX := "res://assets/textures/thalindor/%s_%s.jpg"

const PLAZA := 22.0      # from the middle to the plaza's side walls
const FRONT := 20.0      # the entrance wall (the tunnel runs from here to the doors)
const DOORS := 44.0
const PLATFORM := -6.0   # the plaza's far side: the forge, the throne and the tavern open on it
const BACK := -22.5      # the back wall of the throne's alcove
const THRONE_HALF := 9.0  # half the throne alcove's width
const TOP := 22.0        # the cave's roof
const MIDDLE := 7.0      # the medallion in the middle of the plaza
## The rooms: the forge and the tavern either side of the throne, facing down the plaza, and
## the shop in the west wall at the plaza's near end, facing across it (Will's map; the east
## wall's near end is still rock).
const FORGE_AT := Vector3(-15.7, 0, PLATFORM)
const FLAGON_AT := Vector3(15.55, 0, PLATFORM)
const SHOP_AT := Vector3(-PLAZA, 0, 12.0)
## Will's open gate arch (Golden Mountain Gate) over the tunnel's mouth; without it, a stepped
## gold frame round the mouth.
const ARCH_SCALE := 1.1
const ARCH_PROUD := 1.6  # how far the gate arch's face stands out of the entrance wall
## Will's throne pieces, scaled: the staircase (its top step 2.3 m up), the dais on the
## landing (8.5 m across) and the throne on the dais (4.9 m tall).
const STAIR_SCALE := 1.0
const DAIS_SCALE := 1.0
const THRONE_SCALE := 1.4
## The crest on the back wall: its bottom CREST_LOW up, CREST_TALL metres tall.
const CREST_LOW := 8.5
const CREST_TALL := 10.0
## The guardian statues either side of the throne, this tall.
const STATUE_TALL := 8.0
## Will's Emberforge Hall (the whole Deep Forges in one model: three forges, the anvil, racks,
## benches and stores in a rock-walled hall open at the front), sized so the anvil's face is
## at a dwarf's chest. Its rock shell, floor and side pillars are split off as parts of their
## own (tools/split_room_materials.py) so they can wear the hall's own stone.
const EMBERFORGE := "res://assets/world/thalindor/thalindor_emberforge_split_v01.glb"
const EMBERFORGE_SCALE := 0.8
## The model's own measurements: its width, height and depth, its front's distance ahead of
## its middle, its floor's height, and the great anvil and the spot behind it, in its own
## metres (x across, z toward the open front).
const EMBERFORGE_SIZE := Vector3(15.65, 8.0, 12.52)
const EMBERFORGE_FRONT := 6.22
const EMBERFORGE_FLOOR := 0.38
const EMBERFORGE_ANVIL := Vector2(-0.3, 1.0)
const EMBERFORGE_FORGES := [-2.9, 0.0, 2.9]
## Will's Hearthstone Hall (the Stone Flagon), Golden Hammer Armory (Hilda's shop) and his
## Artisan's Strongbox (her counter), each scaled so its tables stand at a dwarf's height.
const HEARTHSTONE := "res://assets/world/thalindor/thalindor_hearthstone_v01.glb"
const ARMORY := "res://assets/world/thalindor/thalindor_armory_v01.glb"
const STRONGBOX := "res://assets/world/thalindor/thalindor_strongbox_v01.glb"
const HEARTHSTONE_SCALE := 0.85
const ARMORY_SCALE := 0.8
const STRONGBOX_SCALE := 0.85
## Their own measurements, in their own metres (x across, z toward the open front): half
## their width, their front and back from the middle, their floor's height, and their height.
const HEARTHSTONE_SIZE := [7.16, 6.19, 6.16, 0.3, 7.0]
const ARMORY_SIZE := [6.29, 5.41, 5.38, 0.7, 7.0]
## Where things are in them, in their own metres: Orrin at the open end of the bar beside
## the fire, the fire, the three tables; Hilda's counter across the middle and her place.
const HEARTHSTONE_ORRIN := Vector2(-0.6, -3.7)
const HEARTHSTONE_FIRE := Vector3(0.0, 0.9, -5.0)
const HEARTHSTONE_TABLES := [-3.6, 0.0, 3.9]
const ARMORY_COUNTER := Vector2(0.0, -0.4)
const ARMORY_HILDA := Vector2(0.0, -1.6)
## Will's Dwarven Long Wall along the throne platform's front: 1 m tall at this scale.
const PARAPET_SCALE := 1.65
## How tall King Durin and his guards stand (Will's models, the crown and helms included).
const KING_HEIGHT := 1.5
const GUARD_HEIGHT := 1.45

var player: Player
var hud: WorldHud
var interactor: Interactor
var gameplay: Gameplay
var terrain = null  # no ground here: the gameplay layer stands people at their own heights
var place_tag := "thalindor_hall"
var throne_floor := 3.0  # the height the king stands at
var king_spot := Vector3(0, 3.0, BACK + 5.0)
var king: ThroneKing
var spawn := Vector3(0, 0, 37)
var _mats := {}
## The rooms' openings in the plaza's walls, for the walls round them: [front middle,
## facing, width, tall].
var _pockets := []


func _ready() -> void:
	_build_environment()
	_build_tunnel()
	_build_rooms()
	_build_hall()
	_build_throne()
	_build_plaza()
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
		g.position = Vector3(side * 3.4, 0, PLATFORM + 1.2)
		add_child(g)
	interactor = Interactor.new(player, hud)
	add_child(interactor)
	if _arg("nogameplay") == "":
		gameplay = Gameplay.new()
		add_child(gameplay)
		gameplay.attach(self)
	KitBuilding.trigger(self, Vector3(0, 2.5, DOORS - 1.2), Vector3(9, 5, 1.6), _on_exit)
	KitBuilding.trigger(self, Vector3(0, -12.0, (DOORS + BACK) * 0.5), Vector3(PLAZA * 4.0, 4, DOORS - BACK + 20), _on_fall)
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
	var z := FRONT + 10.0  # past the gate arch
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


## The cave: the plaza's floor and walls with the rooms' openings, the throne's alcove at its
## far end, the roof, the entrance wall with the tunnel's mouth under the gate arch, and the
## crest above the throne.
func _build_hall() -> void:
	var rock := _mat("t:cavern_rock/10")
	_box(Vector3(PLAZA * 2.0, 2.0, FRONT - PLATFORM), Vector3(0, -1.0, (FRONT + PLATFORM) * 0.5), _mat("t:ashlar/4"), true)
	_box(Vector3(PLAZA * 2.0 + 24.0, 2.0, DOORS - BACK + 4.0), Vector3(0, TOP + 1.0, (DOORS + BACK) * 0.5), _mat("t:ceiling/10"))
	# the plaza's walls: west and east from the entrance to the far side, and the far side
	# either side of the throne's alcove, each with its rooms' openings
	for side in [-1, 1]:
		_wall_run(Vector3(side * PLAZA, 0, FRONT), Vector3(side * PLAZA, 0, PLATFORM), Vector3(-side, 0, 0))
		_wall_run(Vector3(side * PLAZA, 0, PLATFORM), Vector3(side * THRONE_HALF, 0, PLATFORM), Vector3(0, 0, 1))
		# the alcove's sides, back to the back wall
		_box(Vector3(2.0, TOP, PLATFORM - BACK), Vector3(side * (THRONE_HALF + 1.0), TOP * 0.5, (PLATFORM + BACK) * 0.5), rock, true)
		# a great stone pillar either side of the alcove's mouth
		_box(Vector3(2.2, TOP, 2.2), Vector3(side * (THRONE_HALF - 0.5), TOP * 0.5, PLATFORM - 0.6), _mat("t:brick/3"), true)
		for y in [0.4, 7.5, 14.0]:
			_box(Vector3(2.34, 0.4, 2.34), Vector3(side * (THRONE_HALF - 0.5), y, PLATFORM - 0.6), _gold())
	# the entrance wall, with the tunnel's mouth
	for side in [-1, 1]:
		var w := PLAZA - 5.0
		_box(Vector3(w, TOP, 2.0), Vector3(side * (5.0 + w * 0.5), TOP * 0.5, FRONT + 1.0), rock, true)
		_sconce(Vector3(side * 18.5, 3.0, FRONT), Vector3(0, 0, -1), 1.8)
	_box(Vector3(10.0, TOP - 14.0, 2.0), Vector3(0, (TOP + 14.0) * 0.5, FRONT + 1.0), rock)
	if ResourceLoader.exists(KIT % "arch"):
		_build_arch()
	else:
		_stepped_frame(Vector3(0, 0, FRONT - 0.2), 10.0, 14.0, 0.0)
	# the back wall, and the mountain crest of Thalindor above the throne
	_box(Vector3(THRONE_HALF * 2.0 + 2.0, TOP, 2.0), Vector3(0, TOP * 0.5, BACK - 1.0), rock, true)
	if ResourceLoader.exists(KIT % "crest"):
		# Will's Dwarven Crest Emblem, its back flat to the wall above the throne (the model
		# is 5.5 m tall and 0.42 m deep behind its middle)
		var k := CREST_TALL / 5.5
		var crest := _fit(KIT % "crest", Vector3(0, CREST_LOW, BACK + 0.42 * k), CREST_TALL, 0.0)
		crest.name = "Crest"
		var crest_light := OmniLight3D.new()
		crest_light.light_color = Color(1.0, 0.84, 0.58)
		crest_light.light_energy = 1.4
		crest_light.omni_range = CREST_TALL * 1.3
		crest_light.position = Vector3(0, CREST_LOW + CREST_TALL * 0.55, BACK + 6.0)
		add_child(crest_light)


## A wall of the cave's rock from a to b along the floor, its face toward inward, the whole
## cave's height: solid where no room opens in it (with sconces and banners every few metres),
## and over a room's opening a heavy gold-edged lintel at the room's roof with the rock above.
func _wall_run(a: Vector3, b: Vector3, inward: Vector3) -> void:
	var rock := _mat("t:cavern_rock/10")
	var dir := (b - a).normalized()
	var length := a.distance_to(b)
	var cuts := []
	for p in _pockets:  # the openings on this wall: [from, to, tall] along it
		var f: Vector3 = p[0]
		if (p[1] as Vector3).dot(inward) > 0.9 and absf((f - a).dot(inward)) < 0.1:
			var t := (f - a).dot(dir)
			if t > 0.0 and t < length:  # in this stretch of the wall, not another along the line
				cuts.append([maxf(t - p[2] * 0.5, 0.0), minf(t + p[2] * 0.5, length), p[3]])
	cuts.sort_custom(func(x, y) -> bool: return x[0] < y[0])
	var yaw := atan2(dir.x, dir.z)
	var t := 0.0
	for c in cuts + [[length, length, 0.0]]:
		var t0: float = maxf(c[0], t)
		if t0 - t > 0.05:  # solid from t to the opening
			var mid := a + dir * (t + t0) * 0.5 - inward
			var seg := _box(Vector3(2.0, TOP, t0 - t), mid + Vector3(0, TOP * 0.5, 0), rock, true)
			seg.rotation.y = yaw
			if t0 - t > 3.0:
				var n := maxi(1, int((t0 - t) / 6.0))
				for i in n:
					var at := a + dir * (t + (t0 - t) * (i + 0.5) / n)
					_sconce(at + Vector3(0, 3.2, 0), inward, 1.7)
					if t0 - t > 8.0 and i % 2 == 0:
						_banner(at + inward * 0.3 + Vector3(0, 4.2, 0), atan2(inward.x, inward.z), 1.1)
		var t1: float = c[1]
		if t1 > t0 and c[2] > 0.0:  # the rock over the opening, on a gold-edged stone lintel
			var mid := a + dir * (t0 + t1) * 0.5
			var tall: float = c[2]
			var over := _box(Vector3(2.0, TOP - tall, t1 - t0), mid - inward + Vector3(0, (TOP + tall) * 0.5, 0), rock)
			over.rotation.y = yaw
			var lintel := _box(Vector3(1.4, 0.9, t1 - t0 + 1.2), mid - inward * 0.3 + Vector3(0, tall + 0.45, 0), _mat("t:brick/3"))
			lintel.rotation.y = yaw
			var edge := _box(Vector3(0.12, 0.14, t1 - t0 + 1.2), mid + inward * 0.42 + Vector3(0, tall + 0.07, 0), _gold())
			edge.rotation.y = yaw
		t = maxf(t, t1)


## The gate arch standing over the tunnel's mouth, facing into the hall.
func _build_arch() -> void:
	var probe: Node3D = load(KIT % "arch").instantiate()
	var box: AABB = KitBuilding.model_aabb(probe)
	probe.free()
	var depth := box.size.z * ARCH_SCALE
	# set into the entrance wall, its face standing out of it into the plaza and its legs
	# lining the tunnel's mouth behind
	var m := _fit(KIT % "arch", Vector3(0, 0, FRONT + depth * 0.5 - ARCH_PROUD), box.size.y * ARCH_SCALE, PI)
	m.name = "Arch"
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = (mi as MeshInstance3D).mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)


## A pocket cut back into the rock for one of Will's rooms, open to the plaza: its floor,
## roof, back and ends in the hall's rock. front is the middle of its opening on the floor,
## facing points from it into the plaza, width is the opening's, deep how far back it goes.
func _pocket(front: Vector3, facing: Vector3, width: float, deep: float, tall: float) -> void:
	var rock := _mat("t:cavern_rock/10")
	var across := Vector3(facing.z, 0, -facing.x)
	var yaw := atan2(facing.x, facing.z)
	var mid := front - facing * deep * 0.5
	var parts := [
		[Vector3(width, 2.0, deep), mid + Vector3(0, -1.0, 0), _mat("t:ashlar/4"), true],
		[Vector3(width + 2.0, 2.0, deep + 2.0), mid + Vector3(0, tall + 1.0, 0), rock, false],
		[Vector3(width + 2.0, tall, 2.0), front - facing * (deep + 1.0) + Vector3(0, tall * 0.5, 0), rock, true],
		[Vector3(2.0, tall, deep), mid + across * (width * 0.5 + 1.0) + Vector3(0, tall * 0.5, 0), rock, true],
		[Vector3(2.0, tall, deep), mid - across * (width * 0.5 + 1.0) + Vector3(0, tall * 0.5, 0), rock, true],
	]
	for p in parts:
		var b := _box(p[0], p[1], p[2], p[3])
		b.rotation.y = yaw
	_pockets.append([front, facing, width, tall])


## Where a room model of k's scale, its open front on the plaza at front (the middle of the
## opening) and turned to face along facing, puts its own (x, y, z) metres in the hall; front_k
## is how far its front is ahead of its middle, in its own metres.
func _room_xf(front: Vector3, facing: Vector3, front_k: float, k: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.z)).scaled(Vector3.ONE * k), front - facing * front_k * k)





## Will's three rooms, each in its pocket with its open front on the plaza: the Deep Forges
## and the Stone Flagon either side of the throne, Stonepurse Goods in the west wall.
func _build_rooms() -> void:
	if ResourceLoader.exists(EMBERFORGE):
		_build_emberforge(FORGE_AT, Vector3(0, 0, 1))
	if ResourceLoader.exists(HEARTHSTONE):
		_build_flagon(FLAGON_AT, Vector3(0, 0, 1))
	if ResourceLoader.exists(ARMORY):
		_build_stonepurse(SHOP_AT, Vector3(1, 0, 0))


## The Deep Forges as Will's Emberforge Hall: solid where it's drawn, so you walk in up its
## front step. Fire burns in its three forges and its lanterns glow; Dorrin works the great
## anvil in the middle (fp_dorrin in the zone file stands behind it).
func _build_emberforge(at: Vector3, facing: Vector3) -> void:
	var k := EMBERFORGE_SCALE
	var size: Vector3 = EMBERFORGE_SIZE * k
	_pocket(at, facing, size.x + 0.2, size.z + 0.3, size.y + 0.6)
	var xf := _room_xf(at, facing, EMBERFORGE_FRONT, k)
	_room_model(EMBERFORGE, "Emberforge", xf.origin, atan2(facing.x, facing.z), k)
	var floor_y := EMBERFORGE_FLOOR
	_ramp(at + facing * 1.2, at - facing * 0.2 + Vector3(0, floor_y * k, 0), size.x - 1.0)
	var anvil := Node3D.new()  # a marker where the great anvil stands, for Dorrin and the views
	anvil.name = "GreatAnvil"
	add_child(anvil)
	anvil.position = xf * Vector3(EMBERFORGE_ANVIL.x, floor_y, EMBERFORGE_ANVIL.y)
	for fx in EMBERFORGE_FORGES:  # fire in the three forges, sparks rising
		_sparks(xf * Vector3(fx, floor_y + 0.7, -2.0), Vector3(0.15, 0.04, 0.25) * k, 0.4)
		var fire := FlickerLight.new()
		fire.light_color = Color(1.0, 0.5, 0.18)
		fire.base_energy = 1.3
		fire.omni_range = 6.0
		fire.flicker = 0.6
		fire.position = xf * Vector3(fx, floor_y + 1.1, -0.2)
		add_child(fire)
	for lx in [-2.9, 2.9]:  # its hanging lanterns
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.38)
		l.light_energy = 1.2
		l.omni_range = 6.0
		l.position = xf * Vector3(lx, floor_y + 3.4, -0.3)
		add_child(l)
	_lamp(xf * Vector3(0, floor_y + 4.5, 3.0), 1.3, 14.0)
	_label("The Deep Forges", at + facing * 0.5 + Vector3(0, size.y + 1.6, 0), atan2(facing.x, facing.z), 56)


## The Stone Flagon as Will's Hearthstone Hall: the fire burning in its hearth, lanterns on
## its tables and from its beams; Orrin keeps the open end of the bar by the fire.
func _build_flagon(at: Vector3, facing: Vector3) -> void:
	var k := HEARTHSTONE_SCALE
	var half: float = HEARTHSTONE_SIZE[0] * k
	var deep: float = (HEARTHSTONE_SIZE[1] + HEARTHSTONE_SIZE[2]) * k
	var floor_y: float = HEARTHSTONE_SIZE[3]
	var tall: float = HEARTHSTONE_SIZE[4] * k
	_pocket(at, facing, half * 2.0 + 0.2, deep + 0.3, tall + 0.6)
	var xf := _room_xf(at, facing, HEARTHSTONE_SIZE[1], k)
	_room_model(HEARTHSTONE, "Hearthstone", xf.origin, atan2(facing.x, facing.z), k)
	_ramp(at + facing * 0.9, at - facing * 0.3 + Vector3(0, floor_y * k, 0), half * 2.0 - 2.5)
	var fire: Vector3 = xf * Vector3(HEARTHSTONE_FIRE.x, floor_y + HEARTHSTONE_FIRE.y, HEARTHSTONE_FIRE.z)
	var flame := FlickerLight.new()
	flame.light_color = Color(1.0, 0.52, 0.2)
	flame.base_energy = 2.2
	flame.omni_range = 9.0
	flame.flicker = 0.7
	flame.position = xf * Vector3(HEARTHSTONE_FIRE.x, floor_y + HEARTHSTONE_FIRE.y + 0.1, HEARTHSTONE_FIRE.z + 1.0)
	add_child(flame)
	_sparks(fire - Vector3(0, 0.3, 0), Vector3(0.35, 0.05, 0.15), 0.4)
	for tx in HEARTHSTONE_TABLES:  # the lanterns on the tables
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.light_energy = 0.7
		l.omni_range = 4.5
		l.position = xf * Vector3(tx, floor_y + 1.7, 1.6)
		add_child(l)
	for lx in [-3.0, 3.0]:  # and the two hanging from the beams
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 1.0
		l.omni_range = 7.0
		l.position = xf * Vector3(lx, floor_y + 4.4, -3.4)
		add_child(l)
	_lamp(xf * Vector3(0, 5.4, 1.0), 1.1, 13.0)
	_label("The Stone Flagon", at + facing * 0.5 + Vector3(0, tall + 1.6, 0), atan2(facing.x, facing.z), 56)


## Stonepurse Goods as Will's Golden Hammer Armory, with his Artisan's Strongbox across its
## middle as the counter and Hilda behind it (fp_hilda in the zone file): walk up, buy and go.
func _build_stonepurse(at: Vector3, facing: Vector3) -> void:
	var k := ARMORY_SCALE
	var half: float = ARMORY_SIZE[0] * k
	var deep: float = (ARMORY_SIZE[1] + ARMORY_SIZE[2]) * k
	var floor_y: float = ARMORY_SIZE[3]
	var tall: float = ARMORY_SIZE[4] * k
	var yaw := atan2(facing.x, facing.z)
	_pocket(at, facing, half * 2.0 + 0.2, deep + 0.3, tall + 0.6)
	var xf := _room_xf(at, facing, ARMORY_SIZE[1], k)
	_room_model(ARMORY, "Armory", xf.origin, yaw, k)
	_ramp(at + facing * 0.9, at - facing * 1.3 + Vector3(0, floor_y * k, 0), half * 2.0 - 3.0)
	if ResourceLoader.exists(STRONGBOX):
		var counter := _place(load(STRONGBOX), xf * Vector3(ARMORY_COUNTER.x, floor_y, ARMORY_COUNTER.y), yaw, STRONGBOX_SCALE, true, false)
		counter.name = "Strongbox"
	for lx in [-1.9, 1.9]:  # its hanging lanterns
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.4)
		l.light_energy = 0.9
		l.omni_range = 6.0
		l.position = xf * Vector3(lx, floor_y + 4.3, -2.6)
		add_child(l)
	_lamp(xf * Vector3(0, 5.2, 0.5), 1.1, 11.0)
	_label("Stonepurse Goods", at + facing * 0.5 + Vector3(0, tall + 1.6, 0), yaw, 48)


## The plaza: the blue carpet from the gate to the throne's stairs, the great medallion of the
## crossed hammers inlaid in the floor in its middle, braziers burning on banner-hung stone
## pillars round the medallion and at the entrance, and two market stalls either side.
func _build_plaza() -> void:
	_carpet(Vector3(0, 0, (FRONT + PLATFORM - 1.0) * 0.5), 4.0, FRONT - PLATFORM + 1.0)
	_medallion(Vector3(0, 0, MIDDLE), 3.4)
	for zs in [-1, 1]:
		for xs in [-1, 1]:
			_brazier_pillar(Vector3(xs * 5.5, 0, MIDDLE + zs * 6.0))
	for xs in [-1, 1]:
		_brazier_pillar(Vector3(xs * 6.8, 0, FRONT - ARCH_PROUD - 1.8))
		_stall(Vector3(xs * 11.5, 0, MIDDLE + 1.5), -xs * PI / 2.0)


## The great floor medallion: a gold-ringed disc of dark blue stone inlaid with the crossed
## hammers of Thalindor, a hand's breadth proud of the carpet.
func _medallion(at: Vector3, r: float) -> void:
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color("#1d2a52")
	blue.roughness = 0.55
	blue.metallic = 0.15
	var disc := func(radius: float, h: float, y: float, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = h
		cm.radial_segments = 64
		mi.mesh = cm
		mi.material_override = mat
		mi.position = at + Vector3(0, y, 0)
		mi.name = "Medallion"
		add_child(mi, true)
	disc.call(r + 0.25, 0.04, 0.02, _gold())
	disc.call(r, 0.05, 0.03, _mat("t:ashlar/2"))
	disc.call(r - 0.35, 0.06, 0.035, _gold())
	disc.call(r - 0.5, 0.07, 0.04, blue)
	for s in [-1, 1]:  # the crossed hammers, their heads at the top
		var hammer := Node3D.new()
		hammer.position = at + Vector3(0, 0.08, 0)
		hammer.rotation.y = s * PI / 4.0
		add_child(hammer)
		_box(Vector3(0.22, 0.03, 3.6), Vector3(0, 0, 0.1), _gold(), false, hammer)
		_box(Vector3(1.1, 0.04, 0.5), Vector3(0, 0, -1.65), _gold(), false, hammer)


## A square stone pillar with gold bands, a brazier burning on top and a Thalindor banner
## hanging on the faces toward the carpet and the plaza's sides.
func _brazier_pillar(at: Vector3) -> void:
	var h := 3.0
	var stone := _box(Vector3(1.3, h, 1.3), at + Vector3(0, h * 0.5, 0), _mat("t:brick/3"), true)
	stone.name = "BrazierPillar"
	for y in [0.3, h - 0.25]:
		_box(Vector3(1.42, 0.2, 1.42), at + Vector3(0, y, 0), _gold())
	_box(Vector3(1.6, 0.25, 1.6), at + Vector3(0, h + 0.12, 0), _mat("t:ashlar/2"))
	if ResourceLoader.exists(KIT % "brazier"):
		_brazier(at + Vector3(0, h + 0.25, 0))
	for f in [Vector3(-signf(at.x), 0, 0), Vector3(signf(at.x), 0, 0)]:
		_banner(at + f * 0.68 + Vector3(0, h - 0.3 - 4.0 * 0.42, 0), atan2(f.x, f.z), 0.42)  # hung from its top (the model is 4 m)


## A dwarven market stall: a timber counter with goods on it under a blue canopy on four
## posts, its open side facing yaw.
func _stall(at: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.name = "MarketStall"
	root.position = at
	root.rotation.y = yaw
	add_child(root, true)
	var wood := _mat("timber/#8a5a34")
	var dark := _mat("timber/#5a3a22")
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("#22346e")
	cloth.roughness = 0.9
	_box(Vector3(3.0, 0.9, 1.1), Vector3(0, 0.45, 0.5), wood, true, root)
	_box(Vector3(3.1, 0.08, 1.2), Vector3(0, 0.94, 0.5), dark, false, root)
	_box(Vector3(3.12, 0.06, 0.06), Vector3(0, 0.9, 1.1), _gold(), false, root)
	for px in [-1.45, 1.45]:
		for pz in [-0.6, 1.05]:
			_box(Vector3(0.14, 2.6, 0.14), Vector3(px, 1.3, pz), dark, false, root)
	var canopy := _box(Vector3(3.4, 0.06, 2.3), Vector3(0, 2.7, 0.25), cloth, false, root)
	canopy.rotation.x = -0.18
	for e in [-1, 1]:  # a gold-edged fringe hanging at the front and sides
		_box(Vector3(3.4, 0.32, 0.03), Vector3(0, 2.38, 1.38), cloth, false, root)
		_box(Vector3(0.03, 0.3, 2.3), Vector3(e * 1.7, 2.5, 0.25), cloth, false, root)
	_box(Vector3(3.42, 0.05, 0.04), Vector3(0, 2.22, 1.4), _gold(), false, root)
	# goods: crates, a stack of bars and a sack or two
	for i in 3:
		_box(Vector3(0.5, 0.36, 0.42), Vector3(-1.0 + i * 0.75, 1.16, 0.45), wood if i % 2 == 0 else dark, false, root)
	for i in 4:
		_box(Vector3(0.36, 0.08, 0.12), Vector3(0.9, 1.02 + (i / 2) * 0.08, 0.8 + (i % 2) * 0.14), _gold(), false, root)
	var sack := PlaceholderHumanoid._ball(root, 0.3, _mat("#b89a6a"), Vector3(-1.75, 0.3, 1.0))
	sack.scale = Vector3(1.0, 1.1, 0.9)
	_box(Vector3(0.9, 0.7, 0.7), Vector3(1.9, 0.35, 0.2), wood, true, root)


## The throne's alcove at the plaza's far end: its platform, steps up to the dais, the
## throne, and a guardian statue each side.
func _build_throne() -> void:
	var depth := PLATFORM - BACK
	var mid := (PLATFORM + BACK) * 0.5
	_box(Vector3(THRONE_HALF * 2.0, 3.0, depth), Vector3(0, -1.5, mid), _mat("t:celtic_floor/6"), true)
	for side in [-1, 1]:  # Will's low walls across the alcove's mouth, open in the middle
		_parapet(Vector3(side * 3.0, 0, PLATFORM - 0.4), Vector3(side * (THRONE_HALF - 1.6), 0, PLATFORM - 0.4))
	if ResourceLoader.exists(KIT % "stairs") and ResourceLoader.exists(KIT % "dais"):
		_build_royal_stair()
	else:
		_build_built_steps()
	for side in [-1, 1]:  # a guardian statue each side of the throne, facing the hall
		_statue(Vector3(side * 6.6, throne_floor - 1.43 * DAIS_SCALE, BACK + 3.6), STATUE_TALL)


func _build_lights() -> void:
	# a warm light from high above on the king
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.86, 0.6)
	spot.light_energy = 5.0
	spot.spot_range = 30.0
	spot.spot_angle = 26.0
	spot.position = Vector3(0, TOP - 2.0, PLATFORM + 2.0)
	spot.look_at_from_position(spot.position, king_spot + Vector3(0, 0.5, -1.0))
	spot.shadow_enabled = true
	add_child(spot)
	# shafts of daylight falling from openings in the roof onto the medallion and the throne
	var shaft := ShaderMaterial.new()
	shaft.shader = load("res://shaders/light_shaft.gdshader")
	shaft.set_shader_parameter("half_height", TOP * 0.5)
	shaft.set_shader_parameter("strength", 0.03)
	for sz in [MIDDLE, BACK + 6.0]:
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 2.0
		cyl.bottom_radius = 3.8
		cyl.height = TOP
		cyl.cap_top = false
		cyl.cap_bottom = false
		beam.mesh = cyl
		beam.material_override = shaft
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position = Vector3(0, TOP * 0.5, sz)
		beam.rotation.x = 0.1
		add_child(beam)
	# warm light hanging over the plaza
	for z in [FRONT - 6.0, MIDDLE, PLATFORM + 4.0]:
		for x in [-12.0, 0.0, 12.0]:
			_lamp(Vector3(x, 12.0, z), 0.8, 20.0)
	# and a cooler wash down the length of the hall
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-60, 20, 0)
	fill.light_color = Color(0.7, 0.78, 0.9)
	fill.light_energy = 0.18
	add_child(fill)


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


## Will's pieces: the Stone Staircase climbs from the platform to a landing, the Gilded
## Stone Dais stands on the landing with its own carpeted steps, and the Dwarven Throne
## stands on the dais. Scales are picked so the staircase's top step meets the landing.
## (Measured in the models: the staircase's top tread is 2.27 of its 3.0 m, the dais's
## top 1.43 of 1.5 m with its steps in the front 1.35 m, the throne's seat 1.15 m up.)
func _build_royal_stair() -> void:
	var foot := PLATFORM - 1.0  # where the staircase starts
	var land_y := 2.27 * STAIR_SCALE
	var stair_deep := 5.54 * STAIR_SCALE
	var land_front := foot - stair_deep + 0.7
	var stairs := _fit(KIT % "stairs", Vector3(0, 0, foot - stair_deep * 0.5), 3.0 * STAIR_SCALE, 0.0)
	stairs.name = "RoyalStair"
	_ramp(Vector3(0, 0, foot), Vector3(0, land_y, land_front), 4.6 * STAIR_SCALE / 1.5)
	for side in [-1, 1]:  # the railings, solid
		_box(Vector3(0.4, land_y + 1.2, stair_deep), Vector3(side * 2.55 * STAIR_SCALE / 1.5, (land_y + 1.2) * 0.5, foot - stair_deep * 0.5), _gold(), true).visible = false
	# the landing, ashlar with a gold edge, the Celtic floor on top
	var land_deep := land_front - BACK
	var land_mid := (land_front + BACK) * 0.5
	_box(Vector3(THRONE_HALF * 2.0 - 1.0, land_y - 0.1, land_deep), Vector3(0, (land_y - 0.1) * 0.5, land_mid), _mat("t:ashlar/3"), true)
	_box(Vector3(THRONE_HALF * 2.0 - 0.8, 0.1, land_deep + 0.2), Vector3(0, land_y - 0.05, land_mid), _mat("t:celtic_floor/6"), true)
	_box(Vector3(THRONE_HALF * 2.0 - 0.7, 0.16, 0.3), Vector3(0, land_y - 0.08, land_front + 0.12), _gold())
	for side in [-1, 1]:
		_box(Vector3(0.3, 0.16, land_deep), Vector3(side * (THRONE_HALF - 0.38), land_y - 0.08, land_mid), _gold())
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
		for x in [3.4, THRONE_HALF - 1.6]:
			_sconce(Vector3(side * x, 0.9, land_front), Vector3(0, 0, 1), 1.6)
		_brazier(Vector3(side * 3.4, 0, foot + 1.2))
		_brazier(Vector3(side * (THRONE_HALF - 1.7), land_y, land_front - 1.6))


## Without Will's pieces: six built steps up to a raised dais and a built throne.
func _build_built_steps() -> void:
	var stone := _mat("t:ashlar/4")
	var dais_front := (BACK + 12.0)
	for i in 6:
		var h := 0.5 * (i + 1)
		var front := dais_front + 6.0 - i
		_box(Vector3(20.0 - i * 0.8, h, front - BACK), Vector3(0, h * 0.5, (front + BACK) * 0.5), stone, false)
		_box(Vector3(20.0 - i * 0.8, 0.06, 0.12), Vector3(0, h + 0.03, front - 0.06), _gold())
	_box(Vector3(12.0, 3.0, dais_front - BACK), Vector3(0, 1.5, (dais_front + BACK) * 0.5), _mat("t:celtic_floor/6"), true)
	_ramp(Vector3(0, 0, dais_front + 6.0), Vector3(0, 3.0, dais_front), 19.0)
	_carpet(Vector3(0, 3.0, dais_front - 4.0), 3.0, 12.0)
	var throne_at := Vector3(0, 3.0, (BACK + 4.5))
	throne_floor = 3.0
	king_spot = Vector3(0, 3.0, (BACK + 7.5))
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
		_brazier(Vector3(side * 5.2, 3.0, (BACK + 10.0)))


# ---------------------------------------------------------------- pieces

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
		"plaza": [Vector3(0, 0, FRONT - 3.0), 0.0, 0.1, 12.0],
		"hall": [Vector3(0, 0, FRONT - 4.0), 0.0, 0.25, 3.0],
		"throne": [Vector3(0, 0, MIDDLE - 3.0), 0.0, 0.12, 6.0],
		"dais": [Vector3(0, 2.3, BACK + 11.0), 0.0, 0.08, 7.0],
		"king": [Vector3(0, 4.0, king_spot.z + 2.9), 0.0, 0.06, 3.4],
		"guards": [Vector3(0, 0.0, PLATFORM + 4.5), 0.0, 0.1, 6.0],
		"stalls": [Vector3(-11.5, 0.6, MIDDLE + 1.5), PI * 0.5, -0.12, 7.0],
		"gate": [Vector3(0, 0, MIDDLE - 2.0), PI, 0.12, 6.0],
		"map": [Vector3(0, 0, MIDDLE), 0.0, -0.95, 34.0],                                          # high over the plaza
		"emberforge": [FORGE_AT + Vector3(0, 1.0, 4.6), 0.0, -0.08, 4.6],                          # the Deep Forges from the plaza
		"emberforge_anvil": [FORGE_AT + Vector3(0.9, 1.0, -0.6), -0.12, -0.04, 2.8],                # Dorrin at the anvil up close
		"emberforge_side": [FORGE_AT + Vector3(2.6, 1.0, -1.6), -0.75, -0.08, 4.5],
		"flagon": [FLAGON_AT + Vector3(0, 1.0, 3.0), 0.0, -0.1, 5.5],                              # into the Stone Flagon
		"flagon_bar": [FLAGON_AT + Vector3(-1.6, 1.0, -4.6), -0.6, -0.05, 2.8],                    # Orrin at the bar
		"stonepurse": [SHOP_AT + Vector3(1.6, 1.0, 0), PI * 0.5, -0.05, 3.6],                      # Hilda at her counter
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
	if _arg("overhead") != "":  # straight down on the plan, everything above 6 m cut away
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = FRONT - BACK + 4.0
		cam.near = 0.05
		cam.far = 30.0
		cam.position = Vector3(0, 6.0, (FRONT + BACK) * 0.5)
		cam.rotation = Vector3(-PI / 2.0, 0, 0)
		add_child(cam)
		cam.current = true
	var shot := _arg("shot")
	if shot != "":
		await get_tree().create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
