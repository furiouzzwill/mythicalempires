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
const LENGTH := {"axe": 0.9, "sword": 0.95, "mace": 0.75, "staff": 1.7, "wand": 0.35, "bow": 1.3, "crossbow": 0.8}
## Where the hand closes on it, as a share of the length from the bottom.
const GRIP := {"axe": 0.16, "sword": 0.175, "mace": 0.2, "staff": 0.52, "wand": 0.13, "bow": 0.5, "crossbow": 0.62}
## Which hand holds each type (the right unless listed).
const HAND := {"bow": "Left", "crossbow": "Left"}
## Types with no Meshy model yet that are built from simple shapes instead (rather than showing
## the class's usual weapon): a dwarf Crossbowman's crossbow.
const STANDIN := ["crossbow"]
## Out of a fight weapons ride on the back: where the middle of the weapon goes on the upper
## back, in the spine's own space (y up the spine, z out of the chest), how far it leans across
## (radians; more tips the top over his right shoulder), and flip for hilt-up (a sword hangs
## blade down with its hilt by his right shoulder; an axe or mace head-up over it). How far out
## from the back is measured from the body itself (see _rest_on_back), so it lies against the
## back, or on whatever is strapped there, on any body.
const STOW := {
	"bow": {"at": Vector3(0.0, -0.1, -0.2), "lean": -0.55},
	"staff": {"at": Vector3(0.0, -0.1, -0.19), "lean": 0.4},
	"sword": {"at": Vector3(0.0, -0.06, -0.16), "lean": 0.38, "flip": true},
	"axe": {"at": Vector3(0.0, -0.2, -0.16), "lean": 0.38},
	"mace": {"at": Vector3(0.0, -0.16, -0.16), "lean": 0.38},
	"crossbow": {"at": Vector3(0.0, -0.08, -0.18), "lean": -0.45, "flat": true},
}
## How far the weapon sits off the back (metres), and the most it tilts in or out to follow
## the back's slope (radians).
const BACK_GAP := 0.025
const BACK_TILT := 0.35


## The weapon type an item shows for a class ("bow", "staff"...).
static func type_for(cls: String, item: Dictionary = {}) -> String:
	var path := model_path(cls, item)
	if path != "":
		return path.get_file().get_slice("_", 1)
	var own: String = look_of(item).type
	return own if own in STANDIN else kind_for(cls)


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
	# flat against the back (a bow's curve or a blade's flat across it), leaning over a shoulder
	# (a crossbow's bow already lies across: flat, it needs no quarter turn)
	var turn := Basis(Vector3(0, 0, 1), float(spot.lean)) * (Basis() if spot.get("flat", false) else Basis(Vector3.UP, PI / 2.0))
	if spot.get("flip", false):
		turn = turn * Basis(Vector3(0, 0, 1), PI)
	holder.transform = Transform3D(turn, spot.at)
	mount.add_child(holder)
	var weapon := build(cls, item)
	# its middle on the spot (the grip is the weapon's origin)
	var length: float = LENGTH.get(type, 1.0)
	weapon.position = Vector3(0, -length * (0.5 - float(GRIP.get(type, 0.5))), 0)
	holder.add_child(weapon)
	_rest_on_back(sk, mount, holder, weapon)
	return weapon


