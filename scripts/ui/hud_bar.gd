class_name HudBar
extends Control
## A filled bar for health, rage/mana/focus, experience and casting, with its numbers on it.

var value := 1.0
var max_value := 1.0
var fill := Color(0.25, 0.7, 0.3)
var text := ""
var font_size := 13


static func make(color: Color, width: float, height: float = 14.0, size_px: int = 13) -> HudBar:
	var b := HudBar.new()
	b.fill = color
	b.font_size = size_px
	b.custom_minimum_size = Vector2(width, height)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func set_values(v: float, m: float, t: String = "") -> void:
	if is_equal_approx(v, value) and is_equal_approx(m, max_value) and t == text:
		return
	value = v
	max_value = m
	text = t
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0.72), Color.TRANSPARENT, 0, 2, 0, 0), r)
	var share := clampf(value / max_value, 0.0, 1.0) if max_value > 0.0 else 0.0
	if share > 0.0:
		var fr := Rect2(r.position + Vector2(1, 1), Vector2((r.size.x - 2) * share, r.size.y - 2))
		draw_rect(fr, fill.darkened(0.15))
		draw_rect(Rect2(fr.position, Vector2(fr.size.x, fr.size.y * 0.45)), fill.lightened(0.12))
	draw_style_box(UIKit.box(Color.TRANSPARENT, Color(UIKit.GOLD_DIM, 0.7), 1, 2, 0, 0), r)
	if text != "":
		var f := UIKit.body_medium()
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var y := (size.y + f.get_ascent(font_size) - f.get_descent(font_size)) / 2.0
		var at := Vector2((size.x - w) / 2.0, y)
		draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.85))
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, UIKit.TEXT)
