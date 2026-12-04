class_name WorldMap
extends Control
## The big map on M: the whole zone you're in, drawn from straight above when it opens and
## toned like old parchment, with its named places, the monster camps (red, with what lives
## there), the people with quests (! and ?) and shops, the spots your quests want you at
## (gold rings with the quest's name), and you. Mouse wheel zooms toward the pointer, drag to
## move around, M or Esc closes. Indoors (no ground under the scene) it shows the marks on
## plain parchment.
##
## The overhead picture comes from a camera in a 2048 px SubViewport that renders once each
## time the map opens. It skips render layer 20, where the minimap puts names and particles.

const PICTURE := 2048
const MAP_PX := 820.0                 # the map's square on screen, before zooming
const SHOWN := 500.0                  # opens zoomed in until about this many metres fit across
const ZOOMS := [1.0, 1.8, 3.2, 5.5]
const HEIGHT := 400.0                 # how far above the ground the picture is taken
const QUEST := Color("#ffd23a")
const RED := Color("#d8432f")
const INK := Color("#2b2015")

var gp: Gameplay
var indoors := false
var bounds := Rect2()                 # the square of the world on the map (x, z), metres
var zoom_i := 0
var pan := Vector2.ZERO               # where the picture's top-left corner sits in the map box
var _vp: SubViewport
var _cam: Camera3D
var _picture: TextureRect
var _box: Control                     # the clipped map area
var _marks: Control
var _title: Label
var _sub: Label
var _font: Font
var _drag := false
var _drag_from := Vector2.ZERO


func setup(gameplay: Gameplay) -> void:
	gp = gameplay
	_font = UIKit.display(700)
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scene: Node = gp.valoria
	indoors = gp.terrain == null or ("place_tag" in scene and str(scene.get("place_tag")) != "")
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	# the frame
	var frame := UIKit.panel(16)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.grow_horizontal = Control.GROW_DIRECTION_BOTH
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	frame.custom_minimum_size = Vector2(MAP_PX + 40, 0)
	add_child(frame)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	frame.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -4)
	head.add_child(titles)
	_title = UIKit.label("", 32, UIKit.GOLD_LIGHT, _font)
	titles.add_child(_title)
	_sub = UIKit.label("", 16, UIKit.MUTED)
	titles.add_child(_sub)
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(40, 40)
	close.tooltip_text = "Close (M)"
	close.pressed.connect(func() -> void: visible = false)
	head.add_child(close)
	# the map itself
	_box = Control.new()
	_box.custom_minimum_size = Vector2(MAP_PX, MAP_PX)
	_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.clip_contents = true
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.gui_input.connect(_on_map_input)
	col.add_child(_box)
	var paper := ColorRect.new()
	paper.color = Color("#d9c9a3")
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(paper)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tone := ShaderMaterial.new()
	tone.shader = _parchment_shader()
	_picture.material = tone
	_box.add_child(_picture)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	_box.add_child(_marks)
	var key := UIKit.label("!  new quest      ?  hand in      ●  shop      ◯  monsters      ◎  quest\n"
		+ "Scroll to zoom, drag to look around, M to close", 15, UIKit.MUTED)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(key)


## Open or close the map.
func toggle() -> void:
	if visible:
		visible = false
	else:
		open()


func open() -> void:
	bounds = _zone_bounds()
	_title.text = _zone_name()
	_sub.text = _zone_sub()
	if not indoors:
		_take_picture()
	zoom_i = 0  # big zones (Valoria) open zoomed in round the hero
	while zoom_i < ZOOMS.size() - 1 and bounds.size.x / ZOOMS[zoom_i] > SHOWN:
		zoom_i += 1
	_fit()
	visible = true
	_marks.queue_redraw()


## The square of the world the map covers: the scene's map_bounds() if it has one, the
## playable land otherwise (inside Valoria's boundary walls, a start zone's mountains), or
## indoors the people and you, with room round them.
func _zone_bounds() -> Rect2:
	var scene: Node = gp.valoria
	var r := Rect2()
	if scene.has_method("map_bounds"):
		r = scene.map_bounds()
	elif gp.terrain is ValoriaTerrain:
		r = Rect2(-400, -410, 800, 850)
	elif gp.terrain != null and "size" in gp.terrain:
		var s: float = gp.terrain.size - 10.0
		r = Rect2(-s, -s, s * 2.0, s * 2.0)
	else:
		var p := gp.player.global_position
		r = Rect2(p.x, p.z, 0, 0)
		for id in gp.npcs:
			var n: Node3D = gp.npcs[id]
			r = r.expand(Vector2(n.global_position.x, n.global_position.z))
		r = r.grow(20.0)
	var side := maxf(r.size.x, r.size.y)
	return Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))


func _zone_name() -> String:
	var z := str(FieldsData.data().get("zone", ""))
	if z == "" and gp.terrain is ValoriaTerrain:
		z = "Valoria and the Valorian Fields"
	if indoors and gp.world_hud and str(gp.world_hud.get("zone_title")) != "":
		z = str(gp.world_hud.zone_title)
	return z


