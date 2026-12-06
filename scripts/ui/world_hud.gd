class_name WorldHud
extends CanvasLayer
## On-screen layer while playing: the hero's frame, zone titles as you travel, the controls
## card, and the Esc menu.

var _zone_title: Label
var zone_title := ""  # the last place named by show_zone()
var _zone_sub: Label
var _zone_box: VBoxContainer
var _help: PanelContainer
var _menu: Control
var _zone_tween: Tween
var _prompt: PanelContainer
var _prompt_text: RichTextLabel
var _frame: Control
var _help_text: RichTextLabel


func setup(c: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.make_theme()
	add_child(root)
	_frame = _player_frame(c)
	root.add_child(_frame)
	_build_zone_title(root)
	_build_help(root)
	_build_prompt(root)
	_build_menu(root)


func _player_frame(c: Dictionary) -> Control:
	var race: Dictionary = GameData.races.get(c.get("race", ""), {})
	var cls: Dictionary = GameData.class_for(str(c.get("race", "")), str(c.get("class", "")))
	var p := UIKit.panel(14)
	p.position = Vector2(24, 20)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	var face_path := "res://assets/ui/portraits/%s_%s_face.png" % [race.get("slug", ""), c.get("sex", "male")]
	if ResourceLoader.exists(face_path):
		var tr := TextureRect.new()
		tr.texture = load(face_path)
		tr.custom_minimum_size = Vector2(64, 64)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(tr)
	else:
		row.add_child(UIKit.sigil(str(race.get("name", "?")).substr(0, 1), Color(str(GameData.sides.get(race.get("side", "good"), {}).get("color", "#ffffff"))), 64))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.add_child(UIKit.label(c.get("name", "Hero"), 22, UIKit.GOLD_LIGHT, UIKit.display(700)))
	col.add_child(UIKit.label("Level %d %s %s" % [int(c.get("level", 1)), race.get("name", ""), cls.get("name", "")], 15, UIKit.MUTED))
	col.add_child(_bar(Color(0.25, 0.7, 0.3), 200))
	var res_color := Color(str(cls.get("color", "#3d7be0")))
	col.add_child(_bar(res_color, 200))
	row.add_child(col)
	return p


func _bar(color: Color, width: float) -> Control:
	var bg := PanelContainer.new()
	bg.custom_minimum_size = Vector2(width, 12)
	bg.add_theme_stylebox_override("panel", UIKit.box(Color(0, 0, 0, 0.7), Color(UIKit.GOLD_DIM, 0.6), 1, 2, 1, 1))
	var fill := ColorRect.new()
	fill.color = color
	bg.add_child(fill)
	return bg


func _build_zone_title(root: Control) -> void:
	_zone_box = VBoxContainer.new()
	_zone_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_zone_box.offset_top = 120
	_zone_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_zone_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_title = UIKit.label("", 56, UIKit.GOLD, UIKit.title_font())
	_zone_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_title.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	_zone_title.add_theme_constant_override("outline_size", 10)
	_zone_sub = UIKit.label("", 20, UIKit.TEXT, UIKit.body_medium())
	_zone_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_zone_sub.add_theme_constant_override("outline_size", 6)
	_zone_box.add_child(_zone_title)
	_zone_box.add_child(_zone_sub)
	_zone_box.modulate.a = 0.0
	root.add_child(_zone_box)


## Big title when you enter a new area, e.g. "Valorian Fields" / "Levels 1-3".
func show_zone(title: String, subtitle: String) -> void:
	zone_title = title  # the minimap shows where you are
	_zone_title.text = title
	_zone_sub.text = subtitle
	if _zone_tween:
		_zone_tween.kill()
	_zone_tween = create_tween()
	_zone_tween.tween_property(_zone_box, "modulate:a", 1.0, 0.6)
	_zone_tween.tween_interval(2.6)
	_zone_tween.tween_property(_zone_box, "modulate:a", 0.0, 1.2)


func _build_help(root: Control) -> void:
	_help = PanelContainer.new()
	_help.add_theme_stylebox_override("panel", UIKit.box(Color(0.03, 0.025, 0.02, 0.72), Color(UIKit.GOLD_DIM, 0.6), 1, 4, 14, 10))
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_help.offset_left = 24
	_help.offset_bottom = -24
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := UIKit.rich(16)
	_help_text = t
	t.custom_minimum_size = Vector2(300, 0)
	t.text = "[color=#e2bd6b]WASD[/color]  move     [color=#e2bd6b]Shift[/color]  walk     [color=#e2bd6b]Space[/color]  jump\n" + \
		"[color=#e2bd6b]Right-drag[/color]  turn the camera     [color=#e2bd6b]Wheel[/color]  zoom\n" + \
		"[color=#e2bd6b]F[/color]  open doors and use things\n" + \
		"[color=#e2bd6b]H[/color]  hide this     [color=#e2bd6b]Esc[/color]  menu"
	_help.add_child(t)
	root.add_child(_help)


## "F  Open door" near the bottom of the screen when something can be used.
func _build_prompt(root: Control) -> void:
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", UIKit.box(Color(0.03, 0.025, 0.02, 0.78), Color(UIKit.GOLD_DIM, 0.8), 1, 4, 16, 8))
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_bottom = -150
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_text = UIKit.rich(20)
	_prompt_text.fit_content = true
	_prompt_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_prompt.add_child(_prompt_text)
	_prompt.visible = false
	root.add_child(_prompt)


func show_prompt(text: String) -> void:
	if _prompt == null:
		return
	_prompt.visible = text != ""
	if text != "":
		_prompt_text.text = "[color=#e2bd6b][b]F[/b][/color]   " + text


## Where there's fighting (Valoria's gameplay layer): its HUD draws the hero's frame with
## live health, so this one steps aside, and the controls card lists the fighting keys (the
## class's abilities on 1 to n, food on the key after).
func use_gameplay_hud(abilities: int = 4) -> void:
	if _frame:
		_frame.visible = false
	var n := clampi(abilities, 4, 8)
	if _help_text:
		_help_text.text = "[color=#e2bd6b]WASD[/color]  move     [color=#e2bd6b]Shift[/color]  walk     [color=#e2bd6b]Space[/color]  jump\n" + \
			"[color=#e2bd6b]Right-drag[/color]  turn the camera     [color=#e2bd6b]Wheel[/color]  zoom\n" + \
			"[color=#e2bd6b]Tab[/color] or [color=#e2bd6b]click[/color]  target     [color=#e2bd6b]1-%d[/color]  abilities     [color=#e2bd6b]%d[/color]  eat\n" % [n, n + 1] + \
			"[color=#e2bd6b]F[/color]  talk, open doors, use things     [color=#e2bd6b]Ctrl[/color]  crouch\n" + \
			"[color=#e2bd6b]L[/color]  quests     [color=#e2bd6b]B[/color]  bags     [color=#e2bd6b]C[/color]  character     [color=#e2bd6b]M[/color]  map\n" + \
			"[color=#e2bd6b]H[/color]  hide this     [color=#e2bd6b]Esc[/color]  menu"


func hide_help() -> void:
	_help.visible = false


func _build_menu(root: Control) -> void:
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var p := UIKit.panel(28)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(320, 0)
	p.add_child(v)
	v.add_child(UIKit.section_header("Menu"))
	for item in [["Resume", _toggle_menu], ["Character Select", _to_creator], ["Quit", func(): get_tree().quit()]]:
		var b := Button.new()
		b.text = item[0]
		b.custom_minimum_size = Vector2(0, 50)
		b.pressed.connect(item[1])
		v.add_child(b)
	root.add_child(_menu)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_toggle_menu()
		elif event.keycode == KEY_H:
			_help.visible = not _help.visible


func _toggle_menu() -> void:
	_menu.visible = not _menu.visible
	get_tree().paused = _menu.visible


func _to_creator() -> void:
	get_tree().paused = false
	var creator := str(ProjectSettings.get_setting("application/run/main_scene", "res://scenes/character_creator.tscn"))
	get_tree().change_scene_to_file(creator)
