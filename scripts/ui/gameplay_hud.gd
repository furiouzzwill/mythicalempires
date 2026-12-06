class_name GameplayHud
extends CanvasLayer
## The playing screen's bars and windows: the hero's health and resource, the target, the
## ability bar with cooldowns, the cast bar, experience, the quest tracker, talking to people,
## the quest log (L), the bags (B), loot and XP messages, and the death screen.
## Same look as the rest of the game (UIKit: dark panels, gold frames, Cinzel and Alegreya).

const HP_COLOR := Color("#3fae4a")
const RES_COLOR := {"rage": Color("#c8402e"), "mana": Color("#3d7be0"), "focus": Color("#d9a43a")}
const ARROWS_PER_SECOND := 4.0

var gp: Gameplay
var root: Control
var minimap: Minimap  # top right; the quest tracker sits under it
var world_map: WorldMap  # M
var character: CharacterWindow  # C

var _pf_level: Label
var _pf_hp: Bar
var _pf_res: Bar
var _tf: PanelContainer
var _tf_name: Label
var _tf_level: Label
var _tf_hp: Bar
var _slots: Array = []
## How many ability slots the bar has (the class's abilities, 4 to 8); the food slot follows.
var _n_abil := 4
var _rendered_weapon_skills: Array = []
var _buffs: HBoxContainer
var _momentum: Buff
## Buffs from abilities, by ability id, showing their time left.
var _timed := {}
var _cast: Control
var _cast_bar: Bar
var _xp: Bar
var _tracker: VBoxContainer
var _tracker_rows: Array = []
var _feed: VBoxContainer
var _error: Label
var _error_tween: Tween
var _banner: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_tween: Tween

var _dialog: PanelContainer
var _dlg_name: Label
var _dlg_title: Label
var _dlg_body: VBoxContainer
var _dlg_buttons: HBoxContainer
var _dlg_npc: Npc
var _dlg_choice := -1
var _shop_open := false

var _log: PanelContainer
var _log_list: VBoxContainer
var _log_detail: VBoxContainer
var _log_pick := ""

var _bags: PanelContainer
var _bag_grid: GridContainer
var _bag_equip: VBoxContainer
var _bag_stats: Label
var _bag_money: Label

var _death: Control
var _death_button: Button
var _death_text: Label

var _press_pos := Vector2.ZERO
var _pressed := false
var _arrow_t := 0.0


func setup(gameplay: Gameplay) -> void:
	gp = gameplay
	layer = 5
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.make_theme()
	add_child(root)
	_build_player_frame()
	_build_target_frame()
	_build_action_bar()
	_build_cast_bar()
	_build_minimap()
	_build_tracker()
	_build_feed()
	_build_error()
	_build_banner()
	_build_dialog()
	_build_log()
	_build_bags()
	_build_character()
	_build_world_map()
	_build_death()
	Hero.quests_changed.connect(_rebuild_tracker)
	Hero.quests_changed.connect(func() -> void:
		if _log.visible:
			_fill_log())
	Hero.bag_changed.connect(func() -> void:
		if _bags.visible:
			_fill_bags())
	Hero.changed.connect(func() -> void:
		if _bags.visible:
			_fill_bags())
	Hero.message.connect(feed)
	Hero.quest_event.connect(_on_quest_event)
	Hero.leveled.connect(_on_leveled)
	gp.combat.error.connect(show_error)
	gp.combat.target_changed.connect(_on_target_changed)
	gp.combat.died.connect(func() -> void: _death.visible = true)
	gp.combat.released.connect(func() -> void: _death.visible = false)
	_rebuild_tracker()
	_on_target_changed(null)


# ---------------------------------------------------------------- player and target frames

func _build_player_frame() -> void:
	var p := UIKit.panel(14)
	p.position = Vector2(24, 20)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	var c := GameState.current()
	var race: Dictionary = GameData.races.get(Hero.race, {})
	var face_path := "res://assets/ui/portraits/%s_%s_face.png" % [race.get("slug", ""), Hero.sex]
	if ResourceLoader.exists(face_path):
		var tr := TextureRect.new()
		tr.texture = load(face_path)
		tr.custom_minimum_size = Vector2(68, 68)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(tr)
	else:
		row.add_child(UIKit.sigil(str(race.get("name", "?")).substr(0, 1), Color(str(GameData.sides.get(race.get("side", "good"), {}).get("color", "#ffffff"))), 68))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.add_child(UIKit.label(c.get("name", Hero.char_name), 22, UIKit.GOLD_LIGHT, UIKit.display(700)))
	_pf_level = UIKit.label("", 15, UIKit.MUTED)
	col.add_child(_pf_level)
	_pf_hp = Bar.new()
	_pf_hp.color = HP_COLOR
	_pf_hp.custom_minimum_size = Vector2(230, 17)
	col.add_child(_pf_hp)
	_pf_res = Bar.new()
	_pf_res.color = RES_COLOR.get(Hero.resource_name(), Color.CORNFLOWER_BLUE)
	_pf_res.custom_minimum_size = Vector2(230, 13)
	_pf_res.font_size = 11
	col.add_child(_pf_res)
	row.add_child(col)
	root.add_child(p)
	# the class passive's stacks and Battle Fury, under the frame while they're up
	_buffs = HBoxContainer.new()
	_buffs.position = Vector2(30, 128)
	_buffs.add_theme_constant_override("separation", 6)
	_buffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pv: Dictionary = gp.combat.passive()
	if not pv.is_empty():
		_momentum = Buff.new()
		_momentum.icon = ability_icon(str(pv.get("id", "")))
		_momentum.color = Color(str(pv.get("color", "#ffb04a")))
		_momentum.tooltip_text = "%s\n%s" % [pv.get("name", ""), pv.get("text", "")]
		_buffs.add_child(_momentum)
	# every ability that puts a buff on you (Battle Fury, Stoneform, Rapid Reload...): its time left
	for id in gp.combat.ability_ids():
		var A: Dictionary = GameData.abilities.get(id, {})
		if A.get("target", "") != "self" or not A.has("duration"):
			continue
		var b := Buff.new()
		b.icon = ability_icon(id)
		b.color = Color(str(A.get("color", "#ff8a2a")))
		b.tooltip_text = "%s\n%s" % [A.get("name", ""), A.get("text", "")]
		_buffs.add_child(b)
		_timed[id] = b
	root.add_child(_buffs)


