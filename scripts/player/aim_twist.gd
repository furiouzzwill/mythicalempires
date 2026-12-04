class_name AimTwist
extends SkeletonModifier3D
## Turns the upper body about the body's up axis by `angle` (radians), shared across the three
## spine bones, so a shot made on the move goes where it's aimed while the legs keep running
## their own way. 0 leaves the pose alone.

const BONES := ["mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2"]

var angle := 0.0
var _bones: Array[int] = []


static func make(sk: Skeleton3D) -> AimTwist:
	var t := AimTwist.new()
	t.name = "AimTwist"
	for b in BONES:
		var i := sk.find_bone(b)
		if i >= 0:
			t._bones.append(i)
	return t if not t._bones.is_empty() else null


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or absf(angle) < 0.001:
		return
	# the body's up, in the skeleton's own space
	var up := (sk.global_transform.basis.inverse() * Vector3.UP).normalized()
	var turn := Basis(up, angle / _bones.size())
	for b in _bones:
		var parent := sk.get_bone_parent(b)
		var g := sk.get_bone_global_pose(b)
		var want := turn * g.basis
		var p := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis()
		var local := p.inverse() * want
		sk.set_bone_pose_rotation(b, local.get_rotation_quaternion())