func _zone_sub() -> String:
	var lv := str(FieldsData.data().get("levels", ""))
	if lv == "" and gp.terrain is ValoriaTerrain:
		lv = "1-5"
	return "Levels %s" % GameData.level_range(lv) if lv != "" else ""


func _take_picture() -> void:
	if _vp == null:
		_vp = SubViewport.new()
		_vp.size = Vector2i(PICTURE, PICTURE)
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_vp.positional_shadow_atlas_size = 0
		add_child(_vp)
		_cam = Camera3D.new()
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.near = 1.0
		_cam.far = HEIGHT + 300.0
		_cam.rotation_degrees = Vector3(-90, 0, 0)
		_cam.cull_mask = 0xFFFFF & ~Minimap.LABEL_LAYER
		_cam.environment = _picture_environment()
		_vp.add_child(_cam)
		_cam.current = true
		_picture.texture = _vp.get_texture()
	var c := bounds.get_center()
	_cam.size = bounds.size.y
	_cam.global_position = Vector3(c.x, HEIGHT, c.y)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _picture_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#d9c9a3")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 0.97, 0.92)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	return env


func _parchment_shader() -> Shader:
	var s := Shader.new()
	s.code = """shader_type canvas_item;
// the overhead picture, toned toward old parchment
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 sepia = vec3(l) * vec3(1.08, 0.95, 0.74);
	COLOR = vec4(mix(c.rgb, sepia, 0.38) * 1.04, c.a);
}"""
	return s


# ---------------------------------------------------------------- zoom and pan

func zoom_level() -> float:
	return ZOOMS[zoom_i]


## Zoom one step in (-1 out) keeping the world under `at` (in the map box) where it is.
func zoom(step: int, at: Vector2 = Vector2(MAP_PX, MAP_PX) * 0.5) -> void:
	var before := zoom_level()
	zoom_i = clampi(zoom_i + step, 0, ZOOMS.size() - 1)
	var k := zoom_level() / before
	pan = at - (at - pan) * k
	_clamp_pan()
	_place_picture()


func _fit() -> void:
	pan = Vector2.ZERO
	if zoom_i > 0:  # centre on the hero
		var me := to_map(gp.player.global_position)
		pan += Vector2(MAP_PX, MAP_PX) * 0.5 - me
	_clamp_pan()
	_place_picture()


func _clamp_pan() -> void:
	var side := MAP_PX * zoom_level()
	pan.x = clampf(pan.x, MAP_PX - side, 0.0)
	pan.y = clampf(pan.y, MAP_PX - side, 0.0)


func _place_picture() -> void:
	_picture.position = pan
	_picture.size = Vector2.ONE * MAP_PX * zoom_level()
	_marks.queue_redraw()


func _on_map_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			zoom(1, e.position)
			_box.accept_event()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			zoom(-1, e.position)
			_box.accept_event()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			_drag_from = e.position
			_box.accept_event()
	elif e is InputEventMouseMotion and _drag:
		pan += e.position - _drag_from
		_drag_from = e.position
		_clamp_pan()
		_place_picture()
		_box.accept_event()


## A world position on the map box, in px.
func to_map(p: Vector3) -> Vector2:
	var u := (Vector2(p.x, p.z) - bounds.position) / bounds.size
	return pan + u * MAP_PX * zoom_level()


# ---------------------------------------------------------------- what's on it

func _process(_delta: float) -> void:
	if visible:
		_marks.queue_redraw()


## Everything drawn on the map: [{kind, id, at, label, r}] with kind "place", "camp", "npc",
## "quest" or "player", at in px within the map box and r a radius in px (camps, quests).
func markers() -> Array:
	var out: Array = []
	var k := MAP_PX * zoom_level() / bounds.size.x
	var d := FieldsData.data()
	if not indoors:
		for camp in d.get("camps", []):
			if not camp.has("x"):
				continue
			var after: String = camp.get("after", "")
			if after != "" and not Hero.quest_state(after) in ["active", "complete", "done"]:
				continue
			var m := FieldsData.monster(camp.monster)
			var label := str(m.get("name", camp.monster)) + ("  (Elite)" if m.get("elite", false) else "")
			out.append({"kind": "camp", "id": camp.id, "at": to_map(Vector3(float(camp.x), 0, float(camp.z))),
				"label": label, "r": maxf(float(camp.get("r", 8)) * k, 7.0), "elite": m.get("elite", false)})
		for id in d.get("places", {}):
			var pl: Dictionary = d.places[id]
			if pl.has("x"):
				out.append({"kind": "place", "id": id, "at": to_map(Vector3(float(pl.x), 0, float(pl.z))), "label": _capital(str(pl.get("name", id))), "r": 0.0})
	for id in gp.npcs:
		var n: Node3D = gp.npcs[id]
		if not is_instance_valid(n):
			continue
		var mark := Hero.marker_for(id)
		if mark == "" and FieldsData.npc(id).has("vendor"):
			mark = "vendor"
		out.append({"kind": "npc", "id": id, "at": to_map(n.global_position), "label": str(FieldsData.npc(id).get("name", id)), "mark": mark, "r": 0.0})
	if gp.hud:
		for id in Hero.active_quests():
			if Hero.is_complete(id):
				continue
			var t: Vector3 = gp.hud.quest_target(id)
			if t != Vector3.INF:
				out.append({"kind": "quest", "id": id, "at": to_map(t), "label": str(FieldsData.quest(id).get("title", id)), "r": maxf(14.0 * k, 9.0)})
	out.append({"kind": "player", "id": "you", "at": to_map(gp.player.global_position), "label": "", "r": 0.0})
	return out


