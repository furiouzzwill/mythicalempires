class_name CreatureBody
extends RefCounted
## Stand-in bodies until the Meshy models arrive: a wolf, a boar, a sheep and a robed caster,
## built from capsules, spheres and cones, facing +Z like the kit pieces.
##
## Each body has nodes the game moves: Body (the trunk), Head, LegFL, LegFR, LegBL, LegBR
## and Tail. Bound wolves get glowing violet eyes.

const BOUND_EYES := Color("#c060ff")


static func build(kind: String, color: Color, opts: Dictionary = {}) -> Node3D:
	match kind:
		"boar":
			return _boar(color, opts)
		"sheep":
			return _sheep(opts)
		"dummy":
			return _dummy(color)
		"caster":
			return _caster(color, opts)
		_:
			return _wolf(color, opts)


static func _wolf(fur: Color, opts: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Wolf"
	var body := _node(root, "Body", Vector3(0, 0, 0))
	var coat := _mat(fur)
	var dark := _mat(fur.darkened(0.35))
	var light := _mat(fur.lightened(0.35))
	var trunk := _capsule(body, 0.27, 1.25, coat, Vector3(0, 0.74, -0.02))
	trunk.rotation.x = PI / 2.0
	_ball(body, 0.33, coat, Vector3(0, 0.8, 0.36)).scale = Vector3(0.95, 1.05, 1.1)    # chest
	_ball(body, 0.3, dark, Vector3(0, 0.93, 0.05)).scale = Vector3(0.8, 0.5, 1.6)      # dark back
	_ball(body, 0.26, light, Vector3(0, 0.6, 0.38)).scale = Vector3(0.8, 0.7, 0.9)     # pale chest
	var head := _node(body, "Head", Vector3(0, 1.0, 0.72))
	_ball(head, 0.2, coat, Vector3.ZERO).scale = Vector3(1.0, 0.95, 1.1)
	var snout := _cone(head, 0.06, 0.12, 0.36, light, Vector3(0, -0.06, 0.24))
	snout.rotation.x = PI / 2.0
	_ball(head, 0.045, _mat("#151515"), Vector3(0, -0.04, 0.42))                         # nose
	for s in [-1.0, 1.0]:
		var ear := _cone(head, 0.0, 0.07, 0.2, dark, Vector3(s * 0.1, 0.2, -0.03))
		ear.rotation.z = -s * 0.25
	var eye_col: Color = BOUND_EYES if opts.get("bound", false) else Color("#e0a030")
	var eyes := _mat(eye_col, 0.4, 0.0, eye_col, 4.0 if opts.get("bound", false) else 1.5)
	for s in [-1.0, 1.0]:
		var e := _box(head, Vector3(0.05, 0.03, 0.02), eyes, Vector3(s * 0.085, 0.05, 0.17))
		e.name = "Eye"
	if opts.get("scars", false):
		var scar := _mat("#d8c8b0")
		var sc := _box(head, Vector3(0.025, 0.2, 0.02), scar, Vector3(0.11, 0.05, 0.15))
		sc.rotation.z = 0.5
		_box(body, Vector3(0.02, 0.35, 0.02), scar, Vector3(0.27, 0.85, 0.2)).rotation.x = 0.8
	for leg in [["LegFL", -0.15, 0.42], ["LegFR", 0.15, 0.42], ["LegBL", -0.15, -0.45], ["LegBR", 0.15, -0.45]]:
		var p := _node(body, leg[0], Vector3(leg[1], 0.66, leg[2]))
		_capsule(p, 0.075, 0.7, coat, Vector3(0, -0.32, 0))
		_ball(p, 0.07, dark, Vector3(0, -0.64, 0.03))
	var tail := _node(body, "Tail", Vector3(0, 0.84, -0.62))
	var t := _cone(tail, 0.02, 0.1, 0.62, coat, Vector3(0, -0.12, -0.26))
	t.rotation.x = -1.1
	return root


## A hooded caster in a long robe with a staff (the Gloomspire acolytes and Vessa until their
## Meshy models come): opts "glow" colours the eyes and the staff's orb.
static func _caster(robe: Color, opts: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Caster"
	var body := _node(root, "Body", Vector3.ZERO)
	var cloth := _mat(robe)
	var dark := _mat(robe.darkened(0.45))
	var trim := _mat(robe.lightened(0.25).lerp(Color("#7a4fb0"), 0.5))
	var glow := Color(str(opts.get("glow", "#a868ff")))
	_cone(body, 0.2, 0.46, 1.25, cloth, Vector3(0, 0.62, 0))                        # the robe
	_capsule(body, 0.2, 0.62, cloth, Vector3(0, 1.36, 0)).scale = Vector3(1.15, 1.0, 0.85)
	_ball(body, 0.24, trim, Vector3(0, 1.56, 0)).scale = Vector3(1.35, 0.42, 1.05)   # the mantle
	_box(body, Vector3(0.12, 0.9, 0.03), trim, Vector3(0, 0.75, 0.33)).rotation.x = -0.18  # a sash down the front
	var head := _node(body, "Head", Vector3(0, 1.78, 0.02))
	_ball(head, 0.17, dark, Vector3(0, 0, 0))
	var hood := _cone(head, 0.0, 0.22, 0.42, cloth, Vector3(0, 0.08, -0.04))
	hood.rotation.x = -0.25
	_ball(head, 0.13, _mat("#0b0a0e"), Vector3(0, -0.02, 0.07)).scale = Vector3(1.0, 1.1, 0.6)  # shadow under the hood
	var eyes := _mat(glow, 0.4, 0.0, glow, 4.0)
	for sd in [-1.0, 1.0]:
		_box(head, Vector3(0.04, 0.022, 0.02), eyes, Vector3(sd * 0.05, 0.0, 0.14)).name = "Eye"
	for sd in [-1.0, 1.0]:
		var arm := _node(body, "ArmL" if sd < 0 else "ArmR", Vector3(sd * 0.3, 1.5, 0))
		var sleeve := _capsule(arm, 0.085, 0.62, cloth, Vector3(0, -0.28, 0.05))
		sleeve.rotation.x = -0.35
		_ball(arm, 0.06, dark, Vector3(0, -0.58, 0.22))
	var staff := _node(body, "Staff", Vector3(0.42, 0.0, 0.26))
	_capsule(staff, 0.03, 1.95, _mat("#2b2320"), Vector3(0, 0.98, 0))
	var orb := _ball(staff, 0.09, _mat(glow, 0.3, 0.0, glow, 5.0), Vector3(0, 2.0, 0))
	orb.name = "Orb"
	for k in 3:
		var prong := _cone(staff, 0.0, 0.025, 0.24, _mat("#2b2320"), Vector3(cos(k * TAU / 3.0) * 0.07, 1.98, sin(k * TAU / 3.0) * 0.07))
		prong.rotation.z = cos(k * TAU / 3.0) * -0.4
		prong.rotation.x = sin(k * TAU / 3.0) * 0.4
	return root


static func _boar(hide: Color, opts: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Boar"
	var body := _node(root, "Body", Vector3.ZERO)
	var skin := _mat(hide)
	var dark := _mat(hide.darkened(0.45))
	var trunk := _capsule(body, 0.36, 1.15, skin, Vector3(0, 0.62, -0.02))
	trunk.rotation.x = PI / 2.0
	_ball(body, 0.42, skin, Vector3(0, 0.68, 0.28)).scale = Vector3(1.0, 1.0, 1.0)     # shoulders
	# the thorny ridge down the back
	for i in 7:
		var z := 0.42 - i * 0.14
		var spike := _cone(body, 0.0, 0.05, 0.24 - absf(i - 2) * 0.02, dark, Vector3(0, 1.08 - absf(z - 0.2) * 0.25, z))
		spike.rotation.x = -0.45
	var head := _node(body, "Head", Vector3(0, 0.66, 0.68))
	_ball(head, 0.26, skin, Vector3.ZERO).scale = Vector3(0.95, 0.9, 1.1)
	var snout := _cone(head, 0.12, 0.17, 0.3, skin, Vector3(0, -0.06, 0.26))
	snout.rotation.x = PI / 2.0
	_cone(head, 0.12, 0.12, 0.03, _mat("#d0a090"), Vector3(0, -0.06, 0.42)).rotation.x = PI / 2.0  # snout disc
	var tusk := _mat("#efe6cf", 0.5)
	for s in [-1.0, 1.0]:
		var tk := _cone(head, 0.0, 0.035, 0.24, tusk, Vector3(s * 0.12, -0.08, 0.33))
		tk.rotation = Vector3(-0.6, 0, -s * 0.35)
		var ear := _cone(head, 0.0, 0.08, 0.16, dark, Vector3(s * 0.15, 0.21, -0.04))
		ear.rotation.z = -s * 0.6
		_box(head, Vector3(0.04, 0.03, 0.02), _mat("#151010"), Vector3(s * 0.11, 0.08, 0.2))
	for leg in [["LegFL", -0.17, 0.4], ["LegFR", 0.17, 0.4], ["LegBL", -0.17, -0.42], ["LegBR", 0.17, -0.42]]:
		var p := _node(body, leg[0], Vector3(leg[1], 0.42, leg[2]))
		_capsule(p, 0.08, 0.46, skin, Vector3(0, -0.2, 0))
		_ball(p, 0.075, dark, Vector3(0, -0.4, 0.02))
	var tail := _node(body, "Tail", Vector3(0, 0.75, -0.62))
	_cone(tail, 0.01, 0.03, 0.25, dark, Vector3(0, -0.08, -0.08)).rotation.x = -0.6
	return root


static func _sheep(_opts: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Sheep"
	var body := _node(root, "Body", Vector3.ZERO)
	var wool := _mat("#efeae0", 1.0)
	var face := _mat("#2a2420")
	for b in [[0, 0.72, 0.0, 0.36], [0, 0.74, 0.3, 0.3], [0, 0.74, -0.3, 0.32], [0.16, 0.8, 0.05, 0.27], [-0.16, 0.8, 0.05, 0.27], [0, 0.92, 0.0, 0.26]]:
		_ball(body, b[3], wool, Vector3(b[0], b[1], b[2]))
	var head := _node(body, "Head", Vector3(0, 0.9, 0.56))
	_ball(head, 0.15, face, Vector3.ZERO).scale = Vector3(0.85, 1.0, 1.3)
	_ball(head, 0.13, wool, Vector3(0, 0.1, -0.05))
	for s in [-1.0, 1.0]:
		var ear := _box(head, Vector3(0.14, 0.04, 0.07), face, Vector3(s * 0.14, 0.04, -0.02))
		ear.rotation.z = s * 0.4
	for leg in [["LegFL", -0.13, 0.25], ["LegFR", 0.13, 0.25], ["LegBL", -0.13, -0.25], ["LegBR", 0.13, -0.25]]:
		var p := _node(body, leg[0], Vector3(leg[1], 0.5, leg[2]))
		_capsule(p, 0.045, 0.5, face, Vector3(0, -0.24, 0))
	var tail := _node(body, "Tail", Vector3(0, 0.8, -0.55))
	_ball(tail, 0.09, wool, Vector3.ZERO)
	return root


## A practice dummy: a straw body on a post, with a painted target.
static func _dummy(straw: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Dummy"
	var body := _node(root, "Body", Vector3.ZERO)
	var wood := _mat("#6b4a2e")
	var hay := _mat(straw)
	var sack := _mat("#b89a6a")
	for r in [0.0, PI / 2.0]:
		_box(body, Vector3(0.95, 0.1, 0.14), wood, Vector3(0, 0.05, 0)).rotation.y = r
	_cone(body, 0.06, 0.08, 2.0, wood, Vector3(0, 1.0, 0))
	_capsule(body, 0.27, 0.95, hay, Vector3(0, 1.38, 0))
	_box(body, Vector3(1.25, 0.1, 0.1), wood, Vector3(0, 1.62, 0))
	for s in [-1.0, 1.0]:
		_ball(body, 0.13, hay, Vector3(s * 0.62, 1.62, 0))
	var head := _node(body, "Head", Vector3(0, 2.02, 0))
	_ball(head, 0.2, sack, Vector3.ZERO)
	_box(head, Vector3(0.22, 0.03, 0.02), _mat("#3a2a1a"), Vector3(0, -0.02, 0.19))
	for k in 2:
		var ring := _cone(body, 0.17 - k * 0.09, 0.17 - k * 0.09, 0.02, _mat("#b0302a" if k == 0 else "#efe6cf"), Vector3(0, 1.38, 0.26 + k * 0.005))
		ring.rotation.x = PI / 2.0
	return root


## Swings the legs, tail and head for walking. phase advances with distance travelled.
static func animate(root: Node3D, phase: float, speed01: float, t: float) -> void:
	var body := root.get_node_or_null("Body") as Node3D
	if body == null:
		return
	var a := sin(phase) * 0.7 * speed01
	for pair in [["LegFL", a], ["LegBR", a], ["LegFR", -a], ["LegBL", -a]]:
		var leg := body.get_node_or_null(pair[0]) as Node3D
		if leg:
			leg.rotation.x = pair[1]
	var tail := body.get_node_or_null("Tail") as Node3D
	if tail:
		tail.rotation.y = sin(t * 3.0) * 0.25 + sin(phase * 2.0) * 0.15 * speed01
	var head := body.get_node_or_null("Head") as Node3D
	if head:
		head.rotation.x = sin(phase * 2.0) * 0.06 * speed01 + sin(t * 1.3) * 0.04
	body.position.y = absf(sin(phase)) * 0.05 * speed01
	var staff := body.get_node_or_null("Staff") as Node3D
	if staff:  # a caster's staff sways as they walk and breathe
		staff.rotation.x = sin(t * 1.3) * 0.04 + sin(phase) * 0.08 * speed01


static func _mat(c: Variant, rough: float = 0.9, metal: float = 0.0, glow: Color = Color.BLACK, glow_energy: float = 1.0) -> StandardMaterial3D:
	return PlaceholderHumanoid._mat(c, rough, metal, glow, glow_energy)


static func _node(parent: Node3D, n: String, pos: Vector3) -> Node3D:
	return PlaceholderHumanoid._node(parent, n, pos)


static func _capsule(parent: Node3D, r: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	return PlaceholderHumanoid._capsule(parent, r, h, mat, pos)


static func _ball(parent: Node3D, r: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	return PlaceholderHumanoid._ball(parent, r, mat, pos)


static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	return PlaceholderHumanoid._box(parent, size, mat, pos)


static func _cone(parent: Node3D, top: float, bottom: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	return PlaceholderHumanoid._cone(parent, top, bottom, h, mat, pos)
