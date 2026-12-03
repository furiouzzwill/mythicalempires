class_name Monster
extends Node3D
## One monster: strolls around its home, notices heroes who come close (unless it's a passive
## kind), chases and bites, gives up past its leash, dies and comes back later.
##
## Same rules and numbers as the browser build. Heroes it fights are HeroCombat nodes (anything
## with is_alive(), level(), position_on_ground() and take_hit(monster, damage, kind)).

signal died(monster: Monster)

enum State { IDLE, WANDER, CHASE, RETURN, DEAD }

var type := ""
var data: Dictionary = {}
var level := 1
var home := Vector3.ZERO
var max_hp := 1.0
var hp := 1.0
var state := State.IDLE
var body: MonsterBody
## Who it's fighting, and how much each hero has hurt it (they all get the kill).
var target: Node = null
var threat := {}
var field: MonsterField

var _rng: RandomNumberGenerator
var _terrain
var _atk_t := 1.0
var _resp_t := 0.0
var _wander_t := 0.0
var _wander_to := Vector3.ZERO
var _stun_t := 0.0
var _root_t := 0.0
var _slow_t := 0.0
var _slow := 0.0
var _swings := 0
var _sweep_t := 10.0
var _dead_for := 0.0
var _moving := false
## Bleeds on it: [{"from": hero, "per": damage a tick, "every": s, "t": s to next, "left": s}].
var bleeds: Array = []
var _plate: Label3D
var _bar: Sprite3D
var _bar_img: Image
var _bar_tex: ImageTexture
var _shown_hp := -1.0
var _ring: MeshInstance3D
var _targeted := false


func setup(f: MonsterField, kind: String, lv: int, at: Vector3, terrain, rng: RandomNumberGenerator) -> void:
	field = f
	type = kind
	data = GameData.monsters[kind]
	level = lv
	home = at
	_terrain = terrain
	_rng = rng
	max_hp = round((GameData.tune("mob_hp_base") + GameData.tune("mob_hp_per_level") * lv) * float(data.hp))
	hp = max_hp
	_wander_t = rng.randf() * 5.0
	body = MonsterBody.build(kind)
	add_child(body)
	position = at
	body.rotation.y = rng.randf() * TAU
	_build_plate()
	_build_ring()


func display_name() -> String:
	return str(data.get("name", type))


func size() -> float:
	return float(data.get("size", 1.0))


func is_dead() -> bool:
	return state == State.DEAD


func is_elite() -> bool:
	return bool(data.get("elite", false))


## Passive monsters (aggro 0) only fight back.
func is_passive() -> bool:
	return float(data.get("aggro", 0)) <= 0.0


## Where to aim spells and arrows.
func chest() -> Vector3:
	return global_position + Vector3(0, body.height * 0.55, 0)


func head() -> Vector3:
	return global_position + Vector3(0, body.height + 0.35, 0)


func damage_per_swing() -> float:
	return (GameData.tune("mob_dmg_base") + GameData.tune("mob_dmg_per_level") * level) * float(data.dmg)


func set_targeted(on: bool) -> void:
	_targeted = on
	_ring.visible = on and not is_dead()
	_refresh_bar(true)


## A hit from a hero. ctl: {"stun": s, "root": s, "slow": share, "slow_for": s}.
func hurt(amount: float, from: Node, ctl: Dictionary = {}) -> void:
	if is_dead() or state == State.RETURN:
		return
	hp -= amount
	_engage(from, amount)
	if ctl.has("stun"):
		if _stun_t <= 0.0:
			CombatFx.float_text(get_parent(), head() + Vector3(0, 0.3, 0), "Stunned", Color("#ffd27a"), 34, 0.8)
		_stun_t = maxf(_stun_t, float(ctl.stun))
	if ctl.has("root"):
		_root_t = maxf(_root_t, float(ctl.root))
	if ctl.has("slow"):
		_slow = float(ctl.slow)
		_slow_t = float(ctl.get("slow_for", 4.0))
	_refresh_bar()
	if hp <= 0.0:
		_die()


## Bleed for total damage over seconds (a fresh cut replaces that hero's old bleed).
func add_bleed(hero: Node, total: float, seconds: float) -> void:
	if is_dead():
		return
	var every := 2.0
	var ticks := maxf(1.0, round(seconds / every))
	bleeds = bleeds.filter(func(b): return b.from != hero)
	bleeds.append({"from": hero, "per": total / ticks, "every": every, "t": every, "left": seconds})


## Seconds left on a hero's bleed (0 = none).
func bleed_left(hero: Node) -> float:
	for b in bleeds:
		if b.from == hero:
			return float(b.left)
	return 0.0


func is_stunned() -> bool:
	return _stun_t > 0.0


