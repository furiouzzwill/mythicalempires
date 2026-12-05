extends RefCounted
## Shared, walk-in shells for Western Landing. Local +Z is the doorway.
const Kit = preload("res://scripts/frontier/coast_landmarks.gd")
const Hall = preload("res://scripts/frontier/coast_town_hall.gd")
const WOOD := Color("#72543f")
const BEAM := Color("#463228")
const PLASTER := Color("#aa9579")
const STONE := Color("#8d8c80")
const BLUE := Color("#3a5260")
const TAN := Color("#a67750")
const HOME_HALF := Vector2(2.28, 2.08)
const TAVERN_HALF := Vector2(4.34, 3.78)
const TRADE_HALF := Vector2(3.46, 3.00)
const HOUSE_ROOF := [Color("#3a5260"), Color("#614b45"), Color("#50584b"), Color("#4f5360")]
const TAVERN_COUNTER := Vector3(0, 0, -1.35)
const TRADE_COUNTER := Vector3(-1.72, 0, -0.95)
const STORAGE_CRATE := Vector3(1.75, 0, -0.95)
var kit: Kit
var boards: StandardMaterial3D
var masonry: StandardMaterial3D


func _init(art: Kit) -> void:
	kit = art
	boards = Hall.make_texture("planks", Vector3(3.0, 2.6, 1.0))
	masonry = Hall.make_texture("stone_block", Vector3(2.2, 1.35, 1.0), Color("#a69b86"))


func house(p: Node3D, index: int, label: String) -> void:
	var roof_color: Color = HOUSE_ROOF[index % HOUSE_ROOF.size()]
	var wall_height := [3.15, 3.5, 4.25, 3.3]
	_shell(p, HOME_HALF, wall_height[index], roof_color)
	var chimney := Vector3(1.46, wall_height[index] + 0.34, -1.15)
	kit.box(p, chimney, Vector3(0.55, 2.17, 0.59), STONE)
	kit.box(p, chimney + Vector3.UP * 1.04, Vector3(0.72, 0.20, 0.75), STONE.darkened(0.18))
	if index == 2:
		kit.box(p, Vector3(0, 3.11, 2.16), Vector3(1.52, 0.89, 0.17), BEAM)
		kit.box(p, Vector3(0, 3.11, 2.26), Vector3(1.23, 0.67, 0.07), Color("#b7935e"))
	kit.box(p, Vector3(0, -0.02, 2.63), Vector3(3.17, 0.14, 1.04), WOOD)
	kit.box(p, Vector3(0, 2.49, 2.58), Vector3(3.39, 0.15, 1.45), roof_color,
		false, Vector3(0.16, 0, 0))
	for side: float in [-1.0, 1.0]:
		kit.box(p, Vector3(side * 1.5, 1.19, 2.93), Vector3(0.105, 2.38, 0.105), BEAM)
		_planter(p, Vector3(side * 1.53, 0.83, 2.15), index)
	_lantern(p, Vector3(0.98, 1.94, 2.21))
	var x := float(index % 2) * 0.30
	kit.box(p, Vector3(-1.44, 0.29, -0.55), Vector3(0.75, 0.60, 1.75), WOOD, true)
	kit.box(p, Vector3(-1.44, 0.62, -0.70), Vector3(0.71, 0.15, 1.42), Color("#777d71"))
	kit.box(p, Vector3(-1.44, 0.74, -1.23), Vector3(0.59, 0.10, 0.32), PLASTER)
	kit.box(p, Vector3(1.43, 0.72, -0.78 + x), Vector3(0.66, 0.13, 0.72), WOOD)
	for z: float in [-1.04, -0.53]:
		kit.box(p, Vector3(1.43, 0.34, z + x), Vector3(0.38, 0.69, 0.13), BEAM)
	_crate(p, Vector3(1.59, 0, 1.24))
	_lantern(p, Vector3(1.58, 1.97, -1.72))
	kit.title(p, Vector3(0, 3.02, 2.37), label, 28)


