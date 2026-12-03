class_name Weapons
extends RefCounted
## Puts the hero's weapon in a rigged model's hand (the right, or the left for a bow, the way
## the archery clips hold it): the model of the item equipped (a
## Worn Mace shows a worn mace), from assets/gear/weapons/<class>_<type>_<material>_v01.glb
## (highest version wins). When that exact one isn't made yet: the same type in the nearest
## material below it, then above it, then the class's usual weapon, then a stand-in axe made of
## simple shapes, so the swings always read.
##
## Weapon models stand up: the haft along +Y, the head at the top and the blade's edge facing
## +Z (tools/preview_model.gd shows the edge-on view from the front). They're scaled to LENGTH
## and the hand goes on the middle of the haft at GRIP.

const MODEL_PATH := "res://assets/gear/weapons/%s_%s_%s_v%02d.glb"
## How long each type of weapon is, from the bottom of the grip to the top (metres).
const LENGTH := {"axe": 0.9, "sword": 0.95, "mace": 0.75, "staff": 1.7, "wand": 0.35, "bow": 1.3}
## Where the hand closes on it, as a share of the length from the bottom.
const GRIP := {"axe": 0.16, "sword": 0.175, "mace": 0.2, "staff": 0.52, "wand": 0.13, "bow": 0.5}
## Which hand holds each type (the right unless listed).
const HAND := {"bow": "Left"}
## Long weapons ride on the back out of a fight (a staff or bow held by a hanging arm would
## stick out level): where on the upper back, in the spine bone's own space (y up the spine,
## z out of the chest), and how far it leans across (radians).
const STOW := {
	"bow": {"at": Vector3(0.0, -0.1, -0.2), "lean": -0.55},
	"staff": {"at": Vector3(0.0, -0.1, -0.19), "lean": 0.4},
}


## The weapon type an item shows for a class ("bow", "staff"...).
static func type_for(cls: String, item: Dictionary = {}) -> String:
	var path := model_path(cls, item)
	return path.get_file().get_slice("_", 1) if path != "" else kind_for(cls)


## True if this type goes on the back when not fighting.
static func stows(type: String) -> bool:
	return STOW.has(type)


## Put the weapon on the hero's back (bows and staffs out of a fight). Empties the hands.
static func stow(model: Node3D, cls: String, item: Dictionary = {}) -> Node3D:
	var type := type_for(cls, item)
	if not stows(type):
		return attach(model, cls, item)
	var sk: Skeleton3D = null
	for s in model.find_children("*", "Skeleton3D", true, false):
		sk = s
		break
	if sk == null:
		return null
	var chest := sk.find_bone("mixamorig_Spine2")
	var low := sk.find_bone("mixamorig_Spine")
	var neck := sk.find_bone("mixamorig_Neck")
	if chest < 0 or low < 0 or neck < 0:
		return attach(model, cls, item)
	_clear_hands(sk, "")
	# follows the chest's place and the spine's lean, not the chest bone's own turn (Meshy's
	# clips roll that bone a quarter turn in some, with the bones above turned back)
	var mount := BackCarry.new()
	mount.name = "BackWeapon"
	mount.chest = chest
	mount.low = low
	mount.neck = neck
	sk.add_child(mount)
	var spot: Dictionary = STOW[type]
	var holder := Node3D.new()
	holder.name = "Back"
	# flat against the back (the bow's curve across it), leaning over one shoulder
	holder.transform = Transform3D(Basis(Vector3(0, 0, 1), float(spot.lean)) * Basis(Vector3.UP, PI / 2.0), spot.at)
	mount.add_child(holder)
	var weapon := build(cls, item)
	holder.add_child(weapon)
	return weapon


## Carries a weapon on the upper back: at the chest bone, up along the spine (low back to
## neck), facing the way the skeleton faces. Its space is the spine's: y up it, z out of the
## chest, in metres (the skeleton's own scale taken out).
class BackCarry:
	extends Node3D
	var chest := -1
	var low := -1
	var neck := -1

	func _process(_delta: float) -> void:
		var sk := get_parent() as Skeleton3D
		if sk == null:
			return
		var c := sk.get_bone_global_pose(chest).origin
		var up := (sk.get_bone_global_pose(neck).origin - sk.get_bone_global_pose(low).origin).normalized()
		var fwd := Vector3(0, 0, 1)
		fwd = (fwd - up * fwd.dot(up)).normalized()
		var right := up.cross(fwd)
		var k := sk.get_bone_global_rest(chest).basis.get_scale().x
		var b := Basis(right, up, fwd)
		if k > 0.0001:
			b = b.scaled(Vector3.ONE / k)
		transform = Transform3D(b, c)


## Take off whatever is held or carried, and let every hand but keep_side open again.
static func _clear_hands(sk: Skeleton3D, keep_side: String) -> void:
	for n in ["RightHandWeapon", "LeftHandWeapon", "BackWeapon"]:
		var old := sk.get_node_or_null(n)
		if old:
			sk.remove_child(old)
			old.queue_free()
	for s in ["Right", "Left"]:
		var fist := sk.get_node_or_null(GripFist.node_name(s))
		if fist and s != keep_side:
			sk.remove_child(fist)
			fist.queue_free()
