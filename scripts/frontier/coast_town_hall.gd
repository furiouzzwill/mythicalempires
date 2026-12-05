extends RefCounted
## A physically enterable first settlement hall. Local +Z is the open front.
const Kit = preload("res://scripts/frontier/coast_landmarks.gd")
const STONE := Color("#a8a499")
const PLASTER := Color("#cdbb98")
const WOOD := Color("#684a34")
const TRIM := Color("#4b382c")
const ROOF := Color("#384e5e")
const DOORWAY := Color("#aaa392")
const BLUE := Color("#24465d")
const GOLD := Color("#c5a663")
const HALF := Vector2(6.0, 5.0)
const FRONT_STEP := Vector3(0, 0, 6.6)
const THRESHOLD := Vector3(0, 0, 4.85)
const INSIDE_WALK := Vector3(0, 0, 1.75)
const STEWARD := Vector3(0, 0, -2.55)

var kit: Kit
var plank_material: StandardMaterial3D
var stone_material: StandardMaterial3D


func _init(art: Kit) -> void:
	kit = art
	plank_material = make_texture("planks", Vector3(4.7, 3.8, 1.0))
	stone_material = make_texture("stone_block", Vector3(2.3, 1.8, 1.0))


static func make_texture(name: String, tiles: Vector3, tint := Color.WHITE) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/textures/valoria/%s_albedo.jpg" % name) as Texture2D
	material.albedo_color = tint
	material.uv1_scale = tiles
	material.roughness = 0.96
	return material


func build(root: Node3D) -> void:
	var floor_mesh := kit.box(root, Vector3(0, -0.075, 0), Vector3(12.15, 0.20, 10.35), WOOD)
	floor_mesh.material_override = plank_material
	kit.box(root, Vector3(0, -0.04, 5.55), Vector3(4.25, 0.12, 1.08), STONE)
	for side: float in [-1.0, 1.0]:
		_wall(root, Vector3(side * 5.94, 0, 0), Vector2(0.36, 9.96))
		# Only the flanks of the front facade collide; the center is a real doorway.
		_wall(root, Vector3(side * 3.74, 0, 5.0), Vector2(4.37, 0.4))
		kit.box(root, Vector3(side * 1.5, 1.45, 5.18), Vector3(0.34, 2.9, 0.55), DOORWAY)
		kit.box(root, Vector3(side * 5.73, 2.62, 5.14), Vector3(0.32, 5.24, 0.42), TRIM)
		kit.box(root, Vector3(side * 2.83, 4.35, 5.21), Vector3(0.95, 1.39, 0.08), BLUE)
		kit.box(root, Vector3(side * 2.83, 4.48, 5.26), Vector3(0.35, 0.35, 0.05), GOLD,
			false, Vector3(0, 0, PI / 4.0))
		kit.box(root, Vector3(side * 3.05, 6.02, 0), Vector3(6.88, 0.27, 11.12), ROOF,
			false, Vector3(0, 0, -side * 0.45))
		for frame_z: float in [-3.65, -0.4, 2.8]:
			kit.box(root, Vector3(side * 5.78, 2.50, frame_z), Vector3(0.24, 5.0, 0.26), TRIM)
		kit.box(root, Vector3(side * 4.66, 1.32, -1.65), Vector3(0.55, 2.65, 0.28), BLUE)
		kit.box(root, Vector3(side * 4.66, 1.98, -1.47), Vector3(0.40, 0.25, 0.05), GOLD)
		_lantern(root, Vector3(side * 4.70, 2.47, 1.85))
		_lantern(root, Vector3(side * 3.65, 2.45, -3.91))
	_wall(root, Vector3(0, 0, -5), Vector2(12.0, 0.36))
	kit.box(root, Vector3(0, 3.03, 5.0), Vector3(3.1, 0.46, 0.51), TRIM)
	kit.box(root, Vector3(0, 4.27, 5.0), Vector3(3.05, 2.03, 0.40), PLASTER, true)
	kit.box(root, Vector3(0, 5.28, 5.20), Vector3(12.32, 0.24, 0.28), TRIM)
	kit.box(root, Vector3(0, 5.45, 5.04), Vector3(9.4, 0.51, 0.30), WOOD)
	kit.box(root, Vector3(0, 5.92, 5.04), Vector3(6.9, 0.44, 0.28), WOOD)
	kit.box(root, Vector3(0, 6.34, 5.04), Vector3(4.6, 0.42, 0.27), WOOD)
	kit.box(root, Vector3(0, 6.73, 5.04), Vector3(2.82, 0.40, 0.27), WOOD)
	kit.box(root, Vector3(0, 7.25, 0), Vector3(0.25, 0.23, 11.20), TRIM)
	for z: float in [-3.75, -1.10, 1.80, 4.25]:
		kit.box(root, Vector3(0, 4.87, z), Vector3(11.80, 0.32, 0.30), TRIM)
	kit.box(root, Vector3(0, 5.29, 0), Vector3(11.76, 0.15, 9.83), WOOD)
	_lantern(root, Vector3(1.95, 2.36, 5.50))
	_lantern(root, Vector3(-1.95, 2.36, 5.50))
	kit.title(root, Vector3(0, 3.65, 5.59), "Town Hall", 47)
	_furniture(root)
	_steward(root)


