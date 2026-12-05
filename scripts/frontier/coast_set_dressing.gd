extends RefCounted
## Existing painted Valoria pieces, fitted to the pilot's playable footprints.
## Closed facades and interior dressing never replace the service colliders.
const KitBuilding = preload("res://scripts/world/kit_building.gd")
const River = preload("res://scripts/frontier/coast_river.gd")
const Ground = preload("res://scripts/frontier/territory_ground.gd")
const Kit = preload("res://scripts/frontier/coast_landmarks.gd")
const KIT_PATH := "res://assets/world/valoria/meshy/%s.glb"
const NPC_PATH := "res://assets/characters/npcs/%s_v01.glb"
const STREET := [
	["banner_pole", 130, -12.4, 5.1, 3.5],
	["banner_pole", 130, -3.9, 5.1, 3.5],
	["sacks", 135.8, -2.9, 0.72, 0.3],
	["barrel", 132.8, -13.1, 0.83, 0.3],
	["barrel", 131.6, -13.1, 0.71, -0.4],
	["cart", 141.8, -0.5, 1.47, -0.64],
	["crate", 153.5, -15.5, 0.65, 0.26],
	["sacks", 154.8, -15.5, 0.69, 1.0],
	["notice_board", 155.1, -12.3, 2.38, 0.09],
	["tavern_bench", 137, 3.2, 0.72, 0.23],
	["fence", 135.8, 8, 1.16, 0.16],
	["fence", 134.7, 10.2, 1.16, 1.32],
	["fence", 153.1, 23.1, 1.10, 0.1],
	["fence", 160.1, 22.4, 1.08, 0.1],
	["tavern_bench", 177.3, 13.3, 0.86, -0.32],
	["fence", 173.7, 21.7, 1.12, 0.6],
	["barrel", 178, 18.5, 0.73, 0.0],
	["workbench", 165.9, -25.7, 1.48, 0.13],
	["quench_trough", 169.4, -22.8, 0.90, 0.26],
	["weapon_rack", 160.5, -25.4, 1.64, -0.18],
	["cart", 185.3, -15.2, 1.55, 0.55],
	["sacks", 181.8, -21.6, 0.72, -0.9],
	["banner_pole", 174.0, -10.2, 4.1, 1.57],
	["banner_pole", 174.0, -3.8, 4.1, 1.57],
	["barrel", 203.3, -22, 0.82, 0.0],
	["crate", 202.6, -23.7, 0.68, -0.45],
]
const PEOPLE := [
	["brenn", 126.7, -4.3, -1.26],
	["willa", 160.0, 1.43, PI],
	["bram", 161.8, -22.1, 0.40],
	["marta", 176.4, -22.8, 0.03],
	["tobin", 176.6, 12.7, -1.1],
	["oswin", 135.6, -12.1, -0.2],
	["vance", 205.9, -19.1, -1.4],
]
const BANK := [
	["rock_a", 119.6, 10.8, 2.95, 0.75],
	["rock_b", 122.1, 10.2, 3.30, -0.6],
	["rock_c", 118.3, 8.0, 1.44, 1.23],
	["rock_a", 114.2, 4.6, 1.22, 0.2],
	["rock_b", 120.7, 1.0, 1.05, -0.3],
	["rock_a", 113.2, -16.2, 1.37, 0.35],
	["rock_b", 120.3, -19.3, 1.22, 1.8],
	["rock_c", 111.5, -21, 0.85, -0.3],
	["rock_a", 120.5, -32, 2.10, 0.2],
	["rock_b", 110.9, -44.5, 2.14, 0.17],
	["rock_a", 112.0, -50.2, 2.45, -0.5],
	["pine_a", 111.4, -0.1, 5.4, -0.55],
	["pine_a", 118.9, -29.4, 6.9, 2.47],
	["pine_a", 112.8, -35.1, 7.4, 0.76],
	["oak_a", 121.6, 5.7, 5.55, 0.68],
]
var bounds: Dictionary[String, AABB] = {}
var scenes: Dictionary[String, PackedScene] = {}
var kit: Kit


