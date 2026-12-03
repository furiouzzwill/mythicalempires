class_name GripFist
extends SkeletonModifier3D
## Closes a hand (the right, or the left for a bow) around a held weapon's handle, whatever
## the animation does with the fingers (Meshy's clips leave them half open, so a haft would sit
## on the knuckles or float). Both hands curl their fingers about the joints' own +X; the left
## thumb's axes are the right's mirrored (y and z flipped).
##
## The handle lies across the palm at the base of the fingers, HANDLE_RADIUS thick (Meshy
## handles are thinned to that by tools/thin_grip.py); each finger bends just enough to wrap
## round it and the thumb closes over the top. The grip is always the same shape, so where the
## handle goes is fixed in the hand's own space: grip() says where, and Weapons puts it there.

## The handle's radius (m) the hand closes around.
const HANDLE_RADIUS := 0.014
## How thick a finger is, centre to skin (m): the finger bones sit this far off the handle.
const FINGER_RADIUS := 0.008
## How far the palm's skin is from the line of the knuckle bones (m).
const PALM := 0.008
## The shape of a bend (degrees about each joint's own +X, how Meshy's clips curl fingers):
## knuckle, middle joint, last joint. Each finger scales this until it wraps the handle.
const CURL := [70.0, 90.0, 55.0]
const FINGERS := ["Index", "Middle", "Ring", "Pinky"]
## The thumb over the fingers: [axis in the joint's own space, degrees] per joint (from how the
## fighting stance holds it, a little firmer).
const THUMB := [[Vector3(0.33, 0.3, -0.89), 52.0], [Vector3(-0.17, 0.3, 0.94), 40.0], [Vector3(-0.17, 0.3, 0.94), 25.0]]

## [bone, local rotation] for every bone of the grip.
var _pose: Array = []


## A grip for this skeleton's hand ("Right" or "Left"), or null when it has no finger bones.
static func make(sk: Skeleton3D, side: String = "Right") -> GripFist:
	var fit := solve(sk, side)
	if fit.is_empty():
		return null
	var f := GripFist.new()
	f.name = node_name(side)
	for b in fit.pose:
		f._pose.append([b, fit.pose[b]])
	return f


## The grip's node name on the skeleton for a hand.
static func node_name(side: String) -> String:
	return "GripFist" if side == "Right" else "GripFist" + side


## Where the handle goes, in the hand bone's own space: origin on its middle line, y along it
## from the little finger to the index (so the head comes out on the thumb side).
## Transform3D.IDENTITY when the hand has no fingers.
static func grip(sk: Skeleton3D, side: String = "Right") -> Transform3D:
	var fit := solve(sk, side)
	return fit.frame if not fit.is_empty() else Transform3D.IDENTITY


## {"pose": bone -> local rotation, "frame": the handle's place} or {} without finger bones.
static func solve(sk: Skeleton3D, side: String = "Right") -> Dictionary:
	var chains := {}
	for f in FINGERS:
		var chain: Array[int] = []
		for k in 4:
			var b := sk.find_bone("mixamorig_%sHand%s%d" % [side, f, k + 1])
			if b < 0:
				return {}
			chain.append(b)
		chains[f] = chain
	# the hand's lie: the knuckle line, the way the fingers point, and the palm side (the side
	# the fingers bend towards)
	var knuckles := Vector3.ZERO
	for f in FINGERS:
		knuckles += sk.get_bone_rest(chains[f][0]).origin
	knuckles /= FINGERS.size()
	var y := (sk.get_bone_rest(chains.Index[0]).origin - sk.get_bone_rest(chains.Pinky[0]).origin).normalized()
	var along := knuckles - y * knuckles.dot(y)
	along = along.normalized()
	var palm := y.cross(along).normalized()
	var bent := _joints(sk, chains.Middle, 1.0)
	var straight := _joints(sk, chains.Middle, 0.0)
	if (bent[2] - straight[2]).dot(palm) < 0.0:
		palm = -palm
	var centre := knuckles + palm * (PALM + HANDLE_RADIUS) - along * 0.004
	# each finger bends as far as wraps the handle best: its joints a finger's thickness off it
	var pose := {}
	for f in FINGERS:
		var best := 1.0
		var best_cost := INF
		var m := 0.3
		while m <= 1.6:
			var pts := _joints(sk, chains[f], m)
			var cost := 0.0
			for j in range(1, 4):
				var off: Vector3 = pts[j] - centre
				var d := (off - y * off.dot(y)).length() - (HANDLE_RADIUS + FINGER_RADIUS)
				cost += d * d * (4.0 if d < 0.0 else 1.0)
			if cost < best_cost:
				best_cost = cost
				best = m
			m += 0.02
		for k in 3:
			pose[chains[f][k]] = _rest_rot(sk, chains[f][k]) * Quaternion(Vector3.RIGHT, deg_to_rad(CURL[k] * best))
	for k in 3:
		var b := sk.find_bone("mixamorig_%sHandThumb%d" % [side, k + 1])
		if b >= 0:
			var axis: Vector3 = THUMB[k][0]
			if side == "Left":
				axis = Vector3(axis.x, -axis.y, -axis.z)
			pose[b] = _rest_rot(sk, b) * Quaternion(axis.normalized(), deg_to_rad(THUMB[k][1]))
	return {"pose": pose, "frame": Transform3D(Basis(Quaternion(Vector3.UP, y)), centre)}


## A finger's four joints in the hand's space, bent by m times CURL.
static func _joints(sk: Skeleton3D, chain: Array[int], m: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var xf := Transform3D.IDENTITY
	for k in 4:
		var b := chain[k]
		var rot := _rest_rot(sk, b)
		if k < 3:
			rot = rot * Quaternion(Vector3.RIGHT, deg_to_rad(CURL[k] * m))
		xf = xf * Transform3D(Basis(rot), sk.get_bone_rest(b).origin)
		out.append(xf.origin)
	return out


static func _rest_rot(sk: Skeleton3D, b: int) -> Quaternion:
	return sk.get_bone_rest(b).basis.get_rotation_quaternion()


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	for p in _pose:
		sk.set_bone_pose_rotation(p[0], p[1])
