class_name KitBuilding
extends RefCounted
## The game data saved next to an enterable kit piece as <name>.json by the Blender script
## (tools/blender/build_valoria_interiors.py): its lights, named spots (doors, walk routes)
## and the boxes that count as indoors, all in the piece's own space.

const DIR := "res://assets/world/valoria/%s.json"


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
		var leaf: PackedScene = load("res://assets/world/valoria/%s.glb" % d.asset)
		var local := Transform3D(Basis(Vector3.UP, float(d.yaw)), v3(d.hinge))
		var door := Door.make(leaf, xform * local, float(d.width), float(d.height), float(d.open), bool(d.get("start_open", false)))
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
