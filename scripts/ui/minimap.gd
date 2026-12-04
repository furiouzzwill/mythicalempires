class_name Minimap
extends Control
## The round map in the top-right corner: the world seen from straight above (north up),
## centred on the hero. On top of it: the hero's arrow, people (with their ! and ? quest
## marks), monsters (red, elites ringed in gold), and where your quests want you to go (a
## gold ring, or an arrow on the rim when it's off the map). The zone's name sits above it.
## The mouse wheel over it, or its + and - buttons, zooms. Indoors (no ground under the
## scene) it shows the marks on a plain disc.
##
## The overhead view is a second camera in a small SubViewport, redrawn a dozen times a
## second. 3D labels (names, quest marks) are moved to their own render layer as they appear
## so that camera doesn't draw them; the main camera still sees every layer.

const SIZE := 240.0                            # across, in px
const RANGES := [30.0, 55.0, 90.0, 150.0]      # metres from the centre to the rim
const LABEL_LAYER := 1 << 19                   # render layer 20: what the map camera skips
const REDRAW := 1.0 / 12.0
const HEIGHT := 140.0                          # how far above the hero the map camera hangs
const RED := Color("#e0503c")
const QUEST := Color("#ffd23a")

var gp: Gameplay
var range_i := 1
var indoors := false
var _vp: SubViewport
var _cam: Camera3D
var _view: TextureRect
var _marks: Control
var _zone: Label
var _redraw_t := 0.0
var _font: Font


func setup(gameplay: Gameplay) -> void:
	gp = gameplay
	_font = UIKit.display(700)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	offset_right = -28
	offset_top = 16
	offset_left = offset_right - SIZE
	offset_bottom = offset_top + SIZE + 30
	custom_minimum_size = Vector2(SIZE, SIZE + 30)
	var scene: Node = gp.valoria
	indoors = gp.terrain == null or ("place_tag" in scene and str(scene.get("place_tag")) != "")
	# the zone's name above the map
	_zone = UIKit.label("", 17, UIKit.GOLD_LIGHT, _font)
	_zone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_zone.add_theme_constant_override("outline_size", 6)
	_zone.position = Vector2(-20, 0)
	_zone.size = Vector2(SIZE + 40, 24)
	_zone.clip_text = true
	add_child(_zone)
	_name_zone()
	# the overhead view
	if not indoors:
		_vp = SubViewport.new()
		_vp.size = Vector2i(256, 256)
		_vp.msaa_3d = Viewport.MSAA_DISABLED
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_vp.positional_shadow_atlas_size = 0
		add_child(_vp)
		_cam = Camera3D.new()
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = RANGES[range_i] * 2.0
		_cam.near = 1.0
		_cam.far = HEIGHT + 200.0
		_cam.rotation_degrees = Vector3(-90, 0, 0)  # looking down, north at the top
		_cam.cull_mask = 0xFFFFF & ~LABEL_LAYER
		_cam.environment = _map_environment()
		_vp.add_child(_cam)
		_cam.current = true
		_view = TextureRect.new()
		_view.texture = _vp.get_texture()
		_view.position = Vector2(0, 30)
		_view.size = Vector2(SIZE, SIZE)
		_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_view.stretch_mode = TextureRect.STRETCH_SCALE
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var circle := ShaderMaterial.new()
		circle.shader = _round_shader()
		_view.material = circle
		add_child(_view)
		for n in get_tree().root.find_children("*", "VisualInstance3D", true, false):
			_hide_from_map(n)
		get_tree().node_added.connect(_hide_from_map)
	# the marks on top, and the disc that catches the mouse wheel
	_marks = Control.new()
	_marks.position = Vector2(0, 30)
	_marks.size = Vector2(SIZE, SIZE)
	_marks.mouse_filter = Control.MOUSE_FILTER_STOP
	_marks.tooltip_text = ""
	_marks.draw.connect(_draw_marks)
	_marks.gui_input.connect(_on_map_input)
	add_child(_marks)
	for b in [["+", -1, SIZE - 30.0], ["−", 1, 4.0]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.focus_mode = Control.FOCUS_NONE
		btn.position = Vector2(b[2], 30 + SIZE - 30)
		btn.size = Vector2(26, 26)
		btn.add_theme_font_size_override("font_size", 16)
		btn.tooltip_text = "Zoom in" if b[1] < 0 else "Zoom out"
		btn.pressed.connect(zoom.bind(b[1]))
		add_child(btn)


## Zoom in (-1) or out (+1).
func zoom(step: int) -> void:
	range_i = clampi(range_i + step, 0, RANGES.size() - 1)
	if _cam:
		_cam.size = RANGES[range_i] * 2.0
		_redraw_t = 0.0
	_marks.queue_redraw()


func view_range() -> float:
	return RANGES[range_i]


func _on_map_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(-1)
			_marks.accept_event()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1)
			_marks.accept_event()