func _build_target_frame() -> void:
	_tf = UIKit.panel(12)
	_tf.position = Vector2(400, 20)
	_tf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	_tf_level = UIKit.label("1", 18, UIKit.GOLD, UIKit.display(800))
	_tf_name = UIKit.label("", 19, UIKit.TEXT, UIKit.display(700))
	top.add_child(_tf_level)
	top.add_child(_tf_name)
	col.add_child(top)
	_tf_hp = Bar.new()
	_tf_hp.color = Color("#c8402e")
	_tf_hp.custom_minimum_size = Vector2(250, 17)
	col.add_child(_tf_hp)
	_tf.add_child(col)
	root.add_child(_tf)


func _on_target_changed(m: Monster) -> void:
	_tf.visible = m != null
	if m == null:
		return
	_tf_name.text = m.display_name() + ("  · Elite" if m.is_elite() else "")
	_tf_level.text = str(m.level)
	_tf_level.add_theme_color_override("font_color", level_color(m.level))


## The usual colours for how dangerous a level is to you.
static func level_color(lv: int) -> Color:
	var d := lv - Hero.level
	if d >= 3:
		return Color("#ff3a2a")
	if d == 2:
		return Color("#ff8a2a")
	if d >= -1:
		return Color("#ffe24a")
	if d >= -4:
		return Color("#40d040")
	return Color("#9a9a9a")


# ---------------------------------------------------------------- action bar, cast bar, XP

func _build_action_bar() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -14
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ids := gp.combat.ability_ids()
	_n_abil = clampi(ids.size(), 4, 8)
	var side := 68.0 if _n_abil <= 4 else 62.0
	var capacity := 8 if Hero.uses_shared_weapons() else _n_abil
	for i in capacity + 1:
		var s := Slot.new()
		s.key = str(i + 1)
		s.index = i
		s.custom_minimum_size = Vector2(side, side)
		if i < ids.size() and i < _n_abil:
			var A: Dictionary = GameData.abilities.get(ids[i], {})
			s.title = A.get("name", "")
			s.color = Color(str(A.get("color", "#888888")))
			s.tooltip_text = "%s\n%s\n%s" % [A.get("name", ""), _cost_text(A), A.get("text", "")]
			s.icon = ability_icon(ids[i])
		s.pressed.connect(_on_slot)
		bar.add_child(s)
		_slots.append(s)
	box.add_child(bar)
	_xp = Bar.new()
	_xp.color = Color("#8a4fd0")
	_xp.custom_minimum_size = Vector2((_n_abil + 1) * side + _n_abil * 8, 14)
	_xp.font_size = 11
	box.add_child(_xp)
	root.add_child(box)


## An ability's painted icon (assets/ui/icons/abilities/<id>.png), or null for none yet.
static func ability_icon(id: String) -> Texture2D:
	var path := "res://assets/ui/icons/abilities/%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null


func _cost_text(A: Dictionary) -> String:
	var bits: Array[String] = []
	if float(A.get("cost", 0)) > 0:
		bits.append("%d %s" % [int(A.cost), Hero.resource_name()])
	if float(A.get("cast", 0)) > 0:
		bits.append("%.1f s cast" % float(A.cast))
	else:
		bits.append("Instant")
	if float(A.get("cd", 0)) > 0:
		bits.append("%d s cooldown" % int(A.cd))
	if A.has("range"):
		bits.append("%d m range" % int(A.range))
	if int(A.get("level", 1)) > 1:
		bits.append("Level %d" % int(A.level))
	return " · ".join(bits)


func _on_slot(i: int) -> void:
	if i < _n_abil:
		gp.combat.use_ability(i)
	else:
		var b := gp.combat.first_consumable()
		if b >= 0:
			gp.combat.use_bag_item(b)
		else:
			show_error("Nothing to eat")


func _build_cast_bar() -> void:
	_cast = VBoxContainer.new()
	_cast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_cast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_cast.offset_bottom = -126
	_cast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cast_bar = Bar.new()
	_cast_bar.color = Color("#e2bd6b")
	_cast_bar.custom_minimum_size = Vector2(340, 22)
	_cast_bar.font_size = 14
	_cast.add_child(_cast_bar)
	_cast.visible = false
	root.add_child(_cast)


# ---------------------------------------------------------------- minimap

func _build_minimap() -> void:
	minimap = Minimap.new()
	minimap.name = "Minimap"
	root.add_child(minimap)
	minimap.setup(gp)


func _build_character() -> void:
	character = CharacterWindow.new()
	character.name = "Character"
	root.add_child(character)
	character.setup(gp)
	if OS.get_cmdline_user_args().has("--character"):  # screenshots: open it straight away
		get_tree().create_timer(0.8).timeout.connect(character.toggle)


## Open or close the character window (C).
func toggle_character() -> void:
	character.toggle()


func _build_world_map() -> void:
	world_map = WorldMap.new()
	world_map.name = "WorldMap"
	root.add_child(world_map)
	world_map.setup(gp)
	if OS.get_cmdline_user_args().has("--map"):  # screenshots: open it straight away
		get_tree().create_timer(0.8).timeout.connect(world_map.open)


## Open or close the big map (M).
func toggle_map() -> void:
	world_map.toggle()


# ---------------------------------------------------------------- quest tracker

func _build_tracker() -> void:
	_tracker = VBoxContainer.new()
	_tracker.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_tracker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tracker.offset_right = -28
	_tracker.offset_top = minimap.offset_bottom + 14 if minimap else 24  # under the minimap
	_tracker.custom_minimum_size = Vector2(360, 0)
	_tracker.add_theme_constant_override("separation", 10)
	_tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tracker)


func _rebuild_tracker() -> void:
	for c in _tracker.get_children():
		c.queue_free()
	_tracker_rows.clear()
	var ids := Hero.active_quests()
	if ids.is_empty():
		return
	var head := UIKit.label("Quests", 20, UIKit.GOLD, UIKit.display(700))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tracker.add_child(head)
	for id in ids.slice(0, 6):
		var q := FieldsData.quest(id)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := HBoxContainer.new()
		top.alignment = BoxContainer.ALIGNMENT_END
		top.add_theme_constant_override("separation", 8)
		var arrow := Arrow.new()
		arrow.custom_minimum_size = Vector2(22, 22)
		var dist := UIKit.label("", 15, UIKit.MUTED)
		var title := UIKit.label(q.get("title", id), 18, UIKit.GOLD_LIGHT if Hero.is_complete(id) else Color("#ffd23a"), UIKit.display(700))
		_outline(title)
		top.add_child(dist)
		top.add_child(arrow)
		top.add_child(title)
		box.add_child(top)
		if Hero.is_complete(id):
			var ender := FieldsData.npc(q.get("ender", ""))
			var l := UIKit.label("Return to " + str(ender.get("name", "?")), 16, UIKit.TEXT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_outline(l)
			box.add_child(l)
		else:
			var objs: Array = q.get("objectives", [])
			var p := Hero.progress(id)
			for i in objs.size():
				var o: Dictionary = objs[i]
				var done := int(p[i]) >= int(o.count)
				var l := UIKit.label("%s: %d/%d" % [Hero.objective_label(o), int(p[i]), int(o.count)], 16, Color("#9a9a9a") if done else UIKit.TEXT)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				_outline(l)
				box.add_child(l)
		_tracker.add_child(box)
		_tracker_rows.append({"id": id, "arrow": arrow, "dist": dist})
	_update_arrows()


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)


