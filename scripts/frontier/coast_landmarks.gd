extends RefCounted
## Lightweight greybox landmarks. Colliders are explicit, not tied to final art.

const TIMBER := Color("#604733")
const OAK := Color("#826044")
const PLASTER := Color("#cfbd95")
const SLATE := Color("#3c535f")
const STONE := Color("#828982")
const GOLD := Color("#cdab5f")
const BLUE := Color("#2b526e")
var materials: Dictionary[Color, StandardMaterial3D] = {}


func mat(tint: Color) -> StandardMaterial3D:
	if not materials.has(tint):
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = 0.92
		materials[tint] = m
	return materials[tint]


func box(parent: Node3D, at: Vector3, size: Vector3, tint: Color, solid := false, angles := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	m.mesh = shape
	m.material_override = mat(tint)
	m.position = at
	m.rotation = angles
	parent.add_child(m)
	if solid:
		var body := StaticBody3D.new()
		var coll := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		coll.shape = b
		body.add_child(coll)
		m.add_child(body)
	return m


func cone(parent: Node3D, at: Vector3, radius: float, height: float, tint: Color, cut := 0.0) -> void:
	var n := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = cut
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 8
	c.rings = 0
	n.mesh = c
	n.position = at
	n.material_override = mat(tint)
	parent.add_child(n)


func title(parent: Node3D, at: Vector3, caption: String, size := 38) -> void:
	var banner := Label3D.new()
	banner.text = caption
	banner.font = UIKit.display(700)
	banner.font_size = size
	banner.pixel_size = 0.011
	banner.outline_size = 8
	banner.modulate = Color("#ffdf93")
	banner.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	banner.position = at
	banner.visibility_range_begin = 3.2
	banner.visibility_range_begin_margin = 0.45
	banner.visibility_range_end = 44.0
	parent.add_child(banner)


func wreck(p: Node3D, hull_at: Vector3) -> void:
	var hull := Node3D.new()
	hull.rotation = Vector3(0.05, -0.35, -0.19)
	hull.position = hull_at
	p.add_child(hull)
	box(hull, Vector3(0, 0, 0), Vector3(3.5, 0.38, 12), TIMBER)
	for i in range(6):
		for side: float in [-1.0, 1.0]:
			var h := 0.85 + cos(i * 0.4) * 0.4
			box(hull, Vector3(side * (1.9 - absf(i - 2.5) * 0.20), h * 0.5, -5.0 + i * 2.0),
				Vector3(0.22, h, 2.04), OAK, false, Vector3(0, 0, -side * 0.21))
	var mast := box(hull, Vector3(0.4, 2.0, 1.2), Vector3(0.37, 5.0, 0.37), TIMBER, false, Vector3(0.21, 0, -0.32))
	box(mast, Vector3(0.7, 1.25, 0), Vector3(2.0, 1.2, 0.06), Color("#dbcda8"))
	for i in range(7):
		box(p, Vector3(-3.0 + sin(i * 8.0) * 3.0, -0.10, -3.0 + i * 1.25),
			Vector3(0.36, 0.16, 1.5), OAK, false, Vector3(0, i * 0.86, 0))
	for i in range(4):
		var tint := Color("#666c65").lerp(STONE, float(i) * 0.18)
		cone(p, Vector3(1.4 + i * 2.1, 0.38, 5.5 + sin(i * 2.8)), 0.58 + i * 0.19, 0.65 + i * 0.14, tint, 0.31)
	box(p, Vector3(4.0, 0.05, 3.7), Vector3(0.82, 0.25, 0.92), OAK, false, Vector3(0.08, -0.7, 0.2))


func _house(parent: Node3D, at: Vector3, w: float, depth: float, facing: float) -> void:
	var h := Node3D.new()
	h.position = at
	h.rotation.y = facing
	parent.add_child(h)
	box(h, Vector3(0, 0.34, 0), Vector3(w + 0.2, 0.68, depth + 0.2), STONE, true)
	box(h, Vector3(0, 2.1, 0), Vector3(w, 3.1, depth), PLASTER, true)
	box(h, Vector3(0, 3.30, depth / 2 + 0.065), Vector3(w, 0.26, 0.16), TIMBER)
	box(h, Vector3(0, 0.74, depth / 2 + 0.065), Vector3(w, 0.17, 0.16), TIMBER)
	box(h, Vector3(0, 1.3, depth / 2 + 0.05), Vector3(1.26, 2.35, 0.16), TIMBER)
	for x: float in [-w * 0.28, w * 0.28]:
		box(h, Vector3(x, 2.35, depth / 2 + 0.11), Vector3(0.9, 1.1, 0.13), SLATE)
		box(h, Vector3(x, 2.35, depth / 2 + 0.19), Vector3(0.10, 1.1, 0.06), TIMBER)
	for side: float in [-1.0, 1.0]:
		box(h, Vector3(side * w / 4.0, 4.32, 0), Vector3(w * 0.60, 0.22, depth + 0.75), SLATE,
			false, Vector3(0, 0, -side * 0.38))
		box(h, Vector3(side * (w / 2 - 0.13), 2.2, depth / 2 + 0.06), Vector3(0.25, 3.18, 0.2), TIMBER)
	box(h, Vector3(w * 0.22, 4.30, -depth * 0.20), Vector3(0.85, 2.0, 0.85), STONE)


func town(p: Node3D) -> void:
	# Open timber welcome gate, not a progression barrier.
	for z: float in [-5.15, 1.05]:
		box(p, Vector3(-17.0, 1.87, z), Vector3(0.46, 3.72, 0.46), TIMBER, true)
		box(p, Vector3(-17.0, 0.43, z), Vector3(0.65, 0.87, 0.66), STONE)
		box(p, Vector3(-17.25, 2.71, z), Vector3(0.09, 0.81, 0.46), BLUE)
	box(p, Vector3(-17, 3.69, -2.05), Vector3(0.59, 0.35, 6.75), TIMBER)
	_gate_cap(p)
	# The approach road opens onto a common square; services sit off its edge.
	var paving := StandardMaterial3D.new()
	paving.albedo_texture = load("res://assets/textures/valoria/cobblestone_street_albedo.jpg") as Texture2D
	paving.albedo_color = Color("#d2c5ac")
	paving.uv1_scale = Vector3(10.4, 6.2, 1.0)
	paving.roughness = 0.98
	var square := box(p, Vector3(0, -0.047, -2.4), Vector3(18, 0.15, 16), STONE)
	square.material_override = paving
	var approach := box(p, Vector3(7.55, -0.045, -9.2), Vector3(2.9, 0.15, 4.2), STONE)
	approach.material_override = paving
	way_sign(p, Vector3(-4.6, 0, -3.6), "Settlement Watch")
	_market_stall(p, Vector3(3.0, 0, 7.0), Color("#77413a"))
	_market_stall(p, Vector3(7.8, 0, 8.2), BLUE)
	way_sign(p, Vector3(2.8, 0, 4.8), "Market")
	var cart_source := "res://assets/world/valoria/meshy/cart.glb"
	if ResourceLoader.exists(cart_source):
		var cart := (load(cart_source) as PackedScene).instantiate() as Node3D
		cart.position = Vector3(8.9, 0.04, 7.4)
		cart.rotation.y = -0.48
		cart.scale = Vector3.ONE * 0.77
		p.add_child(cart)
	for i in range(3):
		var x := 5.6 + float(i) * 0.69
		box(p, Vector3(x, 0.33, 6.15), Vector3(0.54, 0.67, 0.49), OAK)
		box(p, Vector3(x, 0.57, 6.15), Vector3(0.56, 0.068, 0.50), TIMBER)
	for x: float in [-19.0, 19.0]:
		box(p, Vector3(x, 1.5, -7), Vector3(0.18, 3, 0.18), TIMBER)
		box(p, Vector3(x + 0.38, 2.38, -7), Vector3(0.62, 1.05, 0.08), BLUE)
	cone(p, Vector3(6.4, 0.54, -2.0), 1.42, 1.09, STONE, 1.42)
	cone(p, Vector3(6.4, 1.10, -2.0), 1.13, 0.05, Color("#435c60"), 1.13)
	for side: float in [-1.0, 1.0]:
		box(p, Vector3(6.4 + side * 0.96, 1.48, -2.0), Vector3(0.14, 2.12, 0.14), TIMBER)
	box(p, Vector3(6.4, 2.53, -2.0), Vector3(2.21, 0.15, 0.20), TIMBER)
	box(p, Vector3(6.4, 1.94, -2.0), Vector3(0.06, 1.03, 0.06), Color("#706957"))
	for i in range(3):
		var at := Vector3(-10.4 + i * 9.6, 0, 4.7)
		box(p, at + Vector3.UP, Vector3(0.19, 2.0, 0.19), TIMBER)
		box(p, at + Vector3.UP * 2.1, Vector3(0.26, 0.31, 0.22), Color("#d9a86e"))


func _gate_cap(p: Node3D) -> void:
	box(p, Vector3(-17.0, 3.91, -2.05), Vector3(0.80, 0.12, 6.95), SLATE)
	title(p, Vector3(-17.32, 4.36, -2.05), "Western Landing", 36)


func _market_stall(p: Node3D, at: Vector3, stripe: Color) -> void:
	for x: float in [-1.45, 1.45]:
		for z: float in [-0.81, 0.81]:
			box(p, at + Vector3(x, 1.21, z), Vector3(0.12, 2.53, 0.12), TIMBER)
	box(p, at + Vector3(0, 0.88, -0.08), Vector3(2.80, 0.19, 1.22), OAK)
	for i in range(8):
		box(p, at + Vector3(-1.46 + i * 0.42, 2.49, 0), Vector3(0.42, 0.09, 2.15),
			stripe if i % 2 == 0 else Color("#d3c1a0"), false, Vector3(-0.19, 0, 0))


func forge(p: Node3D) -> void:
	var offset := Vector3(0, 0, 2.0)
	_market_stall(p, offset, SLATE)
	box(p, offset + Vector3(1.8, 0.53, -0.12), Vector3(1.02, 1.05, 0.86), STONE)
	box(p, offset + Vector3(1.8, 1.06, -0.12), Vector3(0.85, 0.10, 0.70), Color("#bc653a"))
	for i in range(4):
		box(p, offset + Vector3(1.49 + i * 0.19, 1.15, -0.12),
			Vector3(0.17, 0.12, 0.33), Color("#d99355"), false, Vector3(0, 0.25 * i, 0))
	var fire := OmniLight3D.new()
	fire.position = offset + Vector3(1.8, 1.35, -0.12)
	fire.light_color = Color("#ffab64")
	fire.light_energy = 1.30
	fire.omni_range = 5.0
	p.add_child(fire)
	cone(p, offset + Vector3(-0.75, 0.32, 0.0), 0.32, 0.67, OAK, 0.27)
	box(p, offset + Vector3(-0.75, 0.76, 0.0), Vector3(0.65, 0.22, 0.26), Color("#444a51"))
	box(p, offset + Vector3(-0.76, 0.90, 0.0), Vector3(0.88, 0.12, 0.32), Color("#626773"))
	title(p, offset + Vector3(0, 3.16, 0), "Forge", 35)


func gathering_prop(p: Node3D, kind: String) -> void:
	if kind == "wood":
		for i in range(3):
			var log_mesh := CylinderMesh.new()
			log_mesh.height = 1.58 - i * 0.20
			log_mesh.top_radius = 0.22 - i * 0.032
			log_mesh.bottom_radius = log_mesh.top_radius + 0.018
			log_mesh.radial_segments = 7
			var n := MeshInstance3D.new()
			n.mesh = log_mesh
			n.material_override = mat(OAK.darkened(float(i) * 0.09))
			n.rotation_degrees = Vector3(88, i * 19 - 18, 4)
			n.position = Vector3(float(i) * 0.31 - 0.35, 0.20, float(i) * 0.13)
			p.add_child(n)
			box(p, n.position - Vector3(0, 0.02, 0.69 - i * 0.10),
				Vector3(0.22, 0.23, 0.06), Color("#c59d65"))
	else:
		for i in range(5):
			cone(p, Vector3(cos(i * 2.7) * 0.60, 0.19 + 0.06 * i, sin(i * 2.7) * 0.50),
				0.50 - i * 0.032, 0.43 + 0.095 * i, STONE.darkened(float(i) * 0.08), 0.20)
		if kind == "ore":
			for i in range(3):
				box(p, Vector3(-0.28 + i * 0.26, 0.36 + i * 0.055, -0.36),
					Vector3(0.45, 0.085, 0.13), Color("#a9633f"), false, Vector3(0.33, -0.42 * i, -0.60))


func shrine(p: Node3D) -> void:
	cone(p, Vector3(0, 0.27, 0), 2.4, 0.54, STONE, 2.4)
	cone(p, Vector3(0, 0.70, 0), 1.64, 0.36, STONE, 1.64)
	for x: float in [-1.21, 1.21]:
		box(p, Vector3(x, 1.79, 0), Vector3(0.40, 2.2, 0.45), STONE)
	box(p, Vector3(0, 2.95, 0), Vector3(2.92, 0.37, 0.55), STONE)
	box(p, Vector3(0, 2.08, 0), Vector3(0.48, 0.48, 0.48), Color("#86cfc7"),
		false, Vector3(0.56, 0.51, 0.58))
	var glow := OmniLight3D.new()
	glow.position.y = 2.0
	glow.light_color = Color("#8ce8ce")
	glow.light_energy = 1.14
	glow.omni_range = 4.0
	p.add_child(glow)
	title(p, Vector3(0, 3.92, 0), "Waystone Shrine")


func fort(p: Node3D) -> void:
	for z: float in [-10.0, 10.0]:
		for x: float in [-9.4, 9.4]:
			box(p, Vector3(x, 2.2, z), Vector3(4.5, 4.6, 4.5), STONE, true)
			for offset: float in [-1.6, 0.0, 1.6]:
				box(p, Vector3(x + offset, 4.76, z - 1.92), Vector3(0.85, 0.85, 0.65), STONE)
				box(p, Vector3(x + offset, 4.76, z + 1.92), Vector3(0.85, 0.85, 0.65), STONE)
		box(p, Vector3(0, 1.35, z), Vector3(17, 2.7, 0.65), STONE, true)
	box(p, Vector3(9.5, 1.35, 0), Vector3(0.65, 2.7, 17), STONE, true)
	for z: float in [-6.85, 6.85]:
		box(p, Vector3(-9.5, 1.35, z), Vector3(0.65, 2.7, 5.5), STONE, true)
	box(p, Vector3(-9.5, 3.5, 0), Vector3(1.1, 0.58, 8.3), TIMBER)
	box(p, Vector3(1.8, 2.0, 0), Vector3(0.16, 4.0, 0.16), TIMBER)
	box(p, Vector3(1.8, 3.05, 0.72), Vector3(0.12, 1.36, 1.42), BLUE)
	title(p, Vector3(-10, 5.2, 0), "Coastal Fort")


func way_sign(p: Node3D, at: Vector3, label: String) -> void:
	box(p, at + Vector3(0, 0.70, 0), Vector3(0.18, 1.45, 0.18), TIMBER)
	box(p, at + Vector3(0, 1.25, 0), Vector3(1.3, 0.30, 0.13), OAK)
	title(p, at + Vector3(0, 1.9, 0), label, 29)


func pine(p: Node3D, at: Vector3, scale_by: float) -> void:
	cone(p, at + Vector3.UP * 0.9 * scale_by, 0.17 * scale_by, 1.8 * scale_by, TIMBER, 0.12 * scale_by)
	cone(p, at + Vector3.UP * 2.65 * scale_by, 1.28 * scale_by, 3.15 * scale_by, Color("#324d43"))
	cone(p, at + Vector3.UP * 3.62 * scale_by, 0.93 * scale_by, 2.5 * scale_by, Color("#3b5747"))


## The fallen ship's sail is easy to pick out against the pale rocks.
func sail_marker(p: Node3D, tall: bool) -> void:
	var stack := Color("#77786b")
	cone(p, Vector3(0, 0.24, 0), 0.62, 0.49, stack, 0.48)
	cone(p, Vector3(-0.08, 0.57, 0.04), 0.43, 0.23, STONE, 0.24)
	cone(p, Vector3(-0.01, 0.75, 0.04), 0.27, 0.16, stack, 0.14)
	var height := 2.12 if tall else 1.51
	box(p, Vector3(0, height * 0.45, 0.0), Vector3(0.13, height, 0.13), TIMBER,
		false, Vector3(0, 0, -0.075))
	var cloth := Color("#a43a39")
	box(p, Vector3(0.28, height * 0.84, 0.11), Vector3(0.61, 0.29, 0.06), cloth,
		false, Vector3(0, -0.20, -0.29))
	box(p, Vector3(0.60, height * 0.77, 0.20), Vector3(0.30, 0.24, 0.06), cloth,
		false, Vector3(0, 0.38, -0.35))


func cold_camp(p: Node3D) -> void:
	for i in range(8):
		var angle := float(i) * TAU / 8.0
		cone(p, Vector3(cos(angle) * 0.63, 0.13, sin(angle) * 0.63), 0.22, 0.23, STONE, 0.12)
	cone(p, Vector3(0, 0.046, 0), 0.52, 0.11, Color("#4c453a"), 0.46)
	box(p, Vector3(0, 0.14, 0), Vector3(0.87, 0.13, 0.12), TIMBER, false, Vector3(0, 0.46, 0))
	box(p, Vector3(0.06, 0.24, 0.1), Vector3(0.77, 0.11, 0.13), Color("#433f37"), false, Vector3(0, -0.51, 0))
	box(p, Vector3(0.49, 0.06, 1.39), Vector3(0.57, 0.13, 0.91), Color("#9e8158"),
		false, Vector3(0, -0.47, 0))


func bootprint(p: Node3D, at: Vector3, yaw: float) -> void:
	# Separate heel and toe, so they look directional from either side of the trail.
	var print_color := Color("#625a43")
	var toe := Vector3(-sin(yaw), 0, -cos(yaw)) * 0.123
	box(p, at + toe, Vector3(0.18, 0.035, 0.23), print_color, false, Vector3(0, yaw, 0))
	box(p, at - toe, Vector3(0.14, 0.034, 0.15), print_color, false, Vector3(0, yaw, 0))


## An abandoned lean-to just above the switchback, with a campfire and a supply chest.
func ridge_camp(p: Node3D, looted: bool) -> Node3D:
	var fire := Node3D.new()
	fire.position = Vector3(-1.55, 0, 0.42)
	p.add_child(fire)
	cold_camp(fire)
	var canvas := Color("#877453")
	for z: float in [-1.1, 1.1]:
		box(p, Vector3(2.16, 1.03, z), Vector3(0.11, 2.06, 0.11), TIMBER)
		box(p, Vector3(3.56, 0.43, z), Vector3(0.10, 0.86, 0.10), TIMBER)
	box(p, Vector3(2.89, 1.40, 0.0), Vector3(1.99, 0.08, 2.54), canvas,
		false, Vector3(0, 0, -0.68))
	box(p, Vector3(0, 0.24, 0), Vector3(0.93, 0.48, 0.54), OAK)
	for x: float in [-0.33, 0.33]:
		box(p, Vector3(x, 0.24, -0.27), Vector3(0.09, 0.48, 0.06), TIMBER)
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.48, 0.27)
	p.add_child(lid)
	box(lid, Vector3(0, 0, -0.27), Vector3(0.98, 0.13, 0.55), OAK)
	box(lid, Vector3(0, -0.018, -0.54), Vector3(0.15, 0.20, 0.045), GOLD)
	lid.rotation.x = 1.18 if looted else 0.0
	return lid


func housing_plot(p: Node3D, first: bool) -> void:
	box(p, Vector3(0, 0.055, 0), Vector3(4.52, 0.12, 3.86), Color("#80786b"))
	for x: float in [-2.10, 2.10]:
		for z: float in [-1.80, 1.80]:
			box(p, Vector3(x, 0.37, z), Vector3(0.16, 0.59, 0.16), TIMBER)
	if first:
		way_sign(p, Vector3(-3.05, 0, -1.35), "Housing lane · planned")
