class_name CharacterPreview
extends PanelContainer
## The big character picture in the character creator.
##
## Shows the best thing we have for a race and sex, in this order:
##   1. the real 3D model:  assets/characters/<side>/<race>/<race>_<sex>_v01.glb (newest version wins)
##   2. the concept art:    assets/ui/portraits/<race>_<sex>_front.png (+ _back.png), made by
##                          tools/make_portraits.py from the art in assets/concept/
##   3. a stand-in 3D body built by PlaceholderHumanoid
## 3D models turn slowly and can be dragged; concept art flips between front and back.

const PORTRAIT_PATH := "res://assets/ui/portraits/%s_%s_%s.png"

var _viewport: SubViewport
var _view_box: SubViewportContainer
var _turntable: Node3D
var _picture: TextureRect
var _backdrop: TextureRect
var _backdrop_grad := Gradient.new()
var _tag: PanelContainer
var _tag_label: Label
var _source_label: Label
var _turn_button: Button
var _rim: OmniLight3D
var _cam: Camera3D
var _ring_mat := StandardMaterial3D.new()
var _front: Texture2D
var _back: Texture2D
var _showing_back := false
var _dragging := false
var _hold_spin := 0.0
var _t := 0.0
var _model_height := 2.2
var _inspect_face := false
var _manual_turn := false
var _showcase_crop := "full"
var _stage_base: MeshInstance3D
var _stage_ring: MeshInstance3D


func _ready() -> void:
	clip_contents = true
	add_theme_stylebox_override("panel", UIKit.box(Color(0.02, 0.016, 0.012, 0.96), UIKit.GOLD_DIM, 1, 4, 0, 0))

	# soft glow behind the character, in the side's colour
	var tex := GradientTexture2D.new()
	tex.gradient = _backdrop_grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.72)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 256
	tex.height = 256
	_backdrop = TextureRect.new()
	_backdrop.texture = tex
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_backdrop)

	_build_3d()

	var pic_margin := MarginContainer.new()
	pic_margin.add_theme_constant_override("margin_top", 40)
	pic_margin.add_theme_constant_override("margin_bottom", 34)
	pic_margin.add_theme_constant_override("margin_left", 12)
	pic_margin.add_theme_constant_override("margin_right", 12)
	pic_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic_margin.add_child(_picture)
	add_child(pic_margin)

	var overlay := Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	_tag = PanelContainer.new()
	_tag_label = UIKit.label("", 13, UIKit.TEXT, UIKit.display(700))
	_tag.add_child(_tag_label)
	_tag.position = Vector2(12, 12)
	overlay.add_child(_tag)

	_source_label = UIKit.label("", 14, UIKit.FAINT, UIKit.body_italic())
	_source_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_source_label.offset_left = 14
	_source_label.offset_top = -30
	_source_label.offset_bottom = -10
	overlay.add_child(_source_label)

	_turn_button = Button.new()
	_turn_button.text = "Turn"
	_turn_button.tooltip_text = "See the other side"
	_turn_button.add_theme_font_size_override("font_size", 14)
	_turn_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_turn_button.offset_left = -84
	_turn_button.offset_top = -44
	_turn_button.offset_right = -10
	_turn_button.offset_bottom = -10
	_turn_button.pressed.connect(_turn)
	overlay.add_child(_turn_button)


