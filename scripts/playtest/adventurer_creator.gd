extends Control
## Shared-start branch entry point. Race and legacy class remain compatibility
## values, not decisions presented to the player.
const STARTER_KITS := preload("res://scripts/playtest/starter_kits.gd")
const APPEARANCE := preload("res://scripts/playtest/valorian_appearance.gd")
const BACKDROP := preload("res://assets/concept/valoria_style_v01.png")
const BLUR := preload("res://shaders/blurred_backdrop.gdshader")
const PROFILES_PATH := "user://adventurers.json"
const ATLAS_SCENE := "res://scenes/playtest/adventure_atlas.tscn"
const SOUTH_ROAD := Vector3(0, 0, 56)
const RACE := "valoria"
const LEGACY_CLASS := "warrior"
const BODIES := ["male", "female"]
const PALETTE_NAMES := {"royal": "Royal blue", "moss": "Moss green", "ember": "Ember red"}
const NAMES := ["Alden", "Tamsin", "Rowan", "Maren", "Ellis", "Sable", "Briar", "Corin"]
const CATEGORIES := {
	"body": "Body type", "face": "Face shape", "skin": "Skin tone",
	"hair": "Hair color", "mark": "Scars", "outfit": "Outfit dye",
}
const DETAILS := {
	"body": "Choose one of the two human body presets.",
	"face": "Change the width and proportions of your face.",
	"skin": "Choose a tone for your face, neck and hands.",
	"hair": "Change your hair color. The style is part of the current model.",
	"mark": "Add an optional healed scar to the cheek.",
	"outfit": "Dye the blue cloth without recoloring the armor or skin.",
}
const LOOK_LABELS := {"natural": "Natural", "narrow": "Narrow", "broad": "Broad",
	"original": "Original", "fair": "Fair", "olive": "Olive", "deep": "Deep",
	"copper": "Copper", "ash": "Ash", "black": "Black", "none": "None", "cheek": "Cheek scar"}
const KIT_ART := {
	"guard": "res://assets/ui/portraits/valorian_male_face.png",
	"scout": "res://assets/ui/portraits/valorian_female_face.png",
}
const KIT_PRESENTATION := {
	"guard": {"role": "Close-range  /  Steady", "class": "warrior",
		"description": "Take the road with a worn sword and a backup hatchet. A straightforward kit for adventurers who want to get close.",
		"tips": ["Fight in melee", "Carry a backup hatchet", "Recover with travel bread"]},
	"scout": {"role": "Ranged  /  Mobile", "class": "ranger",
		"description": "Open from range with a worn bow. Keep a sword in your pack for fights that move up close.",
		"tips": ["Open a fight from range", "Keep a sword for close quarters", "Carry a healing potion"]},
}
const GEAR_ART := {
	"Worn Sword": "res://assets/concept/valoria_sword_v01.png",
	"Worn Bow": "res://assets/concept/valoria_bow_v01.png",
	"Worn Hatchet": "res://assets/ui/icons/playtest/hatchet.svg",
}
const SKIN_SWATCHES := {"original": Color("#ad805e"), "fair": Color("#e5b994"),
	"olive": Color("#a78457"), "deep": Color("#684230")}
const NAV_BLUE := Color("#84c9e7")
const INK := Color("#edf2f0")
const SOFT := Color("#aabbbb")
const GOLD := Color("#e0bb76")

