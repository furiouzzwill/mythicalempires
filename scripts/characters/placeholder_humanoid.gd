class_name PlaceholderHumanoid
extends RefCounted
## Builds a simple stand-in body out of boxes, spheres and cones for any race and
## class, with that race's features (ears, beards, horns, hats, tails...).
## Used until a race's real Meshy model (.glb) is in assets/characters/.
##
## Same proportions as the browser version: about 2.2 m tall at height 1.0, facing +Z.

const SIDE_TRIM := {"good": Color("#2f6fd0"), "dark": Color("#7a2fc0")}
const GEAR_TINT := Color("#9aa0a8")


## Returns a Node3D with children named Body, Head, ArmL, ArmR, LegL and LegR for idle motion.
static func build(race: Dictionary, cls_id: String) -> Node3D:
	var look: Dictionary = race.get("look", {})
	var side: String = race.get("side", "good")
	var parts: Array = look.get("parts", [])
	var skin := _mat(look.get("skin", "#e2b08a"))
	var hair := _mat(look.get("hair", "#3a2a1a"))
	var trim := _mat(SIDE_TRIM.get(side, Color.WHITE).darkened(0.3))
	var torso_col: StandardMaterial3D
	var pants: StandardMaterial3D
	match cls_id:
		"warrior":
			torso_col = _mat("#8d939c", 0.45, 0.6)
			pants = _mat("#5a5f68")
		"mage":
			torso_col = _mat("#4b4fb0" if side == "good" else "#4a2a6a")
			pants = _mat("#3a3250")
		_:
			torso_col = _mat("#7a5a3a")
			pants = _mat("#4a3a2a")

	var root := Node3D.new()
	root.name = "PlaceholderHumanoid"
	var body := _node(root, "Body")

	var leg_l := _node(body, "LegL", Vector3(-0.15, 0.95, 0))
	var leg_r := _node(body, "LegR", Vector3(0.15, 0.95, 0))
	for lg in [leg_l, leg_r]:
		_capsule(lg, 0.12, 0.92, pants, Vector3(0, -0.44, 0))
		var boot := _capsule(lg, 0.12, 0.42, _mat("#3a2a1e"), Vector3(0, -0.84, 0.06))
		boot.rotation.x = PI / 2.0

	var chest := _cone(body, 0.33, 0.25, 0.74, torso_col, Vector3(0, 1.31, 0))
	chest.scale.z = 0.62
	_ball(body, 0.2, torso_col, Vector3(0, 1.66, 0)).scale = Vector3(1.4, 0.55, 0.9)  # shoulders
	var belt := _cone(body, 0.265, 0.265, 0.13, trim, Vector3(0, 0.99, 0))  # belt in the side's colour
	belt.scale.z = 0.66
	_box(body, Vector3(0.3, 0.52, 0.04), trim, Vector3(0, 1.33, 0.2))  # tabard
	if cls_id == "mage":
		var skirt := _cone(body, 0.34, 0.46, 0.75, torso_col, Vector3(0, 0.62, 0))
		skirt.scale.z = 0.8

	var arm_l := _node(body, "ArmL", Vector3(-0.4, 1.62, 0))
	var arm_r := _node(body, "ArmR", Vector3(0.4, 1.62, 0))
	for ar in [arm_l, arm_r]:
		_capsule(ar, 0.085, 0.66, torso_col, Vector3(0, -0.3, 0))
		_ball(ar, 0.085, skin, Vector3(0, -0.66, 0))
		_ball(ar, 0.17, _mat(GEAR_TINT, 0.5, 0.5), Vector3(0, 0.02, 0), true)  # shoulder guard

	var head := _node(body, "Head", Vector3(0, 1.84, 0))
	_ball(head, 0.22, skin)
	var eye := _mat("#1a1a22")
	_box(head, Vector3(0.05, 0.05, 0.02), eye, Vector3(-0.08, 0.03, 0.21))
	_box(head, Vector3(0.05, 0.05, 0.02), eye, Vector3(0.08, 0.03, 0.21))

	if parts.has("hair"):
		_ball(head, 0.235, hair, Vector3(0, 0.02, -0.025), true)
	if parts.has("beard"):
		var b := _cone(head, 0.2, 0.0, 0.42, hair, Vector3(0, -0.26, 0.09))  # points down
		b.rotation.x = 0.0
	if parts.has("helm"):
		_ball(head, 0.25, _mat("#9aa3ad", 0.6, 0.45), Vector3(0, 0.03, 0), true)
	if parts.has("ears"):
		for s in [-1.0, 1.0]:
			var e := _cone(head, 0.0, 0.06, 0.34, skin, Vector3(s * 0.26, 0.05, -0.02))
			e.rotation.z = -s * 1.25
	if parts.has("big_ears"):
		for s in [-1.0, 1.0]:
			var e := _cone(head, 0.0, 0.11, 0.44, skin, Vector3(s * 0.3, 0.04, 0))
			e.rotation.z = -s * 1.4
			e.scale.z = 0.4
	if parts.has("nose"):
		var n := _cone(head, 0.0, 0.06, 0.24, skin, Vector3(0, -0.02, 0.27))
		n.rotation.x = PI / 2.0
	if parts.has("circlet"):
		_torus(head, 0.23, 0.025, _mat("#f0cf5a", 0.4, 0.8, Color("#5a4a10")), Vector3(0, 0.1, 0))
	if parts.has("hood"):
		_cone(head, 0.0, 0.32, 0.55, _mat(look.get("hood", "#3a3a3a")), Vector3(0, 0.14, -0.04))
	if parts.has("horns_helm"):
		_ball(head, 0.25, _mat("#8a8f96", 0.6, 0.45), Vector3(0, 0.03, 0), true)
		for s in [-1.0, 1.0]:
			var h := _cone(head, 0.0, 0.07, 0.4, _mat("#efe6cf"), Vector3(s * 0.3, 0.18, 0))
			h.rotation.z = -s * 0.9
	if parts.has("fur"):
		_torus(body, 0.34, 0.11, _mat("#d8cdb8"), Vector3(0, 1.66, 0))
	if parts.has("wizard_hat") or parts.has("witch_hat"):
		var hc := _mat(look.get("hat", "#33334a"))
		_cone(head, 0.38, 0.38, 0.04, hc, Vector3(0, 0.14, 0))
		var tip := _cone(head, 0.0, 0.22, 0.62, hc, Vector3(0, 0.46, 0))
		if parts.has("witch_hat"):
			tip.rotation.z = 0.35
			tip.position.x = 0.07
	if parts.has("crest"):
		for i in 4:
			var c := _cone(head, 0.0, 0.05, 0.22, _mat("#e9c27a"), Vector3(0, 0.2 - i * 0.02, 0.1 - i * 0.1))
			c.rotation.x = -0.5 - i * 0.2
	if parts.has("tail"):
		var t := _cone(body, 0.0, 0.1, 0.7, skin, Vector3(0, 0.92, -0.32))
		t.rotation.x = -2.2
	if parts.has("horns"):
		for s in [-1.0, 1.0]:
			var h := _cone(head, 0.0, 0.06, 0.38, _mat("#2a2420"), Vector3(s * 0.17, 0.24, -0.05))
			h.rotation.z = -s * 0.5
			h.rotation.x = -0.5
	if parts.has("glow_eyes"):
		for s in [-1.0, 1.0]:
			_box(head, Vector3(0.07, 0.04, 0.03), _mat("#d070ff", 0.5, 0.0, Color("#b040ff"), 3.0), Vector3(s * 0.08, 0.03, 0.215))
	if parts.has("cape"):
		var cape := _box(body, Vector3(0.56, 1.2, 0.04), _mat(look.get("cape", "#2f6fd0")), Vector3(0, 1.05, -0.22))
		cape.rotation.x = 0.08

	# the class weapon, held at the right hand (the bow in the left)
	var grip := _node(arm_r, "Weapon", Vector3(0, -0.68, 0.05))
	var steel := _mat(GEAR_TINT, 0.35, 0.8)
	match cls_id:
		"warrior":
			var blade := _box(grip, Vector3(0.07, 0.95, 0.16), steel, Vector3(0, -0.1, 0.42))
			blade.rotation.x = PI / 2.0
			_box(grip, Vector3(0.08, 0.06, 0.34), _mat("#6b5a3a"), Vector3.ZERO)
		"mage":
			_cone(grip, 0.035, 0.045, 1.7, _mat("#6b4a2e"), Vector3(0, 0.3, 0))
			_ball(grip, 0.11, _mat("#7fb0ff", 0.3, 0.0, Color("#3d7be0"), 2.5), Vector3(0, 1.18, 0))
		_:
			var bow := _node(arm_l, "Bow", Vector3(0, -0.66, 0.08))
			var wood := _mat("#8a6236")
			for i in 9:
				var a := lerpf(-PI / 2.0, PI / 2.0, i / 8.0)
				var seg := _box(bow, Vector3(0.05, 0.16, 0.05), wood, Vector3(-cos(a) * 0.22, sin(a) * 0.55, 0))
				seg.rotation.z = -a * 0.55
			_box(bow, Vector3(0.01, 1.1, 0.01), _mat("#e8e8e8"), Vector3(0.02, 0, 0))

	var h: float = look.get("height", 1.0)
	var w: float = sqrt(float(look.get("build", 1.0)))
	root.scale = Vector3(h * w, h, h * w)
	return root