## Where a quest wants you to go next: the person to hand it in to, or the place it names.
func quest_target(id: String) -> Vector3:
	var q := FieldsData.quest(id)
	if not Hero.is_complete(id) or q.get("objectives", []).is_empty():
		var where: String = q.get("where", "")
		for o in q.get("objectives", []):
			where = o.get("where", where)
		if not Hero.is_complete(id) and where != "":
			var pl := FieldsData.place(where)
			return Vector3(float(pl.get("x", 0)), 0, float(pl.get("z", 0)))
	var npc = gp.npcs.get(q.get("ender", ""))
	if npc:
		return npc.global_position
	# the one to hand it in to is somewhere else (the King in his throne room): point the way in
	var way: String = q.get("where", "")
	if Hero.is_complete(id) and way != "" and not gp.indoors():
		var pl := FieldsData.place(way)
		if pl.has("x"):
			return Vector3(float(pl.x), 0, float(pl.z))
	return Vector3.INF


func _update_arrows() -> void:
	if gp.player == null:
		return
	var cam := gp.player.camera()
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0
	for row in _tracker_rows:
		var t := quest_target(row.id)
		if t == Vector3.INF:
			row.arrow.visible = false
			continue
		var d := t - gp.player.global_position
		d.y = 0
		row.dist.text = "%d m" % roundi(d.length())
		row.arrow.visible = d.length() > 4.0
		row.dist.visible = d.length() > 4.0
		if d.length() > 0.1 and fwd.length() > 0.01:
			row.arrow.angle = fwd.normalized().signed_angle_to(d.normalized(), Vector3.UP)
			row.arrow.queue_redraw()


# ---------------------------------------------------------------- messages

func _build_feed() -> void:
	_feed = VBoxContainer.new()
	_feed.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_feed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_feed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_feed.offset_right = -28
	_feed.offset_bottom = -30
	_feed.alignment = BoxContainer.ALIGNMENT_END
	_feed.add_theme_constant_override("separation", 2)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_feed)


## A line in the bottom-right corner: loot, money, experience.
func feed(text: String, color: Color = UIKit.TEXT) -> void:
	var l := UIKit.label(text, 17, color, UIKit.body_medium())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_outline(l)
	_feed.add_child(l)
	while _feed.get_child_count() > 7:
		_feed.get_child(0).queue_free()
		_feed.remove_child(_feed.get_child(0))
	var t := l.create_tween()
	t.tween_interval(5.0)
	t.tween_property(l, "modulate:a", 0.0, 1.2)
	t.tween_callback(l.queue_free)


func _build_error() -> void:
	_error = UIKit.label("", 22, Color("#ff6b5a"), UIKit.display(700))
	_error.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_error.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_error.offset_top = 345
	_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(_error)
	_error.modulate.a = 0.0
	root.add_child(_error)


## Red text near the top: "Out of range", "Not enough rage"...
func show_error(text: String) -> void:
	_error.text = text
	if _error_tween:
		_error_tween.kill()
	_error.modulate.a = 1.0
	_error_tween = create_tween()
	_error_tween.tween_interval(1.3)
	_error_tween.tween_property(_error, "modulate:a", 0.0, 0.5)


func _build_banner() -> void:
	_banner = VBoxContainer.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 262
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_title = UIKit.label("", 38, UIKit.GOLD, UIKit.display(800))
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.02))
	_banner_title.add_theme_constant_override("outline_size", 10)
	_banner_sub = UIKit.label("", 20, UIKit.TEXT, UIKit.body_medium())
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_outline(_banner_sub)
	_banner.add_child(_banner_title)
	_banner.add_child(_banner_sub)
	_banner.modulate.a = 0.0
	root.add_child(_banner)


## A big line across the top: a level gained, a quest done.
func banner(title: String, sub: String = "", color: Color = UIKit.GOLD) -> void:
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color)
	_banner_sub.text = sub
	_banner_sub.visible = sub != ""
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_interval(2.4)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.9)


func _on_quest_event(kind: String, id: String, detail: String) -> void:
	var title: String = FieldsData.quest(id).get("title", id)
	match kind:
		"accepted":
			feed("Quest accepted: " + title, Color("#ffd23a"))
		"progress":
			show_progress(detail)
		"complete":
			if not FieldsData.quest(id).get("objectives", []).is_empty():
				banner(title + " complete", "Return to " + str(FieldsData.npc(FieldsData.quest(id).get("ender", "")).get("name", "")), Color("#ffd23a"))
		"turned_in":
			feed("Quest completed: " + title, Color("#ffd23a"))
		"abandoned":
			feed("Quest abandoned: " + title, UIKit.MUTED)


## The yellow "Grey Wolves killed: 3/6" line in the middle of the screen.
func show_progress(text: String) -> void:
	_error.text = text
	_error.add_theme_color_override("font_color", Color("#ffd23a"))
	if _error_tween:
		_error_tween.kill()
	_error.modulate.a = 1.0
	_error_tween = create_tween()
	_error_tween.tween_interval(1.8)
	_error_tween.tween_property(_error, "modulate:a", 0.0, 0.6)
	_error_tween.tween_callback(func() -> void: _error.add_theme_color_override("font_color", Color("#ff6b5a")))


func _on_leveled(level: int) -> void:
	var fresh := ""
	for id in gp.combat.ability_ids():
		if int(GameData.abilities[id].get("level", 1)) == level:
			fresh = "New ability: " + str(GameData.abilities[id].name)
	banner("Level %d" % level, fresh if fresh != "" else "You feel stronger", Color("#ffd250"))
	feed("You reached level %d" % level, Color("#ffd250"))


# ---------------------------------------------------------------- talking to people

