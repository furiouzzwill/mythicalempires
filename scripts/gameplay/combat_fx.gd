class_name CombatFx
extends RefCounted
## Little visual effects for fights: numbers that float up, bolts and arrows, rings on the
## ground, the golden pillar on a level-up, and a sword swish. All built from plain meshes
## so they work before any art arrives.

const DAMAGE := Color("#ffffff")
const CRIT := Color("#ffd24a")
const HURT := Color("#ff5a4a")
const HEAL := Color("#7dff9a")
const XP := Color("#c9a2ff")
const MISS := Color("#b8b0a0")


## A number or word that floats up from a spot and fades.
static func float_text(parent: Node, pos: Vector3, text: String, color: Color, big: bool = false) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.display(700)
	l.font_size = 64 if big else 46
	l.pixel_size = 0.0042 if big else 0.0035
	l.modulate = color
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.render_priority = 10
	parent.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
	var t := l.create_tween()
	t.set_parallel(true)
	t.tween_property(l, "global_position:y", l.global_position.y + (1.6 if big else 1.2), 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if big:
		l.scale = Vector3.ONE * 1.6
		t.tween_property(l, "scale", Vector3.ONE, 0.25)
	t.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.6)
	t.chain().tween_callback(l.queue_free)


static func glow_mat(color: Color, energy: float = 2.5, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## A glowing bolt (or an arrow when kind is "arrow") that flies to a moving target and calls
## on_hit when it arrives. to_pos is a Callable returning the target's current position.
static func projectile(parent: Node, from: Vector3, to_pos: Callable, color: Color, speed: float, on_hit: Callable, kind: String = "bolt", size: float = 0.18) -> void:
	var p := Projectile.new()
	p.to_pos = to_pos
	p.speed = speed
	p.on_hit = on_hit
	if kind == "arrow":
		var shaft := MeshInstance3D.new()
		var m := CylinderMesh.new()
		m.top_radius = 0.025
		m.bottom_radius = 0.025
		m.height = 0.9
		shaft.mesh = m
		shaft.rotation.x = PI / 2.0
		shaft.material_override = glow_mat(color, 0.6)
		p.add_child(shaft)
	else:
		var ball := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = size
		s.height = size * 2.0
		ball.mesh = s
		ball.material_override = glow_mat(color, 3.0)
		p.add_child(ball)
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.4
		light.omni_range = 3.5
		p.add_child(light)
	parent.add_child(p)
	p.global_position = from


## A flat ring on the ground that grows and fades (whirlwind, frost nova, landing a volley).
static func ring(parent: Node, center: Vector3, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 6
	mi.mesh = tm
	mi.material_override = glow_mat(color, 2.0, 0.85)
	parent.add_child(mi)
	mi.global_position = center + Vector3(0, 0.15, 0)
	mi.scale = Vector3(radius * 0.3, 0.3, radius * 0.3)
	var t := mi.create_tween()
	t.set_parallel(true)
	t.tween_property(mi, "scale", Vector3(radius, 0.5, radius), 0.35).set_ease(Tween.EASE_OUT)
	t.tween_property(mi.material_override, "albedo_color:a", 0.0, 0.45).set_delay(0.1)
	t.chain().tween_callback(mi.queue_free)


## The tall golden light on a level-up.
static func pillar(parent: Node, at: Vector3, color: Color = Color("#ffd250")) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 1.1
	cm.height = 9.0
	mi.mesh = cm
	mi.material_override = glow_mat(color, 3.0, 0.55)
	parent.add_child(mi)
	mi.global_position = at + Vector3(0, 4.5, 0)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 4.0
	light.omni_range = 9.0
	light.position.y = -3.0
	mi.add_child(light)
	var t := mi.create_tween()
	t.set_parallel(true)
	t.tween_property(mi, "scale", Vector3(0.2, 1.3, 0.2), 1.6).set_ease(Tween.EASE_IN)
	t.tween_property(mi.material_override, "albedo_color:a", 0.0, 1.6)
	t.tween_property(light, "light_energy", 0.0, 1.6)
	t.chain().tween_callback(mi.queue_free)


## A quick bright arc in front of a fighter: the swing of a sword or a claw.
static func swish(parent: Node, at: Vector3, yaw: float, color: Color = Color("#fff2d0"), radius: float = 1.4) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.88
	tm.outer_radius = radius
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	mi.material_override = glow_mat(color, 1.6, 0.7)
	parent.add_child(mi)
	mi.global_position = at
	mi.rotation = Vector3(0.35, yaw, 0)
	mi.scale = Vector3(1, 0.2, 1)
	var t := mi.create_tween()
	t.set_parallel(true)
	t.tween_property(mi, "rotation:y", yaw + 1.4, 0.22)
	t.tween_property(mi.material_override, "albedo_color:a", 0.0, 0.25)
	t.chain().tween_callback(mi.queue_free)


## A spray of small sparks (a hit landing, a sheep vanishing, a shard taken).
static func burst(parent: Node, at: Vector3, color: Color, count: int = 10, spread: float = 1.2) -> void:
	for i in count:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.06
		s.height = 0.12
		s.radial_segments = 6
		s.rings = 3
		mi.mesh = s
		mi.material_override = glow_mat(color, 2.0)
		parent.add_child(mi)
		mi.global_position = at
		var dir := Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1)).normalized() * spread * randf_range(0.5, 1.0)
		var t := mi.create_tween()
		t.set_parallel(true)
		t.tween_property(mi, "global_position", at + dir, 0.5).set_ease(Tween.EASE_OUT)
		t.tween_property(mi, "scale", Vector3.ONE * 0.1, 0.5)
		t.chain().tween_callback(mi.queue_free)


class Projectile:
	extends Node3D
	var to_pos: Callable
	var speed := 30.0
	var on_hit: Callable
	var _life := 4.0

	func _process(delta: float) -> void:
		_life -= delta
		var target: Vector3 = to_pos.call() if to_pos.is_valid() else global_position
		var d := target - global_position
		var step := speed * delta
		if d.length() <= step or _life <= 0.0:
			if on_hit.is_valid():
				on_hit.call()
			queue_free()
			return
		global_position += d.normalized() * step
		if d.length() > 0.01:
			look_at(target, Vector3.UP)