static func _mat(c: Variant, rough: float = 0.85, metal: float = 0.0, glow: Color = Color.BLACK, glow_energy: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c if c is Color else Color(str(c))
	m.roughness = rough
	m.metallic = metal
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = glow_energy
	return m


static func _node(parent: Node3D, n: String, pos: Vector3 = Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = n
	node.position = pos
	parent.add_child(node)
	return node


static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _capsule(parent: Node3D, r: float, height: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = height
	m.radial_segments = 16
	m.rings = 6
	return _add(parent, m, mat, pos)


static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _add(parent, m, mat, pos)


static func _ball(parent: Node3D, r: float, mat: Material, pos: Vector3 = Vector3.ZERO, half: bool = false) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r if half else r * 2.0
	m.is_hemisphere = half
	m.radial_segments = 24
	m.rings = 12
	return _add(parent, m, mat, pos)


## A cylinder or cone: top radius, bottom radius, height (centred on pos, tip up when top is 0).
static func _cone(parent: Node3D, top: float, bottom: float, height: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = 12
	return _add(parent, m, mat, pos)


## A flat ring lying in the XZ plane.
static func _torus(parent: Node3D, radius: float, tube: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = radius - tube
	m.outer_radius = radius + tube
	m.rings = 24
	m.ring_segments = 8
	return _add(parent, m, mat, pos)