func tavern(p: Node3D) -> void:
	_shell(p, TAVERN_HALF, 4.35, Color("#564b43"))
	_lantern(p, Vector3(-2.68, 2.32, 4.09))
	_lantern(p, Vector3(2.68, 2.32, 4.09))
	kit.title(p, Vector3(0, 3.08, 3.94), "The Wayfarer's Rest", 37)
	kit.box(p, Vector3(0, 0.54, -1.98), Vector3(5.45, 1.12, 0.60), WOOD, true)
	kit.box(p, Vector3(0, 1.11, -1.98), Vector3(5.70, 0.14, 0.77), BEAM)
	for x: float in [-2.50, 2.50]:
		kit.box(p, Vector3(x, 0.77, 0.27), Vector3(1.16, 0.13, 1.41), WOOD, true)
		kit.box(p, Vector3(x, 0.37, 0.27), Vector3(0.41, 0.74, 0.47), BEAM)
		kit.box(p, Vector3(x, 0.45, 1.45), Vector3(0.74, 0.14, 0.31), WOOD)
		kit.box(p, Vector3(x, 0.45, -0.90), Vector3(0.74, 0.14, 0.31), WOOD)
		_lantern(p, Vector3(x, 2.20, -2.91))
	_barrel(p, Vector3(3.52, 0, -2.77))
	_prop(p, "bram_v01", Vector3(0, 0, -2.65))
	kit.title(p, Vector3(0, 2.45, -2.65), "Innkeeper", 29)


func trading_post(p: Node3D) -> void:
	_shell(p, TRADE_HALF, 3.75, BLUE)
	kit.title(p, Vector3(0, 2.96, 3.18), "Trading Post & Storage", 34)
	kit.box(p, Vector3(-1.62, 0.51, -1.47), Vector3(2.49, 1.01, 0.53), WOOD, true)
	kit.box(p, Vector3(-1.62, 1.01, -1.47), Vector3(2.65, 0.16, 0.70), BEAM)
	kit.box(p, Vector3(-1.45, 1.12, -1.45), Vector3(0.53, 0.08, 0.26), PLASTER)
	kit.box(p, Vector3(1.63, 0.83, -2.45), Vector3(2.03, 1.66, 0.56), BEAM)
	for i in range(3):
		kit.box(p, Vector3(1.02 + i * 0.61, 0.54 + i * 0.33, -2.09), Vector3(0.43, 0.29, 0.31), TAN)
	_crate(p, Vector3(2.20, 0, -1.36))
	_lantern(p, Vector3(2.84, 2.33, -2.38))
	_prop(p, "marta_v01", Vector3(-1.68, 0, -2.05))
	kit.title(p, Vector3(2.0, 1.91, -1.48), "Storage", 27)


func tannery(p: Node3D) -> void:
	kit.title(p, Vector3(0, 3.04, 0.36), "Tannery", 35)
	for x: float in [-2.15, 2.15]:
		for z: float in [-1.9, 1.15]:
			kit.box(p, Vector3(x, 1.24, z), Vector3(0.14, 2.5, 0.14), BEAM)
	kit.box(p, Vector3(0, 2.47, -0.39), Vector3(4.65, 0.13, 3.46), Color("#7c755f"),
		false, Vector3(0.14, 0, 0))
	for x: float in [-1.3, 1.2]:
		kit.cone(p, Vector3(x, 0.28, -1.05), 0.58, 0.57, WOOD, 0.66)
		kit.cone(p, Vector3(x, 0.56, -1.05), 0.51, 0.05, Color("#55554a"), 0.53)
	for x: float in [-1.6, 1.6]:
		kit.box(p, Vector3(x, 1.13, -1.89), Vector3(0.11, 2.25, 0.11), BEAM)
	kit.box(p, Vector3(0, 2.17, -1.89), Vector3(3.27, 0.14, 0.12), BEAM)
	for x: float in [-1.05, 0.0, 1.05]:
		kit.box(p, Vector3(x, 1.52, -1.84), Vector3(0.71, 1.25, 0.06), TAN,
			false, Vector3(0, 0, x * 0.077))
	kit.box(p, Vector3(0.25, 0.045, 1.26), Vector3(3.45, 0.12, 0.42), STONE)
	kit.box(p, Vector3(0.25, 0.11, 1.26), Vector3(3.23, 0.04, 0.12), Color("#4d4f47"))
	_barrel(p, Vector3(2.69, 0, -0.75))
	_crate(p, Vector3(-2.56, 0, 0.65))