## For a hand without finger bones (no fist to close), in the right hand's own space (Mixamo
## bones): the haft runs along the knuckles, from the little finger towards the index finger,
## about 8 cm out from the wrist. With fingers, GripFist closes them and says where the haft goes.
const HAFT_DIR := Vector3(-0.48, 0.23, 0.85)
const FINGERS := Vector3(0, 1, 0)
const GRIP_OFFSET := Vector3(0.0, 0.085, 0.025)


## The weapon each class carries when nothing better is equipped.
const CLASS_WEAPON := {"warrior": "axe", "mage": "staff", "ranger": "bow"}


## The weapon a class carries in the hand, or "" for none (yet).
static func kind_for(cls: String) -> String:
	return str(CLASS_WEAPON.get(cls, ""))


## An item's weapon type and material, lower case ({"type": "mace", "mat": "worn"}); items
## saved before they carried "base" and "mat" are read from their name ("Worn Mace of the Owl").
static func look_of(item: Dictionary) -> Dictionary:
	var out := {"type": str(item.get("base", "")).to_lower(), "mat": str(item.get("mat", "")).to_lower()}
	var words := str(item.get("name", "")).split(" ", false)
	if out.mat == "" and words.size() > 0:
		out.mat = words[0].to_lower()
	if out.type == "" and words.size() > 1:
		out.type = words[1].to_lower()
	return out


## Attach a weapon to a rigged model's right hand (replacing the one there): the equipped
## item's model, or the class's usual weapon with no item. Returns the weapon node or null.
static func attach(model: Node3D, cls: String, item: Dictionary = {}) -> Node3D:
	if kind_for(cls) == "":
		return null
	var sk: Skeleton3D = null
	for s in model.find_children("*", "Skeleton3D", true, false):
		sk = s
		break
	if sk == null:
		return null
	# which hand: the bow goes in the left, everything else in the right
	var type := type_for(cls, item)
	var side: String = HAND.get(type, "Right")
	var bone := -1
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).ends_with(side + "Hand"):
			bone = i
			break
	if bone < 0:
		return null
	# take off what was held before, and let a hand that's now empty open again
	_clear_hands(sk, side)
	var mount := BoneAttachment3D.new()
	mount.name = side + "HandWeapon"
	mount.bone_name = sk.get_bone_name(bone)
	sk.add_child(mount)
	var weapon := build(cls, item)
	# close the hand into a fist and put the haft through it: +Y along the hole the fingers make
	# (from the little finger to the index), the blade (+Z) the way the knuckles face
	var at := Transform3D(Basis(Quaternion(Vector3.UP, HAFT_DIR.normalized())), GRIP_OFFSET)
	if sk.get_node_or_null(GripFist.node_name(side)) == null:
		var fist := GripFist.make(sk, side)
		if fist:
			sk.add_child(fist)
	if sk.get_node_or_null(GripFist.node_name(side)):
		at = GripFist.grip(sk, side)
	var y := at.basis.y.normalized()
	var z := (FINGERS - y * FINGERS.dot(y)).normalized()
	var x := y.cross(z)
	var grip := Node3D.new()
	grip.name = "Grip"
	grip.transform = Transform3D(Basis(x, y, z), at.origin)
	# the bone may carry the skeleton's scale; keep the weapon at its real size
	var bone_scale := sk.get_bone_global_rest(bone).basis.get_scale()
	if bone_scale.x > 0.0001:
		grip.scale = Vector3.ONE / bone_scale
	mount.add_child(grip)
	grip.add_child(weapon)
	return weapon


## The weapon on its own, built standing up with the grip at the origin.
static func build(cls: String, item: Dictionary = {}) -> Node3D:
	var path := model_path(cls, item)
	if path != "":
		var weapon := _fit(load(path).instantiate(), path.get_file().get_slice("_", 1))
		weapon.name = path.get_file().get_basename()
		return weapon
	return _standin_axe()


## The model file to show for an item ("" when there's none yet): its own, else the same type
## in the nearest material (below first), else the class's usual weapon in any material.
static func model_path(cls: String, item: Dictionary = {}) -> String:
	var mats: Array = []
	for m in GameData.items.get("materials", []):
		mats.append(str(m[1]).to_lower())
	var look := look_of(item)
	var type: String = look.type if look.type != "" else kind_for(cls)
	var at := mats.find(look.mat)
	if at < 0:
		at = 0
	# the item's own material, then one step down, one step up, two down...
	var order: Array = [at]
	for d in range(1, mats.size()):
		for i in [at - d, at + d]:
			if i >= 0 and i < mats.size():
				order.append(i)
	for t in [type, kind_for(cls)]:
		for i in order:
			for v in range(9, 0, -1):
				var path := MODEL_PATH % [cls, t, mats[i], v]
				if ResourceLoader.exists(path):
					return path
	return ""