func _build_dialog() -> void:
	_dialog = UIKit.panel(24)
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_dialog.offset_left = 70
	_dialog.grow_vertical = Control.GROW_DIRECTION_BOTH
	_dialog.custom_minimum_size = Vector2(540, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_dialog.add_child(v)
	var head := HBoxContainer.new()
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlg_name = UIKit.label("", 26, UIKit.GOLD, UIKit.display(700))
	_dlg_title = UIKit.label("", 16, UIKit.MUTED, UIKit.body_italic())
	names.add_child(_dlg_name)
	names.add_child(_dlg_title)
	head.add_child(names)
	head.add_child(_close_button(close_dialog))
	v.add_child(head)
	v.add_child(UIKit.section_header("", 4))
	_dlg_body = VBoxContainer.new()
	_dlg_body.add_theme_constant_override("separation", 10)
	v.add_child(_dlg_body)
	_dlg_buttons = HBoxContainer.new()
	_dlg_buttons.alignment = BoxContainer.ALIGNMENT_END
	_dlg_buttons.add_theme_constant_override("separation", 12)
	v.add_child(_dlg_buttons)
	_dialog.visible = false
	root.add_child(_dialog)


func _close_button(cb: Callable) -> Button:
	var b := Button.new()
	b.text = "×"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(40, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(cb)
	return b


func _button(text: String, cb: Callable, main: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 46)
	if main:
		UIKit.style_call_to_action(b)
	b.pressed.connect(cb)
	return b


func is_dialog_open() -> bool:
	return _dialog.visible


func open_dialog(npc: Npc) -> void:
	_dlg_npc = npc
	_dlg_name.text = npc.def.get("name", npc.id)
	_dlg_title.text = npc.def.get("title", "")
	var opts := Hero.quest_options(npc.id)
	var useful := opts.filter(func(o) -> bool: return o.kind != "waiting")
	_dialog.visible = true
	if useful.size() == 1 and opts.size() == 1 and not npc.def.has("vendor"):
		_show_quest(useful[0].id, useful[0].kind)
	else:
		_show_menu()


func close_dialog() -> void:
	_dialog.visible = false
	_dlg_npc = null
	_shop_open = false


func _clear_dialog() -> void:
	_shop_open = false
	for c in _dlg_body.get_children():
		c.queue_free()
	for c in _dlg_buttons.get_children():
		c.queue_free()


func _show_menu() -> void:
	_clear_dialog()
	var npc := _dlg_npc
	_dlg_body.add_child(UIKit.para("\"%s\"" % npc.def.get("greeting", "Well met."), 19, UIKit.TEXT, UIKit.body_italic()))
	for o in Hero.quest_options(npc.id):
		var q := FieldsData.quest(o.id)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var mark: String = {"offer": "!", "turn_in": "?", "waiting": "?"}[o.kind]
		b.text = "  %s   %s%s" % [mark, q.get("title", o.id), "  (in progress)" if o.kind == "waiting" else ""]
		b.add_theme_color_override("font_color", Color("#ffd23a") if o.kind != "waiting" else UIKit.MUTED)
		b.custom_minimum_size = Vector2(0, 44)
		var id: String = o.id
		var kind: String = o.kind
		b.pressed.connect(func() -> void: _show_quest(id, kind))
		_dlg_body.add_child(b)
	if npc.def.has("vendor"):
		var shop := Button.new()
		shop.focus_mode = Control.FOCUS_NONE
		shop.alignment = HORIZONTAL_ALIGNMENT_LEFT
		shop.text = "  $   Browse goods"
		shop.add_theme_color_override("font_color", Color("#ffd76a"))
		shop.custom_minimum_size = Vector2(0, 44)
		shop.pressed.connect(_show_shop)
		_dlg_body.add_child(shop)
	_dlg_buttons.add_child(_button("Goodbye", close_dialog))


## A vendor's goods. While it's open, clicking things in your bags sells them.
func _show_shop() -> void:
	_clear_dialog()
	var v: Dictionary = _dlg_npc.def.get("vendor", {})
	_dlg_body.add_child(UIKit.label(v.get("title", "Goods"), 24, Color("#ffd76a"), UIKit.display(700)))
	var listings: Array = v.get("sells", []).duplicate()
	if Hero.uses_shared_weapons() and _dlg_npc.id == "bram":
		listings.append({"gear": {"slot": "weapon", "ilvl": 1, "rarity": 0, "name": "Worn Bow"}, "price": 16})
	for entry in listings:
		var it := Items.from_listing(Hero.cls, entry)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var lbl := UIKit.label(Items.name_of(it), 18, Items.color_of(it))
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.tooltip_text = Items.describe(it)
		lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(lbl)
		row.add_child(UIKit.label(Items.money(int(entry.get("price", 0))), 16, Color("#ffd76a")))
		var b := _button("Buy", func() -> void: Hero.buy(entry))
		b.custom_minimum_size = Vector2(90, 38)
		row.add_child(b)
		_dlg_body.add_child(row)
	_dlg_body.add_child(UIKit.para("Click things in your bags to sell them. Quest items can't be sold.", 15, UIKit.FAINT))
	_dlg_buttons.add_child(_button("Back", _show_menu))
	_shop_open = true
	if not _bags.visible:
		toggle_bags()
	else:
		_fill_bags()


func is_shop_open() -> bool:
	return _shop_open and _dialog.visible


func _show_quest(id: String, kind: String) -> void:
	_clear_dialog()
	_dlg_choice = -1
	var q := FieldsData.quest(id)
	var title := UIKit.label(q.get("title", id), 24, Color("#ffd23a"), UIKit.display(700))
	_dlg_body.add_child(title)
	if q.get("side", false) or q.get("elite", false):
		_dlg_body.add_child(UIKit.label(("Elite · " if q.get("elite", false) else "") + ("Side quest" if q.get("side", false) else ""), 15, Color("#ff9a5a"), UIKit.body_medium()))
	match kind:
		"offer":
			_dlg_body.add_child(UIKit.para(q.get("text", ""), 19, UIKit.TEXT))
			_dlg_body.add_child(UIKit.label("Your task", 18, UIKit.GOLD, UIKit.display(700)))
			_dlg_body.add_child(UIKit.para(q.get("summary", ""), 17, UIKit.MUTED))
			_add_rewards(q, false)
			_dlg_buttons.add_child(_button("Decline", close_dialog))
			_dlg_buttons.add_child(_button("Accept", _accept.bind(id), true))
		"waiting":
			_dlg_body.add_child(UIKit.para(q.get("summary", ""), 18, UIKit.TEXT))
			var objs: Array = q.get("objectives", [])
			var p := Hero.progress(id)
			for i in objs.size():
				_dlg_body.add_child(UIKit.label("%s: %d/%d" % [Hero.objective_label(objs[i]), int(p[i]), int(objs[i].count)], 17, UIKit.MUTED))
			_dlg_buttons.add_child(_button("Back", _show_menu))
		"turn_in":
			_dlg_body.add_child(UIKit.para(q.get("done", ""), 19, UIKit.TEXT))
			_add_rewards(q, true)
			_dlg_buttons.add_child(_button("Complete", _complete.bind(id), true))


func _accept(id: String) -> void:
	Hero.accept(id)
	_after_choice()


func _complete(id: String) -> void:
	var needs_pick: bool = not FieldsData.quest(id).get("rewards", {}).get("choice", []).is_empty()
	if needs_pick and _dlg_choice < 0:
		show_error("Pick a reward first")
		return
	if Hero.turn_in(id, _dlg_choice):
		_after_choice()


## After accepting or handing in: back to their list if they have more to say, else close.
func _after_choice() -> void:
	if _dlg_npc == null:
		return
	var opts := Hero.quest_options(_dlg_npc.id).filter(func(o) -> bool: return o.kind != "waiting")
	if opts.size() == 1:
		_show_quest(opts[0].id, opts[0].kind)
	elif opts.size() > 1:
		_show_menu()
	else:
		close_dialog()


func _add_rewards(q: Dictionary, pickable: bool) -> void:
	var r: Dictionary = q.get("rewards", {})
	if r.is_empty():
		return
	_dlg_body.add_child(UIKit.label("Rewards", 18, UIKit.GOLD, UIKit.display(700)))
	var line: Array[String] = []
	if r.has("xp"):
		line.append("%d experience" % roundi(float(r.xp) * float(Hero.stats().xp)))
	if r.has("copper"):
		line.append(Items.money(int(r.copper)))
	if not line.is_empty():
		_dlg_body.add_child(UIKit.label(" · ".join(line), 17, UIKit.TEXT))
	for spec in r.get("items", []):
		if spec is Array:
			_dlg_body.add_child(UIKit.label("%s x%d" % [FieldsData.item(spec[0]).get("name", spec[0]), int(spec[1])], 17, Color("#e8e8e8")))
		else:
			var g := Items.from_spec(Hero.cls, spec)
			var l := UIKit.label(Items.name_of(g), 17, Items.color_of(g))
			l.tooltip_text = Items.describe(g)
			l.mouse_filter = Control.MOUSE_FILTER_STOP
			_dlg_body.add_child(l)
	var choices: Array = r.get("choice", [])
	if choices.is_empty():
		return
	_dlg_body.add_child(UIKit.label("Choose one:" if pickable else "You'll choose one of:", 16, UIKit.MUTED))
	var group := ButtonGroup.new()
	for i in choices.size():
		var g := Items.from_spec(Hero.cls, choices[i])
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "  %s   %s" % [Items.name_of(g), _gear_bits(g)]
		b.add_theme_color_override("font_color", Items.color_of(g))
		b.add_theme_color_override("font_pressed_color", Items.color_of(g).lightened(0.3))
		b.tooltip_text = Items.describe(g)
		b.disabled = not pickable
		b.custom_minimum_size = Vector2(0, 40)
		var idx := i
		b.toggled.connect(func(on: bool) -> void:
			if on:
				_dlg_choice = idx)
		_dlg_body.add_child(b)


## "+12 health · 7 armor" for a piece of gear.
static func _gear_bits(g: Dictionary) -> String:
	var bits: Array[String] = []
	for line in Items.describe(g).split("\n").slice(2):
		if line.begins_with("+") or line.ends_with("armor"):
			bits.append(line)
	return " · ".join(bits)


# ---------------------------------------------------------------- quest log (L)

func _build_log() -> void:
	_log = UIKit.panel(22)
	_log.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_log.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_log.grow_vertical = Control.GROW_DIRECTION_BOTH
	_log.custom_minimum_size = Vector2(920, 600)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_log.add_child(v)
	var head := HBoxContainer.new()
	var t := UIKit.section_header("Quest Log", 24)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(_close_button(toggle_quest_log))
	v.add_child(head)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 20)
	_log_list = VBoxContainer.new()
	_log_list.custom_minimum_size = Vector2(300, 0)
	_log_list.add_theme_constant_override("separation", 6)
	cols.add_child(_log_list)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_log_detail = VBoxContainer.new()
	_log_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_detail.add_theme_constant_override("separation", 10)
	scroll.add_child(_log_detail)
	cols.add_child(scroll)
	v.add_child(cols)
	_log.visible = false
	root.add_child(_log)


func toggle_quest_log() -> void:
	_log.visible = not _log.visible
	if _log.visible:
		_fill_log()


func _fill_log() -> void:
	for c in _log_list.get_children():
		c.queue_free()
	for c in _log_detail.get_children():
		c.queue_free()
	var ids := Hero.active_quests()
	if ids.is_empty():
		_log_list.add_child(UIKit.para("No quests right now. Look for people with a gold ! over their heads.", 17, UIKit.MUTED))
		return
	if not ids.has(_log_pick):
		_log_pick = ids[0]
	var group := ButtonGroup.new()
	for id in ids:
		var q := FieldsData.quest(id)
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "[%d]  %s%s" % [int(q.get("level", 1)), q.get("title", id), "  (Complete)" if Hero.is_complete(id) else ""]
		b.add_theme_color_override("font_color", level_color(int(q.get("level", 1))))
		b.button_pressed = id == _log_pick
		b.custom_minimum_size = Vector2(0, 42)
		var qid: String = id
		b.pressed.connect(func() -> void:
			_log_pick = qid
			_fill_log())
		_log_list.add_child(b)
	var q := FieldsData.quest(_log_pick)
	_log_detail.add_child(UIKit.label(q.get("title", ""), 26, Color("#ffd23a"), UIKit.display(700)))
	_log_detail.add_child(UIKit.para(q.get("summary", ""), 18, UIKit.TEXT, UIKit.body_medium()))
	var objs: Array = q.get("objectives", [])
	var p := Hero.progress(_log_pick)
	for i in objs.size():
		var done := int(p[i]) >= int(objs[i].count)
		_log_detail.add_child(UIKit.label(("✓  " if done else "•  ") + "%s: %d/%d" % [Hero.objective_label(objs[i]), int(p[i]), int(objs[i].count)], 17, Color("#9fe28a") if done else UIKit.TEXT))
	if Hero.is_complete(_log_pick):
		_log_detail.add_child(UIKit.label("Return to " + str(FieldsData.npc(q.get("ender", "")).get("name", "")), 17, Color("#9fe28a"), UIKit.body_medium()))
	_log_detail.add_child(UIKit.label("Description", 19, UIKit.GOLD, UIKit.display(700)))
	_log_detail.add_child(UIKit.para(q.get("text", ""), 17, UIKit.MUTED))
	var r: Dictionary = q.get("rewards", {})
	var bits: Array[String] = []
	if r.has("xp"):
		bits.append("%d experience" % roundi(float(r.xp) * float(Hero.stats().xp)))
	if r.has("copper"):
		bits.append(Items.money(int(r.copper)))
	for spec in r.get("items", []):
		bits.append(("%s x%d" % [FieldsData.item(spec[0]).get("name", spec[0]), int(spec[1])]) if spec is Array else str(spec.get("name", "Gear")))
	if r.has("choice"):
		bits.append("a choice of gear")
	if not bits.is_empty():
		_log_detail.add_child(UIKit.label("Rewards", 19, UIKit.GOLD, UIKit.display(700)))
		_log_detail.add_child(UIKit.para(" · ".join(bits), 17, UIKit.TEXT))
	var ab := _button("Abandon", func() -> void: Hero.abandon(_log_pick))
	ab.size_flags_horizontal = Control.SIZE_SHRINK_END
	_log_detail.add_child(ab)


# ---------------------------------------------------------------- bags (B)

func _build_bags() -> void:
	_bags = UIKit.panel(22)
	_bags.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_bags.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bags.grow_vertical = Control.GROW_DIRECTION_BOTH
	_bags.offset_right = -60
	_bags.custom_minimum_size = Vector2(470, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_bags.add_child(v)
	var head := HBoxContainer.new()
	var t := UIKit.section_header("Gear and Bags", 22)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(_close_button(toggle_bags))
	v.add_child(head)
	_bag_equip = VBoxContainer.new()
	_bag_equip.add_theme_constant_override("separation", 4)
	v.add_child(_bag_equip)
	_bag_stats = UIKit.label("", 15, UIKit.MUTED)
	_bag_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_bag_stats)
	v.add_child(UIKit.section_header("", 4))
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 6
	_bag_grid.add_theme_constant_override("h_separation", 6)
	_bag_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(_bag_grid)
	_bag_money = UIKit.label("", 17, Color("#ffd76a"), UIKit.body_medium())
	_bag_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_bag_money)
	v.add_child(UIKit.para("Click gear to wear it, food to eat it. Right-click to throw something away.", 14, UIKit.FAINT))
	_bags.visible = false
	root.add_child(_bags)


