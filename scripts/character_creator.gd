extends Control
## Character creation: pick a side, a race, a sex and a class, name your hero, then enter
## your race's home city. Everything on screen comes from GameData, so a new race or class
## added to data/game_data.json shows up here without touching this script.
##
## Test hooks, after "--" on the command line:
##   --side=dark --race=grimgrove --sex=female --cls=mage --name=Zizzla
##   --shot=/tmp/creator.png   (waits for the screen to settle, saves a screenshot, quits)

const BACKDROP_ART := "res://assets/concept/valoria_style_v01.png"
const CITY_ART := "res://assets/concept/%s_style_v01.png"
const FACE_PATH := "res://assets/ui/portraits/%s_%s_face.png"
const CLASS_ICON := "res://assets/ui/icons/class_%s.png"
const BLUR_SHADER := preload("res://shaders/blurred_backdrop.gdshader")
const SAVE_PATH := "user://characters.json"
const WORLD_SCENE := "res://scenes/valoria.tscn"  # for races without a start zone yet
const NAME_RULE := "^[A-Za-z][A-Za-z']{1,15}$"
const SIDE_LABEL := {"good": "Good Realms", "dark": "Dark Realms"}
const BACKDROP_TINT := {"good": Color(1.0, 0.95, 0.88), "dark": Color(0.62, 0.42, 0.95)}

## Off in tests, which only check the saving.
var entering_world := true
var side := "good"
var race_id := "valoria"
var sex := "male"
var cls_id := "warrior"

var _rng := RandomNumberGenerator.new()
var _name_is_generated := true
var _backdrop_mat: ShaderMaterial
var _race_group := ButtonGroup.new()
var _class_group := ButtonGroup.new()
var _sex_group := ButtonGroup.new()
var _side_group := ButtonGroup.new()
var _side_buttons := {}
var _sex_buttons := {}
var _class_buttons := {}
var _race_list: VBoxContainer
var _trait_icon: Control
var _trait_name: Label
var _trait_text: Label
var _trait_from: Label
var _preview: CharacterPreview
var _name_edit: LineEdit
var _name_error: Label
var _title_line: RichTextLabel
var _class_text: Label
var _class_stats: RichTextLabel
var _abilities: GridContainer
var _city_art: TextureRect
var _city_blank: Control
var _city_blank_label: Label
var _city_name: Label
var _city_sub: Label
var _city_ruler: Label
var _zone_name: Label
var _zone_levels: Label
var _zone_monsters: Label
var _road: VBoxContainer
var _enter_title: Label
var _enter_sub: Label
var _toast: PanelContainer
var _toast_label: Label


func _ready() -> void:
	_rng.randomize()
	theme = UIKit.make_theme()
	_build()
	_apply_test_args()
	_rebuild_race_list()
	_refresh(true)
	var shot := _arg("shot")
	if shot != "":
		_take_screenshot(shot)


# ---------------------------------------------------------------- layout

func _build() -> void:
	var backdrop := TextureRect.new()
	backdrop.texture = load(BACKDROP_ART)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = BLUR_SHADER
	_backdrop_mat.set_shader_parameter("tint", BACKDROP_TINT.good)
	backdrop.material = _backdrop_mat
	add_child(backdrop)
	add_child(_vignette())

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for m in [["margin_left", 40], ["margin_right", 40], ["margin_top", 12], ["margin_bottom", 24]]:
		margin.add_theme_constant_override(m[0], m[1])
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var title := UIKit.label("Mythical Empires", 64, UIKit.GOLD, UIKit.title_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	title.add_theme_constant_override("shadow_offset_y", 4)
	col.add_child(title)
	col.add_child(_tabs())

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	body.add_child(_race_panel())
	body.add_child(_hero_panel())
	body.add_child(_city_panel())

	col.add_child(_footer())
	_build_toast()


func _vignette() -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.set_color(1, Color(0, 0, 0, 0.82))
	g.add_point(0.45, Color(0, 0, 0, 0.15))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.45)
	tex.fill_to = Vector2(1.05, 1.05)
	var v := TextureRect.new()
	v.texture = tex
	v.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	v.stretch_mode = TextureRect.STRETCH_SCALE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _tabs() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	for t in ["Character", "Armory", "Talents", "Codex", "Achievements"]:
		var b := Button.new()
		b.text = t
		b.custom_minimum_size = Vector2(132, 38)
		b.focus_mode = Control.FOCUS_NONE
		if t == "Character":
			b.toggle_mode = true
			b.button_pressed = true
			b.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			b.disabled = true
			b.tooltip_text = "Coming soon"
		row.add_child(b)
	return row