## Slide (and tilt a little) the weapon so it lies BACK_GAP off the back along its length: the
## body's mesh, in its rest pose, is measured into a depth map across the back (cached on the
## skeleton); each part of the weapon is kept that far behind the surface under it, and the
## line that does that with the least space overall is the one used.
static func _rest_on_back(sk: Skeleton3D, mount: BackCarry, holder: Node3D, weapon: Node3D) -> void:
	var cell := 0.03
	if not sk.has_meta("back_depth"):
		var depth := {}
		var poses := _idle_poses(sk)
		var to_mount := mount.frame_from(sk, poses).affine_inverse()
		for p in _body_points(sk, poses):
			p = to_mount * p
			var key := Vector2i(floori(p.x / cell), floori(p.y / cell))
			depth[key] = maxf(depth.get(key, -INF), -p.z)
		sk.set_meta("back_depth", depth)
	var depth: Dictionary = sk.get_meta("back_depth")
	# how much further back each stretch of the weapon has to go (or can come in): by height
	var need := {}
	for mi in weapon.find_children("*", "MeshInstance3D", true, false):
		var xf := holder.transform * _chain(mi, holder)
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for surf in mesh.get_surface_count():
			for v: Vector3 in mesh.surface_get_arrays(surf)[Mesh.ARRAY_VERTEX]:
				var p := xf * v
				var key := Vector2i(floori(p.x / cell), floori(p.y / cell))
				if not depth.has(key) or float(depth[key]) < -0.05:
					continue  # nothing of the body behind the chest here
				var r: float = float(depth[key]) + BACK_GAP + p.z
				need[key.y] = maxf(need.get(key.y, -INF), r)
	if need.size() < 2:
		return
	var pts: Array[Vector2] = []
	for yk in need:
		pts.append(Vector2((yk + 0.5) * cell, need[yk]))
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	# the upper hull of (height, need): the line that clears every point, touching the hull
	# where it crosses the middle of the weapon's height
	var hull: Array[Vector2] = []
	for p in pts:
		while hull.size() >= 2 and (hull[-1] - hull[-2]).cross(p - hull[-2]) >= 0.0:
			hull.pop_back()
		hull.append(p)
	var mid := (pts[0].x + pts[-1].x) / 2.0
	var slope := 0.0
	for i in hull.size() - 1:
		if hull[i].x <= mid and hull[i + 1].x >= mid:
			slope = (hull[i + 1].y - hull[i].y) / maxf(hull[i + 1].x - hull[i].x, 0.001)
	slope = clampf(slope, -tan(BACK_TILT), tan(BACK_TILT))
	var shift := -INF
	for p in pts:
		shift = maxf(shift, p.y - slope * p.x)
	# behind the body by shift + slope * height: tilt about the spine's x, then slide back
	holder.transform = Transform3D(Basis(Vector3.RIGHT, -atan(slope)), Vector3(0, 0, -shift)) * holder.transform


## Each bone's pose (skeleton space) standing in the relaxed idle, the way the body is seen
## carrying its weapon most of the time: the clip's first frame, read straight from its tracks
## (whatever the AnimationTree is playing now). The rest pose when there's no idle clip.
static func _idle_poses(sk: Skeleton3D) -> Array:
	var local := []
	for b in sk.get_bone_count():
		local.append(sk.get_bone_rest(b))
	var ap := _body_root(sk).find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip := ""
	for c in IDLE_CLIPS:
		if ap and ap.has_animation(c):
			clip = c
			break
	if clip != "":
		var a := ap.get_animation(clip)
		for t in a.get_track_count():
			var path := a.track_get_path(t)
			if path.get_subname_count() == 0:
				continue
			var b := sk.find_bone(String(path.get_subname(0)))
			if b < 0:
				continue
			var xf: Transform3D = local[b]
			match a.track_get_type(t):
				Animation.TYPE_POSITION_3D:
					xf.origin = a.position_track_interpolate(t, 0.0)
				Animation.TYPE_ROTATION_3D:
					xf.basis = Basis(a.rotation_track_interpolate(t, 0.0)).scaled(xf.basis.get_scale())
				Animation.TYPE_SCALE_3D:
					xf.basis = xf.basis.orthonormalized().scaled(a.scale_track_interpolate(t, 0.0))
			local[b] = xf
	var glob := []
	glob.resize(sk.get_bone_count())
	for b in sk.get_bone_count():
		_global_pose(sk, b, local, glob)
	return glob


const IDLE_CLIPS := HeroAnimator.IDLE_CLIPS


static func _global_pose(sk: Skeleton3D, b: int, local: Array, glob: Array) -> Transform3D:
	if glob[b] != null:
		return glob[b]
	var parent := sk.get_bone_parent(b)
	glob[b] = (_global_pose(sk, parent, local, glob) * local[b]) if parent >= 0 else local[b]
	return glob[b]


