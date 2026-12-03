class_name CombatHud
extends Control
## The fighting part of the HUD, added by WorldHud.bind_hero(): the target's frame, the action
## bar with experience under it, the cast bar, red error lines, the loot and experience log,
## the death screen and the character and bag window (B).

const LOG_LINES := 7

var hero: HeroCombat
var hud: WorldHud

var _target_panel: PanelContainer
var _target_name: Label
var _target_info: Label
var _target_hp: HudBar
var _target_status: Label
var _target_sigil: Control
var _buffs: HBoxContainer
var _momentum_icon: AbilitySlot
var _fury_icon: AbilitySlot
var _slots: Array[AbilitySlot] = []
var _xp: HudBar
var _cast_box: PanelContainer
var _cast_bar: HudBar
var _error: Label
var _error_tween: Tween
var _log: VBoxContainer
var _death: Control
var _rise: Button
var _bag: PanelContainer
var _bag_body: VBoxContainer


func setup(h: HeroCombat, owner_hud: WorldHud) -> void:
	hero = h
	hud = owner_hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_target_frame()
	_build_buffs()
	_build_action_bar()
	_build_cast_bar()
	_build_error()
	_build_log()
	_build_death()
	_build_bag()
	hero.target_changed.connect(_on_target)
	hero.error.connect(show_error)
	hero.log_line.connect(add_log)
	hero.leveled.connect(_on_level)
	hero.died.connect(func(): _death.visible = true)
	hero.revived.connect(func(): _death.visible = false)
	hero.gear_changed.connect(func():
		if _bag.visible:
			_fill_bag()
	)
	_on_target(null)


func _process(_delta: float) -> void:
	if hero == null:
		return
	var t := hero.target
	if t and is_instance_valid(t):
		_target_hp.set_values(t.hp, t.max_hp, "%d / %d" % [ceili(t.hp), int(t.max_hp)])
		var status := PackedStringArray()
		var bleed := t.bleed_left(hero)
		if bleed > 0.0:
			status.append("Bleeding %ds" % ceili(bleed))
		if t.is_stunned():
			status.append("Stunned")
		_target_status.text = "  ·  ".join(status)
	var ids := hero.ability_ids()
	for i in _slots.size():
		var a: Dictionary = GameData.abilities[ids[i]]
		var own := float(hero.cds.get(ids[i], 0.0))
		var left := hero.cooldown_left(ids[i])
		var total := float(a.cd) if own >= hero.gcd and own > 0.0 else GameData.tune("gcd")
		# light up a finisher when its target is low enough
		var ready_now: bool = a.has("below") and t != null and is_instance_valid(t) and not t.is_dead() and t.hp <= t.max_hp * float(a.below)
		_slots[i].set_state(left, total, hero.level() < int(a.level), hero.res < hero.cost_of(ids[i]), hero.cast.get("id", "") == ids[i] or ready_now)
	if _momentum_icon:
		_momentum_icon.visible = hero.momentum > 0
		_momentum_icon.set_badge(str(hero.momentum))
	_fury_icon.visible = hero.fury_t > 0.0
	if hero.fury_t > 0.0:
		_fury_icon.set_state(hero.fury_t, float(GameData.abilities.battle_fury.duration), false, false, true)
	var need := hero.xp_needed()
	if hero.at_cap():
		_xp.set_values(1, 1, "Level %d  ·  highest level" % hero.level())
	else:
		_xp.set_values(float(hero.c.xp), float(need), "Level %d  ·  %d / %d experience" % [hero.level(), int(hero.c.xp), need])
	var p := hero.cast_progress()
	_cast_box.visible = p >= 0.0
	if p >= 0.0:
		var a: Dictionary = GameData.abilities[hero.cast.id]
		_cast_bar.set_values(p, 1.0, "%s   %.1f" % [a.name, maxf(0.0, float(hero.cast.total) - float(hero.cast.t))])
	if _death.visible:
		var left := GameData.tune("respawn_delay") - hero.dead_t
		_rise.disabled = left > 0.0
		_rise.text = "Rise in %d" % ceili(left) if left > 0.0 else "Rise in Valoria"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_B or event.physical_keycode == KEY_I:
			toggle_bag()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_R and _death.visible and hero.can_rise():
			hero.rise()


# ---------------------------------------------------------------- the target

func _build_target_frame() -> void:
	_target_panel = UIKit.panel(12)
	_target_panel.position = Vector2(400, 20)
	_target_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_target_panel.add_child(row)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_target_name = UIKit.label("", 21, UIKit.TEXT, UIKit.display(700))
	_target_info = UIKit.label("", 15, UIKit.MUTED)
	_target_hp = HudBar.make(Color("#c8402a"), 230, 16, 13)
	_target_status = UIKit.label("", 14, Color("#ff8a6a"), UIKit.body_medium())
	col.add_child(_target_name)
	col.add_child(_target_info)
	col.add_child(_target_hp)
	col.add_child(_target_status)
	row.add_child(col)
	add_child(_target_panel)


