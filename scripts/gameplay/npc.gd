class_name Npc
extends Node3D
## A person you can talk to with F: Tobin, Brenn, Captain Vance... They show "!" over their
## head when they have a quest for you, a gold "?" when you can hand one in, and a grey "?"
## while one of theirs is under way. They turn to face you when you come close.
##
## The body is their Meshy model when there is one (assets/characters/npcs/<id>_v01.glb,
## or another person's with "model": "<that id>" in the zone file, facing +Z; an "idle" clip
## plays if it's rigged, or <model>_idle.res beside it when the rig came without one: see
## tools/borrow_clip.gd), otherwise the stand-in body dressed from the "look" in the zone file.

const MODEL_PATH := "res://assets/characters/npcs/%s_v%02d.glb"
const CLASS_SHIRT := {"warrior": "#8d939c", "mage": "#4b4fb0", "ranger": "#7a5a3a"}

var id := ""
var def: Dictionary = {}
var gameplay: Gameplay
var rest_yaw := 0.0

var _body: Node3D
var _anim: AnimationPlayer
## The model's height in metres (for the name plate); the stand-in is about 2.2 m to the helm.
var _height := 0.0
var _static_model := false
var _idles: Array[StringName] = []
var _marker: Label3D
var _plate: Label3D
var _t := randf() * 10.0


func setup(npc_id: String, gp: Gameplay) -> void:
	id = npc_id
	def = FieldsData.npc(npc_id)
	gameplay = gp
	name = "Npc_" + npc_id
	add_to_group("interactable")
	add_to_group("npcs")
	_build_body()
	_build_labels()
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	body.add_child(cs)
	add_child(body)
	refresh_marker()


func short_name() -> String:
	var n: String = def.get("name", id)
	for title in ["Farmer ", "Watchman ", "Captain ", "Scout ", "Sergeant ", "Magister ", "Huntmaster ", "King "]:
		if n.begins_with(title):
			return n.substr(title.length()).split(" ")[0]
	return n.split(" ")[0]


func _build_body() -> void:
	var model_id: String = def.get("model", id)
	for v in range(9, 0, -1):
		var path := MODEL_PATH % [model_id, v]
		if ResourceLoader.exists(path):
			# the model goes in a pivot with its feet on the ground
			var model := load(path).instantiate() as Node3D
			var box := AABB()
			var first := true
			for mi in model.find_children("*", "MeshInstance3D", true, false):
				var b := (mi as MeshInstance3D).get_aabb()
				box = b if first else box.merge(b)
				first = false
			# sized to their height in the zone file (Meshy's rig makes everyone 1.7 m)
			var k := float(def.get("model_height", box.size.y)) / maxf(0.01, box.size.y)
			model.scale = Vector3.ONE * k
			model.position.y = -box.position.y * k
			_height = box.size.y * k
			_body = Node3D.new()
			_body.add_child(model)
			_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_static_model = true
			if _anim:
				_idles = idle_clips(_anim, path)
				if not _idles.is_empty():
					_static_model = false
					if _idles.size() == 1:
						_anim.get_animation(_idles[0]).loop_mode = Animation.LOOP_LINEAR
					else:
						_anim.animation_finished.connect(func(_n: StringName) -> void: _play_idle())
					_play_idle()
					# start somewhere in the clip so people side by side don't move in step
					_anim.seek(randf() * _anim.current_animation_length, true)
			add_child(_body)
			return
	var look: Dictionary = def.get("look", {})
	var cls: String = look.get("cls", "warrior")
	var race := {"side": look.get("side", "good"), "look": look}
	_body = PlaceholderHumanoid.build(race, cls)
	if look.has("shirt"):
		_recolor(_body, Color(CLASS_SHIRT.get(cls, "#ffffff")), Color(str(look.shirt)))
	if cls != "warrior" or look.get("unarmed", false):
		for n in ["Weapon", "Bow"]:
			var w := _body.find_child(n, true, false)
			if w:
				w.queue_free()
	add_child(_body)


## A rigged model's idle clips; when it has none, the one borrowed for it and saved beside
## it as <model>_idle.res (tools/borrow_clip.gd) is added to its player first.
static func idle_clips(anim: AnimationPlayer, model_path: String) -> Array[StringName]:
	var idles: Array[StringName] = []
	for n in anim.get_animation_list():
		if "idle" in String(n).to_lower():
			idles.append(n)
	var borrowed := model_path.get_basename() + "_idle.res"
	if idles.is_empty() and ResourceLoader.exists(borrowed):
		var lib := anim.get_animation_library("")
		if lib and not lib.has_animation(&"Idle_borrowed"):
			lib.add_animation(&"Idle_borrowed", load(borrowed))
		idles.append(&"Idle_borrowed")
	return idles


