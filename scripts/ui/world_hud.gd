class_name WorldHud
extends CanvasLayer
## On-screen layer while playing: the hero's frame, zone titles as you travel, the controls
## card, the Esc menu, and (once a hero is bound) the fight HUD.

## Rage red, mana blue, focus amber, as in the classic games.
const RESOURCE_COLORS := {"rage": Color("#c8302a"), "mana": Color("#2f6fe0"), "focus": Color("#d89a2a")}
const HELP_WALK := "[color=#e2bd6b]WASD[/color]  move     [color=#e2bd6b]Shift[/color]  walk     [color=#e2bd6b]Space[/color]  jump\n" + \
	"[color=#e2bd6b]Right-drag[/color]  turn the camera     [color=#e2bd6b]Wheel[/color]  zoom\n" + \
	"[color=#e2bd6b]F[/color]  open doors and use things\n" + \
	"[color=#e2bd6b]H[/color]  hide this     [color=#e2bd6b]Esc[/color]  menu"
const HELP_FIGHT := "[color=#e2bd6b]WASD[/color]  move     [color=#e2bd6b]Shift[/color]  walk     [color=#e2bd6b]Space[/color]  jump\n" + \
	"[color=#e2bd6b]Right-drag[/color]  turn the camera     [color=#e2bd6b]Wheel[/color]  zoom\n" + \
	"[color=#e2bd6b]Click[/color] a monster or [color=#e2bd6b]Tab[/color]  target     [color=#e2bd6b]1–4[/color]  abilities\n" + \
	"[color=#e2bd6b]B[/color]  character and bag     [color=#e2bd6b]F[/color]  open doors\n" + \
	"[color=#e2bd6b]H[/color]  hide this     [color=#e2bd6b]Esc[/color]  menu"

var _zone_title: Label
var _zone_sub: Label
var _zone_box: VBoxContainer
var _help: PanelContainer
var _menu: Control
var _zone_tween: Tween
var _prompt: PanelContainer
var _prompt_text: RichTextLabel
var _help_text: RichTextLabel
var _root: Control
var _level_label: Label
var _hp_bar: HudBar
var _res_bar: HudBar
## The fight HUD (target, action bar, log...), once a hero that can fight is bound.
var combat: CombatHud
var _hero: HeroCombat


func setup(c: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.make_theme()
	add_child(root)
	_root = root
	root.add_child(_player_frame(c))
	_build_zone_title(root)
	_build_help(root)
	_build_prompt(root)
	_build_menu(root)


func _player_frame(c: Dictionary) -> Control:
	var race: Dictionary = GameData.races.get(c.get("race", ""), {})
	var cls: Dictionary = GameData.classes.get(c.get("class", ""), {})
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
	col.add_theme_constant_override("separation", 3)
	col.add_child(UIKit.label(c.get("name", "Hero"), 22, UIKit.GOLD_LIGHT, UIKit.display(700)))
	_level_label = UIKit.label("Level %d %s %s" % [int(c.get("level", 1)), race.get("name", ""), cls.get("name", "")], 15, UIKit.MUTED)
	col.add_child(_level_label)
	_hp_bar = HudBar.make(Color(0.22, 0.68, 0.28), 230, 16, 13)
	col.add_child(_hp_bar)
	_res_bar = HudBar.make(RESOURCE_COLORS.get(cls.get("resource", ""), Color("#3d7be0")), 230, 12, 11)
	col.add_child(_res_bar)
	row.add_child(col)
	return p



## Give the HUD a hero that can fight: live bars, the target frame, action bar and the rest.
func bind_hero(h: HeroCombat) -> void:
	_hero = h
	combat = CombatHud.new()
	_root.add_child(combat)
	_root.move_child(combat, 1)  # under the zone title, prompt and menu
	combat.setup(h, self)
	_help_text.text = HELP_FIGHT


func _process(_delta: float) -> void:
	if _hero == null:
		return
	var s := _hero.stats()
	_hp_bar.set_values(_hero.hp, s.max_hp, "%d / %d" % [ceili(_hero.hp), int(s.max_hp)])
	_res_bar.set_values(_hero.res, s.res_max, "%d %s" % [int(_hero.res), _hero.resource_name()])
	var c := _hero.c
	var race: Dictionary = GameData.races.get(c.get("race", ""), {})
	_level_label.text = "Level %d %s %s" % [_hero.level(), race.get("name", ""), _hero.cls.get("name", "")]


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
	t.custom_minimum_size = Vector2(300, 0)
	t.text = HELP_WALK
	_help_text = t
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
	get_tree().change_scene_to_file("res://scenes/character_creator.tscn")
