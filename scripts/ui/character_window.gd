class_name CharacterWindow
extends Control
## The character window (C): your hero turning slowly in a small lit stage (drag to spin
## them), the weapon, armor and trinket you're wearing, and everything the gear, class, race
## and level add up to: health, rage/mana/energy, power, armor (and how much it saves you
## against a foe of your level), critical strike, health regeneration, your race's bonus,
## experience and money. Click or right-click a piece of gear to take it off; click gear in
## your bags (B) to wear it. It sits left of centre so the bags can be open beside it.

const VIEW := Vector2(270, 430)

var gp: Gameplay
var _name: Label
var _sub: Label
var _rows := {}            # slot -> {"cell": GameplayHud.Slot, "name": Label, "line": Label}
var _stats: GridContainer
var _trait: Label
var _vp: SubViewport
var _pivot: Node3D
var _cam: Camera3D
var _body: Node3D
var _spin := 0.0
var _drag := false
var _built_for := ""


func setup(gameplay: Gameplay) -> void:
	gp = gameplay
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var panel := UIKit.panel(22)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = 60
	panel.custom_minimum_size = Vector2(700, 0)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	# who you are
	var head := HBoxContainer.new()
	v.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	head.add_child(titles)
	_name = UIKit.label("", 30, UIKit.GOLD_LIGHT, UIKit.display(700))
	titles.add_child(_name)
	_sub = UIKit.label("", 16, UIKit.MUTED)
	titles.add_child(_sub)
	var close := Button.new()
	close.text = "×"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(40, 40)
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close.tooltip_text = "Close (C)"
	close.pressed.connect(toggle)
	head.add_child(close)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 20)
	v.add_child(body)
	body.add_child(_build_view())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UIKit.section_header("Equipped", 18))
	for slot in Items.SLOTS:
		right.add_child(_gear_row(slot))
	right.add_child(UIKit.section_header("Stats", 18))
	_stats = GridContainer.new()
	_stats.columns = 2
	_stats.add_theme_constant_override("h_separation", 16)
	_stats.add_theme_constant_override("v_separation", 3)
	right.add_child(_stats)
	_trait = UIKit.label("", 16, UIKit.GOLD)
	_trait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_trait)
	v.add_child(UIKit.para("Click gear in your bags (B) to wear it. Click a piece here to take it off. Drag your hero to turn them.", 14, UIKit.FAINT))
	Hero.changed.connect(_refresh_if_open)
	Hero.bag_changed.connect(_refresh_if_open)


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()


func _refresh_if_open() -> void:
	if visible:
		refresh()


# ---------------------------------------------------------------- the hero on a little stage

func _build_view() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIKit.box(Color(0.025, 0.02, 0.016, 0.96), Color(UIKit.GOLD_DIM, 0.75), 1, 3, 0, 0))
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = VIEW
	svc.mouse_filter = Control.MOUSE_FILTER_STOP
	svc.gui_input.connect(_on_view_input)
	frame.add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.92, 0.82)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-28, 32, 0)
	key.light_energy = 1.35
	key.light_color = Color(1.0, 0.95, 0.86)
	key.shadow_enabled = true
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 200, 0)
	rim.light_energy = 0.9
	rim.light_color = Color(1.0, 0.8, 0.45)
	_vp.add_child(rim)
	# a dark round plinth with a gold edge
	var plinth := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.62
	disc.bottom_radius = 0.66
	disc.height = 0.08
	disc.radial_segments = 48
	plinth.mesh = disc
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("#1c1611")
	pm.roughness = 0.6
	plinth.material_override = pm
	plinth.position.y = -0.04
	_vp.add_child(plinth)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.63
	tor.outer_radius = 0.67
	tor.rings = 48
	ring.mesh = tor
	var rm := StandardMaterial3D.new()
	rm.albedo_color = UIKit.GOLD
	rm.metallic = 0.8
	rm.roughness = 0.35
	rm.emission_enabled = true
	rm.emission = UIKit.GOLD_DIM
	ring.material_override = rm
	ring.scale = Vector3(1, 0.4, 1)
	_vp.add_child(ring)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_vp.add_child(_cam)
	return frame