func _init(art: Kit) -> void:
	kit = art


func prop(parent: Node3D, id: String, at: Vector3, height: float, yaw := 0.0, max_footprint := 0.0) -> bool:
	if not scenes.has(id):
		var path := KIT_PATH % id
		if not ResourceLoader.exists(path):
			return false
		scenes[id] = load(path) as PackedScene
	var model := scenes[id].instantiate() as Node3D
	if not bounds.has(id):
		bounds[id] = KitBuilding.model_aabb(model)
	var box := bounds[id]
	if box.size.y < 0.001:
		model.free()
		return false
	var factor := height / box.size.y
	if max_footprint > 0:
		factor = minf(factor, max_footprint / maxf(box.size.x, box.size.z))
	var center := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var pose := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * factor), at)
	pose.origin -= pose.basis * center
	model.name = "Set_" + id
	model.transform = pose
	parent.add_child(model, true)
	return true


func chunk(parent: Node3D, ground: Ground, key: Vector2i) -> void:
	if key.x == 2 and key.y >= -2 and key.y <= 0:
		_reeds(parent, ground, key)
	for group: Array in [STREET, BANK]:
		for row: Array in group:
			var at := Vector2(row[1], row[2])
			if Ground.key_at(at) == key:
				var pos := Vector3(at.x, ground.surface_height(at) - (0.17 if group == BANK else 0.0), at.y)
				prop(parent, row[0], pos - parent.global_position, row[3], row[4])
	for row: Array in PEOPLE:
		var at := Vector2(row[1], row[2])
		if Ground.key_at(at) != key:
			continue
		var path := NPC_PATH % row[0]
		if not ResourceLoader.exists(path):
			continue
		var person := (load(path) as PackedScene).instantiate() as Node3D
		person.rotation.y = row[3]
		person.position = Vector3(at.x, ground.surface_height(at), at.y) - parent.global_position
		person.name = "Townsperson_" + row[0]
		parent.add_child(person, true)


func _reeds(parent: Node3D, ground: Ground, key: Vector2i) -> void:
	var low := maxf(key.y * River.CHUNK_SIZE, River.MIN_Z + 5.0)
	var high := minf((key.y + 1) * River.CHUNK_SIZE, River.MAX_Z - 2.0)
	if high <= low:
		return
	var count := 0
	var transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 71293 + key.y
	for i in range(34):
		var z := rng.randf_range(low, high)
		if absf(z - River.BRIDGE.y) < 4.1:
			continue
		var x := River.center(z) + (1.0 if i % 2 == 0 else -1.0) * (River.half_width(z) + rng.randf_range(-0.15, 1.4))
		var y := ground.surface_height(Vector2(x, z))
		if y < River.water_y(z) - 0.22 or y > River.water_y(z) + 1.40:
			continue
		for blade in range(4):
			var at := Vector3(x + rng.randf_range(-0.24, 0.24), maxf(y, River.water_y(z) - 0.06),
				z + rng.randf_range(-0.20, 0.20)) - parent.global_position
			var height := rng.randf_range(0.25, 0.66)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.19, 0.19), 0, rng.randf_range(-0.29, 0.29)))
			transforms.append(Transform3D(basis.scaled_local(Vector3(1.0, height, 1.0)),
				at + basis.y * (height * 0.49)))
			count += 1
	if count == 0:
		return
	var blade_mesh := CylinderMesh.new()
	blade_mesh.radial_segments = 4
	blade_mesh.rings = 0
	blade_mesh.height = 1.0
	blade_mesh.top_radius = 0.011
	blade_mesh.bottom_radius = 0.032
	blade_mesh.material = kit.mat(Color("#7e8652"))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = blade_mesh
	batch.instance_count = count
	for i in range(count):
		batch.set_instance_transform(i, transforms[i])
	var reed_patch := MultiMeshInstance3D.new()
	reed_patch.name = "RiverReeds"
	reed_patch.multimesh = batch
	parent.add_child(reed_patch)
