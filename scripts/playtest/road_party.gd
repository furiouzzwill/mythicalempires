extends Node
## Private LAN movement preview, not the persistent solo gameplay scene.
const WORLD := "res://scenes/valoria.tscn"
const ATLAS := "res://scenes/playtest/adventure_atlas.tscn"
const APPEARANCE := preload("res://scripts/playtest/valorian_appearance.gd")
const PORT := 24680
const LIMIT := 4
const SPAWN := Vector3(0, 0, 56)
const CAMP := Vector3(0, 0, 68)

var _world: Node3D
var _local: CharacterBody3D
var _profiles := {}
var _poses := {}
var _remotes := {}
var _host := false
var _active := false
var _waiting := false
var _clock := 0.0
var _complete := false
var _status: Label
var _lobby: Control
var _hud: Control
var _party_status: Label
var _address: LineEdit
var _host_button: Button
var _join_button: Button
var _deadline := 0.0


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connect_failed)
	multiplayer.server_disconnected.connect(_server_lost)
	_build_ui()


func _build_ui() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 8
	add_child(overlay)
	_lobby = Control.new()
	_lobby.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby.theme = UIKit.make_theme()
	overlay.add_child(_lobby)
	var bg := ColorRect.new()
	bg.color = Color("#111f2a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby.add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lobby.add_child(center)
	var panel := UIKit.panel(30)
	panel.custom_minimum_size.x = 630
	center.add_child(panel)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 15)
	panel.add_child(form)
	form.add_child(UIKit.label("South Road Party", 38, UIKit.GOLD_LIGHT, UIKit.display(700)))
	form.add_child(UIKit.para("LAN preview for up to four friends. Meet at the road marker together. Combat and campaign progress aren’t shared in this test.", 23, UIKit.TEXT))
	_host_button = _button(form, "Host Party", func(): host_party())
	form.add_child(UIKit.label("JOIN A HOST ON YOUR NETWORK", 16, UIKit.GOLD, UIKit.display(700)))
	_address = LineEdit.new()
	_address.placeholder_text = "Host's local IP address"
	_address.custom_minimum_size.y = 51
	_address.max_length = 96
	form.add_child(_address)
	_join_button = _button(form, "Join Party", func(): join_party(_address.text.strip_edges()))
	_status = UIKit.para("", 20, UIKit.MUTED)
	_status.custom_minimum_size.y = 33
	form.add_child(_status)
	_button(form, "Back to Atlas", _leave)
	_hud = MarginContainer.new()
	_hud.position = Vector2(33, 33)
	_hud.theme = UIKit.make_theme()
	overlay.add_child(_hud)
	var road_panel := UIKit.panel(17)
	_hud.add_child(road_panel)
	var road_info := VBoxContainer.new()
	road_panel.add_child(road_info)
	_party_status = UIKit.label("", 24, UIKit.TEXT)
	road_info.add_child(_party_status)
	_button(road_info, "Leave Party", _leave)
	_hud.hide()