func toggle_bags() -> void:
	_bags.visible = not _bags.visible
	if _bags.visible:
		_fill_bags()


func _fill_bags() -> void:
	for c in _bag_equip.get_children():
		c.queue_free()
	for c in _bag_grid.get_children():
		c.queue_free()
	for slot in Items.SLOTS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var k := UIKit.label(Items.SLOT_NAMES[slot], 16, UIKit.MUTED, UIKit.display(600))
		k.custom_minimum_size = Vector2(90, 0)
		row.add_child(k)
		var it = Hero.equip.get(slot)
		var l := UIKit.label(Items.name_of(it) if it is Dictionary else ("Plain clothes" if slot == "armor" else "—"), 17, Items.color_of(it) if it is Dictionary else UIKit.FAINT)
		if it is Dictionary:
			l.tooltip_text = Items.describe(it)
			l.mouse_filter = Control.MOUSE_FILTER_STOP
		row.add_child(l)
		_bag_equip.add_child(row)
	var s := Hero.stats()
	_bag_stats.text = "Health %d · Power %.1f · Armor %d · Critical strike %.1f%%" % [int(s.max_hp), float(s.power), int(s.armor), float(s.crit) * 100.0]
	for i in maxi(Hero.bag_slots, Hero.bag.size()):  # quest items can sit past the end of full bags
		var cell := Slot.new()
		cell.custom_minimum_size = Vector2(62, 62)
		cell.small = true
		cell.index = i
		if i < Hero.bag.size():
			var it: Dictionary = Hero.bag[i]
			cell.title = Items.short_of(it)
			cell.color = Items.swatch_of(it)
			cell.border = Items.color_of(it) if Items.is_gear(it) else Color(UIKit.GOLD_DIM, 0.7)
			cell.count = int(it.get("count", 1)) if not Items.is_gear(it) else 1
			cell.tooltip_text = Items.describe(it)
			cell.pressed.connect(_on_bag_click)
			if is_shop_open():
				var sp := Items.sell_price(it)
				cell.tooltip_text += "\n" + ("Sells for " + Items.money(sp) if sp > 0 else "Can't be sold")
			cell.right_pressed.connect(func(idx: int) -> void: Hero.destroy(idx))
		else:
			cell.empty = true
		_bag_grid.add_child(cell)
	_bag_money.text = Items.money(Hero.copper)


