class_name PlayerCombat
extends Node
## The hero's side of a fight: picking a target (Tab or a click), auto-attack, the class
## abilities on 1-8 (from game_data.json), casting, cooldowns, the class passive (the
## warrior's Momentum), Battle Fury, health and resource regeneration, eating and drinking,
## getting hit, dying and coming back at the farm.
##
## The hero's rigged model plays its moves through the player's HeroAnimator hooks
## (play_ability, start_cast, play_hit, play_death...); the stand-in body swings its arm.
##
## Numbers follow the browser version: a hit is power x the ability's coefficient, +/-10%,
## crits x1.8; damage taken is cut by armor / (armor + 30 + 8 x monster level), at most 60%.

signal target_changed(m: Monster)
signal error(text: String)
signal died
signal released

var gameplay: Gameplay
var player: Player
var target: Monster
var gcd := 0.0
var cds := {}
## {"id", "t", "total", "target"} while casting
var cast := {}
var auto_t := 0.0
var since_combat := 99.0
## health over time from food: {"per_sec", "left"}
var hot := {}
var potion_cd := 0.0
var dead_t := 0.0
var attackers := {}
## Momentum: hits in a row on the same target, each adding the passive's perStack damage.
var momentum := 0
## Seconds of Battle Fury left (more damage, cheaper abilities).
var fury_t := 0.0

var _dash := {}
var _rng := RandomNumberGenerator.new()
var _swing_arm := 0.0
var _stance := false
## Seconds since the hero last swung, shot, cast or was hit: the weapon goes back on the back
## SHEATHE_AFTER seconds after the fighting stops (targeting alone doesn't draw it).
var _armed_t := 99.0
const SHEATHE_AFTER := 3.0


func _init(gp: Gameplay) -> void:
	gameplay = gp
	player = gp.player
	_rng.randomize()


func class_def() -> Dictionary:
	return GameData.classes.get(Hero.cls, {})


func ability_ids() -> Array:
	return class_def().get("abilities", [])


## The class passive ({"id", "name", "text", ...}) or {}.
func passive() -> Dictionary:
	return class_def().get("passive", {})


## What an ability costs right now (Battle Fury halves it).
func cost_of(id: String) -> float:
	var cost := float(GameData.abilities.get(id, {}).get("cost", 0))
	if fury_t > 0.0:
		cost *= float(GameData.abilities.battle_fury.get("costMult", 1.0))
	return round(cost)


## Everything making your hits bigger right now: Momentum's stacks and Battle Fury.
func damage_mult() -> float:
	var mult := 1.0
	var pv := passive()
	if pv.get("id", "") == "momentum":
		mult += momentum * float(pv.get("perStack", 0.0))
	if fury_t > 0.0:
		mult += float(GameData.abilities.battle_fury.get("damage", 0.0))
	return mult


func in_combat() -> bool:
	return not attackers.is_empty()


func is_moving() -> bool:
	return Vector2(player.velocity.x, player.velocity.z).length() > 0.4 and _dash.is_empty()


func _fail(text: String) -> void:
	error.emit(text)


# ---------------------------------------------------------------- targeting

func select(m: Monster) -> void:
	if m == target:
		return
	if target and is_instance_valid(target):
		target.set_targeted(false)
	target = m
	momentum = 0
	if m:
		m.set_targeted(true)
		auto_t = minf(auto_t, 0.25)
	target_changed.emit(m)


func clear_target() -> void:
	select(null)


## The nearest living monster in front of the camera; pressing again moves to the next one.
func tab_target() -> void:
	var cam := player.camera()
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var best: Monster = null
	var best_score := INF
	for m in get_tree().get_nodes_in_group("monsters"):
		if not m.is_alive() or m == target:
			continue
		var d: Vector3 = m.global_position - player.global_position
		d.y = 0
		var dist := d.length()
		if dist > 40.0:
			continue
		var ang := absf(fwd.signed_angle_to(d.normalized(), Vector3.UP)) if dist > 0.1 else 0.0
		var s := dist + ang * 12.0
		if s < best_score:
			best_score = s
			best = m
	if best:
		select(best)
	elif target == null:
		_fail("No monsters nearby")