func _on_target(m: Monster) -> void:
	_target_panel.visible = m != null
	if m == null:
		return
	var hostile := not m.is_passive()
	var col := Color("#ff7a5a") if hostile else Color("#ffd84a")
	_target_name.text = m.display_name()
	_target_name.add_theme_color_override("font_color", col)
	var bits := ["Level %d" % m.level]
	if m.is_elite():
		bits.append("Elite")
	bits.append("Aggressive" if hostile else "Passive")
	_target_info.text = "  ·  ".join(bits)
	if _target_sigil:
		_target_sigil.queue_free()
	_target_sigil = UIKit.sigil(m.display_name().substr(0, 1), col, 58)
	_target_panel.get_child(0).add_child(_target_sigil)
	_target_panel.get_child(0).move_child(_target_sigil, 0)
	_target_panel.reset_size()


# ---------------------------------------------------------------- buffs under your frame

func _build_buffs() -> void:
	_buffs = HBoxContainer.new()
	_buffs.add_theme_constant_override("separation", 6)
	_buffs.position = Vector2(28, 146)
	_buffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pv := hero.passive()
	if not pv.is_empty():
		_momentum_icon = AbilitySlot.make_buff(pv)
		_buffs.add_child(_momentum_icon)
	var fury: Dictionary = GameData.abilities.get("battle_fury", {})
	_fury_icon = AbilitySlot.make_buff(fury)
	_buffs.add_child(_fury_icon)
	add_child(_buffs)


# ---------------------------------------------------------------- action bar and experience

func _build_action_bar() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -22
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := UIKit.panel(10)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	frame.add_child(row)
	var ids := hero.ability_ids()
	for i in ids.size():
		var slot := AbilitySlot.make(str(i + 1), GameData.abilities[ids[i]])
		slot.used.connect(hero.use_ability.bind(i))
		row.add_child(slot)
		_slots.append(slot)
	var bag_btn := Button.new()
	bag_btn.text = "Bag"
	bag_btn.tooltip_text = "Character and bag (B)"
	bag_btn.custom_minimum_size = Vector2(76, 76)
	bag_btn.focus_mode = Control.FOCUS_NONE
	bag_btn.pressed.connect(toggle_bag)
	row.add_child(bag_btn)
	box.add_child(frame)
	_xp = HudBar.make(Color("#8a4ad8"), 560, 16, 13)
	_xp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_xp)
	add_child(box)


func _build_cast_bar() -> void:
	_cast_box = PanelContainer.new()
	_cast_box.add_theme_stylebox_override("panel", UIKit.box(Color(0.03, 0.025, 0.02, 0.8), Color(UIKit.GOLD_DIM, 0.8), 1, 3, 4, 4))
	_cast_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_cast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cast_box.offset_bottom = -200
	_cast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cast_bar = HudBar.make(Color("#e2a83a"), 380, 24, 16)
	_cast_box.add_child(_cast_bar)
	_cast_box.visible = false
	add_child(_cast_box)


# ---------------------------------------------------------------- messages

func _build_error() -> void:
	_error = UIKit.label("", 24, Color("#ff5a48"), UIKit.body_medium())
	_error.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_error.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_error.offset_top = 250
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_error.add_theme_constant_override("outline_size", 6)
	_error.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_error.modulate.a = 0.0
	add_child(_error)


func show_error(text: String) -> void:
	_error.text = text
	if _error_tween:
		_error_tween.kill()
	_error.modulate.a = 1.0
	_error_tween = create_tween()
	_error_tween.tween_interval(1.0)
	_error_tween.tween_property(_error, "modulate:a", 0.0, 0.5)


func _build_log() -> void:
	_log = VBoxContainer.new()
	_log.add_theme_constant_override("separation", 2)
	_log.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_log.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_log.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_log.offset_right = -28
	_log.offset_bottom = -28
	_log.custom_minimum_size = Vector2(440, 0)
	_log.alignment = BoxContainer.ALIGNMENT_END
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_log)


func add_log(text: String, color: Color) -> void:
	var l := UIKit.label(text, 17, color, UIKit.body_medium())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(440, 0)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	_log.add_child(l)
	while _log.get_child_count() > LOG_LINES:
		var old := _log.get_child(0)
		_log.remove_child(old)
		old.queue_free()
	var t := l.create_tween()
	t.tween_interval(9.0)
	t.tween_property(l, "modulate:a", 0.0, 1.5)
	t.tween_callback(l.queue_free)