func village_green(p: Node3D) -> void:
	kit.cone(p, Vector3(0, 0.12, 0), 2.05, 0.24, STONE, 2.10)
	kit.cone(p, Vector3(0, 0.57, 0), 1.23, 0.94, STONE, 1.20)
	kit.cone(p, Vector3(0, 1.06, 0), 0.98, 0.03, Color("#455e5f"), 0.98)
	for x: float in [-1.01, 1.01]:
		kit.box(p, Vector3(x, 1.65, 0), Vector3(0.16, 2.2, 0.16), BEAM)
		kit.box(p, Vector3(x * 0.65, 2.80, 0), Vector3(1.5, 0.13, 1.35), BLUE, false,
			Vector3(0, 0, -signf(x) * 0.47))
	kit.box(p, Vector3(0, 2.25, 0), Vector3(2.16, 0.13, 0.19), BEAM)
	kit.box(p, Vector3(0, 1.85, 0), Vector3(0.045, 0.79, 0.045), TAN)
	kit.cone(p, Vector3(0, 1.41, 0), 0.22, 0.26, WOOD, 0.18)
	for at: Vector3 in [Vector3(-3.3, 0, 1.2), Vector3(2.3, 0, -2.2)]:
		kit.box(p, at + Vector3.UP * 0.49, Vector3(1.8, 0.15, 0.49), WOOD)
		for x: float in [-0.66, 0.66]:
			kit.box(p, at + Vector3(x, 0.20, 0), Vector3(0.22, 0.44, 0.38), STONE)
	_planter(p, Vector3(-2.55, 0.14, -1.5), 1)
	_planter(p, Vector3(2.55, 0.14, 1.5), 0)
	kit.box(p, Vector3(0, 0.43, 0), Vector3(1.73, 0.87, 1.73), STONE, true).visible = false


func merchant_front(p: Node3D, label: String, palette: int) -> void:
	# Closed scenery, not another rentable or interactable property.
	var roof: Color = HOUSE_ROOF[palette]
	kit.box(p, Vector3(0, 1.67, 0), Vector3(5.5, 3.4, 3.75), PLASTER, true)
	kit.box(p, Vector3(0, 0.31, 0), Vector3(5.62, 0.73, 3.87), STONE)
	for side: float in [-1.0, 1.0]:
		kit.box(p, Vector3(side * 1.38, 3.94, 0), Vector3(3.19, 0.18, 4.38), roof,
			false, Vector3(0, 0, -side * 0.40))
		kit.box(p, Vector3(side * 2.56, 1.97, 1.94), Vector3(0.19, 2.4, 0.12), BEAM)
		kit.box(p, Vector3(side * 1.62, 1.64, 1.94), Vector3(0.75, 0.74, 0.10), BLUE)
		_planter(p, Vector3(side * 1.62, 1.19, 2.11), palette)
	kit.box(p, Vector3(0, 2.83, 1.94), Vector3(5.4, 0.18, 0.15), BEAM)
	kit.box(p, Vector3(0, 1.06, 1.96), Vector3(1.12, 2.08, 0.11), WOOD)
	kit.box(p, Vector3(0, 2.56, 2.54), Vector3(2.85, 0.13, 1.42), roof,
		false, Vector3(0.18, 0, 0))
	_lantern(p, Vector3(0.92, 2.05, 2.02))
	if label != "":
		kit.title(p, Vector3(0, 3.22, 2.07), label, 26)