## Picks the monster under a click, if any.
func pick_at(screen: Vector2) -> bool:
	var cam := player.camera()
	var best: Monster = null
	var best_d := INF
	for m in get_tree().get_nodes_in_group("monsters"):
		if not m.is_alive():
			continue
		var p: Vector3 = m.aim_point()
		if cam.is_position_behind(p) or p.distance_to(cam.global_position) > 80.0:
			continue
		var sp := cam.unproject_position(p)
		var top := cam.unproject_position(p + Vector3(0, 0.9 * m.size(), 0))
		var r := maxf(26.0, sp.distance_to(top) * 1.4)
		var d := sp.distance_to(screen)
		if d < r and d < best_d:
			best_d = d
			best = m
	if best:
		select(best)
		return true
	return false


func _flat_dist(m: Node3D) -> float:
	var d := m.global_position - player.global_position
	d.y = 0
	return d.length()


# ---------------------------------------------------------------- abilities

## Uses the ability in a bar slot (0-7). Returns true if it went off (or started casting).
func use_ability(slot: int) -> bool:
	if not Hero.alive:
		return false
	var ids := ability_ids()
	if slot < 0 or slot >= ids.size():
		return false
	var id: String = ids[slot]
	var A: Dictionary = GameData.abilities.get(id, {})
	if Hero.level < int(A.get("level", 1)):
		_fail("%s opens at level %d" % [A.name, int(A.level)])
		return false
	if not cast.is_empty():
		_fail("Already casting")
		return false
	if gcd > 0.0 or cds.get(id, 0.0) > 0.0:
		_fail("Not ready yet")
		return false
	if Hero.res < cost_of(id):
		_fail("Not enough " + Hero.resource_name())
		return false
	var tgt: Monster = null
	if A.target in ["enemy", "at_target"]:
		if target == null or not target.is_alive():
			tab_target()
		tgt = target
		if tgt == null:
			_fail("Nothing to attack")
			return false
		var d := _flat_dist(tgt)
		if d > float(A.get("range", 5)) + tgt.radius():
			_fail("Out of range")
			return false
		if A.has("minRange") and d < float(A.minRange):
			_fail("Too close")
			return false
		if A.has("below") and not tgt.is_dummy() and tgt.hp > tgt.max_hp * float(A.below):
			_fail("Only works on enemies under %d%% health" % roundi(float(A.below) * 100.0))
			return false
	if float(A.get("cast", 0)) > 0.0:
		if is_moving():
			_fail("Stand still to cast")
			return false
		cast = {"id": id, "t": 0.0, "total": float(A.cast), "target": tgt}
		gcd = FieldsData.tune("gcd")
		player.start_cast(id, float(A.cast))
		if tgt:
			_face(tgt.global_position)
		return true
	_resolve(id, tgt)
	return true


func _roll(coef: float, is_ability: bool) -> Array:
	var s := Hero.stats()
	var d: float = s.power * coef * (s.ability if is_ability else 1.0) * damage_mult() * _rng.randf_range(0.9, 1.1)
	var crit := _rng.randf() < float(s.crit)
	if crit:
		d *= FieldsData.tune("crit_mult")
	return [d, crit]


func _deal(m: Monster, amount: float, crit: bool, ctl: Dictionary = {}) -> void:
	if m == null or not is_instance_valid(m) or not m.is_alive():
		return
	since_combat = 0.0
	_armed_t = 0.0
	if m == target and passive().get("id", "") == "momentum":
		momentum = mini(momentum + 1, int(passive().get("max", 5)))
	m.take_damage(amount, crit, ctl)


