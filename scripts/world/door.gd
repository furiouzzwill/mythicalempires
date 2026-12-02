class_name Door
extends Node3D
## A hinged door. The node sits on the hinge; its leaf (a Blender-made GLB) runs along +X
## when closed and swings by open_angle into the room. Its collision moves with it.
## Use it through the Interactor (F), or call set_open() / interact() directly.

const SWING_TIME := 0.85

var open_angle := PI / 2
var width := 1.0
var height := 2.4
var is_open := false
## The other leaf of a double door: they open and close together.
var partner: Door
## Scale and place the leaf model to fill width x height from the hinge (for Meshy leaves,
## which come centred and at their own size); mirror_leaf flips it front to back.
var fit_leaf := false
var mirror_leaf := false

const LEAF_THICKNESS := 0.1

var _leaf_scene: PackedScene
var _hinge: AnimatableBody3D
var _tween: Tween


static func make(leaf: PackedScene, xform: Transform3D, w: float, h: float, angle: float, start_open: bool) -> Door:
	var d := Door.new()
	d._leaf_scene = leaf
	d.transform = xform
	d.width = w
	d.height = h
	d.open_angle = angle
	d.is_open = start_open
	return d


func _ready() -> void:
	_hinge = AnimatableBody3D.new()
	_hinge.sync_to_physics = true
	add_child(_hinge)
	if _leaf_scene:
		var leaf := _leaf_scene.instantiate()
		_hinge.add_child(leaf)
		MaterialLibrary.apply_to_scene(leaf)
		if fit_leaf:
			var box := KitBuilding.model_aabb(leaf)
			var m := -1.0 if mirror_leaf else 1.0
			var s := Vector3(width / box.size.x, height / box.size.y, LEAF_THICKNESS / box.size.z * m)
			leaf.transform = Transform3D(Basis.from_scale(s), Vector3(-box.position.x * s.x, -box.position.y * s.y, -box.get_center().z * s.z))
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, 0.12)
	cs.shape = box
	cs.position = Vector3(width / 2.0, height / 2.0, 0)
	_hinge.add_child(cs)
	_hinge.rotation.y = open_angle if is_open else 0.0
	add_to_group("interactable")


## Where the hero has to be near to use it: the middle of the doorway.
func interact_point() -> Vector3:
	var mid := global_transform * Vector3(width / 2.0, 1.0, 0)
	if partner:
		mid = (mid + partner.global_transform * Vector3(partner.width / 2.0, 1.0, 0)) / 2.0
	return mid


## Big double doors can be used from a little further away.
func interact_reach() -> float:
	var w := width + (partner.width if partner else 0.0)
	return maxf(2.6, w * 0.75)


func interact_label() -> String:
	return "Close door" if is_open else "Open door"


func interact() -> void:
	set_open(not is_open)
	if partner:
		partner.set_open(is_open)


func set_open(value: bool) -> void:
	if value == is_open:
		return
	is_open = value
	if _tween:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_property(_hinge, "rotation:y", open_angle if value else 0.0, SWING_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## How far open it is, 0 (shut) to 1 (wide open).
func openness() -> float:
	return clampf(_hinge.rotation.y / open_angle, 0.0, 1.0) if _hinge else (1.0 if is_open else 0.0)