func _on_bag_click(idx: int) -> void:
	if is_shop_open():
		Hero.sell(idx)
	else:
		gp.combat.use_bag_item(idx)


# ---------------------------------------------------------------- death

func _build_death() -> void:
	_death = Control.new()
	_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.02, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.add_child(center)
	var p := UIKit.panel(30)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.custom_minimum_size = Vector2(420, 0)
	p.add_child(v)
	var t := UIKit.label("You have fallen", 32, Color("#ff8a7a"), UIKit.display(700))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_death_text = UIKit.label("", 17, UIKit.MUTED)
	_death_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_death_text)
	_death_button = _button("Return to %s" % FieldsData.data().get("spawn", {}).get("zone", "camp"), func() -> void: gp.combat.release(), true)
	v.add_child(_death_button)
	_death.visible = false
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_death)


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	var s := Hero.stats()
	var race: Dictionary = GameData.races.get(Hero.race, {})
	var cls: Dictionary = GameData.class_for(Hero.race, Hero.combat_style())
	var style := "Adventurer" if Hero.uses_shared_weapons() else str(cls.get("name", ""))
	_pf_level.text = "Level %d %s %s" % [Hero.level, race.get("name", ""), style]
	if Hero.uses_shared_weapons():
		_pf_res.color = Color(str(cls.get("color", "#b4a1ed")))
	_pf_hp.set_values(Hero.hp, float(s.max_hp), "%d / %d" % [ceili(Hero.hp), int(s.max_hp)])
	_pf_res.set_values(Hero.res, float(s.res_max), "%d / %d" % [roundi(Hero.res), int(s.res_max)])
	var need := Hero.xp_needed()
	_xp.set_values(float(Hero.xp), float(need), "Level %d · %d / %d experience" % [Hero.level, Hero.xp, need])
	var t := gp.combat.target
	if t and is_instance_valid(t):
		_tf_hp.set_values(t.hp, t.max_hp, "%d / %d" % [ceili(t.hp), int(t.max_hp)])
	_update_slots()
	var c := gp.combat.cast
	_cast.visible = not c.is_empty()
	if not c.is_empty():
		_cast_bar.set_values(float(c.t), float(c.total), str(GameData.abilities[c.id].name))
	_arrow_t += delta
	if _arrow_t > 1.0 / ARROWS_PER_SECOND:
		_arrow_t = 0.0
		_update_arrows()
	if _dialog.visible and _dlg_npc and gp.player.global_position.distance_to(_dlg_npc.global_position) > 7.0:
		close_dialog()
	if _death.visible:
		var left := FieldsData.tune("respawn_delay") - gp.combat.dead_t
		_death_button.disabled = not gp.combat.can_release()
		_death_text.text = "Your spirit lingers..." if left > 0.0 else "Watchman Brenn will see you patched up."