func _resolve(id: String, tgt: Monster) -> void:
	var A: Dictionary = GameData.abilities.get(id, {})
	var s := Hero.stats()
	Hero.res = maxf(0.0, Hero.res - cost_of(id))
	gcd = maxf(gcd, FieldsData.tune("gcd"))
	if float(A.get("cd", 0)) > 0.0:
		cds[id] = float(A.cd)
	var col := Color(str(A.get("color", "#ffffff")))
	if tgt:
		_face(tgt.global_position)
	_armed_t = 0.0
	var release := player.play_ability(id)
	var world := gameplay.world
	var hand := player.global_position + Vector3(0, 1.45, 0)
	match id:
		"fireball", "ice_lance", "aimed_shot", "quick_shot":
			var roll := _roll(float(A.coef), true)
			var ctl := {}
			if id == "ice_lance":
				ctl = {"slow": float(A.slow), "slow_for": float(A.slowFor)}
			var m := tgt
			var shoot := func() -> void:
				if not is_instance_valid(m) or not Hero.alive:
					return
				# an arrow sets off from the bow (the left hand) as the string's let go
				var from := player.hand_point("Left") if Hero.cls == "ranger" else hand
				CombatFx.projectile(world, from, func() -> Vector3: return m.aim_point() if is_instance_valid(m) else from,
					col, 26.0 if id == "fireball" else 40.0, func() -> void: _deal(m, roll[0], roll[1], ctl),
					"arrow" if Hero.cls == "ranger" else "bolt", 0.3 if id == "fireball" else 0.16)
			_after(release, shoot)
		"heroic_strike", "rend", "execute":
			var coef := float(A.coef)
			if id == "execute":  # spends the rest of the rage for a bigger chop
				var extra := minf(Hero.res, 100.0)
				Hero.res -= extra
				coef += extra * float(A.get("perRage", 0.0))
			var roll := _roll(coef, true)
			_swing(col)
			_deal(tgt, roll[0], roll[1])
			if id == "rend" and is_instance_valid(tgt) and tgt.is_alive():
				var total: float = float(s.power) * float(A.bleed) * damage_mult()
				tgt.add_bleed(total, float(A.bleedFor))
			if id == "execute":
				CombatFx.burst(world, tgt.aim_point(), col, 16)
		"charge":  # a leaping rush: the hero arcs over the gap and lands stunning the target
			var to := tgt.global_position - player.global_position
			to.y = 0
			var stop := 1.6 + tgt.radius()
			var m := tgt
			var gap := maxf(0.0, to.length() - stop)
			_start_dash(to.normalized(), gap, clampf(0.25 + gap / 30.0, 0.3, 0.75), func() -> void:
				var roll := _roll(float(A.coef), true)
				_deal(m, roll[0], roll[1], {"stun": float(A.stun)})
				Hero.res = minf(Hero.stats().res_max, Hero.res + float(A.gain))
				CombatFx.ring(world, player.global_position, 2.5, col)
				_swing(col), clampf(gap * 0.12, 0.6, 2.4))
		"whirlwind", "frost_nova", "ground_slam":
			var ctl := {}
			if A.has("root"):
				ctl.root = float(A.root)
			if A.has("stun"):
				ctl.stun = float(A.stun)
			for m in get_tree().get_nodes_in_group("monsters"):
				if m.is_alive() and _flat_dist(m) < float(A.radius) + m.radius():
					var roll := _roll(float(A.coef), true)
					_deal(m, roll[0], roll[1], ctl)
					gameplay.ability_used(id, m)
			CombatFx.ring(world, player.global_position, float(A.radius), col)
			if id == "whirlwind":
				_swing(col, 2.2)
			if id == "ground_slam":
				CombatFx.burst(world, player.global_position + _facing() * 1.2, Color("#b89a6a"), 26, 5.0)
		"battle_fury":
			fury_t = float(A.duration)
			CombatFx.ring(world, player.global_position, 4.0, col)
			CombatFx.burst(world, player.global_position + Vector3(0, 2.0, 0), col, 30, 5.0)
			CombatFx.float_text(world, player.global_position + Vector3(0, 2.8, 0), "Battle Fury!", col, true)
		"volley":
			var center := tgt.global_position
			# the rain starts as the bow lets go (the arrow's up and over, out of sight)
			_after(release, func() -> void:
				for i in 9:
					var a := randf() * TAU
					var r := randf() * float(A.radius)
					var p := center + Vector3(cos(a) * r, 0, sin(a) * r)
					p.y = gameplay.ground(p.x, p.z)
					CombatFx.projectile(world, p + Vector3(0, 14, 0), func() -> Vector3: return p, col, 30.0, Callable(), "arrow")
				get_tree().create_timer(0.45).timeout.connect(func() -> void:
					for m in get_tree().get_nodes_in_group("monsters"):
						var d: Vector3 = m.global_position - center
						d.y = 0
						if m.is_alive() and d.length() < float(A.radius) + m.radius():
							var roll := _roll(float(A.coef), true)
							_deal(m, roll[0], roll[1])
							gameplay.ability_used(id, m)
					CombatFx.ring(world, center, float(A.radius), col)))
		"last_stand":
			var heal: float = float(s.max_hp) * float(A.heal)
			Hero.hp = minf(float(s.max_hp), Hero.hp + heal)
			CombatFx.float_text(world, player.global_position + Vector3(0, 2.4, 0), "+%d" % roundi(heal), CombatFx.HEAL, true)
			CombatFx.ring(world, player.global_position, 2.5, col)
		"blink", "disengage":
			var dir := _facing()
			if id == "disengage":
				if tgt == null and target and target.is_alive():
					tgt = target
				if tgt:
					dir = player.global_position - tgt.global_position
					dir.y = 0
					dir = dir.normalized()
				else:
					dir = -dir
			CombatFx.burst(world, player.global_position + Vector3(0, 1.0, 0), col, 10)
			_start_dash(dir, absf(float(A.dash)), 0.1 if id == "blink" else 0.35, func() -> void:
				CombatFx.burst(world, player.global_position + Vector3(0, 1.0, 0), col, 10))
	gameplay.ability_used(id, tgt)