## Plays an idle; with several (Bram has three), a different one each time.
func _play_idle() -> void:
	if _idles.is_empty():
		return
	_anim.play(_idles[randi() % _idles.size()], 0.4)


static func _recolor(root: Node, from: Color, to: Color) -> void:
	var swapped := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m and m.albedo_color.is_equal_approx(from):
			if not swapped.has(m):
				var n := m.duplicate() as StandardMaterial3D
				n.albedo_color = to
				swapped[m] = n
			mi.material_override = swapped[m]


func _build_labels() -> void:
	_plate = Label3D.new()
	_plate.text = "%s\n<%s>" % [def.get("name", id), def.get("title", "")] if def.get("title", "") != "" else def.get("name", id)
	_plate.font = UIKit.display(700)
	_plate.font_size = 32
	_plate.pixel_size = 0.0048
	_plate.modulate = Color("#9fe28a")
	_plate.outline_size = 8
	_plate.outline_modulate = Color(0, 0, 0, 0.8)
	_plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plate.position.y = (_height + 0.32) if _height > 0.0 else 2.42 * float(def.get("look", {}).get("height", 1.0))
	add_child(_plate)
	_marker = Label3D.new()
	_marker.font = UIKit.display(800)
	_marker.font_size = 140
	_marker.pixel_size = 0.0045
	_marker.outline_size = 22
	_marker.outline_modulate = Color(0.15, 0.08, 0.0, 0.9)
	_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_marker.position.y = _plate.position.y + 0.72
	add_child(_marker)


## Updates the "!" / "?" over their head.
func refresh_marker() -> void:
	var m := Hero.marker_for(id)
	_marker.visible = m != ""
	match m:
		"!":
			_marker.text = "!"
			_marker.modulate = Color("#ffd23a")
		"?":
			_marker.text = "?"
			_marker.modulate = Color("#ffd23a")
		"…":
			_marker.text = "?"
			_marker.modulate = Color("#b8b8b8")


func _process(delta: float) -> void:
	_t += delta
	if _marker.visible:
		_marker.position.y = _plate.position.y + 0.72 + sin(_t * 2.2) * 0.06
	if _static_model:
		# a model without an idle clip still breathes a little
		_body.scale = Vector3(1.0, 1.0 + sin(_t * 1.6) * 0.006, 1.0)
	var body := _body.get_node_or_null("Body") as Node3D
	if body:
		body.scale.y = 1.0 + sin(_t * 1.6) * 0.008
		var head := body.get_node_or_null("Head") as Node3D
		if head:
			head.rotation.y = sin(_t * 0.37) * 0.25
	# turn to the hero when they come close, back to the usual spot when they leave
	var target := rest_yaw
	if gameplay and gameplay.player:
		var d := gameplay.player.global_position - global_position
		d.y = 0
		if d.length() < 5.0:
			target = atan2(d.x, d.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(delta * 3.0, 0.0, 1.0))


# ---------------------------------------------------------------- the F key

func interact_point() -> Vector3:
	return global_position


func interact_reach() -> float:
	return 3.4


func interact_label() -> String:
	return "Talk to " + short_name()


func interact() -> void:
	if gameplay:
		gameplay.talk_to(self)


## A small cookfire: a ring of stones, crossed logs, a flame and a wavering light.
static func cookfire() -> Node3D:
	var root := Node3D.new()
	root.name = "Cookfire"
	var stone := PlaceholderHumanoid._mat("#7d7a72")
	for i in 9:
		var a := TAU * i / 9.0
		var s := PlaceholderHumanoid._ball(root, 0.13, stone, Vector3(cos(a) * 0.5, 0.06, sin(a) * 0.5))
		s.scale = Vector3(1.2, 0.7, 1.0)
	var wood := PlaceholderHumanoid._mat("#5a3a22")
	for k in 3:
		var log := PlaceholderHumanoid._capsule(root, 0.06, 0.8, wood, Vector3(0, 0.12, 0))
		log.rotation = Vector3(PI / 2.0, k * PI / 3.0, 0)
	var flame := CombatFx.glow_mat(Color("#ffa040"), 3.0, 0.9)
	for k in 3:
		var f := PlaceholderHumanoid._cone(root, 0.0, 0.16 - k * 0.03, 0.5 - k * 0.08, flame, Vector3((k - 1) * 0.07, 0.35, 0))
		f.name = "Flame%d" % k
	var light := FlickerLight.new()
	light.light_color = Color("#ff9a40")
	light.base_energy = 2.2
	light.omni_range = 6.0
	light.flicker = 0.6
	light.position.y = 0.6
	root.add_child(light)
	return root