## The hero's body (rebuilt only when it's someone else), playing an idle if it has one,
## weapon in hand, and the camera framing them head to toe.
func _build_body() -> void:
	var c := GameState.current()
	var who := "%s/%s/%s/%s" % [c.get("name", ""), c.get("race", ""), c.get("sex", ""), c.get("class", "")]
	if Hero.uses_shared_weapons():
		var weapon: Dictionary = Hero.equip.weapon if Hero.equip.weapon is Dictionary else {}
		who += "/" + str(weapon.get("name", ""))
	if who == _built_for and _body and is_instance_valid(_body):
		return
	_built_for = who
	if _body and is_instance_valid(_body):
		_body.queue_free()
	_body = GameState.build_body(c)
	_pivot.add_child(_body)
	var anim := _body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim:
		var pick := ""
		for clip in anim.get_animation_list():
			var n := String(clip).to_lower()
			if n.contains("idle") and (pick == "" or String(clip).length() < pick.length()):
				pick = clip
		if pick == "" and anim.get_animation_list().size() > 0:
			pick = anim.get_animation_list()[0]
		if pick != "":
			anim.get_animation(pick).loop_mode = Animation.LOOP_LINEAR
			anim.play(pick)
	Weapons.attach(_body, Hero.combat_style() if Hero.uses_shared_weapons() else str(c.get("class", "")), Hero.equip.get("weapon") if Hero.equip.get("weapon") is Dictionary else {})
	var h := maxf(_height(_body), 1.0)
	var dist := h * 0.62 / tan(deg_to_rad(_cam.fov * 0.5))
	_cam.position = Vector3(0, h * 0.55, dist)
	_cam.look_at(Vector3(0, h * 0.5, 0))
	_spin = 0.0


func _height(n: Node3D) -> float:
	var top := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var box: AABB = m.global_transform * m.get_aabb() if m.is_inside_tree() else m.get_aabb()
		top = maxf(top, box.end.y)
	return top


func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		_spin += e.relative.x * 0.012


func _process(delta: float) -> void:
	if not visible or _pivot == null:
		return
	if not _drag:
		_spin += delta * 0.25  # a slow turn so you see all of them
	_pivot.rotation.y = _spin


# ---------------------------------------------------------------- gear and stats