func _facing() -> Vector3:
	if player.model:
		var y := player.model.rotation.y
		return Vector3(sin(y), 0, cos(y))
	return Vector3(0, 0, 1)


func _face(at: Vector3) -> void:
	player.face_point(at)


func _swing(color: Color, radius: float = 1.3) -> void:
	_swing_arm = 0.3
	CombatFx.swish(gameplay.world, player.global_position + Vector3(0, 1.1, 0) + _facing() * 0.6, player.model.rotation.y - 0.7 if player.model else 0.0, color.lerp(Color.WHITE, 0.5), radius)


## Rush along dir; hop > 0 arcs the body that high over the way (a leap).
func _start_dash(dir: Vector3, dist: float, dur: float, then: Callable, hop: float = 0.0) -> void:
	if dist < 0.2:
		then.call()
		return
	player.set_physics_process(false)
	_dash = {"vel": dir * (dist / dur), "left": dur, "total": dur, "hop": hop, "then": then}
	if player.model:
		player.model.rotation.y = atan2(dir.x, dir.z)


# ---------------------------------------------------------------- items

## Eats, drinks or puts on the item in a bag slot.
func use_bag_item(index: int) -> void:
	if index < 0 or index >= Hero.bag.size():
		return
	var it: Dictionary = Hero.bag[index]
	if Items.is_gear(it):
		Hero.equip_from_bag(index)
		return
	var def := FieldsData.item(it.get("id", ""))
	var s := Hero.stats()
	match def.get("kind", ""):
		"food":
			if not Hero.alive:
				return
			if in_combat():
				_fail("You can't eat while fighting")
				return
			if Hero.hp >= float(s.max_hp) - 0.5:
				_fail("You're not hungry")
				return
			hot = {"per_sec": float(s.max_hp) * float(def.heal) / float(def.over), "left": float(def.over)}
			Hero.remove_item(it.id, 1)
			CombatFx.float_text(gameplay.world, player.global_position + Vector3(0, 2.4, 0), "Eating", CombatFx.HEAL)
		"potion":
			if not Hero.alive:
				return
			if potion_cd > 0.0:
				_fail("Not ready yet")
				return
			var heal := float(s.max_hp) * float(def.heal)
			Hero.hp = minf(float(s.max_hp), Hero.hp + heal)
			potion_cd = float(def.get("cooldown", 60))
			Hero.remove_item(it.id, 1)
			CombatFx.float_text(gameplay.world, player.global_position + Vector3(0, 2.4, 0), "+%d" % roundi(heal), CombatFx.HEAL, true)
		"bag":
			if Hero.bag_slots >= 32:
				_fail("Your bags can't get any bigger")
				return
			Hero.remove_item(it.id, 1)
			Hero.bag_slots = mini(32, Hero.bag_slots + int(def.get("slots", 4)))
			Hero.bag_changed.emit()
			Hero.message.emit("Your bags hold %d now" % Hero.bag_slots, Color("#1eff00"))
		"quest":
			_fail("That's for a quest")