func _update_buffs() -> void:
	if _momentum:
		var n: int = gp.combat.passive_stacks()
		_momentum.visible = n > 0
		_momentum.text = str(n)
	for id in _timed:
		var left: float = gp.combat.buff_left(id)
		_timed[id].visible = left > 0.0
		_timed[id].text = str(ceili(left))


## Refresh immediately when the player equips a weapon with a different moveset.
func refresh_weapon_skills() -> void:
	_update_slots()


func _update_slots() -> void:
	_update_buffs()
	var ids := gp.combat.ability_ids()
	if Hero.uses_shared_weapons() and ids != _rendered_weapon_skills:
		_rendered_weapon_skills = ids.duplicate()
		_n_abil = clampi(ids.size(), 4, 8)
		for i in _slots.size():
			var element: Slot = _slots[i]
			element.visible = i <= _n_abil
			element.icon = ability_icon(ids[i]) if i < ids.size() else null
			element.locked = false
			element.empty = false
			element.count = 0
			element.cd_text = ""
			if i < ids.size():
				var new_ability: Dictionary = GameData.abilities.get(ids[i], {})
				element.title = new_ability.get("name", "")
				element.color = Color(str(new_ability.get("color", "#888888")))
				element.tooltip_text = "%s\n%s\n%s" % [new_ability.get("name", ""),
					_cost_text(new_ability), new_ability.get("text", "")]
		_xp.custom_minimum_size.x = (_n_abil + 1) * _slots[0].custom_minimum_size.x + _n_abil * 8
	var gcd_total := FieldsData.tune("gcd")
	for i in _slots.size():
		var s: Slot = _slots[i]
		if not s.visible:
			continue
		if i < _n_abil:
			if i >= ids.size():
				continue
			var A: Dictionary = GameData.abilities.get(ids[i], {})
			var locked := Hero.level < int(A.get("level", 1))
			var cd: float = gp.combat.cds.get(ids[i], 0.0)
			var frac := 0.0
			if cd > 0.0:
				frac = cd / maxf(0.01, float(A.get("cd", 1)))
			elif gp.combat.gcd > 0.0:
				frac = gp.combat.gcd / gcd_total
			s.cooldown = frac
			s.cd_text = str(ceili(cd)) if cd > 1.0 else ""
			s.locked = locked
			s.lock_text = "Lv %d" % int(A.get("level", 1))
			var usable := not locked and Hero.res >= gp.combat.cost_of(ids[i]) and Hero.alive
			if usable and A.get("target", "") in ["enemy", "at_target"]:
				var t := gp.combat.target
				if t and is_instance_valid(t):
					var d := t.global_position - gp.player.global_position
					d.y = 0
					usable = d.length() <= float(A.get("range", 5)) + t.radius()
			s.usable = usable
		else:
			var b := gp.combat.first_consumable()
			if b >= 0:
				var it: Dictionary = Hero.bag[b]
				s.title = Items.short_of(it)
				s.color = Items.swatch_of(it)
				s.count = Hero.count_item(it.id)
				s.usable = true
				s.empty = false
				s.tooltip_text = Items.describe(it)
			else:
				s.title = "Eat"
				s.count = 0
				s.usable = false
				s.empty = true
				s.tooltip_text = "Food and potions from your bags go here."
			s.cooldown = gp.combat.potion_cd / 60.0 if gp.combat.potion_cd > 0 else 0.0
		s.queue_redraw()


# ---------------------------------------------------------------- keys and clicks

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		# windows close first, then the target clears, and only then does the menu open
		if _dialog.visible or _log.visible or _bags.visible or world_map.visible or character.visible:
			close_dialog()
			_log.visible = false
			_bags.visible = false
			world_map.visible = false
			character.visible = false
			get_viewport().set_input_as_handled()
		elif gp.combat.target:
			gp.combat.clear_target()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				var k: int = event.keycode - KEY_1
				if k <= _n_abil:
					_on_slot(k)
			KEY_TAB:
				gp.combat.tab_target()
				get_viewport().set_input_as_handled()
			KEY_L:
				toggle_quest_log()
			KEY_B, KEY_I:
				toggle_bags()
			KEY_M:
				toggle_map()
			KEY_C:
				toggle_character()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
			_pressed = true
		elif _pressed:
			_pressed = false
			if event.position.distance_to(_press_pos) < 6.0:
				gp.combat.pick_at(event.position)


# ---------------------------------------------------------------- little controls

## A bar with a fill and centred text, like the health bar.
class Bar:
	extends Control
	var value := 1.0
	var max_value := 1.0
	var color := Color.GREEN
	var text := ""
	var font_size := 13

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(v: float, m: float, t: String) -> void:
		if is_equal_approx(v, value) and is_equal_approx(m, max_value) and t == text:
			return
		value = v
		max_value = m
		text = t
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0, 0, 0, 0.72))
		var f := clampf(value / maxf(0.001, max_value), 0.0, 1.0)
		if f > 0.0:
			var fill := Rect2(Vector2(1, 1), Vector2((size.x - 2) * f, size.y - 2))
			draw_rect(fill, color.darkened(0.15))
			draw_rect(Rect2(fill.position, Vector2(fill.size.x, fill.size.y * 0.45)), color.lightened(0.12))
		draw_rect(r, Color(UIKit.GOLD_DIM, 0.75), false, 1.0)
		if text != "":
			var font := UIKit.body_medium()
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			var y := (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
			draw_string_outline(font, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0, 0, 0, 0.8))
			draw_string(font, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)