func _race_panel() -> PanelContainer:
	var p := UIKit.panel(20)
	p.custom_minimum_size = Vector2(430, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(UIKit.section_header("Race"))

	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 8)
	for s in ["good", "dark"]:
		var b := Button.new()
		b.text = SIDE_LABEL[s]
		b.toggle_mode = true
		b.button_group = _side_group
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		var c := _side_color(s)
		var picked := UIKit.box(Color(c.darkened(0.7), 0.95), c, 1, 3)
		picked.border_width_bottom = 3
		UIKit.style_toggle(b, UIKit.box(UIKit.ROW_BG, Color(UIKit.GOLD_DIM, 0.45)),
			UIKit.box(UIKit.ROW_HOVER, Color(c, 0.8)), picked)
		b.pressed.connect(_pick_side.bind(s))
		sides.add_child(b)
		_side_buttons[s] = b
	v.add_child(sides)

	_race_list = VBoxContainer.new()
	_race_list.add_theme_constant_override("separation", 7)
	_race_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_race_list)

	var trait_box := PanelContainer.new()
	trait_box.add_theme_stylebox_override("panel", UIKit.box(UIKit.ROW_BG, Color(UIKit.GOLD_DIM, 0.5), 1, 3, 12, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	trait_box.add_child(row)
	_trait_icon = Control.new()
	_trait_icon.custom_minimum_size = Vector2(52, 52)
	row.add_child(_trait_icon)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trait_name = UIKit.label("", 19, UIKit.GOLD, UIKit.display(700))
	_trait_text = UIKit.para("", 17, UIKit.TEXT)
	_trait_from = UIKit.label("", 14, UIKit.FAINT, UIKit.body_italic())
	tv.add_child(_trait_name)
	tv.add_child(_trait_text)
	tv.add_child(_trait_from)
	row.add_child(tv)
	v.add_child(trait_box)
	return p


func _hero_panel() -> PanelContainer:
	var p := UIKit.panel(22)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	v.add_child(top)
	_preview = CharacterPreview.new()
	_preview.custom_minimum_size = Vector2(350, 540)
	top.add_child(_preview)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(right)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 0)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 16
	_name_edit.placeholder_text = "Name your hero"
	_name_edit.custom_minimum_size = Vector2(0, 56)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(_on_name_typed)
	_name_edit.text_submitted.connect(func(_t): _enter_world())
	name_row.add_child(_name_edit)
	var rnd := Button.new()
	rnd.text = "Random"
	rnd.tooltip_text = "A random name for this race"
	rnd.custom_minimum_size = Vector2(118, 56)
	rnd.focus_mode = Control.FOCUS_NONE
	rnd.pressed.connect(_random_name)
	name_row.add_child(rnd)
	right.add_child(name_row)
	_name_error = UIKit.label("", 15, UIKit.ERROR)
	right.add_child(_name_error)

	_title_line = UIKit.rich(26)
	_title_line.add_theme_font_override("normal_font", UIKit.body_medium())
	right.add_child(_title_line)

	var sexes := HBoxContainer.new()
	sexes.add_theme_constant_override("separation", 8)
	for s in ["male", "female"]:
		var b := Button.new()
		b.text = s.capitalize()
		b.toggle_mode = true
		b.button_group = _sex_group
		b.custom_minimum_size = Vector2(120, 40)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_pick_sex.bind(s))
		sexes.add_child(b)
		_sex_buttons[s] = b
	right.add_child(sexes)

	right.add_child(_spacer(4))
	right.add_child(UIKit.section_header("Class", 20))
	var classes := HBoxContainer.new()
	classes.add_theme_constant_override("separation", 18)
	classes.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in GameData.classes:
		var cls: Dictionary = GameData.classes[c]
		var cc := Color(str(cls.get("color", "#ffffff")))
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _class_group
		b.custom_minimum_size = Vector2(100, 100)
		b.icon = load(CLASS_ICON % c)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = cls.get("text", "")
		var picked := UIKit.box(Color(0, 0, 0, 0.6), cc, 2, 4, 3, 3)
		picked.shadow_color = Color(cc, 0.55)
		picked.shadow_size = 14
		UIKit.style_toggle(b, UIKit.box(Color(0, 0, 0, 0.6), Color(UIKit.GOLD_DIM, 0.8), 1, 4, 3, 3),
			UIKit.box(Color(0, 0, 0, 0.6), UIKit.GOLD_LIGHT, 1, 4, 3, 3), picked)
		b.pressed.connect(_pick_class.bind(c))
		cell.add_child(b)
		var l := UIKit.label(cls.get("name", c), 16, UIKit.TEXT, UIKit.display(600))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l)
		classes.add_child(cell)
		_class_buttons[c] = {"button": b, "label": l}
	right.add_child(classes)
	_class_text = UIKit.para("", 17, UIKit.TEXT)
	right.add_child(_class_text)
	_class_stats = UIKit.rich(16)
	right.add_child(_class_stats)

	v.add_child(UIKit.section_header("Abilities", 20))
	_abilities = GridContainer.new()
	_abilities.columns = 2
	_abilities.add_theme_constant_override("h_separation", 22)
	_abilities.add_theme_constant_override("v_separation", 12)
	v.add_child(_abilities)
	return p