## The first food or potion in the bags, for the bar's eat slot.
func first_consumable() -> int:
	for i in Hero.bag.size():
		var it: Dictionary = Hero.bag[i]
		if not Items.is_gear(it) and FieldsData.item(it.get("id", "")).get("kind", "") in ["food", "potion"]:
			return i
	return -1


# ---------------------------------------------------------------- getting hit and dying

func take_hit(m: Monster, amount: float) -> void:
	if not Hero.alive:
		return
	var s := Hero.stats()
	var red := minf(0.6, float(s.armor) / (float(s.armor) + FieldsData.tune("armor_k") + 8.0 * m.level))
	var d := amount * (1.0 - red) * float(s.taken)
	Hero.hp -= d
	since_combat = 0.0
	_armed_t = 0.0
	hot = {}
	if Hero.cls == "warrior":
		Hero.res = minf(float(s.res_max), Hero.res + FieldsData.tune("rage_per_hurt"))
	CombatFx.float_text(gameplay.world, player.global_position + Vector3(0, 1.9, 0), str(roundi(d)), CombatFx.HURT)
	player.play_hit()
	if target == null:
		select(m)
	if not cast.is_empty():
		cast.t = maxf(0.0, float(cast.t) - 0.3)
	if Hero.hp <= 0.0:
		_die()


func _die() -> void:
	Hero.hp = 0.0
	Hero.alive = false
	dead_t = 0.0
	cast = {}
	hot = {}
	fury_t = 0.0
	clear_target()
	attackers.clear()
	player.stop_cast()
	if player.animator:
		player.play_death()
	elif player.model:
		var t := create_tween()
		t.tween_property(player.model, "rotation:x", -PI / 2.0, 0.5).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(player.model, "position:y", 0.3, 0.5)
	player.set_physics_process(false)
	died.emit()


func can_release() -> bool:
	return not Hero.alive and dead_t >= FieldsData.tune("respawn_delay")


## Back on your feet at the start zone's spawn (Brightmeadow Farm in Valoria).
func release() -> void:
	if not can_release():
		return
	Hero.alive = true
	Hero.refill()
	if player.animator:
		player.revive()
	elif player.model:
		player.model.rotation.x = 0.0
		player.model.position.y = 0.0
	player.set_physics_process(true)
	gameplay.move_player(Hero.farm_spawn())
	CombatFx.ring(gameplay.world, player.global_position, 3.0, Color("#ffe9a8"))
	CombatFx.pillar(gameplay.world, player.global_position, Color("#fff0c0"))
	released.emit()


# ---------------------------------------------------------------- every frame

func _physics_process(delta: float) -> void:
	if not Hero.alive:
		dead_t += delta
		return
	gcd = maxf(0.0, gcd - delta)
	potion_cd = maxf(0.0, potion_cd - delta)
	fury_t = maxf(0.0, fury_t - delta)
	if since_combat > 5.0:
		momentum = 0
	for id in cds.keys():
		cds[id] = maxf(0.0, cds[id] - delta)
	for m in attackers.keys():
		if not is_instance_valid(m) or not m.in_combat():
			attackers.erase(m)
	if target and (not is_instance_valid(target) or not target.is_alive() or _flat_dist(target) > 80.0):
		clear_target()
	if in_combat():
		since_combat = 0.0
	else:
		since_combat += delta
	# weapon out while fighting, back on the back a few seconds after
	_armed_t = 0.0 if (in_combat() or not cast.is_empty() or not _dash.is_empty()) else _armed_t + delta
	var stance := _armed_t < SHEATHE_AFTER
	if stance != _stance:
		_stance = stance
		player.set_combat_ready(stance)
	if not _dash.is_empty():
		_step_dash(delta)
	elif not cast.is_empty():
		_step_cast(delta)
	else:
		_auto_attack(delta)
	_regen(delta)


func _step_dash(delta: float) -> void:
	var v: Vector3 = _dash.vel
	player.velocity = Vector3(v.x, -4.0, v.z)
	player.move_and_slide()
	_dash.left = float(_dash.left) - delta
	if player.model and float(_dash.get("hop", 0.0)) > 0.0:
		var f := 1.0 - clampf(float(_dash.left) / float(_dash.total), 0.0, 1.0)
		player.model.position.y = sin(f * PI) * float(_dash.hop)
	if float(_dash.left) <= 0.0:
		var then: Callable = _dash.then
		if player.model and float(_dash.get("hop", 0.0)) > 0.0:
			player.model.position.y = 0.0
		_dash = {}
		player.velocity = Vector3.ZERO
		player.set_physics_process(true)
		if then.is_valid():
			then.call()


