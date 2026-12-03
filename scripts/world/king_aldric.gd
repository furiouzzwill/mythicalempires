class_name KingAldric
extends Node3D
## King Aldric the Brave, standing before his throne. His body is the newest
## assets/characters/npcs/aldric_v0N.glb (facing +Z); a rigged one plays its idle clips.
## Press F near him to hear him speak.

const MODEL_PATH := "res://assets/characters/npcs/aldric_v%02d.glb"
const HEIGHT := 1.85
const LINES := [
	"Welcome to my hall, %s. Valoria stands because her people stand for her.",
	"The wolves grow bold in the fields. Help my people, and Valoria will remember it.",
	"When you are ready, the wider realm waits beyond our walls. Make us proud.",
]

var hud: WorldHud
var _anim: AnimationPlayer
var _idles: Array[StringName] = []
var _line := 0


func _ready() -> void:
	add_to_group("interactable")
	var scene: PackedScene = null
	for v in range(9, 0, -1):
		if ResourceLoader.exists(MODEL_PATH % v):
			scene = load(MODEL_PATH % v)
			break
	if scene:
		var body: Node3D = scene.instantiate()
		add_child(body)
		var size := _height_of(body)
		if size > 0.1:
			body.scale = Vector3.ONE * HEIGHT / size
		_anim = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim:
			for clip in _anim.get_animation_list():
				if String(clip).to_lower().contains("idle"):
					_idles.append(clip)
			if _idles.is_empty() and _anim.get_animation_list().size() > 0:
				_idles.append(_anim.get_animation_list()[0])
			if not _idles.is_empty():
				_anim.animation_finished.connect(func(_n): _play_idle())
				_play_idle()
	var plate := Label3D.new()
	plate.text = "King Aldric the Brave"
	plate.font = UIKit.display(700)
	plate.font_size = 40
	plate.pixel_size = 0.0035
	plate.modulate = UIKit.GOLD_LIGHT
	plate.outline_size = 10
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.position.y = HEIGHT + 0.3
	add_child(plate)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = HEIGHT
	cs.shape = cap
	cs.position.y = HEIGHT * 0.5
	sb.add_child(cs)
	add_child(sb)


func _play_idle() -> void:
	var clip: StringName = _idles[randi() % _idles.size()]
	_anim.get_animation(clip).loop_mode = Animation.LOOP_NONE if _idles.size() > 1 else Animation.LOOP_LINEAR
	_anim.play(clip)


func _height_of(n: Node3D) -> float:
	var top := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (mi as MeshInstance3D).get_aabb()
		top = maxf(top, box.end.y)
	return top


func interact_point() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


func interact_reach() -> float:
	return 3.6


func interact_label() -> String:
	return "Talk to King Aldric"


func interact() -> void:
	var line: String = LINES[_line % LINES.size()]
	if line.contains("%s"):
		line = line % GameState.current().get("name", "traveller")
	_line += 1
	if hud:
		hud.show_zone("King Aldric the Brave", "“%s”" % line)