func _city_panel() -> PanelContainer:
	var p := UIKit.panel(20)
	p.custom_minimum_size = Vector2(440, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UIKit.section_header("Home City"))

	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIKit.box(Color(0.02, 0.016, 0.012), UIKit.GOLD_DIM, 1, 3, 1, 1))
	frame.custom_minimum_size = Vector2(0, 178)
	frame.clip_contents = true
	_city_art = TextureRect.new()
	_city_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_city_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(_city_art)
	_city_blank = CenterContainer.new()
	var blank_col := VBoxContainer.new()
	_city_blank_label = UIKit.label("", 30, Color(UIKit.GOLD_DIM, 0.9), UIKit.title_font())
	_city_blank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blank_col.add_child(_city_blank_label)
	var soon := UIKit.label("City art coming soon", 15, UIKit.FAINT, UIKit.body_italic())
	soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blank_col.add_child(soon)
	_city_blank.add_child(blank_col)
	frame.add_child(_city_blank)
	v.add_child(frame)

	_city_name = UIKit.label("", 34, UIKit.GOLD, UIKit.title_font())
	v.add_child(_city_name)
	var sub_col := VBoxContainer.new()
	sub_col.add_theme_constant_override("separation", 0)
	_city_sub = UIKit.label("", 18, UIKit.TEXT, UIKit.body_medium())
	_city_ruler = UIKit.label("", 16, UIKit.MUTED, UIKit.body_italic())
	sub_col.add_child(_city_sub)
	sub_col.add_child(_city_ruler)
	v.add_child(sub_col)

	v.add_child(_spacer(2))
	v.add_child(UIKit.section_header("Starting Zone", 18))
	var zone := PanelContainer.new()
	var zsb := UIKit.box(UIKit.ROW_PICKED, Color(UIKit.GOLD, 0.8), 1, 3, 14, 10)
	zsb.shadow_color = Color(UIKit.GOLD, 0.12)
	zsb.shadow_size = 8
	zone.add_theme_stylebox_override("panel", zsb)
	var zv := VBoxContainer.new()
	zv.add_theme_constant_override("separation", 2)
	_zone_name = UIKit.label("", 22, UIKit.GOLD_LIGHT, UIKit.display(700))
	_zone_levels = UIKit.label("", 15, UIKit.MUTED)
	_zone_monsters = UIKit.para("", 16, UIKit.TEXT)
	zv.add_child(_zone_name)
	zv.add_child(_zone_levels)
	zv.add_child(_zone_monsters)
	zone.add_child(zv)
	v.add_child(zone)

	v.add_child(UIKit.section_header("The Road Ahead", 18))
	_road = VBoxContainer.new()
	_road.add_theme_constant_override("separation", 6)
	v.add_child(_road)
	return p