func _tick_bleeds(delta: float) -> void:
	for b in bleeds.duplicate():
		b.left = float(b.left) - delta
		b.t = float(b.t) - delta
		if float(b.t) <= 0.0:
			b.t = float(b.every)
			if is_instance_valid(b.from) and b.from.has_method("deal_damage"):
				b.from.deal_damage(self, float(b.per), false, {}, true)
			if is_dead():
				return
		if float(b.left) <= 0.0:
			bleeds.erase(b)


func _engage(hero: Node, amount: float) -> void:
	if hero == null:
		return
	threat[hero] = float(threat.get(hero, 0.0)) + maxf(amount, 1.0)
	if state != State.CHASE:
		state = State.CHASE
		target = hero
		_atk_t = minf(_atk_t, 0.6)


func _die() -> void:
	hp = 0.0
	state = State.DEAD
	bleeds = []
	_dead_for = 0.0
	_resp_t = GameData.tune("boss_respawn") if is_elite() else GameData.tune("mob_respawn")
	_ring.visible = false
	_plate.visible = false
	_bar.visible = false
	CombatFx.burst(get_parent(), chest(), Color(str(data.get("color", "#ffffff"))), 16)
	died.emit(self)
	threat = {}
	target = null


func _respawn() -> void:
	hp = max_hp
	state = State.IDLE
	bleeds = []
	position = home
	threat = {}
	target = null
	_stun_t = 0.0
	_root_t = 0.0
	_slow_t = 0.0
	visible = true
	body.position.y = 0.0
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_refresh_bar(true)


# ---------------------------------------------------------------- the brain

func tick(delta: float, heroes: Array) -> void:
	_stun_t = maxf(0.0, _stun_t - delta)
	_root_t = maxf(0.0, _root_t - delta)
	_slow_t = maxf(0.0, _slow_t - delta)
	_moving = false
	if state == State.DEAD:
		_dead_for += delta
		_resp_t -= delta
		if _dead_for > 3.0 and visible:  # sink away after lying there a moment
			body.position.y = -minf(_dead_for - 3.0, 1.5) * 1.2
			if _dead_for > 4.5:
				visible = false
		if _resp_t <= 0.0:
			_respawn()
		body.animate(delta, false, true)
		return
	_tick_bleeds(delta)
	if is_dead():
		return
	var speed := float(data.speed) * (1.0 - _slow if _slow_t > 0.0 else 1.0)
	match state:
		State.IDLE, State.WANDER:
			_wander_t -= delta
			if _wander_t <= 0.0:
				_wander_t = 4.0 + _rng.randf() * 6.0
				var a := _rng.randf() * TAU
				var d := _rng.randf() * GameData.tune("wander")
				_wander_to = home + Vector3(cos(a) * d, 0, sin(a) * d)
				state = State.WANDER
			if state == State.WANDER and _move_to(_wander_to, speed * 0.35, delta, 0.5):
				state = State.IDLE
			if not is_passive():
				var best: Node = null
				var best_d := INF
				for h in heroes:
					if not h.is_alive():
						continue
					var r := maxf(4.0, float(data.aggro) - maxf(0.0, h.level() - level) * 1.2)
					var d := _flat_dist(h.position_on_ground())
					if d < r and d < best_d:
						best = h
						best_d = d
				if best:
					_engage(best, 1.0)
					CombatFx.float_text(get_parent(), head(), "!", Color("#ff5a3a"), 64, 0.6)
		State.RETURN:
			hp = minf(max_hp, hp + max_hp * delta * 0.5)
			_refresh_bar()
			if _move_to(home, speed * 1.6, delta, 1.0):
				state = State.IDLE
				hp = max_hp
				threat = {}
				target = null
		State.CHASE:
			_chase(delta, speed, heroes)
	_refresh_plate()
	body.animate(delta, _moving, false)


func _chase(delta: float, speed: float, heroes: Array) -> void:
	if target == null or not is_instance_valid(target) or not target.is_alive():
		threat.erase(target)
		var next: Node = null
		for h in threat:
			if is_instance_valid(h) and h.is_alive() and (next == null or threat[h] > threat[next]):
				next = h
		if next == null:
			_evade()
			return
		target = next
	var leash := GameData.tune("leash") * (0.8 if is_elite() else 1.0)
	if _flat_dist(home) > leash:
		_evade()
		return
	var to: Vector3 = target.position_on_ground()
	var d := _flat_dist(to)
	var ranged := float(data.get("ranged", 0))
	var reach := ranged - 2.0 if ranged > 0.0 else 1.4 + size() * 0.9
	if _stun_t > 0.0:
		return
	if d > reach and _root_t <= 0.0:
		_move_to(to, speed, delta, reach)
	else:
		_face(to)
	_atk_t -= delta
	if d <= reach + 0.6 and _atk_t <= 0.0:
		_atk_t = float(data.every)
		_attack(target)
	if data.has("sweep"):
		_sweep_t -= delta
		if _sweep_t <= 0.0:
			_sweep_t = 10.0
			var r := float(data.sweep)
			for h in heroes:
				if h.is_alive() and _flat_dist(h.position_on_ground()) < r:
					h.take_hit(self, damage_per_swing() * 1.4, 2)
			CombatFx.ring(get_parent(), global_position, r, Color("#ff7a3a"))


