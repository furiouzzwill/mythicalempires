class_name AbilitySlot
extends Control
## One button on the action bar: the ability's icon (the painted one in
## assets/ui/icons/abilities/<id>.png when there is one, otherwise a drawn symbol), its key, the
## cooldown sweeping round, and a dim veil when it's locked or you can't afford it.

signal used

var key := "1"
var ability: Dictionary = {}
var cooldown := 0.0
var cooldown_total := 0.0
var locked := false
var short_of := false
var lit := false
## Small text in the bottom corner (stacks on a buff).
var badge := ""
## A small buff icon: no key, no click.
var mini := false
## The painted icon, or null to draw the symbol.
var icon: Texture2D

const ICON_PATH := "res://assets/ui/icons/abilities/%s.png"


static func make(k: String, a: Dictionary) -> AbilitySlot:
	var s := AbilitySlot.new()
	s.key = k
	s.ability = a
	var path := ICON_PATH % str(a.get("id", ""))
	if a.has("id") and ResourceLoader.exists(path):
		s.icon = load(path)
	s.custom_minimum_size = Vector2(76, 76)
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.focus_mode = Control.FOCUS_NONE
	var lines := PackedStringArray([str(a.get("name", "")), str(a.get("text", ""))])
	var bits := PackedStringArray()
	if float(a.get("cost", 0)) > 0.0:
		bits.append("Costs %d" % int(a.cost))
	if float(a.get("cast", 0)) > 0.0:
		bits.append("%.1f s cast" % float(a.cast))
	else:
		bits.append("Instant")
	if float(a.get("cd", 0)) > 0.0:
		bits.append("%d s cooldown" % int(a.cd))
	if a.has("range") and float(a.range) > 5.0:
		bits.append("%d m range" % int(a.range))
	lines.append(" · ".join(bits))
	if int(a.get("level", 1)) > 1:
		lines.append("Opens at level %d" % int(a.level))
	s.tooltip_text = "\n".join(lines)
	return s


## A buff or passive shown as a small icon (stacks as a badge, the time left as a sweep).
static func make_buff(a: Dictionary) -> AbilitySlot:
	var s := make("", a)
	s.mini = true
	s.custom_minimum_size = Vector2(46, 46)
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	s.tooltip_text = "%s\n%s" % [a.get("name", ""), a.get("text", "")]
	return s


func set_badge(text: String) -> void:
	if text != badge:
		badge = text
		queue_redraw()


func set_state(cd: float, cd_total: float, is_locked: bool, short: bool, active: bool) -> void:
	if is_equal_approx(cd, cooldown) and is_locked == locked and short == short_of and active == lit:
		return
	cooldown = cd
	cooldown_total = maxf(cd_total, 0.01)
	locked = is_locked
	short_of = short
	lit = active
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if mini:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		used.emit()
		accept_event()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var col := Color(str(ability.get("color", "#ffffff")))
	draw_style_box(UIKit.box(Color(0.03, 0.025, 0.02, 0.95), Color(UIKit.GOLD if lit else UIKit.GOLD_DIM, 1.0), 2, 4, 0, 0), r)
	var inner := r.grow(-3 if mini else -5)
	if icon:
		draw_texture_rect(icon, inner, false)
	else:
		# the ability's colour glowing out from the middle behind the symbol
		draw_rect(inner, col.darkened(0.62))
		for i in 8:
			var k := float(i + 1) / 8.0
			draw_circle(inner.get_center(), inner.size.x * 0.62 * (1.0 - k * 0.8), Color(col.darkened(0.55 - k * 0.5), 0.32))
		_symbol(inner, col.lightened(0.2))
	if locked:
		draw_rect(inner, Color(0, 0, 0, 0.72))
		_text("Lv %d" % int(ability.get("level", 1)), r.get_center() + Vector2(0, 7), 18, UIKit.MUTED, true)
	elif short_of:
		draw_rect(inner, Color(0.02, 0.03, 0.12, 0.5))
	if cooldown > 0.05 and not locked:
		var share := clampf(cooldown / cooldown_total, 0.0, 1.0)
		var c := inner.get_center()
		var pts := PackedVector2Array([c])
		var n := 32
		for i in n + 1:
			var a := -PI / 2.0 + TAU * share * float(i) / n
			var p := c + Vector2(cos(a), sin(a)) * inner.size.x
			pts.append(Vector2(clampf(p.x, inner.position.x, inner.end.x), clampf(p.y, inner.position.y, inner.end.y)))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.62))
		if cooldown >= 1.0 and not mini:
			_text(str(ceili(cooldown)), r.get_center() + Vector2(0, 9), 26, UIKit.GOLD_LIGHT, true)
	if key != "":
		_text(key, Vector2(10, 18), 15, UIKit.GOLD_LIGHT, false)
	if badge != "":
		var f := UIKit.display(800)
		var w := f.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_text(badge, Vector2(size.x - w - 4, size.y - 5), 17, Color.WHITE, false)