func _footer() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)

	var left := HBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rand_all := Button.new()
	rand_all.text = "Randomize"
	rand_all.tooltip_text = "Random side, race, class and name"
	rand_all.custom_minimum_size = Vector2(190, 54)
	rand_all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rand_all.focus_mode = Control.FOCUS_NONE
	rand_all.pressed.connect(_randomize_all)
	left.add_child(rand_all)
	row.add_child(left)

	var enter := Button.new()
	enter.custom_minimum_size = Vector2(560, 86)
	enter.focus_mode = Control.FOCUS_NONE
	UIKit.style_call_to_action(enter)
	enter.pressed.connect(_enter_world)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 0)
	ev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enter_title = UIKit.label("", 30, UIKit.GOLD_LIGHT, UIKit.display(800))
	_enter_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_enter_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_enter_title.add_theme_constant_override("shadow_offset_y", 2)
	_enter_sub = UIKit.label("", 15, Color(UIKit.TEXT, 0.8))
	_enter_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_enter_title)
	ev.add_child(_enter_sub)
	center.add_child(ev)
	enter.add_child(center)
	row.add_child(enter)

	var right := HBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.alignment = BoxContainer.ALIGNMENT_END
	var quit := Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(190, 54)
	quit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	quit.focus_mode = Control.FOCUS_NONE
	quit.pressed.connect(func(): get_tree().quit())
	right.add_child(quit)
	row.add_child(right)
	return row


func _build_toast() -> void:
	_toast = PanelContainer.new()
	var sb := UIKit.box(Color(0.05, 0.04, 0.03, 0.97), UIKit.GOLD, 1, 4, 26, 14)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 20
	_toast.add_theme_stylebox_override("panel", sb)
	_toast_label = UIKit.label("", 20, UIKit.TEXT, UIKit.body_medium())
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_child(_toast_label)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 150
	_toast.modulate.a = 0.0
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


# ---------------------------------------------------------------- choices

func _pick_side(s: String) -> void:
	if s == side:
		return
	side = s
	race_id = GameData.race_ids_for_side(side)[0]
	_rebuild_race_list()
	_refresh(true)


func _pick_race(id: String) -> void:
	race_id = id
	_refresh(true)


func _pick_sex(s: String) -> void:
	sex = s
	_rebuild_race_list()
	_refresh(true)


func _pick_class(c: String) -> void:
	cls_id = c
	_refresh()


func _randomize_all() -> void:
	side = ["good", "dark"][_rng.randi() % 2]
	var ids := GameData.race_ids_for_side(side)
	race_id = ids[_rng.randi() % ids.size()]
	sex = ["male", "female"][_rng.randi() % 2]
	var cls_ids := GameData.classes.keys()
	cls_id = cls_ids[_rng.randi() % cls_ids.size()]
	_name_is_generated = true
	_rebuild_race_list()
	_refresh(true)


func _random_name() -> void:
	var names: Array = GameData.races[race_id].get("names", {}).get(sex, [])
	if names.is_empty():
		return
	var pick: String = names[_rng.randi() % names.size()]
	if names.size() > 1:
		while pick == _name_edit.text:
			pick = names[_rng.randi() % names.size()]
	_name_edit.text = pick
	_name_is_generated = true
	_name_error.text = ""


func _on_name_typed(_t: String) -> void:
	_name_is_generated = false
	_name_error.text = ""