func _button(parent: Control, label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = 46
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func host_party(port: int = PORT, bind_ip: String = "*") -> bool:
	if _active or _waiting:
		return false
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(bind_ip)
	if peer.create_server(port, LIMIT - 1) != OK:
		_status.text = "Couldn’t open a party on UDP port %d." % port
		return false
	multiplayer.multiplayer_peer = peer
	_host = true
	_enter_road()
	_profiles[1] = _clean_profile(GameState.current())
	_broadcast_roster()
	return true


func join_party(address: String, port: int = PORT) -> bool:
	if _active or _waiting:
		return false
	if address.is_empty():
		_status.text = "Enter the host’s local IP address."
		return false
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		_status.text = "Couldn’t connect to that address."
		return false
	_waiting = true
	_deadline = Time.get_ticks_msec() + 9000
	_join_button.disabled = true
	_host_button.disabled = true
	_status.text = "Connecting…"
	multiplayer.multiplayer_peer = peer
	return true


func _connected() -> void:
	_waiting = false
	_enter_road()
	_register.rpc_id(1, _clean_profile(GameState.current()))


func _connect_failed() -> void:
	_reset_peer()
	_status.text = "Couldn’t join. Check the host’s IP and that both games are on the same network."


func _server_lost() -> void:
	_reset_peer()
	_status.text = "The host ended the party or disconnected."


func _enter_road() -> void:
	_world = (load(WORLD) as PackedScene).instantiate()
	_world.set("party_preview", true)
	GameState.spawn = {"pos": SPAWN, "yaw": 0.0}
	add_child(_world)
	_local = _world.get("player")
	_make_marker()
	_active = true
	_lobby.hide()
	_hud.show()
	_refresh_hud()


func _make_marker() -> void:
	var label := Label3D.new()
	label.text = "ROAD MARKER"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font = UIKit.display(700)
	label.font_size = 42
	label.outline_size = 9
	label.modulate = UIKit.GOLD_LIGHT
	var terrain = _world.get("terrain")
	label.position = Vector3(CAMP.x, terrain.height(CAMP.x, CAMP.z) + 2.4, CAMP.z)
	_world.add_child(label)


static func _clean_profile(raw: Dictionary) -> Dictionary:
	var cut := str(raw.get("name", "Adventurer")).substr(0, 16)
	var check := RegEx.create_from_string("^[A-Za-z][A-Za-z'-]{0,14}[A-Za-z]$")
	var dyes := APPEARANCE.PALETTES
	var dye := str(raw.get("playtest_palette", "royal"))
	return {
		"name": cut if check.search(cut) != null else "Adventurer",
		"sex": "female" if raw.get("sex") == "female" else "male",
		"playtest_palette": dye if dyes.has(dye) else "royal",
		"playtest_look": APPEARANCE.clean(raw.get("playtest_look", {})),
	}


@rpc("any_peer", "call_remote", "reliable")
func _register(raw: Dictionary) -> void:
	if not _host or not _active:
		return
	var id := multiplayer.get_remote_sender_id()
	if id <= 1 or _profiles.has(id) or _profiles.size() >= LIMIT:
		return
	_profiles[id] = _clean_profile(raw)
	_broadcast_roster()


func _peer_left(id: int) -> void:
	if _host:
		_profiles.erase(id)
		_poses.erase(id)
		_broadcast_roster()


func _broadcast_roster() -> void:
	_refresh_models()
	_roster.rpc(_profiles, _complete)


@rpc("authority", "call_remote", "reliable")
func _roster(profiles: Dictionary, complete: bool) -> void:
	_profiles = profiles
	_complete = complete
	_refresh_models()


func _refresh_models() -> void:
	var local_id := multiplayer.get_unique_id()
	for id in _remotes.keys():
		if not _profiles.has(id):
			_remotes[id].queue_free()
			_remotes.erase(id)
			_poses.erase(id)
	for id in _profiles:
		if id == local_id or _remotes.has(id):
			continue
		var p: Dictionary = _profiles[id]
		var peer := Node3D.new()
		peer.visible = false
		var model := GameState.model_scene("valoria", p.sex, "warrior")
		if model:
			var body: Node3D = model.instantiate()
			APPEARANCE.apply(body, p.playtest_palette, p.sex, p.playtest_look)
			peer.add_child(body)
			var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if anim:
				peer.set_meta("anim", anim)
		var nameplate := Label3D.new()
		nameplate.text = p.name
		nameplate.position.y = 2.06
		nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nameplate.font_size = 28
		nameplate.outline_size = 8
		nameplate.modulate = Color("#b6deee")
		peer.add_child(nameplate)
		_world.add_child(peer)
		_remotes[id] = peer
	_refresh_hud()


func _physics_process(delta: float) -> void:
	if _waiting and Time.get_ticks_msec() > _deadline:
		_connect_failed()
	if not _active:
		return
	_clock += delta
	if _clock >= 0.1:
		_clock = 0.0
		var heading: float = _local.get("model").rotation.y
		var pos := _local.global_position
		if _host:
			_poses[1] = [pos, heading]
			_check_rendezvous()
			_party_positions.rpc(_poses)
		else:
			_report_position.rpc_id(1, pos, heading)
	for id in _remotes:
		if not _poses.has(id):
			continue
		var remote: Node3D = _remotes[id]
		var next: Vector3 = _poses[id][0]
		var moved := Vector2(next.x - remote.position.x, next.z - remote.position.z).length() > 0.14
		remote.position = remote.position.lerp(next, minf(delta * 14.0, 1.0)) if remote.visible else next
		remote.rotation.y = lerp_angle(remote.rotation.y, float(_poses[id][1]), minf(delta * 15.0, 1.0))
		remote.visible = true
		if remote.has_meta("anim"):
			var anim: AnimationPlayer = remote.get_meta("anim")
			var clip := "Walking" if moved else "Idle_02"
			if anim.has_animation(clip) and anim.current_animation != clip:
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				anim.play(clip, 0.14)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _report_position(pos: Vector3, yaw: float) -> void:
	if not _host or not _active:
		return
	var id := multiplayer.get_remote_sender_id()
	if not _profiles.has(id) or not pos.is_finite() or not is_finite(yaw):
		return
	# Co-located movement preview. Future combat uses host-owned simulation,
	# not these client-reported cosmetic transforms.
	if absf(pos.x) > 180 or pos.z < -180 or pos.z > 220 or absf(pos.y) > 60:
		return
	_poses[id] = [pos, wrapf(yaw, -PI, PI)]


@rpc("authority", "call_remote", "unreliable_ordered")
func _party_positions(poses: Dictionary) -> void:
	_poses = poses


func _check_rendezvous() -> void:
	if _complete or _profiles.size() < 2:
		return
	for id in _profiles:
		if not _poses.has(id):
			return
		var p: Vector3 = _poses[id][0]
		if Vector2(p.x, p.z).distance_to(Vector2(CAMP.x, CAMP.z)) > 3.5:
			return
	_complete = true
	_broadcast_roster()


func _refresh_hud() -> void:
	if _party_status == null:
		return
	var line := "Party gathered at the road marker." if _complete else "Gather at the road marker."
	_party_status.text = "%s  ·  %d/%d\n%s" % ["Hosting" if _host else "Joined", _profiles.size(), LIMIT, line]


func _reset_peer() -> void:
	_active = false
	_waiting = false
	_host = false
	_complete = false
	_profiles.clear()
	_poses.clear()
	_remotes.clear()
	var peer := multiplayer.multiplayer_peer
	if peer != null:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		peer.close()
	if is_instance_valid(_world):
		_world.queue_free()
	_world = null
	_local = null
	_lobby.show()
	_hud.hide()
	_join_button.disabled = false
	_host_button.disabled = false


func _leave() -> void:
	_reset_peer()
	GameState.travel(ATLAS)