func _step_cast(delta: float) -> void:
	if is_moving():
		cast = {}
		player.stop_cast()
		_fail("Interrupted")
		return
	var tgt = cast.get("target")
	if tgt != null and (not is_instance_valid(tgt) or not tgt.is_alive()):
		cast = {}
		player.stop_cast()
		return
	if tgt:
		_face(tgt.global_position)
	cast.t = float(cast.t) + delta
	if float(cast.t) >= float(cast.total):
		var id: String = cast.id
		cast = {}
		if Hero.res < cost_of(id):
			player.stop_cast()
			_fail("Not enough " + Hero.resource_name())
			return
		gcd = 0.0
		_resolve(id, tgt)


func _auto_attack(delta: float) -> void:
	auto_t = maxf(0.0, auto_t - delta)
	if target == null or not target.is_alive():
		return
	var A: Dictionary = class_def().get("auto", {})
	if _flat_dist(target) > float(A.get("range", 3)) + target.radius():
		return
	if auto_t > 0.0:
		return
	auto_t = float(A.get("every", 2.0))
	var m := target
	_face(m.global_position)
	_armed_t = 0.0
	var roll := _roll(float(A.get("coef", 1.0)), false)
	if A.get("kind", "melee") == "melee":
		player.play_attack("melee")
		_swing(Color("#fff2d0"))
		_deal(m, roll[0], roll[1])
		if Hero.cls == "warrior":
			Hero.res = minf(Hero.stats().res_max, Hero.res + FieldsData.tune("rage_per_hit"))
	else:
		var kind: String = A.get("kind", "bolt")
		var release := player.play_attack("arrow" if kind == "arrow" else "bolt")
		_after(release, func() -> void:
			if not is_instance_valid(m) or not Hero.alive:
				return
			var from := player.hand_point("Left") if kind == "arrow" else player.global_position + Vector3(0, 1.45, 0)
			CombatFx.projectile(gameplay.world, from,
				func() -> Vector3: return m.aim_point() if is_instance_valid(m) else from,
				Color("#c9b6ff") if kind == "bolt" else Color("#e8d8a0"), 38.0,
				func() -> void: _deal(m, roll[0], roll[1]), "arrow" if kind == "arrow" else "bolt", 0.12))


## Run then after so many seconds (straight away for 0).
func _after(seconds: float, then: Callable) -> void:
	if seconds <= 0.0:
		then.call()
	else:
		get_tree().create_timer(seconds, false, true).timeout.connect(then)


func _regen(delta: float) -> void:
	var s := Hero.stats()
	match Hero.resource_name():
		"rage":
			if since_combat > 3.0:
				Hero.res = maxf(0.0, Hero.res - FieldsData.tune("rage_decay") * delta)
		"mana":
			Hero.res = minf(float(s.res_max), Hero.res + float(s.res_max) * FieldsData.tune("mana_regen") * delta)
		_:
			Hero.res = minf(float(s.res_max), Hero.res + FieldsData.tune("focus_regen") * delta)
	var rate := FieldsData.tune("rest_regen") if since_combat > FieldsData.tune("rest_after") else FieldsData.tune("combat_regen")
	var hp := Hero.hp + float(s.max_hp) * rate * float(s.regen) * delta
	if not hot.is_empty():
		hp += float(hot.per_sec) * delta
		hot.left = float(hot.left) - delta
		if float(hot.left) <= 0.0:
			hot = {}
	Hero.hp = minf(float(s.max_hp), hp)


func _process(delta: float) -> void:
	# the stand-in body's sword arm swings on a hit
	if _swing_arm > 0.0 and player.model and player.animator == null:
		_swing_arm = maxf(0.0, _swing_arm - delta)
		var arm := player.model.find_child("ArmR", true, false) as Node3D
		if arm:
			arm.rotation.x = -sin(clampf(_swing_arm / 0.3, 0.0, 1.0) * PI) * 1.6