# ---------------------------------------------------------------- showing the choices

func _rebuild_race_list() -> void:
	for c in _race_list.get_children():
		c.queue_free()
	for id in GameData.race_ids_for_side(side):
		_race_list.add_child(_race_row(id))


func _race_row(id: String) -> Button:
	var r: Dictionary = GameData.races[id]
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = _race_group
	b.custom_minimum_size = Vector2(0, 72)
	b.focus_mode = Control.FOCUS_NONE
	var picked := UIKit.box(UIKit.ROW_PICKED, UIKit.GOLD, 1, 3)
	picked.shadow_color = Color(UIKit.GOLD, 0.18)
	picked.shadow_size = 8
	UIKit.style_toggle(b, UIKit.box(UIKit.ROW_BG, Color(UIKit.GOLD_DIM, 0.35)),
		UIKit.box(UIKit.ROW_HOVER, UIKit.GOLD_DIM), picked)
	b.button_pressed = id == race_id
	b.pressed.connect(_pick_race.bind(id))

	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(k, 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	m.add_child(row)
	row.add_child(_race_icon(r, 54))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UIKit.label(r.get("name", id), 21, UIKit.TEXT, UIKit.display(700)))
	col.add_child(UIKit.label("%s  ·  %s" % [r.get("city", ""), r.get("text", "")], 15, UIKit.MUTED))
	row.add_child(col)
	b.add_child(m)
	_ignore_mouse(m)
	return b


## The race's face from its concept art, or a lettered sigil until it has some.
func _race_icon(r: Dictionary, size: float) -> Control:
	var face_path := FACE_PATH % [r.get("slug", ""), sex]
	if ResourceLoader.exists(face_path):
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UIKit.box(Color.BLACK, _side_color(r.get("side", "good")), 1, 3, 1, 1))
		var tr := TextureRect.new()
		tr.texture = load(face_path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(size, size)
		frame.add_child(tr)
		frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return frame
	var s := UIKit.sigil(str(r.get("name", "?")).substr(0, 1), _side_color(r.get("side", "good")), size)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


func _refresh(rename: bool = false) -> void:
	var r: Dictionary = GameData.races[race_id]
	var cls: Dictionary = GameData.class_for(race_id, cls_id)
	var cc := Color(str(cls.get("color", "#ffffff")))
	var sc := _side_color(side)

	_side_buttons[side].button_pressed = true
	_sex_buttons[sex].button_pressed = true
	for c in _class_buttons:
		var picked: bool = c == cls_id
		# a race can have its own take on a class (a dwarf ranger is a Crossbowman)
		var kit: Dictionary = GameData.class_for(race_id, c)
		_class_buttons[c].button.button_pressed = picked
		_class_buttons[c].button.tooltip_text = kit.get("text", "")
		_class_buttons[c].label.text = kit.get("name", c)
		_class_buttons[c].label.add_theme_color_override("font_color",
			Color(str(kit.get("color", "#ffffff"))).lightened(0.25) if picked else UIKit.MUTED)
	if rename and (_name_is_generated or _name_edit.text.strip_edges() == ""):
		_random_name()

	_title_line.text = "%s [color=#%s]%s[/color]" % [r.get("name", ""), cc.lightened(0.15).to_html(false), cls.get("name", "")]
	_class_text.text = cls.get("text", "")
	_class_stats.text = "[color=#a8987f]Health[/color] %d   [color=#a8987f]Power[/color] %s   [color=#a8987f]Armor[/color] %d   [color=#a8987f]Uses[/color] [color=#%s]%s[/color]" % [
		int(cls.get("hp", 0)), _num(cls.get("power", 0)), int(cls.get("armor", 0)),
		cc.lightened(0.2).to_html(false), str(cls.get("resource", "")).capitalize()]

	for c in _abilities.get_children():
		c.queue_free()
	for aid in cls.get("abilities", []):
		_abilities.add_child(_ability_cell(GameData.abilities.get(aid, {})))

	for c in _trait_icon.get_children():
		c.queue_free()
	var icon := _race_icon(r, 52)
	_trait_icon.add_child(icon)
	_trait_name.text = r.get("trait", "")
	_trait_text.text = r.get("text", "")
	_trait_from.text = "%s racial trait" % r.get("name", "")

	_preview.show_character(r, sex, cls_id, SIDE_LABEL[side], sc)
	_refresh_city(r, sc)
	_backdrop_tint(side)


func _ability_cell(a: Dictionary) -> Control:
	var ac := Color(str(a.get("color", "#ffffff")))
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 12)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon := PanelContainer.new()
	icon.custom_minimum_size = Vector2(46, 46)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var isb := UIKit.box(Color(ac.darkened(0.72), 0.95), Color(ac, 0.85), 1, 4, 0, 0)
	icon.add_theme_stylebox_override("panel", isb)
	var letter := UIKit.label(str(a.get("name", "?")).substr(0, 1), 22, ac.lightened(0.2), UIKit.display(800))
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_child(letter)
	cell.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.add_child(UIKit.label(a.get("name", ""), 17, ac.lightened(0.1), UIKit.display(700)))
	var lv := int(a.get("level", 1))
	if lv > 1:
		var tag := UIKit.label("  Level %d" % lv, 14, UIKit.FAINT, UIKit.body_italic())
		head.add_child(tag)
	col.add_child(head)
	var text := UIKit.para(a.get("text", ""), 15, UIKit.MUTED)
	text.custom_minimum_size = Vector2(220, 0)
	col.add_child(text)
	cell.add_child(col)
	return cell


