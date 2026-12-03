class_name CombatFx
extends RefCounted
## Short-lived effects for fights: floating numbers, bolts and arrows, rings on the ground,
## bursts of sparks and the level-up pillar. Each adds itself under a parent and frees itself.

static var _mats := {}


## A glowing unshaded material (colours above 1 bloom with the world's glow).
static func glow_mat(c: Color, strength: float = 2.2, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), strength, alpha]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(c.r * strength, c.g * strength, c.b * strength, alpha)
		if alpha < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]


## A number or word that rises and fades: damage, heals, "+57 XP", "Evade".
static func float_text(parent: Node, pos: Vector3, text: String, color: Color, size: int = 44, rise: float = 1.4) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.display(800)
	l.font_size = size
	# the same size on screen however far away, like the classic games' combat text
	l.fixed_size = true
	l.pixel_size = 0.00072
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.outline_render_priority = 9
	parent.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "global_position:y", pos.y + rise, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(l, "modulate:a", 0.0, 0.45).set_delay(0.6)
	t.chain().tween_callback(l.queue_free)


## A glowing ball that flies from a point to a moving target and calls on_hit when it lands.
## target: a Callable returning the point to fly at (re-read every frame).
static func projectile(parent: Node, from: Vector3, target: Callable, color: Color, speed: float, on_hit: Callable = Callable(), size: float = 0.25) -> void:
	var p := Bolt.new()
	p.target = target
	p.speed = speed
	p.on_hit = on_hit
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = glow_mat(color, 1.9)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	# a softer halo round the core, so it reads as the spell's colour rather than white
	var halo := MeshInstance3D.new()
	halo.mesh = sm
	halo.scale = Vector3.ONE * 1.9
	halo.material_override = glow_mat(color, 1.1, 0.35)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(halo)
	# a faint trail of the same colour
	var trail := CPUParticles3D.new()
	trail.amount = 16
	trail.lifetime = 0.25
	trail.local_coords = false
	trail.mesh = sm
	trail.scale_amount_min = 0.25
	trail.scale_amount_max = 0.5
	trail.direction = Vector3.ZERO
	trail.spread = 180.0
	trail.initial_velocity_min = 0.0
	trail.initial_velocity_max = 0.3
	trail.gravity = Vector3.ZERO
	trail.material_override = glow_mat(color, 2.0, 0.5)
	p.add_child(trail)
	parent.add_child(p)
	p.global_position = from


## A ring that spreads across the ground and fades (whirlwind, frost nova, a monster's sweep).
static func ring(parent: Node, pos: Vector3, radius: float, color: Color, dur: float = 0.6) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	mi.mesh = tm
	var m := glow_mat(color, 2.5, 0.9).duplicate() as StandardMaterial3D
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(radius * 0.3, 0.05, radius * 0.3)
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.15, 0)
	var t := mi.create_tween().set_parallel()
	t.tween_property(mi, "scale", Vector3(radius, 0.05, radius), dur).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	t.tween_property(m, "albedo_color:a", 0.0, dur).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(mi.queue_free)


## Sparks flying out from a point (hits, deaths, blinks).
static func burst(parent: Node, pos: Vector3, color: Color, amount: int = 14, speed: float = 4.0) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.6
	p.explosiveness = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	p.material_override = glow_mat(color, 2.4)
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)


## The golden column of light on a level-up.
static func pillar(parent: Node, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 1.2
	cm.height = 12.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 24
	mi.mesh = cm
	var m := glow_mat(Color("#ffd250"), 1.8, 0.55).duplicate() as StandardMaterial3D
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0, 6.0, 0)
	mi.scale = Vector3(0.2, 1, 0.2)
	var t := mi.create_tween()
	t.tween_property(mi, "scale", Vector3.ONE, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_interval(1.2)
	t.tween_property(m, "albedo_color:a", 0.0, 1.0)
	t.tween_callback(mi.queue_free)
	burst(parent, pos + Vector3(0, 1.2, 0), Color("#ffe9a8"), 40, 6.0)


class Bolt:
	extends Node3D
	var target: Callable
	var speed := 30.0
	var on_hit: Callable
	var _life := 3.0

	func _process(delta: float) -> void:
		_life -= delta
		var to: Vector3 = target.call() if target.is_valid() else global_position
		var d := to - global_position
		var step := speed * delta
		if d.length() <= step or _life <= 0.0:
			global_position = to
			if on_hit.is_valid():
				on_hit.call()
			set_process(false)
			var particles := find_children("*", "CPUParticles3D", false, false)
			for c in get_children():
				if c is MeshInstance3D:
					c.visible = false
			for p in particles:
				(p as CPUParticles3D).emitting = false
			get_tree().create_timer(0.3).timeout.connect(queue_free)
			return
		global_position += d / d.length() * step