func fence(p: Node3D) -> void:
	for x: float in [-1.5, 1.5]:
		kit.box(p, Vector3(x, 0.55, 0), Vector3(0.16, 1.16, 0.16), BEAM)
	for y: float in [0.42, 0.82]:
		kit.box(p, Vector3(0, y, 0), Vector3(3.10, 0.13, 0.12), WOOD)


func _shell(p: Node3D, half: Vector2, height: float, roof: Color) -> void:
	var floor_mesh := kit.box(p, Vector3(0, -0.04, 0), Vector3(half.x * 2.0, 0.14, half.y * 2.0), WOOD)
	floor_mesh.material_override = boards
	var door_width := 1.53 if half.x < 2.5 else 2.27
	var flank := half.x - door_width * 0.5
	for side: float in [-1.0, 1.0]:
		_wall(p, Vector3(side * half.x, 0, 0), Vector2(0.25, half.y * 2.0), height)
		_wall(p, Vector3(side * (half.x + door_width * 0.5) * 0.5, 0, half.y),
			Vector2(flank, 0.24), height)
		kit.box(p, Vector3(side * half.x * 0.54, 1.65, half.y + 0.15), Vector3(0.57, 0.68, 0.07), BLUE)
		kit.box(p, Vector3(side * half.x * 0.54, 1.65, half.y + 0.21), Vector3(0.07, 0.68, 0.055), BEAM)
		kit.box(p, Vector3(side * (door_width * 0.50 + 0.02), 1.10, half.y + 0.12), Vector3(0.16, 2.20, 0.25), BEAM)
		kit.box(p, Vector3(side * half.x * 0.51, height + half.x * 0.23, 0),
			Vector3(half.x * 1.17, 0.19, half.y * 2.0 + 0.56), roof, false, Vector3(0, 0, -side * 0.42))
	_wall(p, Vector3(0, 0, -half.y), Vector2(half.x * 2.0, 0.26), height)
	kit.box(p, Vector3(0, (height + 2.28) * 0.5, half.y),
		Vector3(door_width, height - 2.28, 0.24), PLASTER, true)
	kit.box(p, Vector3(0, 2.27, half.y + 0.09), Vector3(door_width + 0.22, 0.14, 0.27), BEAM)
	kit.box(p, Vector3(0, height + half.x * 0.45, 0),
		Vector3(0.17, 0.16, half.y * 2.0 + 0.62), BEAM)

	var fronts := SurfaceTool.new()
	fronts.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var z := side * half.y
		var left := Vector3(-side * half.x, height, z)
		var right := Vector3(side * half.x, height, z)
		var crest := Vector3(0, height + half.x * 0.43, z)
		for vertex: Vector3 in [left, crest, right]:
			fronts.set_normal(Vector3(0, 0, side))
			fronts.add_vertex(vertex)
		kit.box(p, Vector3(0, height - 0.04, z), Vector3(half.x * 2.0, 0.18, 0.25), BEAM)
		for x: float in [-0.92, 0.92]:
			var edge := x * (half.x - 0.12)
			var h := height - 0.62
			kit.box(p, Vector3(edge, 0.62 + h * 0.5, z + side * 0.14), Vector3(0.18, h, 0.13), BEAM)
		if half.x > 3.0:
			var attic := Vector3(0, height + 0.55, z + side * 0.10)
			kit.box(p, attic, Vector3(0.74, 0.72, 0.12), BEAM)
			kit.box(p, attic + Vector3(0,0,side * 0.075), Vector3(0.51, 0.52, 0.05), BLUE)
			kit.box(p, attic + Vector3(0,0,side * 0.1), Vector3(0.07, 0.54, 0.04), WOOD)
	var gable := MeshInstance3D.new()
	gable.mesh = fronts.commit()
	gable.material_override = kit.mat(PLASTER.darkened(0.18))
	p.add_child(gable)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.65 * half.y, 0.65 * half.y]:
			var at := Vector3(side * (half.x + 0.15), 1.75, z)
			kit.box(p, at, Vector3(0.13, 0.80, 0.71), BEAM)
			kit.box(p, at + Vector3(side * 0.071,0,0), Vector3(0.045, 0.60, 0.49), BLUE)
			kit.box(p, at + Vector3(side * 0.10,-0.42,0), Vector3(0.23, 0.13, 0.82), WOOD)
		kit.box(p, Vector3(side * (half.x + 0.13), height - 0.53, 0),
			Vector3(0.15, 0.15, half.y * 2.02), BEAM)