func _refresh_city(r: Dictionary, sc: Color) -> void:
	var city: String = r.get("city", "")
	var side_info: Dictionary = GameData.sides.get(side, {})
	var art := CITY_ART % city.to_lower()
	if ResourceLoader.exists(art):
		_city_art.texture = load(art)
		_city_art.visible = true
		_city_blank.visible = false
	else:
		_city_art.visible = false
		_city_blank.visible = true
		_city_blank_label.text = city
	_city_name.text = city
	if city == side_info.get("capital", ""):
		_city_sub.text = "Capital of %s" % str(side_info.get("name", "")).replace("The ", "the ")
	else:
		_city_sub.text = "Home of the %s" % r.get("people", "")
	_city_sub.add_theme_color_override("font_color", sc.lightened(0.35))
	_city_ruler.text = "Ruled by %s" % r.get("ruler", "")

	var st := GameData.start_for(race_id)
	var start: String = st.get("zone", GameData.start_zones.get(side, ""))
	var z := GameData.zone(start)
	_zone_name.text = start
	_zone_levels.text = "Levels %s" % GameData.level_range(z.get("lv", st.get("levels", "1-5")))
	var beasts := GameData.monsters_in_zone(start)
	if beasts.is_empty():
		beasts = GameData.start_beasts(race_id)
	_zone_monsters.text = "Watch for: %s" % ", ".join(beasts) if beasts.size() > 0 else ""

	for c in _road.get_children():
		c.queue_free()
	var ahead: Array = []
	for zz in GameData.zones:
		var lv: String = zz.get("lv", "")
		if lv == "City" or GameData.start_zones.values().has(zz.get("name", "")):
			continue
		ahead.append(zz)
	ahead.sort_custom(func(a, b): return int(str(a.lv).split("-")[0]) < int(str(b.lv).split("-")[0]))
	for zz in ahead:
		_road.add_child(_road_row(zz))

	_enter_title.text = "Enter %s" % city
	_enter_sub.text = "Begin in %s  ·  Level 1" % start


func _road_row(z: Dictionary) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(0.06, 0.047, 0.038, 0.9), Color(UIKit.GOLD_DIM, 0.25), 1, 3, 14, 7))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -2)
	col.add_child(UIKit.label(z.get("name", ""), 19, Color(UIKit.TEXT, 0.62), UIKit.display(700)))
	var lv: String = z.get("lv", "")
	col.add_child(UIKit.label("Levels %s  ·  opens at level %s" % [GameData.level_range(lv), lv.split("-")[0]], 14, UIKit.FAINT))
	p.add_child(col)
	return p


