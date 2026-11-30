class_name FlickerLight
extends OmniLight3D
## A warm light that wavers like a flame. flicker 0 keeps it steady.

var base_energy := 1.0
var flicker := 0.0
var _t := randf() * 100.0


func _ready() -> void:
	light_energy = base_energy


func _process(delta: float) -> void:
	if flicker <= 0.0:
		return
	_t += delta
	var n := sin(_t * 7.3) * 0.5 + sin(_t * 13.1 + 1.7) * 0.3 + sin(_t * 23.7 + 4.1) * 0.2
	light_energy = base_energy * (1.0 + n * flicker * 0.5)