func _build_3d() -> void:
	_view_box = SubViewportContainer.new()
	_view_box.stretch = true
	_view_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_view_box.gui_input.connect(_on_view_input)
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_view_box.add_child(_viewport)
	add_child(_view_box)

	var world := Node3D.new()
	_viewport.add_child(world)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.56, 0.5)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	_cam = Camera3D.new()
	_cam.fov = 30.0
	world.add_child(_cam)
	_frame(2.2)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, 32, 0)
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.0
	key.shadow_enabled = true
	world.add_child(key)

	_rim = OmniLight3D.new()
	_rim.position = Vector3(-1.5, 2.4, -1.7)
	_rim.omni_range = 6.0
	_rim.light_energy = 2.2
	world.add_child(_rim)

	var fill := OmniLight3D.new()
	fill.position = Vector3(1.9, 1.3, 2.6)
	fill.omni_range = 8.0
	fill.light_energy = 0.55
	fill.light_color = Color(0.75, 0.82, 1.0)
	world.add_child(fill)

	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.1, 0.085, 0.07)
	stone.roughness = 0.9
	var plinth_mesh := CylinderMesh.new()
	plinth_mesh.top_radius = 0.95
	plinth_mesh.bottom_radius = 1.0
	plinth_mesh.height = 0.12
	plinth_mesh.radial_segments = 48
	var plinth := MeshInstance3D.new()
	plinth.mesh = plinth_mesh
	plinth.material_override = stone
	plinth.position.y = -0.06
	world.add_child(plinth)
	_stage_base = plinth

	_ring_mat.emission_enabled = true
	_ring_mat.emission_energy_multiplier = 0.9
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.935
	ring_mesh.outer_radius = 0.955
	ring_mesh.rings = 64
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	ring.material_override = _ring_mat
	ring.position.y = 0.005
	world.add_child(ring)
	_stage_ring = ring

	_turntable = Node3D.new()
	world.add_child(_turntable)


## Show a race (a GameData.races entry), sex ("male"/"female") and class id.
func show_character(race: Dictionary, sex: String, cls_id: String, side_name: String, side_color: Color) -> void:
	_tag_label.text = side_name.to_upper()
	_tag.add_theme_stylebox_override("panel", UIKit.box(Color(side_color, 0.22), side_color, 1, 10, 10, 3))
	_rim.light_color = side_color
	_ring_mat.albedo_color = side_color
	_ring_mat.emission = side_color
	_backdrop_grad.set_color(0, Color(side_color.darkened(0.55), 1.0))
	_backdrop_grad.set_color(1, Color(0.02, 0.016, 0.012))

	var slug: String = race.get("slug", "")
	var model := GameState.model_scene(race.get("id", ""), sex, cls_id)
	if model != null:
		_show_3d(model.instantiate())
		_source_label.text = "3D model"
		return
	var front_path := PORTRAIT_PATH % [slug, sex, "front"]
	if ResourceLoader.exists(front_path):
		_front = load(front_path)
		var back_path := PORTRAIT_PATH % [slug, sex, "back"]
		_back = load(back_path) if ResourceLoader.exists(back_path) else null
		_showing_back = false
		_picture.texture = _front
		_picture.visible = true
		_view_box.visible = false
		_turn_button.disabled = _back == null
		_source_label.text = "Concept art"
		return
	_show_3d(PlaceholderHumanoid.build(race, cls_id))
	_source_label.text = "Stand-in model · real model coming"


func _show_3d(node: Node3D) -> void:
	for c in _turntable.get_children():
		_turntable.remove_child(c)
		c.queue_free()
	_turntable.rotation.y = 0.0
	_turntable.add_child(node)
	_model_height = _height_of(node)
	_frame(_model_height)
	_turntable.rotation.y = 0.4
	_picture.visible = false
	_view_box.visible = true
	_turn_button.disabled = false
	_play_idle(node)


## Standing clips, best first. Meshy's library calls its calm standing loops things like
## "Idle", "Alert" or "Breathing Idle".
const IDLE_WORDS := ["idle", "alert", "breath", "stand"]


## Rigged models from Meshy come with clips like Walking, Running and an idle: loop the
## standing one (or the first clip if there isn't one) so the character stands naturally.
func _play_idle(node: Node) -> void:
	var anim := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null:
		return
	var names := anim.get_animation_list()
	if names.is_empty():
		return
	var pick: String = names[0]
	var found := false
	for word in IDLE_WORDS:
		for n in names:
			if word in String(n).to_lower():
				pick = n
				found = true
				break
		if found:
			break
	anim.get_animation(pick).loop_mode = Animation.LOOP_LINEAR
	anim.play(pick)


