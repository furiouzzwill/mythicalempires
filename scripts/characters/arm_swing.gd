class_name ArmSwing
extends SkeletonModifier3D
## Attack and cast poses on top of a rigged (Mixamo-named) model's clips, until the models have
## real attack animations: the right arm winds up and strikes, both arms reach forward to cast.
## Works in the skeleton's space (Y up, the model facing +Z), so it doesn't depend on how each
## bone's own axes point.

## 0..1 through a swing: wind up over the head, then strike down in front.
var swing := 0.0
## 0..1: both arms held forward (casting a spell, drawing a bow).
var reach := 0.0

var _right := -1
var _left := -1


func _ready() -> void:
	var sk := get_skeleton()
	if sk:
		_right = _find(sk, "RightArm")
		_left = _find(sk, "LeftArm")


static func _find(sk: Skeleton3D, part: String) -> int:
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.ends_with(part) and not n.ends_with("Fore" + part):
			return i
	return -1


static func fits(sk: Skeleton3D) -> bool:
	return _find(sk, "RightArm") >= 0


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _right < 0:
		return
	var up := 0.0
	if swing > 0.0:
		var t := 1.0 - swing  # 0 at the start of the swing
		up = lerpf(0.0, 2.5, ease(t / 0.35, 0.6)) if t < 0.35 else lerpf(2.5, 0.35, ease((t - 0.35) / 0.65, 2.2))
	_raise(sk, _right, maxf(up, reach * 1.35))
	if _left >= 0 and reach > 0.0:
		_raise(sk, _left, reach * 1.25)


## Swing an upper arm forward and up about the shoulder by an angle (radians).
func _raise(sk: Skeleton3D, bone: int, angle: float) -> void:
	if angle <= 0.001:
		return
	var gp := sk.get_bone_global_pose(bone)
	gp.basis = Basis(Vector3.RIGHT, -angle) * gp.basis
	sk.set_bone_global_pose(bone, gp)