func _on_level(lv: int, ability: String) -> void:
	hud.show_zone("Level %d!" % lv, ("New ability: %s" % ability) if ability != "" else "You feel stronger")
	add_log("You have reached level %d." % lv, UIKit.GOLD_LIGHT)
	for i in _slots.size():
		_slots[i].queue_redraw()


# ---------------------------------------------------------------- death

func _build_death() -> void:
	_death = Control.new()
	_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := ColorRect.new()
	tint.color = Color(0.25, 0.02, 0.0, 0.35)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(tint)
	var p := UIKit.panel(26)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 300
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.custom_minimum_size = Vector2(360, 0)
	p.add_child(v)
	var title := UIKit.label("You have died", 34, UIKit.ERROR, UIKit.display(800))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := UIKit.label("Rise at the gates of Valoria with full health.", 17, UIKit.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	_rise = Button.new()
	_rise.custom_minimum_size = Vector2(0, 52)
	_rise.focus_mode = Control.FOCUS_NONE
	_rise.pressed.connect(func(): hero.rise())
	UIKit.style_call_to_action(_rise)
	v.add_child(_rise)
	_death.add_child(p)
	_death.visible = false
	add_child(_death)


# ---------------------------------------------------------------- character and bag

func _build_bag() -> void:
	_bag = UIKit.panel(18)
	_bag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_bag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bag.grow_vertical = Control.GROW_DIRECTION_BOTH
	_bag.offset_right = -28
	_bag.mouse_filter = Control.MOUSE_FILTER_STOP
	_bag_body = VBoxContainer.new()
	_bag_body.add_theme_constant_override("separation", 6)
	_bag_body.custom_minimum_size = Vector2(430, 0)
	_bag.add_child(_bag_body)
	_bag.visible = false
	add_child(_bag)


func toggle_bag() -> void:
	_bag.visible = not _bag.visible
	if _bag.visible:
		_fill_bag()


func is_bag_open() -> bool:
	return _bag.visible


func _fill_bag() -> void:
	for ch in _bag_body.get_children():
		_bag_body.remove_child(ch)
		ch.queue_free()
	var c := hero.c
	var s := hero.stats()
	_bag_body.add_child(UIKit.section_header(str(c.get("name", "Hero")), 20))
	var st := UIKit.label("Health %d     Power %.1f     Armor %d     Crit %.1f%%" % [
		int(s.max_hp), s.power, int(s.armor), s.crit * 100.0], 16, UIKit.MUTED)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bag_body.add_child(st)
	_bag_body.add_child(UIKit.section_header("Equipped", 16))
	for slot in Loot.SLOTS:
		var it = c.equip.get(slot, {})
		_bag_body.add_child(_item_row(it if typeof(it) == TYPE_DICTIONARY else {}, slot.capitalize(), -1))
	_bag_body.add_child(UIKit.section_header("Bag  %d / %d" % [c.bag.size(), int(GameData.tune("bag_slots"))], 16))
	if c.bag.is_empty():
		_bag_body.add_child(UIKit.label("Empty. Monsters sometimes drop gear.", 16, UIKit.FAINT, UIKit.body_italic()))
	for i in c.bag.size():
		_bag_body.add_child(_item_row(c.bag[i], "", i))
	var gold := UIKit.label(HeroCombat.gold_text(int(c.gold)), 18, Color("#ffd76a"), UIKit.display(700))
	gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bag_body.add_child(gold)
	var hint := UIKit.label("Click an item in your bag to wear it.   B closes", 14, UIKit.FAINT)
	_bag_body.add_child(hint)
	_place_bag.call_deferred()


## Shrink the window to what's in it and keep it centred on the right edge.
func _place_bag() -> void:
	_bag.reset_size()
	_bag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE)
	_bag.offset_left -= 28
	_bag.offset_right -= 28


func _item_row(it: Dictionary, slot_label: String, bag_index: int) -> Control:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_override("font", UIKit.body_medium())
	b.add_theme_font_size_override("font_size", 17)
	if it.is_empty():
		b.text = "%s:  (nothing)" % slot_label
		b.disabled = true
		return b
	var col := Loot.color(it)
	b.text = ("%s:  " % slot_label if slot_label != "" else "") + str(it.name) + "    " + "  ".join(Loot.stat_lines(it))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(state, col)
	var worn = hero.c.equip.get(it.slot, {})
	var tip := PackedStringArray(["%s  (%s %s, item level %d)" % [it.name, Loot.rarity_name(it), str(it.slot), int(it.ilvl)]])
	tip.append_array(Loot.stat_lines(it))
	if bag_index >= 0:
		var better := Loot.score(it) - Loot.score(worn)
		tip.append("")
		tip.append(("An upgrade over your %s" if better > 0.0 else "Not better than your %s") % str(it.slot))
		b.pressed.connect(hero.equip.bind(bag_index))
	else:
		b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.tooltip_text = "\n".join(tip)
	return b