func _attack(hero: Node) -> void:
	_swings += 1
	body.atk = 1.0
	var dmg := damage_per_swing() * (0.85 + _rng.randf() * 0.3)
	var kind := 1 if float(data.get("ranged", 0)) > 0.0 else 0
	if data.has("breath") and _swings % int(data.breath) == 0:
		dmg *= 1.5
		kind = 3
	if kind == 1 or kind == 3:
		var col := Color("#b9d34a") if kind == 1 else Color("#ff6a2a")
		var from := chest() + Vector3(0, 0.3, 0)
		var h: Node = hero
		CombatFx.projectile(get_parent(), from, func(): return h.position_on_ground() + Vector3(0, 1.2, 0) if is_instance_valid(h) else from, col, 22.0 if kind == 1 else 26.0, Callable(), 0.18 if kind == 1 else 0.4)
	hero.take_hit(self, dmg, kind)


## Gives up: runs home healing, and can't be hurt on the way.
func _evade() -> void:
	state = State.RETURN
	target = null
	threat = {}
	bleeds = []
	CombatFx.float_text(get_parent(), head(), "Evade", Color("#e8dcc4"), 40)


func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - position.x, p.z - position.z).length()


## Step toward a point; true once within stop metres.
func _move_to(p: Vector3, speed: float, delta: float, stop: float) -> bool:
	var d := Vector2(p.x - position.x, p.z - position.z)
	var len := d.length()
	if len <= stop:
		return true
	var step := minf(len - stop, speed * delta)
	var nx := position.x + d.x / len * step
	var nz := position.z + d.y / len * step
	if ValoriaTerrain.outside_city(nx, nz) < 3.0:
		return true  # monsters stay out of the city
	position.x = nx
	position.z = nz
	position.y = _terrain.height(nx, nz)
	_face(p)
	_moving = true
	return false


func _face(p: Vector3) -> void:
	var want := atan2(p.x - position.x, p.z - position.z)
	body.rotation.y = lerp_angle(body.rotation.y, want, 0.25)


# ---------------------------------------------------------------- nameplate and ring

func _build_plate() -> void:
	_plate = Label3D.new()
	_plate.text = display_name()
	_plate.font = UIKit.display(700)
	_plate.font_size = 36
	_plate.pixel_size = 0.0062
	_plate.outline_size = 9
	_plate.outline_modulate = Color(0, 0, 0, 0.85)
	# yellow: leaves you be; red: attacks on sight
	_plate.modulate = Color("#ffd84a") if is_passive() else Color("#ff6a50")
	_plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plate.position.y = body.height + 0.62
	_plate.visibility_range_end = 45.0
	add_child(_plate)
	_bar_img = Image.create(64, 6, false, Image.FORMAT_RGBA8)
	_bar_tex = ImageTexture.create_from_image(_bar_img)
	_bar = Sprite3D.new()
	_bar.texture = _bar_tex
	_bar.pixel_size = 0.026
	_bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_bar.shaded = false
	_bar.position.y = body.height + 0.3
	_bar.visibility_range_end = 45.0
	add_child(_bar)
	_refresh_bar(true)


func _refresh_plate() -> void:
	_plate.visible = not is_dead()


## The little health bar shows once it's hurt or targeted.
func _refresh_bar(force: bool = false) -> void:
	if _bar == null:
		return
	_bar.visible = not is_dead() and (hp < max_hp or _targeted)
	var share := clampf(hp / max_hp, 0.0, 1.0)
	if not force and absf(share - _shown_hp) < 0.01:
		return
	_shown_hp = share
	_bar_img.fill(Color(0, 0, 0, 0.75))
	var w := int(round(62.0 * share))
	if w > 0:
		_bar_img.fill_rect(Rect2i(1, 1, w, 4), Color("#d8402a") if not is_passive() else Color("#d8b02a"))
	_bar_tex.update(_bar_img)


func _build_ring() -> void:
	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.88
	tm.outer_radius = 1.0
	tm.rings = 40
	tm.ring_segments = 4
	_ring.mesh = tm
	_ring.material_override = CombatFx.glow_mat(Color("#ff4a30") if not is_passive() else Color("#ffd040"), 1.6, 0.9)
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := 0.9 * size() + 0.4
	_ring.scale = Vector3(r, 0.04, r)
	_ring.position.y = 0.08
	_ring.visible = false
	add_child(_ring)
