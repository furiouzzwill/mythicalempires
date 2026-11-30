class_name Interactor
extends Node
## Lets the hero use things: finds the nearest node in the "interactable" group within reach
## (doors for now; NPCs and chests later), shows its prompt on the HUD, and F uses it.
## An interactable has interact_point() -> Vector3, interact_label() -> String, interact().

var player: Node3D
var hud: WorldHud
var reach := 2.6
var _current: Node


func _init(p: Node3D, h: WorldHud) -> void:
	player = p
	hud = h


func _process(_delta: float) -> void:
	if player == null:
		return
	var best: Node = null
	var best_d := INF
	var here := player.global_position
	for n in get_tree().get_nodes_in_group("interactable"):
		var at: Vector3 = n.interact_point()
		if absf(at.y - here.y) > 3.0:
			continue
		var d := Vector2(at.x - here.x, at.z - here.z).length()
		var r: float = n.interact_reach() if n.has_method("interact_reach") else reach
		if d < r and d < best_d:
			best = n
			best_d = d
	_current = best
	if hud:
		hud.show_prompt(best.interact_label() if best else "")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _current:
		use()
		get_viewport().set_input_as_handled()


## Use whatever is in reach (the F key, or a demo step).
func use() -> void:
	if _current:
		_current.interact()
