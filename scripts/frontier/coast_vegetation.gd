extends RefCounted
## Deterministic forests streamed with the coastal terrain. Low-poly stand-ins
## fill the slopes; a small budget of the existing painted pines lines the pass.
const Ground = preload("res://scripts/frontier/territory_ground.gd")
const SETS := {
	"pine": "res://assets/world/valoria/pine_a.glb",
	"pine_alt": "res://assets/world/valoria/pine_b.glb",
	"hero_pine": "res://assets/world/valoria/meshy/pine_a.glb",
	"rock": "res://assets/world/valoria/meshy/rock_a.glb",
	"brush": "res://assets/world/valoria/bush_a.glb",
}
var _mesh_parts := {}


func grow(parent: Node3D, ground: Ground, key: Vector2i, is_clear: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) + 61531
	var groups := {}
	var trunk_body := StaticBody3D.new()
	trunk_body.name = "PineTrunks"
	parent.add_child(trunk_body)
	var featured := 0
	# One jittered sample per cell, so density has no random clumps across seams.
	for z in range(8):
		for x in range(8):
			var step_size := float(Ground.CHUNK) / 8.0
			var local := Vector2(x + rng.randf_range(0.13, 0.87), z + rng.randf_range(0.13, 0.87)) * step_size
			var at := Vector2(key * Ground.CHUNK) + local
			var h := ground.surface_height(at)
			var verge := Ground.approach_distance(at)
			var road := ground.trail_distance(at)
			if h < 2.9 or at.x - Ground.shore(at.y) < 32.0 or bool(is_clear.call(at)):
				continue
			if (at.x < 143.0 and verge < 5.4) or road < 6.9:
				continue
			var slope := absf(ground.surface_height(at + Vector2.RIGHT * 1.5) - h) + absf(ground.surface_height(at + Vector2.DOWN * 1.5) - h)
			var woods := smoothstep(28.0, 61.0, at.x) * (1.0 - smoothstep(23.0, 35.0, h))
			var roll := rng.randf()
			var kind := ""
			var size := 1.0
			if slope < 2.25 and roll < woods * 0.70:
				if featured < 11 and at.x >= 38.0 and at.x < 174.0 and verge < 29.0 and rng.randf() < 0.88:
					kind = "hero_pine"
					size = rng.randf_range(0.66, 1.06)
					featured += 1
				else:
					kind = "pine" if rng.randf() < 0.58 else "pine_alt"
					size = rng.randf_range(0.79, 1.50)
			elif slope < 2.8 and roll < woods * 0.89:
				kind = "brush"
				size = rng.randf_range(0.48, 1.11)
			elif h < 45.0 and roll < (0.28 if h > 13.0 else 0.13):
				kind = "rock"
				size = rng.randf_range(0.50, 1.42)
			if kind.is_empty():
				continue
			var pos := Vector3(local.x, h - (0.22 if kind == "rock" else 0.12), local.y)
			var yaw := rng.randf_range(0, TAU)
			var scale_by := Vector3(0.84 if kind == "hero_pine" else 1.0, rng.randf_range(0.92, 1.12), 1.0) * size
			var placement := Transform3D(Basis(Vector3.UP, yaw).scaled(scale_by), pos)
			if not groups.has(kind):
				groups[kind] = []
			groups[kind].append(placement)
			if kind.begins_with("pine") or kind == "hero_pine":
				_add_trunk(trunk_body, pos, size)
	for kind: String in groups:
		_batch(parent, kind, groups[kind])


func _add_trunk(body: StaticBody3D, at: Vector3, size: float) -> void:
	var collider := CollisionShape3D.new()
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.23 * size
	trunk.height = 2.0 * size
	collider.shape = trunk
	collider.position = at + Vector3.UP * size
	body.add_child(collider)


func _batch(parent: Node3D, kind: String, placements: Array) -> void:
	if not _mesh_parts.has(kind):
		var resource := load(SETS[kind]) as PackedScene
		var model := resource.instantiate() as Node3D
		var parts: Array[Dictionary] = []
		_collect(model, Transform3D.IDENTITY, parts)
		model.free()
		if kind == "pine" or kind == "pine_alt":
			for part: Dictionary in parts:
				var duplicate := (part.mesh as Mesh).duplicate() as Mesh
				for i in range(duplicate.get_surface_count()):
					var src := duplicate.surface_get_material(i) as StandardMaterial3D
					if src:
						var mat := src.duplicate() as StandardMaterial3D
						var tint := src.albedo_color
						mat.albedo_color = Color("#3e5843") if tint.g > tint.r * 1.07 else Color("#59483a")
						duplicate.surface_set_material(i, mat)
				part.mesh = duplicate
		_mesh_parts[kind] = parts
	for part: Dictionary in _mesh_parts[kind]:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = part.mesh
		batch.instance_count = placements.size()
		for i in range(placements.size()):
			var transform: Transform3D = placements[i]
			batch.set_instance_transform(i, transform * part.transform)
		var n := MultiMeshInstance3D.new()
		n.name = kind.capitalize()
		n.multimesh = batch
		parent.add_child(n, true)


func _collect(node: Node3D, transform: Transform3D, out: Array[Dictionary]) -> void:
	var local := transform * node.transform
	if node is MeshInstance3D:
		out.append({"mesh": node.mesh, "transform": local})
	for child in node.get_children():
		if child is Node3D:
			_collect(child, local, out)