func _text(t: String, at: Vector2, fs: int, color: Color, centred: bool) -> void:
	var f := UIKit.display(800)
	var pos := at
	if centred:
		pos.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2.0
	draw_string_outline(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.9))
	draw_string(f, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## A simple white-gold symbol for each ability.
func _symbol(r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var s := r.size.x * 0.38
	var w := 4.0
	var light := Color(1, 0.97, 0.88)
	match str(ability.get("id", "")):
		"heroic_strike":  # an axe coming down
			draw_line(c + Vector2(-s * 0.9, s), c + Vector2(s * 0.5, -s * 0.6), col.lightened(0.2), w, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.15, -s * 0.75), c + Vector2(s * 0.75, -s), c + Vector2(s, -s * 0.35), c + Vector2(s * 0.55, -s * 0.2)]), light)
			draw_arc(c + Vector2(-s * 0.2, s * 0.2), s * 1.05, -2.6, -1.2, 12, Color(light, 0.5), 2.0, true)
		"rend":  # three claw cuts
			for i in 3:
				var dx := (i - 1) * s * 0.55
				draw_line(c + Vector2(dx - s * 0.35, -s * 0.85), c + Vector2(dx + s * 0.35, s * 0.85), light if i != 1 else col.lightened(0.4), w, true)
			for i in 3:
				draw_circle(c + Vector2((i - 1) * s * 0.55 + s * 0.4, s * 0.95), 3.0, col)
		"ground_slam":  # a fist hitting cracked ground
			draw_line(c + Vector2(-s, s * 0.55), c + Vector2(s, s * 0.55), light, w, true)
			for d in [Vector2(-0.6, 0.95), Vector2(0.0, 1.0), Vector2(0.6, 0.95)]:
				draw_line(c + Vector2(0, s * 0.55), c + Vector2(d.x * s, s * 0.55 + d.y * s * 0.45), col.lightened(0.3), 2.5, true)
			draw_rect(Rect2(c + Vector2(-s * 0.3, -s * 0.75), Vector2(s * 0.6, s * 0.75)), light)
			for i in 3:
				draw_line(c + Vector2(-s * 0.3, -s * 0.75 + i * s * 0.22), c + Vector2(s * 0.3, -s * 0.75 + i * s * 0.22), col.darkened(0.4), 1.5)
		"execute":  # an axe head over a red drop
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.9, -s * 0.9), c + Vector2(s * 0.6, -s * 0.9), c + Vector2(s * 0.9, -s * 0.25), c + Vector2(-s * 0.2, -s * 0.05)]), light)
			draw_line(c + Vector2(-s * 0.9, -s * 0.9), c + Vector2(-s * 0.9, s * 0.2), col.lightened(0.2), w, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.3, s * 0.2), c + Vector2(s * 0.55, s * 0.7), c + Vector2(s * 0.05, s * 0.7)]), Color("#ff3a2a"))
			draw_circle(c + Vector2(s * 0.3, s * 0.72), s * 0.26, Color("#ff3a2a"))
		"battle_fury":  # a flame
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.35, -s * 0.35), c + Vector2(s * 0.7, -s * 0.5), c + Vector2(s * 0.75, s * 0.25), c + Vector2(s * 0.35, s * 0.9), c + Vector2(-s * 0.35, s * 0.9), c + Vector2(-s * 0.75, s * 0.25), c + Vector2(-s * 0.55, -s * 0.45), c + Vector2(-s * 0.25, -s * 0.2)]), col.lightened(0.15))
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s * 0.35), c + Vector2(s * 0.35, s * 0.3), c + Vector2(s * 0.2, s * 0.85), c + Vector2(-s * 0.2, s * 0.85), c + Vector2(-s * 0.35, s * 0.3)]), light)
		"momentum":  # stacked chevrons climbing
			for i in 3:
				var y := s * (0.75 - i * 0.6)
				draw_polyline(PackedVector2Array([c + Vector2(-s * 0.7, y + s * 0.35), c + Vector2(0, y - s * 0.25), c + Vector2(s * 0.7, y + s * 0.35)]), light if i == 2 else col.lightened(0.3), w, true)
		"charge":  # two chevrons
			for dx in [-s * 0.55, s * 0.15]:
				draw_polyline(PackedVector2Array([c + Vector2(dx, -s * 0.7), c + Vector2(dx + s * 0.55, 0), c + Vector2(dx, s * 0.7)]), light, w + 2.0, true)
		"whirlwind":  # spinning arcs
			for i in 3:
				var a0 := TAU * i / 3.0
				draw_arc(c, s * (0.45 + i * 0.2), a0, a0 + 2.0, 16, [light, col, light][i], w, true)
		"last_stand":  # a shield with a cross
			var sh := PackedVector2Array([c + Vector2(-s * 0.75, -s * 0.8), c + Vector2(s * 0.75, -s * 0.8), c + Vector2(s * 0.75, 0), c + Vector2(0, s), c + Vector2(-s * 0.75, 0), c + Vector2(-s * 0.75, -s * 0.8)])
			draw_polyline(sh, light, w + 1.0, true)
			draw_line(c + Vector2(0, -s * 0.55), c + Vector2(0, s * 0.45), col, w + 2.0, true)
			draw_line(c + Vector2(-s * 0.4, -s * 0.15), c + Vector2(s * 0.4, -s * 0.15), col, w + 2.0, true)
		"fireball":  # a ball with a flame tail
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.1, -s * 0.45), c + Vector2(-s, -s * 0.9), c + Vector2(-s * 0.35, s * 0.05), c + Vector2(-s * 0.9, s * 0.5), c + Vector2(s * 0.1, s * 0.45)]), Color(col, 0.85))
			draw_circle(c + Vector2(s * 0.25, 0), s * 0.5, light)
		"ice_lance":  # a long shard
			draw_colored_polygon(PackedVector2Array([c + Vector2(s, -s), c + Vector2(s * 0.1, s * 0.25), c + Vector2(-s, s), c + Vector2(-s * 0.25, -s * 0.1)]), light)
			draw_line(c + Vector2(s, -s), c + Vector2(-s, s), col, 1.5, true)
		"frost_nova":  # a snowflake
			for i in 6:
				var a := TAU * i / 6.0
				var tip := c + Vector2(cos(a), sin(a)) * s
				draw_line(c, tip, light, w, true)
				var mid := c + Vector2(cos(a), sin(a)) * s * 0.55
				for side in [-0.6, 0.6]:
					draw_line(mid, mid + Vector2(cos(a + side), sin(a + side)) * s * 0.3, col, 2.0, true)
		"blink":  # a burst of light
			for i in 8:
				var a := TAU * i / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.25, c + Vector2(cos(a), sin(a)) * s * (1.0 if i % 2 == 0 else 0.6), light, w, true)
			draw_circle(c, s * 0.22, col)
		"aimed_shot":  # a crosshair
			draw_arc(c, s * 0.7, 0, TAU, 32, light, w, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * s * 0.35, c + d * s, col, w, true)
			draw_circle(c, 3.0, light)
		"quick_shot":  # an arrow
			draw_line(c + Vector2(-s, s), c + Vector2(s * 0.8, -s * 0.8), light, w, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s, -s), c + Vector2(s * 0.3, -s * 0.75), c + Vector2(s * 0.75, -s * 0.3)]), light)
			draw_line(c + Vector2(-s, s), c + Vector2(-s * 0.55, s * 0.95), col, w, true)
			draw_line(c + Vector2(-s, s), c + Vector2(-s * 0.95, s * 0.55), col, w, true)
		"disengage":  # a leap backwards
			draw_arc(c + Vector2(s * 0.1, s * 0.3), s * 0.75, PI, TAU, 20, light, w + 1.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.65, s * 0.3), c + Vector2(-s, -s * 0.05), c + Vector2(-s * 0.35, -s * 0.05)]), light)
		"volley":  # arrows raining down
			for dx in [-s * 0.6, 0.0, s * 0.6]:
				var top := c + Vector2(dx, -s)
				var tip := c + Vector2(dx, s * 0.7)
				draw_line(top, tip, light, w - 0.5, true)
				draw_colored_polygon(PackedVector2Array([tip + Vector2(0, s * 0.3), tip + Vector2(-s * 0.18, 0), tip + Vector2(s * 0.18, 0)]), col.lightened(0.3))
		_:
			draw_string(UIKit.display(800), c + Vector2(-s * 0.5, s * 0.4), str(ability.get("name", "?")).substr(0, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 1.6), light)