func _gear_row(slot: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var cell := GameplayHud.Slot.new()
	cell.custom_minimum_size = Vector2(64, 64)
	cell.small = true
	cell.pressed.connect(func(_i: int) -> void: _take_off(slot))
	cell.right_pressed.connect(func(_i: int) -> void: _take_off(slot))
	row.add_child(cell)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var n := UIKit.label("", 18, UIKit.TEXT)
	n.clip_text = true
	words.add_child(n)
	var line := UIKit.label("", 14, UIKit.MUTED)
	words.add_child(line)
	_rows[slot] = {"cell": cell, "name": n, "line": line}
	return row


func _take_off(slot: String) -> void:
	if not (Hero.equip.get(slot) is Dictionary):
		return
	if Hero.free_slots() <= 0:
		Hero.message.emit("Your bags are full", UIKit.ERROR)
		return
	Hero.unequip(slot)


func refresh() -> void:
	var c := GameState.current()
	var race: Dictionary = GameData.races.get(Hero.race, {})
	var klass: Dictionary = GameData.class_for(Hero.race, Hero.combat_style())
	_name.text = Hero.char_name
	_sub.text = "Level %d %s %s" % [Hero.level, race.get("name", ""), ("Adventurer" if Hero.uses_shared_weapons() else klass.get("name", Hero.cls.capitalize()))]
	if race.get("city", "") != "":
		_sub.text += "  ·  %s" % race.city
	_build_body()
	for slot in Items.SLOTS:
		var r: Dictionary = _rows[slot]
		var cell = r.cell
		var it = Hero.equip.get(slot)
		if it is Dictionary:
			cell.empty = false
			cell.title = Items.short_of(it)
			cell.color = Items.swatch_of(it)
			cell.border = Items.color_of(it)
			cell.tooltip_text = Items.describe(it) + "\nClick to take it off."
			r.name.text = Items.name_of(it)
			r.name.add_theme_color_override("font_color", Items.color_of(it))
			r.line.text = _gear_line(it)
		else:
			cell.empty = true
			cell.border = Color(UIKit.GOLD_DIM, 0.45)
			cell.tooltip_text = "%s: nothing" % Items.SLOT_NAMES[slot]
			r.name.text = "Plain clothes" if slot == "armor" else "Nothing"
			r.name.add_theme_color_override("font_color", UIKit.FAINT)
			r.line.text = Items.SLOT_NAMES[slot]
		cell.queue_redraw()
	_fill_stats()
	_trait.text = "%s: %s" % [race.get("trait", ""), race.get("text", "")] if race.has("trait") else ""


## The main numbers a piece of gear gives, on one line.
func _gear_line(it: Dictionary) -> String:
	var bits: Array[String] = []
	if it.has("dmg"):
		bits.append("+%s damage" % str(it.dmg))
	if it.has("armor"):
		bits.append("%d armor" % int(it.armor))
	if it.has("hp"):
		bits.append("+%d health" % int(it.hp))
	if it.has("crit"):
		bits.append("+%.1f%% crit" % (float(it.crit) * 100.0))
	if it.has("regen"):
		bits.append("+%d%% regen" % roundi(float(it.regen) * 100.0))
	var r: Dictionary = GameData.rarity[clampi(int(it.get("rar", 0)), 0, GameData.rarity.size() - 1)]
	return "%s · %s" % [r.get("name", ""), ", ".join(bits)] if not bits.is_empty() else str(r.get("name", ""))


## [label, value, tooltip] for every stat shown, in order.
func stat_lines() -> Array:
	var s := Hero.stats()
	var res := Hero.resource_name()
	var foe := Hero.level
	var cut := minf(0.6, float(s.armor) / (float(s.armor) + FieldsData.tune("armor_k") + 8.0 * foe))
	var out: Array = [
		["Health", "%d" % int(s.max_hp), "Your most health. From your class and level, your armor and anything with +health."],
		[res.capitalize(), "%d" % int(s.res_max), "What your abilities cost."],
		["Power", "%.1f" % float(s.power), "Every hit and spell scales with this. Your weapon adds to it."],
		["Armor", "%d  (−%d%%)" % [int(s.armor), roundi(cut * 100.0)], "Takes %d%% off the damage a level %d foe does to you." % [roundi(cut * 100.0), foe]],
		["Critical strike", "%.1f%%" % (float(s.crit) * 100.0), "The chance a hit or spell does double damage."],
		["Health regen", "%d%%" % roundi(float(s.regen) * 100.0), "How fast you heal over time, out of a fight and in one."],
	]
	if float(s.speed) != 1.0:
		out.append(["Move speed", "%+d%%" % roundi((float(s.speed) - 1.0) * 100.0), "From your race."])
	if float(s.xp) != 1.0:
		out.append(["Experience", "%+d%%" % roundi((float(s.xp) - 1.0) * 100.0), "From your race."])
	if float(s.taken) != 1.0:
		out.append(["Damage taken", "%+d%%" % roundi((float(s.taken) - 1.0) * 100.0), "From your race."])
	if float(s.ability) != 1.0:
		out.append(["Ability damage", "%+d%%" % roundi((float(s.ability) - 1.0) * 100.0), "From your race."])
	var cap := int(FieldsData.tune("level_cap"))
	out.append(["Level", "%d  (%s)" % [Hero.level, "max" if Hero.level >= cap else "%d / %d xp" % [Hero.xp, Hero.xp_needed()]], "Quests and kills give experience."])
	out.append(["Money", Items.money(Hero.copper), "Spend it with the shopkeepers."])
	return out


func _fill_stats() -> void:
	for ch in _stats.get_children():
		ch.queue_free()
	for line in stat_lines():
		var k := UIKit.label(line[0], 16, UIKit.MUTED)
		k.tooltip_text = line[2]
		k.mouse_filter = Control.MOUSE_FILTER_STOP
		_stats.add_child(k)
		var val := UIKit.label(line[1], 16, Color("#ffd76a") if line[0] == "Money" else UIKit.TEXT, UIKit.body_medium())
		val.tooltip_text = line[2]
		val.mouse_filter = Control.MOUSE_FILTER_STOP
		_stats.add_child(val)