## Height of everything visible under a node, from its meshes' bounds.
func _height_of(node: Node3D) -> float:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	if node is MeshInstance3D:
		box = node.global_transform * node.get_aabb() if first else box.merge(node.global_transform * node.get_aabb())
		first = false
	return clampf(box.end.y, 0.8, 6.0) if not first else 2.2


## Modes exposed to the shared-start creator; the original creator keeps its own look.
func set_showcase_style() -> void:
	_manual_turn = true
	_tag.hide()
	_source_label.hide()
	_turn_button.hide()
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_backdrop.hide()
	_stage_base.scale = Vector3(0.74, 1.0, 0.74)
	_stage_ring.scale = Vector3(0.74, 1.0, 0.74)
	_ring_mat.albedo_color = Color("#3d5867")
	_ring_mat.emission = Color("#647e8d")
	_ring_mat.emission_energy_multiplier = 0.16


func preview_model() -> Node3D:
	return _turntable.get_child(0) as Node3D if _turntable.get_child_count() else null


func set_face_view(enabled: bool) -> void:
	_inspect_face = enabled
	_turntable.rotation.y = 0.04 if enabled else 0.40
	_frame(_model_height)


func set_showcase_crop(crop: String) -> void:
	_showcase_crop = crop
	_stage_ring.visible = crop == "full"
	_stage_base.visible = crop == "full"
	_frame(_model_height)


func set_showcase_angle(yaw: float) -> void:
	_turntable.rotation.y = yaw


func showcase_angle() -> float:
	return _turntable.rotation.y


func turn_model() -> void:
	_turn()


## Point the camera so a character this tall fills the picture with a little room around it.
func _frame(height: float) -> void:
	var fit := height * 1.45
	var dist := (fit * 0.5) / tan(deg_to_rad(_cam.fov * 0.5))
	var focus := 0.47
	var incline := 0.08
	if _inspect_face:
		focus = 0.89
		dist *= 0.19 if _showcase_crop == "detail" else 0.26
		incline = 0.016
	elif _showcase_crop == "hero":
		focus = 0.68
		dist *= 0.60
		incline = 0.026
	elif _manual_turn:
		focus = 0.49
		dist *= 0.86
		incline = 0.07
	var target := Vector3(0, height * focus, 0)
	_cam.look_at_from_position(target + Vector3(0, height * incline, dist), target)


func _turn() -> void:
	if _picture.visible:
		if _back == null:
			return
		_showing_back = not _showing_back
		_picture.texture = _back if _showing_back else _front
	else:
		_hold_spin = 2.0
		create_tween().tween_property(_turntable, "rotation:y", _turntable.rotation.y + PI, 0.6) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventScreenTouch:
		_dragging = event.pressed
	elif (event is InputEventMouseMotion or event is InputEventScreenDrag) and _dragging:
		_turntable.rotation.y += event.relative.x * 0.012
		_hold_spin = 3.0


func _process(delta: float) -> void:
	_t += delta
	if not _view_box.visible:
		return
	if _hold_spin > 0.0:
		_hold_spin -= delta
	elif not _dragging and not _manual_turn:
		_turntable.rotation.y += delta * 0.3
	# a gentle breathing idle for the stand-in body
	var body := _turntable.find_child("Body", true, false) as Node3D
	if body:
		body.position.y = sin(_t * 1.8) * 0.012
		var arm_l := body.get_node_or_null("ArmL") as Node3D
		var arm_r := body.get_node_or_null("ArmR") as Node3D
		if arm_l:
			arm_l.rotation.z = -0.05 - sin(_t * 1.8) * 0.02
		if arm_r:
			arm_r.rotation.z = 0.05 + sin(_t * 1.8) * 0.02