## A Meshy weapon: scaled to its type's length, the middle of the haft at the grip moved to
## the origin (the head can stick out to one side, so it isn't the middle of the box).
static func _fit(inst: Node3D, type: String) -> Node3D:
	var holder := Node3D.new()
	holder.add_child(inst)
	var pts := PackedVector3Array()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != inst and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for surf in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]:
				pts.append(xf * v)
	if pts.is_empty():
		return holder
	var lo := INF
	var hi := -INF
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var tall := hi - lo
	if tall < 0.001:
		return holder
	var grip_y := lo + tall * float(GRIP.get(type, 0.2))
	var mid := Vector2.ZERO
	var count := 0
	for p in pts:
		if absf(p.y - grip_y) < tall * 0.03:
			mid += Vector2(p.x, p.z)
			count += 1
	if count > 0:
		mid /= count
	var s: float = LENGTH.get(type, 1.0) / tall
	inst.scale = Vector3.ONE * s
	inst.position = -Vector3(mid.x, grip_y, mid.y) * s
	return holder


static func _standin_axe() -> Node3D:
	var axe := Node3D.new()
	axe.name = "StandInAxe"
	var wood := _mat(Color("#5b3a22"), 0.0, 0.8)
	var leather := _mat(Color("#2a1c13"), 0.0, 0.9)
	var steel := _mat(Color("#b8c0c9"), 0.85, 0.3)
	var gold := _mat(Color("#c9a24a"), 0.9, 0.35)
	var blue := _mat(Color("#27458f"), 0.0, 0.8)
	var length: float = LENGTH.axe
	var bottom := -length * float(GRIP.axe)
	_cyl(axe, 0.02, 0.024, length, wood, Vector3(0, bottom + length / 2.0, 0))
	_cyl(axe, 0.027, 0.027, 0.22, leather, Vector3(0, 0.02, 0))
	_cyl(axe, 0.029, 0.029, 0.03, blue, Vector3(0, -0.1, 0))
	var pommel := _cyl(axe, 0.0, 0.035, 0.07, gold, Vector3(0, bottom - 0.02, 0))
	pommel.rotation.x = PI
	var top := bottom + length
	_cyl(axe, 0.032, 0.032, 0.05, gold, Vector3(0, top - 0.27, 0))
	# the head: a bearded blade facing +Z and a spike behind
	var blade := MeshInstance3D.new()
	blade.mesh = _extrude(PackedVector2Array([
		Vector2(0.0, 0.07), Vector2(0.09, 0.09), Vector2(0.19, 0.16), Vector2(0.235, 0.08),
		Vector2(0.25, -0.02), Vector2(0.235, -0.12), Vector2(0.17, -0.2), Vector2(0.11, -0.12),
		Vector2(0.06, -0.07), Vector2(0.0, -0.06)]), 0.018)
	blade.material_override = steel
	blade.position = Vector3(0, top - 0.13, 0)
	axe.add_child(blade)
	var edge := MeshInstance3D.new()
	edge.mesh = _extrude(PackedVector2Array([
		Vector2(0.185, 0.155), Vector2(0.235, 0.08), Vector2(0.25, -0.02), Vector2(0.235, -0.12),
		Vector2(0.17, -0.2), Vector2(0.16, -0.17), Vector2(0.215, -0.11), Vector2(0.23, -0.02),
		Vector2(0.217, 0.07)]), 0.022)
	edge.material_override = _mat(Color("#e9eef3"), 0.9, 0.18)
	edge.position = blade.position
	axe.add_child(edge)
	var socket := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.05, 0.16, 0.07)
	socket.mesh = sb
	socket.material_override = steel
	socket.position = Vector3(0, top - 0.13, 0)
	axe.add_child(socket)
	var spike := _cyl(axe, 0.0, 0.03, 0.12, steel, Vector3(0, top - 0.13, -0.09))
	spike.rotation.x = -PI / 2.0
	var cap := _cyl(axe, 0.0, 0.026, 0.07, steel, Vector3(0, top + 0.0, 0))
	cap.rotation.x = 0.0
	return axe


static func _cyl(parent: Node3D, top_r: float, bottom_r: float, h: float, m: Material, pos: Vector3) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bottom_r
	cm.height = h
	cm.radial_segments = 10
	cm.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


## A flat shape (in the Z-Y plane: x is how far out along +Z, y is up) given thickness in X.
static func _extrude(outline: PackedVector2Array, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(outline)
	var h := thick / 2.0
	for side in [-1.0, 1.0]:
		for i in range(0, tris.size(), 3):
			var idx := [tris[i], tris[i + 1], tris[i + 2]]
			if side < 0.0:
				idx.reverse()
			for k in idx:
				var p := outline[k]
				st.add_vertex(Vector3(side * h, p.y, p.x))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var quad := [Vector3(-h, a.y, a.x), Vector3(h, a.y, a.x), Vector3(h, b.y, b.x), Vector3(-h, b.y, b.x)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(quad[k])
	st.generate_normals()
	return st.commit()


static func _mat(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m