func _backdrop_tint(s: String) -> void:
	var from: Color = _backdrop_mat.get_shader_parameter("tint")
	var to: Color = BACKDROP_TINT[s]
	if from.is_equal_approx(to):
		return
	create_tween().tween_method(func(c: Color): _backdrop_mat.set_shader_parameter("tint", c), from, to, 0.5)
	create_tween().tween_method(func(v: float): _backdrop_mat.set_shader_parameter("brightness", v),
		_backdrop_mat.get_shader_parameter("brightness"), 0.55 if s == "good" else 0.4, 0.5)


## 14.0 -> "14", 14.5 -> "14.5"
static func _num(v: Variant) -> String:
	var f := float(v)
	return str(int(f)) if is_equal_approx(f, roundf(f)) else str(f)


func _side_color(s: String) -> Color:
	return Color(str(GameData.sides.get(s, {}).get("color", "#ffffff")))


func _ignore_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore_mouse(c)


# ---------------------------------------------------------------- saving

func _enter_world() -> void:
	var n := _name_edit.text.strip_edges()
	var re := RegEx.new()
	re.compile(NAME_RULE)
	if re.search(n) == null:
		_name_error.text = "Names are 2 to 16 letters, with no spaces or numbers."
		return
	n = n.substr(0, 1).to_upper() + n.substr(1)
	var r: Dictionary = GameData.races[race_id]
	var hero := {
		"name": n, "side": side, "race": race_id, "sex": sex, "class": cls_id,
		"level": 1, "city": r.get("city", ""), "created": Time.get_datetime_string_from_system(true),
	}
	# a hero with the same name is replaced by this one
	var saved := _load_characters().filter(func(c): return str(c.get("name", "")).to_lower() != n.to_lower())
	saved.append(hero)
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"characters": saved}, "\t"))
	f = null
	_name_edit.text = n
	_name_is_generated = false
	GameState.character = hero
	var start := GameData.start_for(race_id)
	if not r.has("start"):
		_show_toast("%s isn't built yet, so %s starts in Valoria for now." % [r.get("city", ""), n])
		await get_tree().create_timer(1.6).timeout
	if entering_world:
		# progress carries on for a returning name and class; a new hero starts at their
		# race's start zone (Brightmeadow Farm for Valorians)
		Hero.begin(hero)
		GameState.spawn = Hero.spawn_point()
		get_tree().change_scene_to_file(start.get("scene", WORLD_SCENE))


func _load_characters() -> Array:
	if not FileAccess.file_exists(SAVE_PATH):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("characters")) == TYPE_ARRAY:
		return data.characters
	return []


func _show_toast(text: String) -> void:
	_toast_label.text = text
	var t := create_tween()
	t.tween_property(_toast, "modulate:a", 1.0, 0.25)
	t.tween_interval(3.0)
	t.tween_property(_toast, "modulate:a", 0.0, 0.6)


# ---------------------------------------------------------------- test hooks

func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


func _apply_test_args() -> void:
	var s := _arg("side")
	if s in ["good", "dark"]:
		side = s
		race_id = GameData.race_ids_for_side(side)[0]
	var r := _arg("race")
	if GameData.races.has(r):
		race_id = r
		side = GameData.races[r].get("side", side)
	var x := _arg("sex")
	if x in ["male", "female"]:
		sex = x
	var c := _arg("cls")
	if GameData.classes.has(c):
		cls_id = c
	var n := _arg("name")
	if n != "":
		_name_edit.text = n
		_name_is_generated = false
	if _backdrop_mat:
		_backdrop_mat.set_shader_parameter("tint", BACKDROP_TINT[side])
		_backdrop_mat.set_shader_parameter("brightness", 0.55 if side == "good" else 0.4)


func _take_screenshot(path: String) -> void:
	await get_tree().create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved screenshot: ", path)
	get_tree().quit()