## Names, quest marks, particles and the like stay off the map.
func _hide_from_map(n: Node) -> void:
	if n is Label3D or n is Sprite3D or n is CPUParticles3D or n is GPUParticles3D:
		(n as VisualInstance3D).layers = LABEL_LAYER


func _map_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1d1914")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 0.97, 0.92)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	return env


func _round_shader() -> Shader:
	var s := Shader.new()
	s.code = """shader_type canvas_item;
void fragment() {
	float r = length(UV - 0.5);
	COLOR = texture(TEXTURE, UV);
	COLOR.rgb *= 1.0 - smoothstep(0.30, 0.5, r) * 0.25;
	COLOR.a *= 1.0 - smoothstep(0.485, 0.5, r);
}"""
	return s


func _process(delta: float) -> void:
	if gp == null or gp.player == null or not is_instance_valid(gp.player):
		return
	var p := gp.player.global_position
	if _cam:
		_cam.global_position = Vector3(p.x, p.y + HEIGHT, p.z)
		_redraw_t -= delta
		if _redraw_t <= 0.0:
			_redraw_t = REDRAW
			_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_name_zone()
	_marks.queue_redraw()


## The place the world last named (the world HUD's title), or the zone's own name.
func _name_zone() -> void:
	var zone_name := ""
	if gp.world_hud and "zone_title" in gp.world_hud:
		zone_name = str(gp.world_hud.zone_title)
	if zone_name == "":
		zone_name = str(FieldsData.data().get("zone", "Valoria"))
	_zone.text = zone_name


## What's on the map right now, nearest last: [{kind, id, at, mark}] where kind is "npc",
## "monster", "quest" (a spot on the map) or "quest_edge" (off the map: at is on the rim),
## and at is in px from the centre (x east, y south).
func markers() -> Array:
	var out: Array = []
	if gp == null or gp.player == null:
		return out
	var p := gp.player.global_position
	var r := SIZE * 0.5
	var k := r / view_range()
	for m in get_tree().get_nodes_in_group("monsters"):
		if not m.is_alive():
			continue
		var v := Vector2(m.global_position.x - p.x, m.global_position.z - p.z) * k
		if v.length() < r - 5.0:
			out.append({"kind": "monster", "id": m.kind, "at": v, "mark": "elite" if m.is_elite() else ("dummy" if m.is_dummy() else "")})
	for id in gp.npcs:
		var n: Node3D = gp.npcs[id]
		if not is_instance_valid(n):
			continue
		var v := Vector2(n.global_position.x - p.x, n.global_position.z - p.z) * k
		if v.length() < r - 6.0:
			var mark := Hero.marker_for(id)
			if mark == "" and FieldsData.npc(id).has("vendor"):
				mark = "vendor"
			out.append({"kind": "npc", "id": id, "at": v, "mark": mark})
	if gp.hud:
		for id in Hero.active_quests():
			if Hero.is_complete(id):
				continue  # its "?" is already on the person to hand it in to
			var t: Vector3 = gp.hud.quest_target(id)
			if t == Vector3.INF:
				continue
			var v := Vector2(t.x - p.x, t.z - p.z) * k
			if v.length() < r - 12.0:
				out.append({"kind": "quest", "id": id, "at": v, "mark": ""})
			elif v.length() > 0.01:
				out.append({"kind": "quest_edge", "id": id, "at": v.normalized() * (r - 9.0), "mark": ""})
	return out


