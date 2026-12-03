class_name QuestObject
extends Node3D
## Something in the world a quest asks you to use with F: a stray sheep to shoo home, the
## violet shard in the wolves' den. It only shows (and only takes F) while a quest wants it.

var oid := ""
var def: Dictionary = {}
var gameplay: Gameplay
var _body: Node3D
var _active := false
var _gone := false
var _leaving := false
var _t := randf() * 10.0
var _light: OmniLight3D


func setup(object_id: String, gp: Gameplay) -> void:
	oid = object_id
	def = FieldsData.data().get("objects", {}).get(object_id, {})
	gameplay = gp
	name = "Object_" + object_id
	match def.get("kind", ""):
		"sheep":
			_body = CreatureBody.build("sheep", Color.WHITE)
		"shard":
			_body = _shard()
		"well":
			_body = _glint()
		_:
			_body = Node3D.new()
	add_child(_body)
	_refresh()


func _shard() -> Node3D:
	var root := Node3D.new()
	var glow := CombatFx.glow_mat(Color("#b050ff"), 3.5, 0.92)
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	glow.roughness = 0.15
	glow.metallic = 0.3
	for c in [[0.0, 0.0, 0.62, 0.0], [0.16, 0.06, 0.36, 0.45], [-0.14, -0.08, 0.3, -0.5]]:
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = 0.1
		m.height = c[2]
		m.radial_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = glow
		mi.position = Vector3(c[0], c[2] * 0.5 + 0.05, c[1])
		mi.rotation.z = c[3]
		root.add_child(mi)
	_light = OmniLight3D.new()
	_light.light_color = Color("#b050ff")
	_light.light_energy = 2.5
	_light.omni_range = 5.0
	_light.position.y = 0.5
	root.add_child(_light)
	return root


## A small golden twinkle that marks something to use (the ring down the well).
func _glint() -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	mi.mesh = sm
	mi.material_override = CombatFx.glow_mat(Color("#ffe08a"), 4.0)
	mi.position.y = 1.0
	root.add_child(mi)
	_light = OmniLight3D.new()
	_light.light_color = Color("#ffd870")
	_light.light_energy = 1.2
	_light.omni_range = 2.5
	_light.position.y = 1.0
	root.add_child(_light)
	return root


func _wanted() -> bool:
	match def.get("kind", ""):
		"sheep":
			return Hero.wants_use("sheep")
		"shard", "well":
			return Hero.wants_item(def.get("item", ""))
	return false


func _refresh() -> void:
	if _leaving:
		return
	var wanted := _wanted()
	if not wanted:
		_gone = false  # so it comes back if the quest is taken again
	var want := wanted and not _gone
	if want == _active:
		return
	_active = want
	visible = want
	if want:
		scale = Vector3.ONE
		if def.has("x"):
			position = Vector3(float(def.x), gameplay.ground(float(def.x), float(def.z)) if gameplay else position.y, float(def.z))
		add_to_group("interactable")
	else:
		remove_from_group("interactable")


func _process(delta: float) -> void:
	_t += delta
	_refresh()
	if not _active:
		return
	if def.get("kind", "") == "sheep":
		CreatureBody.animate(_body, 0.0, 0.0, _t)
		var head := _body.get_node_or_null("Body/Head") as Node3D
		if head:
			head.rotation.x = 0.35 + sin(_t * 0.9) * 0.15  # grazing
	elif _light:
		_light.light_energy = 2.5 + sin(_t * 3.0) * 0.8
		_body.rotation.y += delta * 0.4


func interact_point() -> Vector3:
	return global_position


func interact_reach() -> float:
	return 2.4


func interact_label() -> String:
	match def.get("kind", ""):
		"sheep":
			return "Shoo the sheep home"
		"shard":
			return "Take the strange crystal"
		"well":
			return "Crank up the bucket"
	return "Use"


func interact() -> void:
	if not _active:
		return
	match def.get("kind", ""):
		"sheep":
			_gone = true
			Hero.notify_use("sheep")
			_run_home()
		"shard", "well":
			if Hero.add_item(def.get("item", ""), 1) > 0:
				_gone = true
				var col := Color("#c070ff") if def.kind == "shard" else Color("#ffe08a")
				CombatFx.burst(get_parent(), global_position + Vector3(0, 0.6, 0), col, 16, 1.6)
				if def.kind == "well":
					CombatFx.float_text(get_parent(), global_position + Vector3(0, 1.6, 0), "A ring!", Color("#ffe08a"))
				_refresh()


func _trot(k: float) -> void:
	CreatureBody.animate(_body, k * 30.0, 1.0, _t)


## The sheep trots off toward the pen and fades away.
func _run_home() -> void:
	_leaving = true
	remove_from_group("interactable")
	var pen: Array = FieldsData.data().get("home_pen", [global_position.x, global_position.z])
	var to := Vector3(float(pen[0]), 0, float(pen[1]))
	var dir := (to - global_position)
	dir.y = 0
	rotation.y = atan2(dir.x, dir.z)
	var end := global_position + dir.normalized() * minf(dir.length(), 9.0)
	if gameplay:
		end.y = gameplay.ground(end.x, end.z)
	CombatFx.float_text(get_parent(), global_position + Vector3(0, 1.4, 0), "Baa!", Color("#f6f0e0"))
	var t := create_tween()
	t.tween_method(_trot, 0.0, 1.0, 2.2)
	t.parallel().tween_property(self, "global_position", end, 2.2)
	t.parallel().tween_property(self, "scale", Vector3.ONE * 0.01, 0.6).set_delay(1.6)
	t.tween_callback(func() -> void:
		visible = false
		_active = false
		_leaving = false)
