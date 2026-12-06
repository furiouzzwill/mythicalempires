extends Control
## Shared-start branch entry point. Race and legacy class remain compatibility
## values, not decisions presented to the player.
const APPEARANCE := preload("res://scripts/playtest/valorian_appearance.gd")
const BACKDROP := preload("res://assets/concept/valoria_style_v01.png")
const BLUR := preload("res://shaders/blurred_backdrop.gdshader")
const PROFILES_PATH := "user://adventurers.json"
const START_SCENE := "res://scenes/valoria.tscn"
const SOUTH_ROAD := Vector3(0, 0, 56)
const RACE := "valoria"
const LEGACY_CLASS := "warrior"
const BODIES := ["male", "female"]
const PALETTE_NAMES := {"royal": "Royal blue", "moss": "Moss green", "ember": "Ember red"}
const NAMES := ["Alden", "Tamsin", "Rowan", "Maren", "Ellis", "Sable", "Briar", "Corin"]
const INK := Color("#edf2f0")
const SOFT := Color("#aabbbb")
const GOLD := Color("#e0bb76")

var _profiles: Array = []
var _selected := -1
var _body := "male"
var _palette := "royal"
var _face := false
var _busy := false
var _preview: CharacterPreview
var _name: LineEdit
var _existing: OptionButton
var _submit: Button
var _roll_button: Button
var _error: Label
var _body_buttons := {}
var _palette_buttons := {}
var _view_button: Button


func _ready() -> void:
	_profiles = _read_profiles()
	theme = UIKit.make_theme()
	_build()
	_load_draft(-1)
	var shot := _arg("creator-shot")
	if not shot.is_empty():
		var chosen_body := _arg("body")
		if chosen_body in BODIES:
			_set_body(chosen_body)
		var chosen_dye := _arg("dye")
		if APPEARANCE.PALETTES.has(chosen_dye):
			_set_palette(chosen_dye)
		_capture(shot)


