extends Control
const MAP := preload("res://scripts/playtest/realm_map_art.gd")
const ROAD := "res://scenes/valoria.tscn"
const PARTY := "res://scenes/playtest/road_party.tscn"
const CREATOR := "res://scenes/playtest/adventurer_creator.tscn"
const START := Vector3(0, 0, 56)

const DESTINATIONS := {
	"valoria": [Vector2(.45,.75), "Valoria", "THE VALORIAN REALMS", "South Road", "Start outside the capital gates. This is the shared opening for every character.", true],
	"landing": [Vector2(.25,.75), "Western Landing", "THE VALORIAN REALMS", "Road to Western Landing", "Follow the road to the walled settlement. The town we’ve been refining is the visual target for the next adventure.", false],
	"elarion": [Vector2(.42,.52), "Elarion", "THE ELDERWOODS", "The missing trail", "A future forest adventure: track the missing wardens and uncover a way through the woods.", false],
	"thalindor": [Vector2(.49,.24), "Thalindor", "THE DWARVEN HOLDFAST", "Beneath Frostshield Pass", "A future mountain adventure: a dwarven road, a sealed mine, and a reason to bring a torch.", false],
	"wastes": [Vector2(.86,.51), "Shattered Wastes", "THE CORRUPTED BORDER", "The last watch", "A future frontier adventure. Follow the watchfires to the edge of the corrupted realm.", false],
}
var _selected := "valoria"
var _buttons := {}
var _realm: Label
var _adventure: Label
var _summary: Label
var _availability: Label
var _solo: Button
var _party: Button


func _ready() -> void:
	theme = UIKit.make_theme()
	var bg := ColorRect.new()
	bg.color = Color("#111f2a")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_" + side, 52)
	add_child(margin)
	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 22)
	margin.add_child(main)
	var top := HBoxContainer.new()
	main.add_child(top)
	var title := UIKit.label("Adventure Atlas", 52, UIKit.GOLD_LIGHT, UIKit.display(720))
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	_button(top, "Character Select", func(): GameState.travel(CREATOR))
	main.add_child(UIKit.para("One world to explore, alone or with friends.", 24, Color("#a6b8bc")))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	main.add_child(columns)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UIKit.box(Color("#14252f"), Color("#c3a870"), 1, 3, 4, 4))
	columns.add_child(frame)
	var map := MAP.new()
	map.clip_contents = true
	frame.add_child(map)
	for id: String in DESTINATIONS:
		var d: Array = DESTINATIONS[id]
		var marker := _button(map, d[1], select_realm.bind(id))
		marker.toggle_mode = true
		marker.set_anchors_and_offsets_preset(PRESET_CENTER)
		var point: Vector2 = d[0]
		marker.anchor_left = point.x
		marker.anchor_right = point.x
		marker.anchor_top = point.y
		marker.anchor_bottom = point.y
		var w := 196 if id in ["wastes","landing"] else 150
		marker.offset_left = -w / 2.0
		marker.offset_right = w / 2.0
		marker.offset_top = -19
		marker.offset_bottom = 19
		_buttons[id] = marker
	var side := UIKit.panel(28)
	side.custom_minimum_size.x = 425
	columns.add_child(side)
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 16)
	side.add_child(detail)
	_realm = UIKit.label("", 17, UIKit.GOLD, UIKit.display(700))
	detail.add_child(_realm)
	_adventure = UIKit.para("", 36, UIKit.TEXT, UIKit.display(700))
	detail.add_child(_adventure)
	_summary = UIKit.para("", 25, UIKit.TEXT)
	detail.add_child(_summary)
	_availability = UIKit.para("", 21, UIKit.MUTED)
	_availability.size_flags_vertical = SIZE_EXPAND_FILL
	detail.add_child(_availability)
	_solo = _button(detail, "Play Solo", start_solo)
	_party = _button(detail, "Party Preview", start_party)
	select_realm("valoria")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--atlas-shot="):
			_capture(arg.split("=", true, 1)[1])


func select_realm(id: String) -> void:
	if not DESTINATIONS.has(id):
		return
	_selected = id
	var place: Array = DESTINATIONS[id]
	for key in _buttons:
		_buttons[key].set_pressed_no_signal(key == id)
	_realm.text = place[2]
	_adventure.text = place[3]
	_summary.text = place[4]
	_availability.text = ("AVAILABLE NOW\nSolo opening and a separate LAN party test." if place[5]
		else "PLANNED ADVENTURE\nThis route is marked on the atlas, but is not playable yet.")
	_solo.visible = place[5]
	_party.visible = place[5]


func start_solo() -> void:
	if _selected != "valoria":
		return
	var spawn: Dictionary = Hero.spawn_point() if Hero.loaded and Hero.saved_spot.has("pos") else {"pos": START, "yaw": 0.0}
	GameState.travel(ROAD, spawn)


func start_party() -> void:
	if _selected == "valoria":
		GameState.travel(PARTY)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 48
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_stylebox_override("normal", UIKit.box(Color("#182c39ed"), Color("#82744f"), 1, 4))
	b.add_theme_stylebox_override("hover", UIKit.box(Color("#31485a"), UIKit.GOLD, 1, 4))
	b.add_theme_stylebox_override("pressed", UIKit.box(Color("#625334"), UIKit.GOLD_LIGHT, 1, 4))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _capture(path: String) -> void:
	await get_tree().create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var saved := get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit(0 if saved == OK else 1)