## The body's surface points in skeleton space, skinned to the given bone poses (every other
## vertex is plenty for a depth map). Weapons and other gear are left out.
static func _body_points(sk: Skeleton3D, poses: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for node in _body_root(sk).find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if _is_gear(mi, sk) or mi.mesh == null:
			continue
		var skin := mi.skin
		var binds := []
		if skin:
			for i in skin.get_bind_count():
				var b := skin.get_bind_bone(i)
				if b < 0:
					b = sk.find_bone(skin.get_bind_name(i))
				binds.append((poses[b] as Transform3D) * skin.get_bind_pose(i) if b >= 0 else Transform3D.IDENTITY)
		var xf := _to_skeleton(mi, sk)
		for surf in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(surf)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones = arr[Mesh.ARRAY_BONES]
			var weights = arr[Mesh.ARRAY_WEIGHTS]
			var per: int = (bones.size() / verts.size()) if skin and bones and verts.size() > 0 else 0
			for vi in range(0, verts.size(), 2):
				var v := verts[vi]
				if per == 0:
					out.append(xf * v)
					continue
				var acc := Vector3.ZERO
				for j in per:
					var w: float = weights[vi * per + j]
					if w > 0.0:
						acc += (binds[bones[vi * per + j]] as Transform3D) * v * w
				out.append(acc)
	return out


## True for a weapon's own mesh (on the back or in a hand), so it isn't taken as the body.
static func _is_gear(n: Node, sk: Skeleton3D) -> bool:
	while n != null and n != sk:
		if String(n.name) in ["RightHandWeapon", "LeftHandWeapon", "BackWeapon"]:
			return true
		n = n.get_parent()
	return false


## A node's transform in the skeleton's space (through their common parent).
static func _to_skeleton(n: Node, sk: Skeleton3D) -> Transform3D:
	var top := _body_root(sk)
	return _chain(sk, top).affine_inverse() * _chain(n, top)


## The model the skeleton belongs to (its imported scene's root).
static func _body_root(sk: Skeleton3D) -> Node:
	return sk.owner if sk.owner != null else sk.get_parent()


static func _chain(n: Node, top: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while n != null and n != top and n is Node3D:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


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
		transform = _frame(sk, sk.get_bone_global_pose(chest).origin,
			sk.get_bone_global_pose(neck).origin - sk.get_bone_global_pose(low).origin)

	## Where it sits with the bones posed so (skeleton-space poses by bone, as from _idle_poses):
	## what the back's depth map is measured in.
	func frame_from(sk: Skeleton3D, poses: Array) -> Transform3D:
		return _frame(sk, (poses[chest] as Transform3D).origin,
			(poses[neck] as Transform3D).origin - (poses[low] as Transform3D).origin)

	func _frame(sk: Skeleton3D, c: Vector3, spine: Vector3) -> Transform3D:
		var up := spine.normalized()
		var fwd := Vector3(0, 0, 1)
		fwd = (fwd - up * fwd.dot(up)).normalized()
		var right := up.cross(fwd)
		var k := sk.get_bone_global_rest(chest).basis.get_scale().x
		var b := Basis(right, up, fwd)
		if k > 0.0001:
			b = b.scaled(Vector3.ONE / k)
		return Transform3D(b, c)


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
	if type == "crossbow":
		return _hold_crossbow(sk, cls, item)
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
	if look_of(item).type == "crossbow":
		return _standin_crossbow()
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
	# a type built from shapes for now (a crossbow) doesn't fall back to the class's own weapon
	for t in ([type] if type in STANDIN else [type, kind_for(cls)]):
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


## A crossbow is held up to the shoulder along the line from the right hand to the left (at
## full draw in the archery clips, the right hand by the cheek and the left out in front), and
## along the left forearm when the hands come together.
static func _hold_crossbow(sk: Skeleton3D, cls: String, item: Dictionary) -> Node3D:
	if sk.get_node_or_null(GripFist.node_name("Left")) == null:
		var fist := GripFist.make(sk, "Left")
		if fist:
			sk.add_child(fist)
	var mount := CrossbowHold.new()
	mount.name = "LeftHandWeapon"
	mount.left = sk.find_bone("mixamorig_LeftHand")
	mount.right = sk.find_bone("mixamorig_RightHand")
	mount.fore = sk.find_bone("mixamorig_LeftForeArm")
	sk.add_child(mount)
	var weapon := build(cls, item)
	mount.add_child(weapon)
	return weapon


class CrossbowHold:
	extends Node3D
	var left := -1
	var right := -1
	var fore := -1

	func _ready() -> void:
		var sk := get_parent() as Skeleton3D
		if sk:
			sk.skeleton_updated.connect(_follow)

	## After the skeleton's modifiers (the aim's twist included), so it sits in the hands shown.
	func _follow() -> void:
		var sk := get_parent() as Skeleton3D
		if sk == null or left < 0 or right < 0 or fore < 0:
			return
		var l := sk.get_bone_global_pose(left).origin
		var r := sk.get_bone_global_pose(right).origin
		var f := sk.get_bone_global_pose(fore).origin
		var aim := l - r
		var arm := (l - f).normalized()
		var w := smoothstep(0.35, 0.6, aim.length())
		var dir := arm.lerp(aim.normalized(), w).normalized()
		var up := Vector3.UP
		if absf(dir.dot(up)) > 0.95:
			up = Vector3(0, 0, 1)
		var x := dir.cross(up).normalized()
		var z := x.cross(dir).normalized()
		var k := sk.get_bone_global_rest(left).basis.get_scale().x
		var b := Basis(x, dir, z)
		if k > 0.0001:
			b = b.scaled(Vector3.ONE / k)
		transform = Transform3D(b, l)


## A stand-in crossbow of simple shapes, standing like every weapon here: the stock along +Y
## (butt down, the front up), the fore-grip at the origin, the bow across X and the bolt on top
## (+Z).
static func _standin_crossbow() -> Node3D:
	var cb := Node3D.new()
	cb.name = "StandInCrossbow"
	var wood := _mat(Color("#5a3b22"), 0.0, 0.75)
	var dark := _mat(Color("#2b211a"), 0.0, 0.85)
	var iron := _mat(Color("#7f868e"), 0.85, 0.35)
	var string_mat := _mat(Color("#d8ccb0"), 0.0, 0.9)
	var length: float = LENGTH.crossbow
	var bottom := -length * float(GRIP.crossbow)
	var top := bottom + length
	# the stock: a long box, deeper at the butt
	_box(cb, Vector3(0.05, length * 0.78, 0.07), wood, Vector3(0, bottom + length * 0.39, 0))
	_box(cb, Vector3(0.055, 0.2, 0.12), wood, Vector3(0, bottom + 0.1, -0.025))
	_box(cb, Vector3(0.06, 0.03, 0.13), dark, Vector3(0, bottom + 0.005, -0.025))
	# the trigger guard and the rail on top
	_box(cb, Vector3(0.015, 0.06, 0.05), iron, Vector3(0, bottom + 0.3, -0.055))
	_box(cb, Vector3(0.03, length * 0.5, 0.01), dark, Vector3(0, top - length * 0.3, 0.04))
	# the bow (prod) across the front, swept back a little at the tips, and its iron stirrup
	for side in [-1.0, 1.0]:
		var limb := _box(cb, Vector3(0.3, 0.04, 0.03), iron, Vector3(side * 0.15, top - 0.08, 0.02))
		limb.rotation.z = side * -0.18
	var stirrup := _cyl(cb, 0.04, 0.04, 0.012, iron, Vector3(0, top + 0.02, 0.02))
	stirrup.rotation.x = PI / 2.0
	# the string, drawn back to the nut, and a bolt on the rail
	for side in [-1.0, 1.0]:
		var st := _box(cb, Vector3(0.006, 0.006, 0.006), string_mat, Vector3.ZERO)
		var a := Vector3(side * 0.29, top - 0.13, 0.025)
		var b := Vector3(0, top - 0.33, 0.045)
		st.position = (a + b) / 2.0
		st.scale = Vector3(1, (a - b).length() / 0.006, 1)
		st.rotation.z = atan2(-(a - b).x, (a - b).y)
	var bolt := _cyl(cb, 0.008, 0.008, 0.34, wood, Vector3(0, top - 0.17, 0.055))
	bolt.rotation.x = 0.0
	var tip := _cyl(cb, 0.0, 0.016, 0.05, iron, Vector3(0, top + 0.02, 0.055))
	tip.rotation.x = 0.0
	return cb


static func _box(parent: Node3D, size: Vector3, m: Material, pos: Vector3) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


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