func _draw_marks() -> void:
	var r := SIZE * 0.5
	var c := Vector2(r, r)
	if indoors:
		_marks.draw_circle(c, r, Color(0.09, 0.075, 0.06, 0.88))
	var k := r / view_range()
	var all := markers()
	for m in all:
		if m.kind == "quest":
			_marks.draw_circle(c + m.at, maxf(12.0 * k, 7.0), Color(QUEST, 0.22))
			_marks.draw_arc(c + m.at, maxf(12.0 * k, 7.0), 0, TAU, 24, QUEST, 1.5, true)
	for m in all:
		var at: Vector2 = c + m.at
		match m.kind:
			"monster":
				if m.mark == "elite":
					_marks.draw_circle(at, 5.5, Color(0, 0, 0, 0.7))
					_marks.draw_circle(at, 4.0, RED)
					_marks.draw_arc(at, 6.5, 0, TAU, 16, UIKit.GOLD, 1.5, true)
				else:
					_marks.draw_circle(at, 3.6, Color(0, 0, 0, 0.6))
					_marks.draw_circle(at, 2.6, Color("#9a9a9a") if m.mark == "dummy" else RED)
			"npc":
				if m.mark == "!" or m.mark == "?":
					_glyph(at, m.mark, 20, QUEST)
				elif m.mark == "…":
					_glyph(at, "?", 17, Color("#9a9a9a"))
				else:
					_marks.draw_circle(at, 4.0, Color(0, 0, 0, 0.7))
					_marks.draw_circle(at, 2.8, UIKit.GOLD if m.mark == "vendor" else Color("#f2e6c8"))
			"quest_edge":
				var d: Vector2 = (m.at as Vector2).normalized()
				var side := Vector2(-d.y, d.x)
				var tip := at + d * 7.0
				var tri := PackedVector2Array([tip, at - d * 4.0 + side * 6.0, at - d * 4.0 - side * 6.0])
				_marks.draw_colored_polygon(PackedVector2Array([tip + d * 1.5, at - d * 5.5 + side * 7.5, at - d * 5.5 - side * 7.5]), Color(0, 0, 0, 0.7))
				_marks.draw_colored_polygon(tri, QUEST)
	# the hero, at the centre, pointing the way they face
	var yaw: float = gp.player.model.rotation.y - PI if gp.player.model else gp.player.cam_yaw
	var f := Vector2(-sin(yaw), -cos(yaw))
	var s := Vector2(-f.y, f.x)
	var arrow := PackedVector2Array([c + f * 9.0, c - f * 6.0 + s * 6.5, c - f * 2.5, c - f * 6.0 - s * 6.5])
	var shadow := PackedVector2Array()
	for v in arrow:
		shadow.append(c + (v - c) * 1.35)
	_marks.draw_colored_polygon(shadow, Color(0, 0, 0, 0.75))
	_marks.draw_colored_polygon(arrow, Color("#fff4d6"))
	# the rim, and north
	_marks.draw_arc(c, r - 1.5, 0, TAU, 64, Color("#2a2118"), 4.0, true)
	_marks.draw_arc(c, r - 3.5, 0, TAU, 64, UIKit.GOLD, 1.5, true)
	_marks.draw_circle(c + Vector2(0, -r + 2), 10.0, Color("#2a2118"))
	_marks.draw_arc(c + Vector2(0, -r + 2), 10.0, 0, TAU, 20, UIKit.GOLD, 1.2, true)
	_glyph(c + Vector2(0, -r + 2), "N", 13, UIKit.GOLD_LIGHT)


func _glyph(at: Vector2, text: String, size: int, color: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := at + Vector2(-w * 0.5, size * 0.36)
	_marks.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.9))
	_marks.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
