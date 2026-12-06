extends SkeletonModifier3D
## Small, cosmetic head-proportion presets. The imported rig and animations
## are not rewritten, and the body collider remains identical.
var proportions := Vector3.ONE

func _process_modification() -> void:
	var rig := get_skeleton()
	if rig == null:
		return
	var head := rig.find_bone("mixamorig_Head")
	if head < 0:
		head = rig.find_bone("mixamorig:Head")
	if head >= 0:
		rig.set_bone_pose_scale(head, rig.get_bone_pose_scale(head) * proportions)