## A square button on the ability bar or in the bags, with a cooldown sweep.
class Slot:
	extends Control
	signal pressed(index: int)
	signal right_pressed(index: int)
	var index := 0
	var key := ""
	var title := ""
	var color := Color("#555555")
	var border := Color(UIKit.GOLD_DIM, 0.9)
	var cooldown := 0.0
	var cd_text := ""
	var usable := true
	var locked := false
	var lock_text := ""
	var count := 0
	var empty := false
	var small := false
	## A painted icon fills the square instead of the colour and name.
	var icon: Texture2D
	var _hover := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_entered.connect(func() -> void:
			_hover = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hover = false
			queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT and not empty:
				pressed.emit(index)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT and not empty:
				right_pressed.emit(index)
				accept_event()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.03, 0.025, 0.02, 0.92))
		if not empty and icon:
			var inner := r.grow(-3)
			draw_texture_rect(icon, inner, false)
			_draw_state(inner)
		elif not empty:
			var inner := r.grow(-3)
			var base := color.darkened(0.55)
			draw_rect(inner, base)
			draw_rect(Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.5)), color.darkened(0.3))
			draw_circle(inner.get_center() + Vector2(0, -4 if not small else -2), inner.size.x * 0.18, color.lightened(0.1))
			var font := UIKit.display(700)
			var fs := 12 if small else 13
			var words := title.split(" ")
			var lines := [title] if words.size() < 2 else [words[0], " ".join(words.slice(1))]
			for ln in lines:  # shrink long names until they fit the square
				while fs > 9 and font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > inner.size.x - 4:
					fs -= 1
			var y := inner.end.y - 6 - (lines.size() - 1) * (fs + 1)
			for ln in lines:
				var w := font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string_outline(font, Vector2(inner.get_center().x - w / 2.0, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
				draw_string(font, Vector2(inner.get_center().x - w / 2.0, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
				y += fs + 1
			_draw_state(inner)
		if key != "":
			var kf := UIKit.display(800)
			draw_string_outline(kf, Vector2(6, 17), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
			draw_string(kf, Vector2(6, 17), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UIKit.GOLD_LIGHT)
		draw_rect(r, UIKit.GOLD if _hover else border, false, 2.0 if _hover else 1.5)

	## Dimming, the cooldown sweep, the level lock and the stack count, over the face.
	func _draw_state(inner: Rect2) -> void:
		if not usable or locked:
			draw_rect(inner, Color(0, 0, 0, 0.55))
		if cooldown > 0.0:
			var c := inner.get_center()
			var rad := inner.size.length() * 0.75
			var pts := PackedVector2Array([c])
			var steps := 32
			for k in steps + 1:
				var a := -PI / 2.0 + TAU * (1.0 - cooldown) + TAU * cooldown * k / steps
				pts.append(c + Vector2(cos(a), sin(a)) * rad)
			draw_set_transform(Vector2.ZERO)
			_draw_clipped_fan(pts, inner)
			if cd_text != "":
				var bf := UIKit.display(800)
				var w2 := bf.get_string_size(cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
				draw_string_outline(bf, Vector2(c.x - w2 / 2.0, c.y + 8), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color.BLACK)
				draw_string(bf, Vector2(c.x - w2 / 2.0, c.y + 8), cd_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UIKit.GOLD_LIGHT)
		if locked and lock_text != "":
			var lf := UIKit.display(700)
			var w3 := lf.get_string_size(lock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(lf, Vector2(inner.get_center().x - w3 / 2.0, inner.get_center().y), lock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UIKit.MUTED)
		if count > 1:
			var cf := UIKit.body_medium()
			var ct := str(count)
			var w4 := cf.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string_outline(cf, Vector2(inner.end.x - w4 - 3, inner.position.y + 15), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color.BLACK)
			draw_string(cf, Vector2(inner.end.x - w4 - 3, inner.position.y + 15), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

	## The dark cooldown wedge, kept inside the square.
	func _draw_clipped_fan(pts: PackedVector2Array, clip: Rect2) -> void:
		var out := PackedVector2Array()
		for p in pts:
			out.append(Vector2(clampf(p.x, clip.position.x, clip.end.x), clampf(p.y, clip.position.y, clip.end.y)))
		for k in range(1, out.size() - 1):
			draw_colored_polygon(PackedVector2Array([out[0], out[k], out[k + 1]]), Color(0, 0, 0, 0.6))


## A buff under the player frame: its icon (or colour) with a number on it (stacks, seconds).
class Buff:
	extends Control
	var icon: Texture2D
	var color := Color.WHITE
	var text := ""

	func _ready() -> void:
		custom_minimum_size = Vector2(38, 38)
		mouse_filter = Control.MOUSE_FILTER_PASS
		visible = false

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.03, 0.025, 0.02, 0.92))
		var inner := r.grow(-2)
		if icon:
			draw_texture_rect(icon, inner, false)
		else:
			draw_rect(inner, color.darkened(0.3))
		draw_rect(r, color, false, 1.5)
		if text != "":
			var f := UIKit.display(800)
			var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var at := Vector2(inner.end.x - w - 2, inner.end.y - 3)
			draw_string_outline(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color.BLACK)
			draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)


## A small gold arrow pointing where to go (relative to the camera).
class Arrow:
	extends Control
	var angle := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5
		# angle 0 = straight ahead (up on screen); positive = to the left
		var a := -angle
		var tip := c + Vector2(sin(a), -cos(a)) * r
		var left := c + Vector2(sin(a + 2.5), -cos(a + 2.5)) * r * 0.85
		var right := c + Vector2(sin(a - 2.5), -cos(a - 2.5)) * r * 0.85
		var back := c + Vector2(sin(a + PI), -cos(a + PI)) * r * 0.35
		draw_colored_polygon(PackedVector2Array([tip, left, back, right]), Color(0, 0, 0, 0.6))
		var s := 0.8
		draw_colored_polygon(PackedVector2Array([c + (tip - c) * s, c + (left - c) * s, c + (back - c) * s, c + (right - c) * s]), Color("#ffd23a"))