func _build() -> void:
	var bg := TextureRect.new()
	bg.texture = BACKDROP
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fade := ShaderMaterial.new()
	fade.shader = BLUR
	fade.set_shader_parameter("radius", 3.0)
	fade.set_shader_parameter("brightness", 0.36)
	fade.set_shader_parameter("saturation", 0.52)
	fade.set_shader_parameter("tint", Color("#b9d6e0"))
	bg.material = fade
	add_child(bg)
	var veil := ColorRect.new()
	veil.color = Color("#07151f72")
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(veil)

	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + edge, 70)
	for edge in ["top", "bottom"]:
		safe.add_theme_constant_override("margin_" + edge, 56)
	add_child(safe)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 22)
	safe.add_child(frame)
	frame.add_child(UIKit.label("M Y T H I C A L   E M P I R E S", 26, GOLD, UIKit.display(750)))
	var rule := ColorRect.new()
	rule.color = Color("#cbb48686")
	rule.custom_minimum_size.y = 1
	frame.add_child(rule)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_child(columns)

	var intro := VBoxContainer.new()
	intro.custom_minimum_size.x = 386
	intro.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_theme_constant_override("separation", 15)
	columns.add_child(intro)
	intro.add_child(UIKit.label("S H A R E D   S T A R T   /   0 1", 17, GOLD, UIKit.display(700)))
	intro.add_child(UIKit.label("Become an\nadventurer", 47, INK, UIKit.display(720)))
	_add_note(intro, "Your story starts on the South Road, outside the gates of Valoria.", 25)
	_spacer(intro, 62)
	intro.add_child(UIKit.label("STARTER KIT", 16, GOLD, UIKit.display(700)))
	intro.add_child(UIKit.label("Worn sword", 27, INK, UIKit.display(650)))
	_add_note(intro, "Standard gear for this playtest. You’re not choosing a permanent class.", 21)

	var stage := VBoxContainer.new()
	stage.add_theme_constant_override("separation", 16)
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_child(stage)
	_preview = CharacterPreview.new()
	_preview.custom_minimum_size.x = 435
	_preview.size_flags_vertical = SIZE_EXPAND_FILL
	stage.add_child(_preview)
	var orbit := HBoxContainer.new()
	orbit.alignment = BoxContainer.ALIGNMENT_CENTER
	orbit.add_theme_constant_override("separation", 10)
	stage.add_child(orbit)
	_view_button = _button(orbit, "Face view", _change_view)
	_button(orbit, "Turn", func(): _preview.turn_model())
	var hint := UIKit.label("Drag on your adventurer to rotate", 17, SOFT, UIKit.body())
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage.add_child(hint)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 476
	panel.size_flags_vertical = SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", UIKit.box(Color("#101c26f4"), Color("#827453"), 1, 10, 28, 27))
	columns.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = 616
	panel.add_child(scroll)
	var form := VBoxContainer.new()
	form.size_flags_horizontal = SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 11)
	scroll.add_child(form)
	form.add_child(UIKit.label("Your adventurer", 30, INK, UIKit.display(700)))
	_existing = OptionButton.new()
	_existing.custom_minimum_size.y = 44
	_existing.add_item("New adventurer")
	for profile in _profiles:
		_existing.add_item(str(profile.get("name", "")))
	_existing.item_selected.connect(func(index: int): _load_draft(index - 1))
	_existing.visible = not _profiles.is_empty()
	form.add_child(_existing)

	_spacer(form, 9)
	form.add_child(UIKit.label("BODY TYPE", 15, GOLD, UIKit.display(700)))
	var body_choices := HBoxContainer.new()
	body_choices.add_theme_constant_override("separation", 8)
	form.add_child(body_choices)
	for i in BODIES.size():
		var key: String = BODIES[i]
		var body_button := _button(body_choices, "Type %s" % ("A" if i == 0 else "B"), _set_body.bind(key))
		body_button.toggle_mode = true
		body_button.size_flags_horizontal = SIZE_EXPAND_FILL
		_body_buttons[key] = body_button

	_spacer(form, 7)
	form.add_child(UIKit.label("OUTFIT DYE", 15, GOLD, UIKit.display(700)))
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 8)
	form.add_child(swatches)
	for key: String in PALETTE_NAMES:
		var button := _button(swatches, PALETTE_NAMES[key], _set_palette.bind(key))
		button.toggle_mode = true
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_override("font", UIKit.body_medium())
		button.add_theme_stylebox_override("pressed",
			UIKit.box(APPEARANCE.PALETTES[key].darkened(0.47), GOLD, 1, 4, 10, 6))
		button.add_theme_stylebox_override("hover_pressed",
			UIKit.box(APPEARANCE.PALETTES[key].darkened(0.33), GOLD, 1, 4, 10, 6))
		_palette_buttons[key] = button

	_spacer(form, 7)
	form.add_child(UIKit.label("CHARACTER NAME", 15, GOLD, UIKit.display(700)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	form.add_child(row)
	_name = LineEdit.new()
	_name.max_length = 16
	_name.placeholder_text = "Enter a name"
	_name.custom_minimum_size.y = 50
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.add_theme_font_size_override("font_size", 23)
	_name.text_changed.connect(func(_next: String): _error.text = "")
	_name.text_submitted.connect(func(_next: String): _start())
	row.add_child(_name)
	_roll_button = _button(row, "Roll name", _roll_name)
	_error = UIKit.para("", 17, UIKit.ERROR)
	_error.custom_minimum_size.y = 22
	form.add_child(_error)
	_submit = _button(form, "Enter Valoria", _start)
	_submit.custom_minimum_size.y = 59
	_submit.add_theme_font_size_override("font_size", 20)
	_submit.add_theme_stylebox_override("normal", UIKit.box(Color("#d6af69"), Color("#f4d89a"), 1, 4))
	_submit.add_theme_stylebox_override("hover", UIKit.box(Color("#f0ce8c"), Color("#fff0c7"), 1, 4))
	_submit.add_theme_color_override("font_color", Color("#1b1814"))
	_submit.add_theme_color_override("font_hover_color", Color("#1b1814"))
	_submit.add_theme_color_override("font_focus_color", Color("#1b1814"))
	_add_note(form, "Playtest characters save separately.", 17)


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size.y = 43
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal", UIKit.box(Color("#1e2d36"), Color("#536475"), 1, 4, 10, 6))
	b.add_theme_stylebox_override("hover", UIKit.box(Color("#2c3c47"), GOLD, 1, 4, 10, 6))
	b.add_theme_stylebox_override("pressed", UIKit.box(Color("#34424d"), GOLD, 1, 4, 10, 6))
	b.add_theme_stylebox_override("focus", UIKit.box(Color.TRANSPARENT, Color("#c4d7df"), 1, 4))
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _add_note(parent: Control, text: String, font_size: int) -> void:
	parent.add_child(UIKit.para(text, font_size, SOFT, UIKit.body()))


func _spacer(parent: Control, height: float) -> void:
	var space := Control.new()
	space.custom_minimum_size.y = height
	parent.add_child(space)


func _load_draft(index: int) -> void:
	_selected = index
	var profile: Dictionary = _profiles[index] if index >= 0 else {}
	_body = str(profile.get("sex", "male"))
	_palette = str(profile.get("playtest_palette", "royal"))
	_name.text = str(profile.get("name", ""))
	_name.editable = index < 0
	_roll_button.disabled = index >= 0
	_error.text = ""
	_submit.text = "Continue to Valoria" if index >= 0 else "Enter Valoria"
	_refresh_preview()


func _set_body(body: String) -> void:
	_body = body
	_refresh_preview()


func _set_palette(palette: String) -> void:
	_palette = palette
	_refresh_preview()


func _refresh_preview() -> void:
	for key in _body_buttons:
		_body_buttons[key].set_pressed_no_signal(key == _body)
	for key in _palette_buttons:
		_palette_buttons[key].set_pressed_no_signal(key == _palette)
	_preview.show_character(GameData.races[RACE], _body, LEGACY_CLASS, "Valoria", Color("#91b1cb"))
	_preview.set_showcase_style()
	_preview.set_face_view(_face)
	var model := _preview.preview_model()
	if model != null:
		APPEARANCE.apply(model, _palette)


func _change_view() -> void:
	_face = not _face
	_view_button.text = "Full body" if _face else "Face view"
	_preview.set_face_view(_face)


func _roll_name() -> void:
	if _selected >= 0:
		return
	var unused := NAMES.filter(func(n): return n != _name.text and _find_name(n) < 0)
	if not unused.is_empty():
		_name.text = unused.pick_random()
		_error.text = ""


func _find_name(value: String) -> int:
	for i in _profiles.size():
		if str(_profiles[i].get("name", "")).nocasecmp_to(value) == 0:
			return i
	return -1


func _draft() -> Dictionary:
	if _busy:
		return {}
	var value := _name.text.strip_edges()
	var pattern := RegEx.create_from_string("^[A-Za-z][A-Za-z'-]{0,14}[A-Za-z]$")
	if pattern.search(value) == null:
		_error.text = "Use 2–16 letters. Apostrophes and hyphens can go inside the name."
		return {}
	if _find_name(value) >= 0 and _find_name(value) != _selected:
		_error.text = "That adventurer already exists. Choose them above or try a new name."
		return {}
	return {"name": value.substr(0, 1).to_upper() + value.substr(1), "race": RACE,
		"side": "good", "class": LEGACY_CLASS, "sex": _body, "playtest_palette": _palette,
		"level": 1, "city": "Valoria"}


func _remember(draft: Dictionary) -> bool:
	var next := _profiles.duplicate()
	if _selected < 0:
		next.append(draft)
	else:
		next[_selected] = draft
	var draft_file := FileAccess.open(PROFILES_PATH + ".tmp", FileAccess.WRITE)
	if draft_file == null:
		return false
	draft_file.store_string(JSON.stringify({"adventurers": next}, "\t"))
	var saved := draft_file.get_error() == OK
	draft_file.close()
	if not saved:
		return false
	if DirAccess.rename_absolute(PROFILES_PATH + ".tmp", PROFILES_PATH) != OK:
		return false
	_profiles = next
	return true


func _read_profiles() -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PROFILES_PATH)) if FileAccess.file_exists(PROFILES_PATH) else {}
	if parsed is not Dictionary or parsed.get("adventurers") is not Array:
		return []
	var profiles: Array = []
	for row in parsed.adventurers:
		if row is not Dictionary:
			continue
		if (row.get("race") == RACE and row.get("sex") in BODIES
				and APPEARANCE.PALETTES.has(row.get("playtest_palette"))
				and not str(row.get("name", "")).is_empty()):
			profiles.append(row)
	return profiles


func _start() -> void:
	var draft := _draft()
	if draft.is_empty():
		return
	if not _remember(draft):
		_error.text = "Your adventurer couldn’t be saved. Please try again."
		return
	_busy = true
	_submit.disabled = true
	GameState.character = draft
	Hero.begin(draft)
	if _selected < 0:
		Hero.equip["weapon"] = Items.make_gear(LEGACY_CLASS, "weapon", 1, 0, "", "Worn Sword")
		Hero.changed.emit()
	var spawn := Hero.spawn_point() if Hero.saved_spot.has("pos") else {"pos": SOUTH_ROAD, "yaw": 0.0}
	if _selected < 0:
		Hero.save(spawn)
	GameState.travel(START_SCENE, spawn)


func _capture(path: String) -> void:
	await get_tree().create_timer(0.65).timeout
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit(0 if result == OK else 1)


static func _arg(key: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--" + key + "="):
			return arg.split("=", true, 1)[1]
	return ""
