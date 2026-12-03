class_name ThroneKing
extends Node3D
## A ruler standing before their throne who says a line when you press F near them, like
## King Aldric (king_aldric.gd) but for any race's hall. Their body is the newest
## assets/characters/npcs/<id>_v0N.glb (facing +Z; a rigged one plays its idle clips), or
## until there is one, a stand-in of their race in a gold crown.

const MODEL_PATH := "res://assets/characters/npcs/%s_v%02d.glb"

var id := ""
var title := ""
var height := 1.85
var lines: Array = []
var race: Dictionary = {}   # the race's entry in game_data.json, for the stand-in
var hud: WorldHud
var _anim: AnimationPlayer
var _idles: Array[StringName] = []
var _line := 0


func _ready() -> void:
	add_to_group("interactable")
	var scene: PackedScene = null
	for v in range(9, 0, -1):
		if ResourceLoader.exists(MODEL_PATH % [id, v]):
			scene = load(MODEL_PATH % [id, v])
			break
	if scene:
		var body: Node3D = scene.instantiate()
		add_child(body)
		var top := 0.0
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			top = maxf(top, (mi as MeshInstance3D).get_aabb().end.y)
		if top > 0.1:
			body.scale = Vector3.ONE * height / top
		_anim = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim:
			for clip in _anim.get_animation_list():
				if String(clip).to_lower().contains("idle"):
					_idles.append(clip)
			if not _idles.is_empty():
				_anim.animation_finished.connect(func(_n): _play_idle())
				_play_idle()
	else:
		var body := PlaceholderHumanoid.build(race, "warrior")
		add_child(body)
		var crown := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.17
		cyl.bottom_radius = 0.15
		cyl.height = 0.12
		crown.mesh = cyl
		crown.material_override = CombatFx.glow_mat(Color("#e8b84a"), 0.6)
		crown.position.y = height + 0.02
		add_child(crown)
	var plate := Label3D.new()
	plate.text = title
	plate.font = UIKit.display(700)
	plate.font_size = 40
	plate.pixel_size = 0.0035
	plate.modulate = UIKit.GOLD_LIGHT
	plate.outline_size = 10
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.position.y = height + 0.4
	add_child(plate)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = maxf(height, 0.9)
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	sb.add_child(cs)
	add_child(sb)


func _play_idle() -> void:
	var clip: StringName = _idles[randi() % _idles.size()]
	_anim.get_animation(clip).loop_mode = Animation.LOOP_NONE if _idles.size() > 1 else Animation.LOOP_LINEAR
	_anim.play(clip)


func interact_point() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func interact_reach() -> float:
	return 3.6


func interact_label() -> String:
	return "Talk to %s" % title


func interact() -> void:
	if lines.is_empty():
		return
	var line: String = lines[_line % lines.size()]
	if line.contains("%s"):
		line = line % GameState.current().get("name", "traveller")
	_line += 1
	if hud:
		hud.show_zone(title, "“%s”" % line)