func _wall(p: Node3D, at: Vector3, size: Vector2, height: float) -> void:
	kit.box(p, at + Vector3(0, height / 2.0, 0), Vector3(size.x, height, size.y), PLASTER, true)
	kit.box(p, at + Vector3(0, 0.30, 0), Vector3(size.x + 0.055, 0.62, size.y + 0.055), STONE).material_override = masonry
	kit.box(p, at + Vector3(0, 2.51, 0), Vector3(size.x + 0.10, 0.15, size.y + 0.10), BEAM)


func _prop(p: Node3D, id: String, at: Vector3) -> void:
	var path := "res://assets/characters/npcs/%s.glb" % id
	if ResourceLoader.exists(path):
		var s := (load(path) as PackedScene).instantiate() as Node3D
		s.position = at
		p.add_child(s)


func _crate(p: Node3D, at: Vector3) -> void:
	kit.box(p, at + Vector3.UP * 0.39, Vector3(0.70, 0.78, 0.63), WOOD)
	kit.box(p, at + Vector3.UP * 0.63, Vector3(0.73, 0.10, 0.66), BEAM)


func _barrel(p: Node3D, at: Vector3) -> void:
	kit.cone(p, at + Vector3.UP * 0.37, 0.34, 0.75, WOOD, 0.32)
	kit.cone(p, at + Vector3.UP * 0.60, 0.348, 0.07, BEAM, 0.348)


func _lantern(p: Node3D, at: Vector3) -> void:
	kit.box(p, at, Vector3(0.23, 0.29, 0.23), Color("#efaf66"))
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("#ffc487")
	light.light_energy = 0.78
	light.omni_range = 5.0
	p.add_child(light)


func garden(p: Node3D) -> void:
	for x: float in [-0.89, 0.89]:
		kit.box(p, Vector3(x, 0.11, 0), Vector3(1.62, 0.25, 2.66), WOOD)
		kit.box(p, Vector3(x, 0.22, 0), Vector3(1.43, 0.08, 2.41), Color("#554635"))
		for i in range(6):
			var dx := 0.34 if i % 2 == 0 else -0.32
			var z := -0.82 + float(i / 2) * 0.74
			kit.cone(p, Vector3(x + dx, 0.38, z), 0.23, 0.29, Color("#657745"), 0.08)
			kit.cone(p, Vector3(x + dx, 0.48, z), 0.12, 0.14, Color("#789254"), 0.07)
	_barrel(p, Vector3(-1.44, 0, 1.90))
	kit.box(p, Vector3(0.02, 0.31, 1.72), Vector3(1.41, 0.12, 0.43), BEAM)


func _planter(p: Node3D, at: Vector3, palette: int) -> void:
	kit.box(p, at, Vector3(1.05, 0.23, 0.39), WOOD)
	var blooms := [Color("#ba5d5f"), Color("#d4a64e"), Color("#bd83a2"), Color("#ebd4a0")]
	for i in range(5):
		var x := (float(i) - 2.0) * 0.19
		kit.cone(p, at + Vector3(x, 0.22, 0), 0.136, 0.23, Color("#677e48"), 0.045)
		kit.cone(p, at + Vector3(x, 0.35 + 0.04 * (i % 2), 0.018), 0.07, 0.13,
			blooms[(palette + i / 3) % blooms.size()], 0.056)
