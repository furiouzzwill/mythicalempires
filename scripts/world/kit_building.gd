class_name KitBuilding
extends RefCounted
## The game data saved next to an enterable kit piece as <name>.json by the Blender script
## (tools/blender/build_valoria_interiors.py): its lights, named spots (doors, walk routes)
## and the boxes that count as indoors, all in the piece's own space.

const DIR := "res://assets/world/valoria/%s.json"
const KIT := "res://assets/world/valoria/%s.glb"
## A model here with the same name as a kit piece replaces it everywhere (Meshy versions).
const MESHY := "res://assets/world/valoria/meshy/%s.glb"
## Meshy door leaves that replace the Blender ones (one model can serve several doorways).
const MESHY_DOORS := {"door_tavern_in": "door_oak", "door_store": "door_oak", "door_smithy_bay": "door_barn"}

static var _scenes := {}
## Off = always use Blender's stand-ins (for before/after comparisons).
static var use_meshy := true
## When not empty, only these kit pieces use their Meshy models (for build-progress videos).
static var meshy_only := {}


## Kit pieces that share a Meshy model until their own variant exists (oak_b looks like oak_a...).
const SHARES := {"oak_b": "oak_a", "oak_c": "oak_a", "pine_b": "pine_a",
	"house_b": "house_a", "house_c": "house_a", "house_shop": "house_a",
	"rock_b": "rock_a", "rock_c": "rock_a"}


## The model for a kit piece: the Meshy one when meshy/ has it, otherwise Blender's stand-in.
static func scene(asset: String) -> PackedScene:
	if not _scenes.has(asset):
		var better := MESHY % asset
		var key := asset
		if use_meshy and not ResourceLoader.exists(better) and SHARES.has(asset):
			better = MESHY % SHARES[asset]
			key = SHARES[asset]
		var allowed := meshy_only.is_empty() or meshy_only.has(key)
		_scenes[asset] = load(better if use_meshy and allowed and ResourceLoader.exists(better) else KIT % asset)
	return _scenes[asset]


## True when the game is using a Meshy model for this kit piece.
static func is_meshy(asset: String) -> bool:
	return use_meshy and (meshy_only.is_empty() or meshy_only.has(asset)) and ResourceLoader.exists(MESHY % asset)


## The bounds of everything a model draws, in its own space.
static func model_aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b: AABB = t * (mi as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


## Barrels, crates and other separate models a building asks for, fitted to the size it gives
## (lying ones on their side), each with a simple box to bump into.
static func add_props(parent: Node, xform: Transform3D, m: Dictionary) -> void:
	for pr in m.get("props", []):
		var packed := scene(pr.asset)
		if packed == null:
			push_error("prop model failed to load: %s" % pr.asset)
			continue
		var inst: Node3D = packed.instantiate()
		var box := model_aabb(inst)
		var want = pr.get("height")
		var s: float = float(want) / box.size.y if want != null and box.size.y > 0.01 else 1.0
		var yaw := Basis(Vector3.UP, float(pr.yaw))
		var pos := v3(pr.pos)
		var local: Transform3D
		var fit = pr.get("fit")
		if fit != null:  # an exact size on each axis, centred over pos
			var sc := Vector3(float(fit[0]) / box.size.x, float(fit[1]) / box.size.y, float(fit[2]) / box.size.z)
			var c := box.get_center() * sc
			local = Transform3D(yaw * Basis.from_scale(sc), pos - yaw * Vector3(c.x, box.position.y * sc.y, c.z))
		elif pr.get("lie", false):
			var length := box.size.y * s
			var radius := maxf(box.size.x, box.size.z) * 0.5 * s
			local = Transform3D((yaw * Basis(Vector3(0, 0, 1), PI / 2)).scaled(Vector3.ONE * s),
				pos + yaw * Vector3(length / 2.0, radius, 0))
		else:
			local = Transform3D(yaw.scaled(Vector3.ONE * s), pos - Vector3(0, box.position.y * s, 0))
		inst.transform = xform * local
		parent.add_child(inst)
		MaterialLibrary.apply_to_scene(inst)
		if not pr.get("solid", true):
			continue
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = box.size
		cs.shape = shape
		cs.position = box.get_center()
		body.add_child(cs)
		inst.add_child(body)


static func meta(asset: String) -> Dictionary:
	var path := DIR % asset
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Add the piece's lights under parent, placed with the piece's transform.
static func add_lights(parent: Node, xform: Transform3D, m: Dictionary) -> Array:
	var made := []
	var shadows := RenderingServer.get_current_rendering_method() == "forward_plus"
	for l in m.get("lights", []):
		var light := FlickerLight.new()
		light.position = xform * v3(l.pos)
		var c: Array = l.color
		light.light_color = Color(c[0], c[1], c[2])
		light.base_energy = float(l.energy)
		light.omni_range = float(l.range)
		light.omni_attenuation = 1.8
		light.flicker = float(l.get("flicker", 0.0))
		light.shadow_enabled = shadows and float(l.energy) >= 2.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_length = 15.0
		parent.add_child(light)
		made.append(light)
	return made


## The piece's doors, hinged and ready to open; double doors are partnered. Returns them.
static func add_doors(parent: Node, xform: Transform3D, m: Dictionary) -> Array:
	var made := []
	var pairs := {}
	for d in m.get("doors", []):
		var leaf: PackedScene = load(KIT % d.asset)
		var fit := false
		var meshy: String = MESHY_DOORS.get(d.asset, "")
		if use_meshy and meshy != "" and ResourceLoader.exists(MESHY % meshy) and (meshy_only.is_empty() or meshy_only.has(meshy)):
			leaf = load(MESHY % meshy)
			fit = true
		var local := Transform3D(Basis(Vector3.UP, float(d.yaw)), v3(d.hinge))
		var door := Door.make(leaf, xform * local, float(d.width), float(d.height), float(d.open), bool(d.get("start_open", false)))
		# A Meshy leaf is fitted to the doorway; on the second leaf of a pair (turned round) it is
		# mirrored so its front still faces out and the two leaves match.
		door.fit_leaf = fit
		door.mirror_leaf = fit and absf(float(d.yaw)) > 1.0
		parent.add_child(door)
		made.append(door)
		var pair = d.get("pair")
		if pair != null:
			if pairs.has(pair):
				door.partner = pairs[pair]
				pairs[pair].partner = door
			else:
				pairs[pair] = door
	return made


## The piece's named spots in world space.
static func points(xform: Transform3D, m: Dictionary) -> Dictionary:
	var out := {}
	var p: Dictionary = m.get("points", {})
	for k in p:
		out[k] = xform * v3(p[k])
	return out


## Areas that tell on_enter/on_exit when a body steps into or out of the building.
static func add_indoor_areas(parent: Node, xform: Transform3D, m: Dictionary, on_enter: Callable, on_exit: Callable) -> void:
	for box in m.get("indoor", []):
		var lo := v3(box.min)
		var hi := v3(box.max)
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = hi - lo
		cs.shape = shape
		area.add_child(cs)
		area.transform = xform * Transform3D(Basis(), (lo + hi) * 0.5)
		area.monitorable = false
		parent.add_child(area)
		area.body_entered.connect(on_enter)
		area.body_exited.connect(on_exit)


## A plain trigger box: calls on_enter(body) when something walks into it.
static func trigger(parent: Node, center: Vector3, size: Vector3, on_enter: Callable) -> Area3D:
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	area.add_child(cs)
	area.position = center
	area.monitorable = false
	parent.add_child(area)
	area.body_entered.connect(on_enter)
	return area