func _wall(root: Node3D, at: Vector3, footprint: Vector2) -> void:
	var stone := kit.box(root, at + Vector3(0, 0.73, 0),
		Vector3(footprint.x, 1.46, footprint.y), STONE, true)
	stone.material_override = stone_material
	kit.box(root, at + Vector3(0, 3.30, 0),
		Vector3(footprint.x, 3.70, footprint.y), PLASTER, true)
	kit.box(root, at + Vector3(0, 1.47, 0),
		Vector3(footprint.x + 0.13, 0.18, footprint.y + 0.13), TRIM)


func _furniture(root: Node3D) -> void:
	var rug := Color("#513e38")
	kit.box(root, Vector3(0, 0.04, 0.82), Vector3(2.82, 0.06, 5.32), rug)
	for x: float in [-1.32, 1.32]:
		kit.box(root, Vector3(x, 0.076, 0.82), Vector3(0.07, 0.026, 5.19), GOLD)
	# Council table off the main aisle. Keep the center walkable from entrance to steward.
	kit.box(root, Vector3(3.55, 0.91, -2.4), Vector3(3.35, 0.20, 1.08), WOOD, true)
	for x: float in [2.23, 4.87]:
		kit.box(root, Vector3(x, 0.42, -2.4), Vector3(0.22, 0.84, 0.77), TRIM)
	kit.box(root, Vector3(3.55, 1.02, -2.33), Vector3(0.84, 0.043, 0.51), Color("#dbc292"),
		false, Vector3(0, 0.18, 0))
	kit.box(root, Vector3(-4.18, 0.53, -2.95), Vector3(1.83, 1.05, 0.52), WOOD, true)
	kit.box(root, Vector3(-4.18, 1.59, -3.25), Vector3(2.30, 1.19, 0.10), TRIM)
	for i in range(4):
		kit.box(root, Vector3(-5.01 + i * 0.53, 1.60, -3.17), Vector3(0.32, 0.47, 0.028), Color("#ddd2ad"),
			false, Vector3(0, 0, 0.09 - i * 0.064))
	for side: float in [-1.0, 1.0]:
		kit.box(root, Vector3(side * 4.26, 0.46, 1.44), Vector3(0.58, 0.14, 2.06), WOOD, true)
		kit.box(root, Vector3(side * 4.26, 0.23, 0.69), Vector3(0.42, 0.45, 0.18), TRIM)
		kit.box(root, Vector3(side * 4.26, 0.23, 2.18), Vector3(0.42, 0.45, 0.18), TRIM)


func _steward(root: Node3D) -> void:
	var source := "res://assets/characters/npcs/oswin_v01.glb"
	if ResourceLoader.exists(source):
		var model := (load(source) as PackedScene).instantiate() as Node3D
		model.position = STEWARD
		root.add_child(model)
	kit.title(root, STEWARD + Vector3.UP * 2.32, "Town Steward", 35)


func _lantern(root: Node3D, local: Vector3) -> void:
	kit.box(root, local - Vector3.UP * 0.20, Vector3(0.25, 0.30, 0.25), TRIM)
	var glass := kit.box(root, local, Vector3(0.20, 0.30, 0.20), Color("#e9ae62"))
	var light_glass := StandardMaterial3D.new()
	light_glass.albedo_color = Color("#efb970")
	light_glass.emission_enabled = true
	light_glass.emission = Color("#eb963c")
	light_glass.emission_energy_multiplier = 0.7
	glass.material_override = light_glass
	var light := OmniLight3D.new()
	light.position = local
	light.light_color = Color("#f3b470")
	light.light_energy = 0.78
	light.omni_range = 6.0
	root.add_child(light)