func _capital(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else s


func _draw_marks() -> void:
	var all := markers()
	var labels: Array = []
	for m in all:
		var at: Vector2 = m.at
		match m.kind:
			"camp":
				_marks.draw_circle(at, m.r, Color(RED, 0.18))
				_marks.draw_arc(at, m.r, 0, TAU, 32, Color(RED, 0.85), 2.0 if m.elite else 1.4, true)
				if m.elite:
					_marks.draw_arc(at, m.r + 3.0, 0, TAU, 32, UIKit.GOLD, 1.4, true)
				labels.append([at + Vector2(0, m.r + 13), m.label, 13, Color("#5a140c"), Color(1, 0.95, 0.85, 0.75)])
			"place":
				var dia := PackedVector2Array([at + Vector2(0, -4), at + Vector2(4, 0), at + Vector2(0, 4), at + Vector2(-4, 0)])
				_marks.draw_colored_polygon(dia, INK)
				labels.append([at + Vector2(0, -9), m.label, 15, INK, Color(0.95, 0.9, 0.78, 0.8)])
			"quest":
				_marks.draw_circle(at, m.r, Color(QUEST, 0.25))
				_marks.draw_arc(at, m.r, 0, TAU, 32, Color("#b8860b"), 2.0, true)
				_marks.draw_arc(at, m.r + 4.0, 0, TAU, 32, Color(QUEST, 0.8), 1.2, true)
	for m in all:
		var at: Vector2 = m.at
		if m.kind == "npc":
			if m.mark == "!" or m.mark == "?":
				_glyph(at, m.mark, 24, QUEST, 6)
			elif m.mark == "vendor":
				_marks.draw_circle(at, 5.0, INK)
				_marks.draw_circle(at, 3.6, UIKit.GOLD)
			else:
				_marks.draw_circle(at, 3.5, INK)
				_marks.draw_circle(at, 2.4, Color("#f6ecd2"))
	for m in all:
		if m.kind == "quest":  # quest names go first
			labels.push_front([(m.at as Vector2) + Vector2(0, -m.r - 8), m.label, 15, Color("#4a3300"), Color(1, 0.92, 0.55, 0.85)])
	# names, most important first, skipping any that would land on one already written
	var taken: Array[Rect2] = []
	for l in labels:
		var w := _font.get_string_size(l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, l[2]).x
		var box := Rect2(l[0] - Vector2(w * 0.5 + 3, l[2] * 0.6), Vector2(w + 6, l[2] * 1.2))
		if taken.any(func(t: Rect2) -> bool: return t.intersects(box)):
			continue
		taken.append(box)
		_label(l[0], l[1], l[2], l[3], l[4])
	# you
	for m in all:
		if m.kind == "player":
			_hero_arrow(m.at)
	# a dark edge round the map
	_marks.draw_rect(Rect2(Vector2.ZERO, Vector2(MAP_PX, MAP_PX)), INK, false, 3.0)


func _hero_arrow(at: Vector2) -> void:
	var yaw: float = gp.player.model.rotation.y - PI if gp.player.model else gp.player.cam_yaw
	var f := Vector2(-sin(yaw), -cos(yaw))
	var s := Vector2(-f.y, f.x)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	_marks.draw_arc(at, 14.0 + pulse * 6.0, 0, TAU, 32, Color(1, 1, 1, 0.55 - pulse * 0.35), 2.0, true)
	var arrow := PackedVector2Array([at + f * 14.0, at - f * 9.0 + s * 10.0, at - f * 4.0, at - f * 9.0 - s * 10.0])
	var shadow := PackedVector2Array()
	for v in arrow:
		shadow.append(at + (v - at) * 1.3)
	_marks.draw_colored_polygon(shadow, Color(0, 0, 0, 0.8))
	_marks.draw_colored_polygon(arrow, Color("#fff4d6"))


func _glyph(at: Vector2, text: String, size: int, color: Color, outline: int) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := at + Vector2(-w * 0.5, size * 0.36)
	_marks.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.9))
	_marks.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


## Text centred on `at`, with a soft halo so it reads on any ground.
func _label(at: Vector2, text: String, size: int, color: Color, halo: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := at + Vector2(-w * 0.5, size * 0.36)
	_marks.draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, halo)
	_marks.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