var _profiles: Array = []
var _selected := -1
var _kit := STARTER_KITS.DEFAULT
var _kit_buttons := {}
var _kit_text: Label
var _body := "male"
var _palette := "royal"
var _face := false
var _look := APPEARANCE.clean({})
var _category := "face"
var _page := "archetype"
var _body_row: HBoxContainer
var _stage: VBoxContainer
var _kit_intro: PanelContainer
var _kit_stats: PanelContainer
var _kit_cards: HBoxContainer
var _kit_intro_content: VBoxContainer
var _kit_stats_content: VBoxContainer
var _look_container: PanelContainer
var _identity_container: PanelContainer
var _face_stage: VBoxContainer
var _face_preview: CharacterPreview
var _archetype_tab: Button
var _next: Button
var _back: Button
var _randomize: Button
var _reset: Button
var _view_button: Button
var _look_panel: VBoxContainer
var _identity_panel: VBoxContainer
var _option_groups := {}
var _category_buttons := {}
var _look_buttons := {}
var _look_heading: Label
var _look_detail: Label
var _appearance_tab: Button
var _identity_tab: Button
var _busy := false
var _preview: CharacterPreview
var _name: LineEdit
var _existing: OptionButton
var _submit: Button
var _roll_button: Button
var _error: Label
var _body_buttons := {}
var _palette_buttons := {}


func _ready() -> void:
	_profiles = _read_profiles()
	theme = UIKit.make_theme()
	_build()
	_load_draft(-1)
	_show_page("archetype")
	var shot := _arg("creator-shot")
	if not shot.is_empty():
		var chosen_body := _arg("body")
		if chosen_body in BODIES:
			_set_body(chosen_body)
		var chosen_dye := _arg("dye")
		if APPEARANCE.PALETTES.has(chosen_dye):
			_set_palette(chosen_dye)
		for group in ["face", "skin", "hair", "mark"]:
			var value := _arg(group)
			if not value.is_empty():
				_set_look(group, value)
		var category := _arg("category")
		if CATEGORIES.has(category):
			_show_page("appearance")
			_show_category(category)
		if _arg("step") == "archetype":
			_pick_kit(STARTER_KITS.normalize(_arg("kit")))
			_show_page("archetype")
		if _arg("step") == "identity":
			_pick_kit(STARTER_KITS.normalize(_arg("kit")))
			_show_step(true)
		_capture(shot)


func _build() -> void:
	var bg := _texture("", Vector2.ZERO)
	bg.texture = BACKDROP
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var fade := ShaderMaterial.new()
	fade.shader = BLUR
	fade.set_shader_parameter("radius", 1.6)
	fade.set_shader_parameter("brightness", 0.55)
	fade.set_shader_parameter("saturation", 0.80)
	fade.set_shader_parameter("tint", Color("#d4dee6"))
	bg.material = fade
	add_child(bg)
	var veil := ColorRect.new()
	veil.color = Color("#06101864")
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(veil)

	var safe := MarginContainer.new()
	safe.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		safe.add_theme_constant_override("margin_" + edge, 42)
	for edge in ["top", "bottom"]:
		safe.add_theme_constant_override("margin_" + edge, 26)
	add_child(safe)
	var frame := VBoxContainer.new()
	frame.add_theme_constant_override("separation", 12)
	safe.add_child(frame)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	frame.add_child(header)
	var title := UIKit.label("MYTHICAL EMPIRES", 26, GOLD, UIKit.display(750))
	title.custom_minimum_size.x = 314
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	_archetype_tab = _button(header, "I.  Archetype", _show_page.bind("archetype"))
	_appearance_tab = _button(header, "II.  Appearance", _show_page.bind("appearance"))
	_identity_tab = _button(header, "III.  Identity", _show_page.bind("identity"))
	_appearance_tab.add_theme_stylebox_override("pressed", _blue_box())
	_appearance_tab.add_theme_stylebox_override("hover_pressed", _blue_box())
	for tab in [_archetype_tab, _appearance_tab, _identity_tab]:
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(206, 51)
	var world_label := _button(header, "IV.  World", func(): pass)
	world_label.disabled = true
	world_label.tooltip_text = "Name your adventurer to open the Adventure Atlas."
	world_label.custom_minimum_size = Vector2(164, 51)
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(space)
	frame.add_child(_divider())

	_body_row = HBoxContainer.new()
	_body_row.add_theme_constant_override("separation", 22)
	_body_row.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_child(_body_row)

	_kit_intro = _paper(_body_row, 427, GOLD)
	_kit_intro_content = _panel_column(_kit_intro)
	_stage = VBoxContainer.new()
	_stage.size_flags_horizontal = SIZE_EXPAND_FILL
	_stage.add_theme_constant_override("separation", 6)
	_body_row.add_child(_stage)
	_preview = CharacterPreview.new()
	_preview.custom_minimum_size = Vector2(370, 345)
	_preview.size_flags_vertical = SIZE_EXPAND_FILL
	_stage.add_child(_preview)
	var orbit := HBoxContainer.new()
	orbit.alignment = BoxContainer.ALIGNMENT_CENTER
	orbit.add_theme_constant_override("separation", 8)
	_stage.add_child(orbit)
	_button(orbit, "Front", func(): _preview.set_showcase_angle(0.0))
	_button(orbit, "Side", func(): _preview.set_showcase_angle(PI / 2.0))
	_button(orbit, "Back", func(): _preview.set_showcase_angle(PI))
	_view_button = _button(orbit, "Face view", _change_view)
	var hint := UIKit.label("DRAG TO ROTATE", 15, SOFT, UIKit.display(650))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(hint)

	_kit_stats = _paper(_body_row, 374, GOLD)
	_kit_stats_content = _panel_column(_kit_stats)

	_face_stage = VBoxContainer.new()
	_face_stage.custom_minimum_size.x = 280
	_face_stage.size_flags_vertical = SIZE_SHRINK_CENTER
	_face_stage.add_theme_constant_override("separation", 6)
	_body_row.add_child(_face_stage)
	_face_stage.add_child(UIKit.label("FACE DETAIL", 16, NAV_BLUE, UIKit.display(700)))
	var inset := PanelContainer.new()
	inset.add_theme_stylebox_override("panel", UIKit.box(Color("#101a23f3"), NAV_BLUE.darkened(.22), 1, 4, 3, 3))
	_face_stage.add_child(inset)
	_face_preview = CharacterPreview.new()
	_face_preview.custom_minimum_size = Vector2(266, 330)
	inset.add_child(_face_preview)

	_look_container = _paper(_body_row, 735, NAV_BLUE)
	_look_panel = _panel_column(_look_container)
	_look_panel.add_child(UIKit.label("APPEARANCE", 18, NAV_BLUE, UIKit.display(700)))
	var category_nav := GridContainer.new()
	category_nav.columns = 3
	category_nav.add_theme_constant_override("h_separation", 7)
	category_nav.add_theme_constant_override("v_separation", 7)
	_look_panel.add_child(category_nav)
	for key: String in CATEGORIES:
		var tab := _button(category_nav, CATEGORIES[key], _show_category.bind(key))
		tab.toggle_mode = true
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.add_theme_stylebox_override("pressed", _blue_box())
		tab.add_theme_stylebox_override("hover_pressed", _blue_box())
		_category_buttons[key] = tab
	_look_panel.add_child(_divider())
	_look_heading = UIKit.label("", 36, INK, UIKit.display(730))
	_look_panel.add_child(_look_heading)
	_look_detail = UIKit.para("", 22, SOFT)
	_look_panel.add_child(_look_detail)
	for key: String in CATEGORIES:
		var group := GridContainer.new()
		group.columns = 2
		group.add_theme_constant_override("h_separation", 10)
		group.add_theme_constant_override("v_separation", 10)
		_look_panel.add_child(group)
		_option_groups[key] = group
		match key:
			"body":
				for i in BODIES.size():
					var id: String = BODIES[i]
					_body_buttons[id] = _appearance_choice(group, "Type %s" % ("A" if i == 0 else "B"), _set_body.bind(id))
			"outfit":
				for id: String in PALETTE_NAMES:
					_palette_buttons[id] = _appearance_choice(group, PALETTE_NAMES[id], _set_palette.bind(id), APPEARANCE.PALETTES[id])
			_:
				_look_buttons[key] = {}
				var choices: Array
				match key:
					"face": choices = APPEARANCE.FACES.keys()
					"skin": choices = APPEARANCE.SKIN.keys()
					"hair": choices = APPEARANCE.HAIR.keys()
					_: choices = APPEARANCE.MARKS
				for id: String in choices:
					var swatch := Color.TRANSPARENT
					if key == "skin":
						swatch = SKIN_SWATCHES[id]
					elif key == "hair":
						swatch = APPEARANCE.HAIR[id]
					_look_buttons[key][id] = _appearance_choice(group, LOOK_LABELS[id], _set_look.bind(key, id), swatch)
	_look_panel.add_child(_divider())
	_add_note(_look_panel, "Your look carries into solo and party play.", 19)

	_identity_container = _paper(_body_row, 555, GOLD)
	_identity_panel = _panel_column(_identity_container)
	var form := _identity_panel
	form.add_child(UIKit.label("IDENTITY", 18, GOLD, UIKit.display(700)))
	form.add_child(UIKit.para("Name your adventurer", 34, INK, UIKit.display(700)))
	_existing = OptionButton.new()
	_existing.custom_minimum_size.y = 45
	_existing.add_item("New adventurer")
	for profile in _profiles:
		_existing.add_item(str(profile.get("name", "")))
	_existing.item_selected.connect(func(index: int): _load_draft(index - 1))
	_existing.visible = not _profiles.is_empty()
	form.add_child(_existing)
	form.add_child(UIKit.label("CHARACTER NAME", 16, GOLD, UIKit.display(700)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	form.add_child(row)
	_name = LineEdit.new()
	_name.max_length = 16
	_name.placeholder_text = "Enter a name"
	_name.custom_minimum_size.y = 52
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.add_theme_font_size_override("font_size", 23)
	_name.text_changed.connect(func(_next: String): _error.text = "")
	_name.text_submitted.connect(func(_next: String): _start())
	row.add_child(_name)
	_roll_button = _button(row, "Roll name", _roll_name)
	_error = UIKit.para("", 18, UIKit.ERROR)
	_error.custom_minimum_size.y = 28
	form.add_child(_error)
	form.add_child(_divider())
	form.add_child(UIKit.label("YOUR ORIGIN", 17, GOLD, UIKit.display(700)))
	_kit_text = UIKit.para("", 22, INK)
	form.add_child(_kit_text)
	_add_note(form, "Everyone begins on Valoria’s South Road. Your character and progress are saved separately on the playtest branch.", 21)

	_kit_cards = HBoxContainer.new()
	_kit_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_kit_cards.add_theme_constant_override("separation", 18)
	frame.add_child(_kit_cards)
	for id: String in STARTER_KITS.KITS:
		_kit_buttons[id] = _kit_card(_kit_cards, id)

	frame.add_child(_divider())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	frame.add_child(footer)
	_back = _button(footer, "Back", _go_back)
	_back.custom_minimum_size = Vector2(147, 62)
	_randomize = _button(footer, "Randomize", _randomize_look)
	_reset = _button(footer, "Reset", _reset_appearance)
	var fill := Control.new()
	fill.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(fill)
	_next = _button(footer, "Continue  →", _continue)
	_footer_action(_next)
	_submit = _button(footer, "Open Adventure Atlas  →", _start)
	_footer_action(_submit)


func _kit_card(parent: Control, id: String) -> Button:
	var b := _button(parent, "", _pick_kit.bind(id))
	b.custom_minimum_size = Vector2(429, 136)
	b.toggle_mode = true
	b.add_theme_stylebox_override("normal", UIKit.box(Color("#101b26ed"), Color("#8f7752"), 1, 4))
	var picked := UIKit.box(Color("#342918ee"), GOLD, 2, 4)
	picked.shadow_color = Color("#c681325f")
	picked.shadow_size = 14
	b.add_theme_stylebox_override("pressed", picked)
	b.add_theme_stylebox_override("hover_pressed", picked)
	var body := HBoxContainer.new()
	body.mouse_filter = MOUSE_FILTER_IGNORE
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.offset_left = 14
	body.offset_right = -14
	body.offset_top = 9
	body.offset_bottom = -9
	body.add_theme_constant_override("separation", 17)
	b.add_child(body)
	var portrait := _texture(KIT_ART[id], Vector2(114, 114))
	body.add_child(portrait)
	var col := VBoxContainer.new()
	col.mouse_filter = MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(col)
	var kit: Dictionary = STARTER_KITS.KITS[id]
	col.add_child(UIKit.label(kit.label, 30, INK, UIKit.display(750)))
	col.add_child(UIKit.label(KIT_PRESENTATION[id].role, 22, GOLD, UIKit.body_medium()))
	return b


func _paper(parent: Control, min_width: float, accent: Color) -> PanelContainer:
	var p := UIKit.panel(21)
	p.custom_minimum_size.x = min_width
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	var style := UIKit.box(Color("#0b1520ee"), accent.darkened(.27), 1, 4, 21, 20)
	style.shadow_color = Color("#02050a8e")
	style.shadow_size = 12
	p.add_theme_stylebox_override("panel", style)
	parent.add_child(p)
	return p


func _panel_column(panel: PanelContainer) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	return col


func _divider() -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color("#bfa47383")
	bar.custom_minimum_size.y = 1
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	return bar


func _blue_box() -> StyleBoxFlat:
	return UIKit.box(Color("#244257"), NAV_BLUE, 2, 4, 11, 8)


func _footer_action(control: Button) -> void:
	control.custom_minimum_size = Vector2(284, 62)
	control.add_theme_font_size_override("font_size", 20)
	control.add_theme_stylebox_override("normal", UIKit.box(Color("#815224"), Color("#f4ca80"), 2, 6))
	control.add_theme_stylebox_override("hover", UIKit.box(Color("#a06529"), Color("#fff0c7"), 2, 6))


func _appearance_choice(parent: Control, title: String, action: Callable, swatch: Color = Color.TRANSPARENT) -> Button:
	var b := _button(parent, ("     " + title) if swatch.a > 0 else title, action)
	b.toggle_mode = true
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(150, 56)
	b.add_theme_font_override("font", UIKit.body_medium())
	b.add_theme_font_size_override("font_size", 23)
	b.add_theme_stylebox_override("pressed", _blue_box())
	b.add_theme_stylebox_override("hover_pressed", _blue_box())
	if swatch.a > 0:
		var chip := ColorRect.new()
		chip.color = swatch
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		chip.set_anchors_and_offsets_preset(PRESET_CENTER_LEFT)
		chip.offset_left = 14
		chip.offset_right = 40
		chip.offset_top = -13
		chip.offset_bottom = 13
		b.add_child(chip)
	return b


func _show_step(identity: bool) -> void:
	_show_page("identity" if identity else "appearance")


func _show_page(page: String) -> void:
	_page = page
	_archetype_tab.set_pressed_no_signal(page == "archetype")
	_appearance_tab.set_pressed_no_signal(page == "appearance")
	_identity_tab.set_pressed_no_signal(page == "identity")
	_kit_intro.visible = page == "archetype"
	_kit_stats.visible = page == "archetype"
	_kit_cards.visible = page == "archetype"
	_face_stage.visible = page == "appearance"
	_look_container.visible = page == "appearance"
	_look_panel.visible = page == "appearance"
	_identity_container.visible = page == "identity"
	_identity_panel.visible = page == "identity"
	_submit.visible = page == "identity"
	_next.visible = page != "identity"
	_back.disabled = page == "archetype"
	_randomize.visible = page == "appearance"
	_reset.visible = page == "appearance"
	_set_camera(false)
	_refresh_preview()
	if page == "appearance":
		_show_category(_category)


func _continue() -> void:
	_show_page("appearance" if _page == "archetype" else "identity")


func _go_back() -> void:
	_show_page("archetype" if _page == "appearance" else "appearance")


func _reset_appearance() -> void:
	var saved: Dictionary = _profiles[_selected] if _selected >= 0 else {}
	_body = str(saved.get("sex", "male"))
	_palette = str(saved.get("playtest_palette", "royal"))
	_look = APPEARANCE.clean(saved.get("playtest_look", {}))
	_refresh_preview()


func _show_category(category: String) -> void:
	_category = category
	_look_heading.text = CATEGORIES[category]
	_look_detail.text = DETAILS[category]
	for key in _option_groups:
		_option_groups[key].visible = key == category
		_category_buttons[key].set_pressed_no_signal(key == category)
	if _page == "appearance":
		_set_camera(false)


func _set_camera(face_close: bool) -> void:
	_face = face_close
	_view_button.text = ("Kit view" if _page == "archetype" else "Full body") if _face else "Face view"
	_preview.set_face_view(_face)
	if _face_stage.visible:
		_face_preview.set_showcase_angle(_preview.showcase_angle())


func _set_look(key: String, value: String) -> void:
	var next := _look.duplicate()
	next[key] = value
	_look = APPEARANCE.clean(next)
	_refresh_preview()


func _randomize_look() -> void:
	_body = BODIES.pick_random()
	_palette = PALETTE_NAMES.keys().pick_random()
	_look = {"face": APPEARANCE.FACES.keys().pick_random(),
		"skin": APPEARANCE.SKIN.keys().pick_random(), "hair": APPEARANCE.HAIR.keys().pick_random(),
		"mark": APPEARANCE.MARKS.pick_random()}
	_refresh_preview()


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
	_look = APPEARANCE.clean(profile.get("playtest_look", {}))
	_kit = STARTER_KITS.normalize(profile.get("starter_kit", STARTER_KITS.DEFAULT))
	_refresh_kit()
	_name.text = str(profile.get("name", ""))
	_name.editable = index < 0
	_roll_button.disabled = index >= 0
	_error.text = ""
	_submit.text = "Continue to Atlas" if index >= 0 else "Open Adventure Atlas"
	_refresh_preview()


func _pick_kit(id: String) -> void:
	if _selected < 0:
		_kit = STARTER_KITS.normalize(id)
	_refresh_kit()
	if _page == "archetype":
		_refresh_preview()


func _refresh_kit() -> void:
	for id in _kit_buttons:
		_kit_buttons[id].set_pressed_no_signal(id == _kit)
		_kit_buttons[id].disabled = _selected >= 0
	var definition: Dictionary = STARTER_KITS.KITS[_kit]
	_kit_text.text = definition.summary if _selected < 0 else "Origin: %s. Your saved equipment is kept." % definition.label
	_refresh_kit_panels()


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
	for group in _look_buttons:
		for value in _look_buttons[group]:
			_look_buttons[group][value].set_pressed_no_signal(value == _look[group])
	_refresh_model(_preview, _face)
	if _page == "archetype":
		_attach_kit_weapon()
	if _page == "appearance":
		_refresh_face_preview()


func _refresh_model(target: CharacterPreview, close: bool) -> void:
	target.show_character(GameData.races[RACE], _body, LEGACY_CLASS, "Valoria", NAV_BLUE)
	target.set_showcase_style()
	target.set_showcase_crop("detail" if target == _face_preview else ("hero" if _page == "archetype" else "full"))
	target.set_face_view(close)
	var model := target.preview_model()
	if model != null:
		APPEARANCE.apply(model, _palette, _body, _look)


func _refresh_face_preview() -> void:
	if _face_stage.visible:
		_refresh_model(_face_preview, true)
		_face_preview.set_showcase_angle(_preview.showcase_angle())


func _attach_kit_weapon() -> void:
	var model := _preview.preview_model()
	if model == null:
		return
	var kit: Dictionary = STARTER_KITS.KITS[_kit]
	var weapon := STARTER_KITS.make_weapon(kit.primary)
	Weapons.stow(model, STARTER_KITS.combat_style(weapon), weapon)


func _process(_delta: float) -> void:
	if is_instance_valid(_face_stage) and _face_stage.visible:
		_face_preview.set_showcase_angle(_preview.showcase_angle())


func _change_view() -> void:
	_set_camera(not _face)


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
		"playtest_look": _look.duplicate(), "starter_kit": _kit, "level": 1, "city": "Valoria"}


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
	var spawn := Hero.spawn_point() if Hero.saved_spot.has("pos") else {"pos": SOUTH_ROAD, "yaw": 0.0}
	if _selected < 0:
		Hero.save(spawn)
	GameState.travel(ATLAS_SCENE)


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

func _refresh_kit_panels() -> void:
	var definition: Dictionary = STARTER_KITS.KITS[_kit]
	var presentation: Dictionary = KIT_PRESENTATION[_kit]
	for box in [_kit_intro_content, _kit_stats_content]:
		for entry in box.get_children():
			box.remove_child(entry)
			entry.queue_free()
	var left := _kit_intro_content
	left.add_child(UIKit.label("CHOOSE YOUR ARCHETYPE", 18, GOLD, UIKit.display(700)))
	left.add_child(UIKit.label(definition.label, 46, INK, UIKit.display(750)))
	left.add_child(UIKit.label(presentation.role, 23, GOLD, UIKit.body_italic()))
	_add_note(left, presentation.description, 24)
	left.add_child(_divider())
	left.add_child(UIKit.label("WEAPON SKILLS", 17, GOLD, UIKit.display(700)))
	var abilities: Array = GameData.class_for(RACE, presentation.class).get("abilities", [])
	for i in mini(3, abilities.size()):
		var ability: Dictionary = GameData.abilities.get(abilities[i], {})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		left.add_child(row)
		var icon := _texture("res://assets/ui/icons/abilities/%s.png" % abilities[i], Vector2(37, 37))
		if icon.texture == null:
			icon.texture = load("res://assets/ui/icons/class_%s.png" % presentation.class)
		row.add_child(icon)
		var level := int(ability.get("level", 1))
		var title := str(ability.get("name", ""))
		row.add_child(UIKit.label(title if level == 1 else "%s  /  Lv %d" % [title, level], 21, INK))
	var right := _kit_stats_content
	right.add_child(UIKit.label("STARTING GEAR", 18, GOLD, UIKit.display(700)))
	for item: String in [definition.primary, definition.backup]:
		_gear_row(right, item, str(GEAR_ART.get(item, "res://assets/ui/icons/class_warrior.png")))
	right.add_child(UIKit.label("1× " + ("Healing potion" if _kit == "scout" else "Travel bread"), 21, INK))
	right.add_child(_divider())
	right.add_child(UIKit.label("PLAYSTYLE", 18, GOLD, UIKit.display(700)))
	for line in presentation.tips:
		_add_note(right, "◆  " + str(line), 21)
	right.add_child(_divider())
	_add_note(right, "Your kit only changes starting gear. Everyone begins on the South Road.", 21)


func _gear_row(parent: Control, name: String, texture_path: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	parent.add_child(row)
	row.add_child(_texture(texture_path, Vector2(44, 44)))
	row.add_child(UIKit.label(name, 22, INK))


func _texture(path: String, dimensions: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.custom_minimum_size = dimensions
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	if not path.is_empty() and ResourceLoader.exists(path):
		rect.texture = load(path)
	return rect
