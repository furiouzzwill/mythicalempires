class_name HeroCombat
extends Node
## The hero's side of a fight: health and rage/mana/focus, picking a target (Tab or click),
## the class's abilities on 1-8, auto-attacks, the class passive (warrior: Momentum),
## experience and level-ups, gold and item drops, dying and rising again.
##
## With a rigged model, each blow lands when the swing in its animation does (the "hit" time
## of its move in data/game_data.json "animations"); a stand-in body hits straight away.
##
## Lives beside the Player (which only moves). Progress (level, xp, gold, gear, bag) is kept
## in GameState.character and saved to characters.json.

signal target_changed(monster: Monster)
## A short red line in the middle of the screen: "Not enough rage", "Out of range".
signal error(text: String)
## A line in the log: loot, experience, gold.
signal log_line(text: String, color: Color)
signal leveled(level: int, new_ability: String)
signal died
signal revived
signal cast_started(ability_name: String, seconds: float)
signal cast_ended
## Gold, bag or gear changed.
signal gear_changed
## An ability went off (or started casting).
signal ability_used(id: String)

const RESOURCE_NAMES := {"rage": "rage", "mana": "mana", "focus": "focus"}

var player: Player
var field: MonsterField
## Where effects go (the world).
var fx_parent: Node3D
var terrain
## Where you rise after dying: [Vector3 position, yaw].
var rise_at := [Vector3(0, 0, 22), PI]

var c: Dictionary
var cls: Dictionary
var race_fx: Dictionary
var hp := 1.0
var res := 0.0
var alive := true
var dead_t := 0.0
var gcd := 0.0
var cds := {}
## {"id", "t", "total", "target"} while casting.
var cast := {}
## The move a cast is playing (its wind-up), handed to _resolve when the cast finishes.
var _cast_move := {}
var target: Monster
var combat_t := 99.0
var rng := RandomNumberGenerator.new()

## Momentum: hits in a row on the same enemy (the class passive), and on whom.
var momentum := 0
var _momentum_on: Monster
## Seconds of Battle Fury left.
var fury_t := 0.0

var _auto_t := 0.5
var _swing := -1
var _save_t := 0.0
var _dirty := false
var _press := Vector2.ZERO
var _press_button := 0


func setup(p: Player, f: MonsterField, world: Node3D, ground) -> void:
	player = p
	field = f
	fx_parent = world
	terrain = ground
	rng.randomize()
	_register_keys()
	c = GameState.ensure_progress()
	cls = GameData.classes.get(c.get("class", "warrior"), GameData.classes.warrior)
	race_fx = GameData.races.get(c.get("race", ""), {}).get("fx", {})
	var s := stats()
	hp = s.max_hp
	res = s.res_max if float(cls.get("resStart", 0)) > 0.0 else 0.0
	player.speed_mult = s.speed
	field.heroes.append(self)
	field.monster_died.connect(_on_monster_died)
	# the weapon in hand is the one equipped
	gear_changed.connect(_show_weapon)
	_show_weapon()


func _show_weapon() -> void:
	var it = c.get("equip", {}).get("weapon", {})
	player.set_weapon(it if typeof(it) == TYPE_DICTIONARY else {})


func _exit_tree() -> void:
	if not c.is_empty():
		GameState.save_character()


# ---------------------------------------------------------------- what monsters see

func is_alive() -> bool:
	return alive


func level() -> int:
	return int(c.get("level", 1))


func position_on_ground() -> Vector3:
	return player.global_position


# ---------------------------------------------------------------- stats

func _gear(key: String) -> float:
	var total := 0.0
	for slot in Loot.SLOTS:
		var it = c.equip.get(slot, {})
		if typeof(it) == TYPE_DICTIONARY:
			total += float(it.get(key, 0.0))
	return total


func stats() -> Dictionary:
	var lv := level()
	return {
		"max_hp": round((float(cls.hp) + float(cls.hpPerLevel) * (lv - 1)) * float(race_fx.get("hp", 1.0)) + _gear("hp")),
		"power": float(cls.power) + float(cls.powerPerLevel) * (lv - 1) + _gear("dmg"),
		"armor": float(cls.armor) + _gear("armor"),
		"crit": GameData.tune("crit_chance") + float(race_fx.get("crit", 0.0)) + _gear("crit"),
		"regen": float(race_fx.get("regen", 1.0)) * (1.0 + _gear("regen")),
		"speed": float(race_fx.get("speed", 1.0)),
		"ability": float(race_fx.get("ability", 1.0)),
		"leech": float(race_fx.get("leech", 0.0)),
		"taken": float(race_fx.get("taken", 1.0)),
		"xp": float(race_fx.get("xp", 1.0)),
		"gold": float(race_fx.get("gold", 1.0)),
		"kill_heal": float(race_fx.get("killHeal", 0.0)),
		"res_max": float(cls.resMax) + (10.0 * (lv - 1) if cls.resource == "mana" else 0.0),
	}


func resource_name() -> String:
	return str(cls.get("resource", "rage"))


func xp_needed() -> int:
	return GameData.xp_needed(level())


func at_cap() -> bool:
	return level() >= int(GameData.tune("level_cap"))


func in_combat() -> bool:
	return combat_t < 5.0


## The class's abilities, in bar order.
func ability_ids() -> Array:
	return cls.get("abilities", [])


## The class passive ({"id", "name", "text", ...}) or {}.
func passive() -> Dictionary:
	return cls.get("passive", {})


## What an ability costs right now (Battle Fury halves it).
func cost_of(id: String) -> float:
	var a: Dictionary = GameData.abilities[id]
	var cost := float(a.cost)
	if fury_t > 0.0:
		cost *= float(GameData.abilities.battle_fury.costMult)
	return round(cost)


## Everything that makes your hits bigger right now: Momentum and Battle Fury.
func damage_mult() -> float:
	var mult := 1.0
	var pv := passive()
	if pv.get("id", "") == "momentum":
		mult += momentum * float(pv.perStack)
	if fury_t > 0.0:
		mult += float(GameData.abilities.battle_fury.damage)
	return mult


## The fight move (animation) a class plays for an ability or "auto", or "".
func _move_for(id: String) -> String:
	var ca: Dictionary = GameData.animations.get("classes", {}).get(str(c.get("class", "")), {})
	if id == "auto":
		var autos: Array = ca.get("auto", [])
		if autos.is_empty():
			return ""
		_swing = (_swing + 1) % autos.size()
		return autos[_swing]
	return str(ca.get("abilities", {}).get(id, ""))


## Run something after a delay (a blow landing when the swing does); straight away if none.
func _later(seconds: float, fn: Callable) -> void:
	if seconds <= 0.01:
		fn.call()
	else:
		get_tree().create_timer(seconds, false).timeout.connect(fn)


## Seconds until an ability can be used again (the longer of its cooldown and the global one).
func cooldown_left(id: String) -> float:
	return maxf(float(cds.get(id, 0.0)), gcd)


# ---------------------------------------------------------------- input

static func _register_keys() -> void:
	var keys := {"ability_1": KEY_1, "ability_2": KEY_2, "ability_3": KEY_3, "ability_4": KEY_4,
		"ability_5": KEY_5, "ability_6": KEY_6, "ability_7": KEY_7, "ability_8": KEY_8, "target_next": KEY_TAB}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var e := InputEventKey.new()
		e.physical_keycode = keys[action]
		InputMap.action_add_event(action, e)


func _unhandled_input(event: InputEvent) -> void:
	for i in mini(ability_ids().size(), 8):
		if event.is_action_pressed("ability_%d" % (i + 1)):
			use_ability(i)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("target_next"):
		tab_target()
		get_viewport().set_input_as_handled()
		return
	# a click without a drag picks what's under the cursor (dragging turns the camera)
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_press = event.position
			_press_button = event.button_index
		elif event.button_index == _press_button and event.position.distance_to(_press) < 8.0:
			pick_at(event.position)


## Target whatever monster is drawn nearest a point on the screen (or nothing).
func pick_at(screen: Vector2) -> void:
	var cam := player.camera()
	var best: Monster = null
	var best_d := INF
	var scale := get_viewport().get_visible_rect().size.y / 1080.0
	for m in field.monsters:
		if m.is_dead() or not m.visible:
			continue
		var p := m.chest()
		if cam.is_position_behind(p) or p.distance_to(cam.global_position) > 60.0:
			continue
		var sp := cam.unproject_position(p)
		var d := sp.distance_to(screen)
		if d < (60.0 + m.size() * 28.0) * scale and d < best_d:
			best = m
			best_d = d
	set_target(best)


## The nearest living monster ahead of the camera, cycling through them on repeat presses.
func tab_target() -> void:
	var here := player.global_position
	var fwd := Vector3(-sin(player.cam_yaw), 0, -cos(player.cam_yaw))
	var scored: Array = []
	for m in field.living_near(here, 40.0):
		var to := m.position - here
		to.y = 0
		var ang := fwd.angle_to(to.normalized()) if to.length() > 0.1 else 0.0
		if ang > 1.4:
			continue  # behind you
		scored.append([to.length() + ang * 12.0, m])
	scored.sort_custom(func(a, b): return a[0] < b[0])
	if scored.is_empty():
		error.emit("No monsters nearby")
		return
	for s in scored:
		if s[1] != target:
			set_target(s[1])
			return


func set_target(m: Monster) -> void:
	if m == target:
		return
	if target and is_instance_valid(target):
		target.set_targeted(false)
	if m != null and m != _momentum_on:
		momentum = 0
	target = m
	if target:
		target.set_targeted(true)
		_auto_t = minf(_auto_t, 0.15)
	target_changed.emit(target)


func _valid_target() -> Monster:
	if target and is_instance_valid(target) and not target.is_dead():
		return target
	return null


# ---------------------------------------------------------------- abilities

func _fail(text: String) -> void:
	error.emit(text)


## Use the ability in bar slot 0..3.
func use_ability(slot: int) -> void:
	if not alive:
		return
	var ids := ability_ids()
	if slot < 0 or slot >= ids.size():
		return
	var id: String = ids[slot]
	var a: Dictionary = GameData.abilities[id]
	if level() < int(a.level):
		_fail("%s opens at level %d" % [a.name, int(a.level)])
		return
	if not cast.is_empty():
		_fail("Already casting")
		return
	if cooldown_left(id) > 0.0:
		_fail("Not ready yet")
		return
	if res < cost_of(id):
		_fail("Not enough %s" % resource_name())
		return
	var tgt: Monster = null
	if a.target in ["enemy", "at_target"]:
		tgt = _valid_target()
		if tgt == null:
			tab_target()
			tgt = _valid_target()
		if tgt == null:
			_fail("No target")
			return
		var d := _dist(tgt)
		if d > float(a.range) + tgt.size():
			_fail("Out of range")
			return
		if a.has("minRange") and d < float(a.minRange):
			_fail("Too close")
			return
		if a.has("below") and tgt.hp > tgt.max_hp * float(a.below):
			_fail("Only works on enemies under %d%% health" % int(float(a.below) * 100.0))
			return
	if float(a.cast) > 0.0:
		if player.is_moving():
			_fail("Stand still to cast")
			return
		cast = {"id": id, "t": 0.0, "total": float(a.cast), "target": tgt}
		gcd = GameData.tune("gcd")
		player.set_casting(true)
		if tgt:
			player.face_point(tgt.position)
		# the wind-up plays through the cast bar and lets go as it fills
		_cast_move = player.play_move(_move_for(id), -1.0, float(a.cast))
		cast_started.emit(str(a.name), float(a.cast))
		ability_used.emit(id)
		return
	_resolve(id, tgt)
	ability_used.emit(id)


func _resolve(id: String, tgt: Monster) -> void:
	var a: Dictionary = GameData.abilities[id]
	var s := stats()
	var col := Color(str(a.get("color", "#ffffff")))
	res -= cost_of(id)
	gcd = maxf(gcd, GameData.tune("gcd"))
	if float(a.cd) > 0.0:
		cds[id] = float(a.cd)
	if a.has("coef"):
		combat_t = 0.0
	if tgt:
		player.face_point(tgt.position)
	# the swing: the blow lands at the move's hit time (straight away for stand-ins).
	# A leap flies longer and higher the further it goes.
	var flight := -1.0
	var hop := 0.0
	if id == "charge" and tgt:
		var gap := _dist(tgt)
		flight = clampf(0.35 + gap / 26.0, 0.5, 1.2)
		hop = clampf(gap * 0.15, 0.8, 3.2)
	var move: Dictionary
	if float(a.cast) > 0.0 and not _cast_move.is_empty():
		# the cast's wind-up has just let go: the spell leaves the hand now
		move = _cast_move.duplicate()
		move.impact = 0.0
		_cast_move = {}
	else:
		move = player.play_move(_move_for(id), flight)
	if move.is_empty():
		player.play_attack()
	if move.has("planted"):
		player.plant(float(move.planted))
	var impact := float(move.get("impact", 0.0))
	var me := player.global_position
	match id:
		"fireball", "ice_lance", "aimed_shot", "quick_shot":
			var roll := _roll(float(a.coef), true)
			var ctl := {"slow": float(a.slow), "slow_for": float(a.slowFor)} if id == "ice_lance" else {}
			var m := tgt
			var hand := str(move.get("hand", "right"))
			_later(impact, func():
				if not alive or not is_instance_valid(m) or m.is_dead():
					return
				CombatFx.projectile(fx_parent, _hand(hand), func(): return m.chest(), col, 26.0 if id == "fireball" else 40.0,
					func(): deal_damage(m, roll[0], roll[1], ctl), 0.45 if id == "fireball" else 0.22)
			)
		"heroic_strike", "rend", "execute":
			var coef := float(a.coef)
			if id == "execute":
				# spends the rest of the rage for a bigger chop
				var extra := minf(res, 100.0)
				res -= extra
				coef += extra * float(a.perRage)
			var m := tgt
			_later(impact, func():
				if not alive or not is_instance_valid(m) or m.is_dead():
					return
				var roll := _roll(coef, true)
				deal_damage(m, roll[0], roll[1])
				CombatFx.burst(fx_parent, m.chest(), col, 16 if id == "execute" else 10)
				if id == "rend" and not m.is_dead():
					m.add_bleed(self, stats().power * float(a.bleed) * damage_mult(), float(a.bleedFor))
				if id == "execute":
					player.shake(0.06, 0.25)
			)
		"charge":
			var to := tgt.position - me
			to.y = 0
			var stop := 1.6 + tgt.size()
			var dest := me + to.normalized() * maxf(0.0, to.length() - stop)
			dest.y = terrain.height(dest.x, dest.z) + 0.05 if terrain else tgt.position.y
			var m := tgt
			var land := func():
				if not alive:
					return
				if is_instance_valid(m) and not m.is_dead():
					var roll := _roll(float(a.coef), true)
					deal_damage(m, roll[0], roll[1], {"stun": float(a.stun)})
					CombatFx.burst(fx_parent, m.chest(), col, 14)
				res = minf(stats().res_max, res + float(a.gain))
				CombatFx.ring(fx_parent, player.global_position, 2.5, col, 0.4)
				player.shake(0.05, 0.2)
			if move.has("air"):
				# move only while the feet are off the ground, arcing high, steering onto the target
				var air: Array = move.air
				var aim := func() -> Vector3:
					if not is_instance_valid(m) or m.is_dead():
						return dest
					var here := player.global_position
					var off := m.position - here
					off.y = 0
					var p := here + off.normalized() * maxf(0.0, off.length() - stop) if off.length() > stop else here
					p.y = terrain.height(p.x, p.z) + 0.05 if terrain else m.position.y
					return p
				_later(float(air[0]), func():
					if alive:
						player.dash(aim.call(), maxf(0.15, float(air[1]) - float(air[0])), hop, land, aim)
				)
			else:
				player.dash(dest, 0.28, 0.0, func():
					land.call()
					player.play_attack()
				)
		"whirlwind", "frost_nova", "ground_slam":
			var ctl := {}
			if a.has("root"):
				ctl.root = float(a.root)
			if a.has("stun"):
				ctl.stun = float(a.stun)
			var radius := float(a.radius)
			_later(impact, func():
				if not alive:
					return
				var here := player.global_position
				for m in field.living_near(here, radius + 2.0):
					if _dist(m) < radius + m.size():
						var roll := _roll(float(a.coef), true)
						deal_damage(m, roll[0], roll[1], ctl)
				CombatFx.ring(fx_parent, here, radius, col)
				if id == "ground_slam":
					CombatFx.burst(fx_parent, here + player.facing() * 1.2, Color("#b89a6a"), 26, 5.0)
					player.shake(0.09, 0.35)
			)
		"volley":
			var centre := tgt.position
			var radius := float(a.radius)
			for i in 9:
				var ang := rng.randf() * TAU
				var r := rng.randf() * radius
				var hit := centre + Vector3(cos(ang) * r, 0, sin(ang) * r)
				CombatFx.projectile(fx_parent, hit + Vector3(0, 14, 0), func(): return hit, col, 30.0, Callable(), 0.14)
			get_tree().create_timer(0.45).timeout.connect(func():
				if not is_instance_valid(self) or not alive:
					return
				for m in field.living_near(centre, radius + 2.0):
					if Vector2(m.position.x - centre.x, m.position.z - centre.z).length() < radius + m.size():
						var roll := _roll(float(a.coef), true)
						deal_damage(m, roll[0], roll[1])
				CombatFx.ring(fx_parent, centre, radius, col)
			)
		"last_stand":
			var heal: float = s.max_hp * float(a.heal)
			hp = minf(s.max_hp, hp + heal)
			CombatFx.float_text(fx_parent, me + Vector3(0, 2.6, 0), "+%d" % int(heal), Color("#7dff9a"))
			CombatFx.ring(fx_parent, me, 2.5, col)
		"battle_fury":
			fury_t = float(a.duration)
			_later(impact, func():
				if alive:
					CombatFx.ring(fx_parent, player.global_position, 4.0, col, 0.8)
					CombatFx.burst(fx_parent, player.global_position + Vector3(0, 2.0, 0), col, 30, 5.0)
					CombatFx.float_text(fx_parent, player.global_position + Vector3(0, 2.8, 0), "Battle Fury!", col, 46)
					player.shake(0.04, 0.4)
			)
		"blink", "disengage":
			var dir := player.facing()
			if id == "disengage":
				var t := _valid_target()
				dir = (me - t.position) if t else -player.facing()
				dir.y = 0
				dir = dir.normalized()
			var dest := _clear_spot(me, dir, absf(float(a.dash)))
			if id == "blink":
				CombatFx.burst(fx_parent, me + Vector3(0, 1, 0), col, 12)
				player.global_position = dest
				player.velocity = Vector3.ZERO
				CombatFx.burst(fx_parent, dest + Vector3(0, 1, 0), col, 12)
			else:
				player.dash(dest, 0.35, 1.2)


## Where the hero can land going a distance in a direction, stopping short of walls and trees.
func _clear_spot(from: Vector3, dir: Vector3, dist: float) -> Vector3:
	var chest := from + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(chest, chest + dir * dist)
	q.exclude = [player.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	var go := dist
	if not hit.is_empty():
		go = maxf(0.0, chest.distance_to(hit.position) - 0.8)
	var p := from + dir * go
	if terrain:
		p.y = terrain.height(p.x, p.z) + 0.1
	return p


## Where a spell or arrow sets off: the casting hand when the body has one, else in front of
## the chest.
func _hand(which: String = "right") -> Vector3:
	var at = player.hand_point(which)
	if at != null:
		return (at as Vector3) + player.facing() * 0.15
	return player.global_position + Vector3(0, 1.5, 0) + player.facing() * 0.5


func _dist(m: Monster) -> float:
	var p := player.global_position
	return Vector2(m.position.x - p.x, m.position.z - p.z).length()


## [damage, crit?] for a hit worth coef x power.
func _roll(coef: float, ability: bool) -> Array:
	var s := stats()
	var d: float = s.power * coef * (s.ability if ability else 1.0) * damage_mult() * (0.9 + rng.randf() * 0.2)
	var crit: bool = rng.randf() < s.crit
	if crit:
		d *= GameData.tune("crit_mult")
	return [d, crit]


## Hurt a monster. A bleed tick (dot) shows in red and doesn't build Momentum.
func deal_damage(m: Monster, d: float, crit: bool, ctl: Dictionary = {}, dot: bool = false) -> void:
	if m == null or not is_instance_valid(m) or m.is_dead():
		return
	var s := stats()
	if s.leech > 0.0:
		hp = minf(s.max_hp, hp + d * s.leech)
	var col := Color("#ff6a5a") if dot else (Color("#ffe14a") if crit else Color("#ffffff"))
	CombatFx.float_text(fx_parent, m.head(), str(int(round(d))) + ("!" if crit else ""), col, 60 if crit else (36 if dot else 44))
	combat_t = 0.0
	if not dot and m == target and passive().get("id", "") == "momentum":
		momentum = mini(momentum + 1, int(passive().max))
		_momentum_on = m
	m.hurt(d, self, ctl)


func _auto_attack(delta: float) -> void:
	var t := _valid_target()
	if t == null or not cast.is_empty() or player.is_dashing():
		return
	var auto: Dictionary = cls.auto
	_auto_t -= delta
	if _dist(t) > float(auto.range) + t.size() or _auto_t > 0.0:
		return
	_auto_t = float(auto.every)
	if not player.is_moving():
		player.face_point(t.position)
	var roll := _roll(float(auto.coef), false)
	if auto.kind == "melee":
		# a swing of the combo (unless an ability's swing is already playing)
		var move := {} if player.is_acting() else player.play_move(_move_for("auto"))
		if move.is_empty() and not player.is_acting():
			player.play_attack()
		_later(float(move.get("impact", 0.0)), func():
			if not alive or not is_instance_valid(t) or t.is_dead():
				return
			deal_damage(t, roll[0], roll[1])
			if resource_name() == "rage":
				res = minf(stats().res_max, res + GameData.tune("rage_per_hit"))
		)
	else:
		var move := {} if player.is_acting() else player.play_move(_move_for("auto"))
		if move.is_empty() and not player.is_acting():
			player.play_attack()
		var col := Color("#c9b6ff") if auto.kind == "bolt" else Color("#e8d8a0")
		var hand := str(move.get("hand", "right"))
		_later(float(move.get("impact", 0.0)), func():
			if not alive or not is_instance_valid(t) or t.is_dead():
				return
			CombatFx.projectile(fx_parent, _hand(hand), func(): return t.chest(), col, 38.0, func(): deal_damage(t, roll[0], roll[1]), 0.16)
		)


# ---------------------------------------------------------------- being hit, dying, rising

func take_hit(m: Monster, dmg: float, kind: int) -> void:
	if not alive:
		return
	var s := stats()
	var reduce := minf(0.6, s.armor / (s.armor + GameData.tune("armor_k") + 8.0 * m.level))
	var d: float = dmg * (1.0 - reduce) * s.taken
	hp -= d
	combat_t = 0.0
	if resource_name() == "rage":
		res = minf(s.res_max, res + GameData.tune("rage_per_hurt"))
	CombatFx.float_text(fx_parent, player.global_position + Vector3(0, 2.4, 0), str(int(round(d))), Color("#ff5a4a"), 40, 1.0)
	player.hit_react(kind == 3 or d > s.max_hp * 0.15)
	if _valid_target() == null:
		set_target(m)
	if not cast.is_empty() and kind != 1:
		cast.t = maxf(0.0, float(cast.t) - 0.3)  # pushed back
	if hp <= 0.0:
		_die()


func _die() -> void:
	hp = 0.0
	alive = false
	dead_t = 0.0
	fury_t = 0.0
	momentum = 0
	_end_cast(true)
	set_target(null)
	player.set_dead(true)
	died.emit()


func can_rise() -> bool:
	return not alive and dead_t >= GameData.tune("respawn_delay")


## Back on your feet at the city gate.
func rise() -> void:
	if not can_rise():
		return
	var p: Vector3 = rise_at[0]
	if terrain:
		p.y = terrain.height(p.x, p.z) + 0.3
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.face(float(rise_at[1]))
	alive = true
	var s := stats()
	hp = s.max_hp
	res = s.res_max if float(cls.get("resStart", 0)) > 0.0 else 0.0
	player.set_dead(false)
	CombatFx.ring(fx_parent, p, 3.0, Color("#ffe9a8"))
	revived.emit()
	GameState.save_character()


# ---------------------------------------------------------------- rewards

func _on_monster_died(m: Monster, credit: Array) -> void:
	if m == target:
		set_target(null)
	if not credit.has(self):
		return
	var s := stats()
	var diff := m.level - level()
	var fac := 0.0 if diff <= -5 else (0.4 if diff <= -3 else (1.25 if diff >= 3 else 1.0))
	var xp := int(round((GameData.tune("xp_per_kill_base") + GameData.tune("xp_per_kill_level") * m.level) * float(m.data.xp) * s.xp * fac))
	if xp > 0 and not at_cap():
		c.xp = int(c.xp) + xp
		CombatFx.float_text(fx_parent, player.global_position + Vector3(0, 3.0, 0), "+%d XP" % xp, Color("#c99cff"), 40, 1.2)
		log_line.emit("%s dies, you gain %d experience." % [m.display_name(), xp], Color("#c99cff"))
	var gold := int(round(GameData.tune("gold_per_level") * m.level * (0.5 + rng.randf()) * s.gold * (12.0 if m.is_elite() else 1.0)))
	c.gold = int(c.gold) + gold
	log_line.emit("You loot %s." % gold_text(gold), Color("#ffd76a"))
	if s.kill_heal > 0.0:
		hp = minf(s.max_hp, hp + s.max_hp * s.kill_heal)
	var drops: Array = [3, 2] if m.is_elite() else ([Loot.roll_rarity(m.level, rng)] if rng.randf() < GameData.tune("drop_chance") else [])
	for rar in drops:
		var slot: String = Loot.SLOTS[rng.randi() % 3]
		var it := Loot.make_item(str(c.get("class", "warrior")), slot, m.level, rar, rng)
		if c.bag.size() >= int(GameData.tune("bag_slots")):
			var price: int = int(it.ilvl) * 8 * (int(rar) + 1)
			c.gold = int(c.gold) + price
			log_line.emit("Bag full: sold %s for %s." % [it.name, gold_text(price)], UIKit.MUTED)
			continue
		c.bag.append(it)
		log_line.emit("You receive loot: [%s]" % it.name, Loot.color(it))
		if Loot.score(it) > Loot.score(c.equip.get(slot, {})):
			log_line.emit("Better than your %s: press B to equip it." % slot, Color("#a8ffc8"))
	while not at_cap() and int(c.xp) >= xp_needed():
		_level_up()
	if at_cap():
		c.xp = 0
	_dirty = true
	gear_changed.emit()
	if not drops.is_empty():
		GameState.save_character()


func _level_up() -> void:
	c.xp = int(c.xp) - xp_needed()
	c.level = level() + 1
	var s := stats()
	hp = s.max_hp
	if float(cls.get("resStart", 0)) > 0.0:
		res = s.res_max
	var fresh := ""
	for id in ability_ids():
		if int(GameData.abilities[id].level) == level():
			fresh = str(GameData.abilities[id].name)
	CombatFx.pillar(fx_parent, player.global_position)
	leveled.emit(level(), fresh)
	GameState.save_character()


## Put on an item from the bag (what was worn goes into the bag).
func equip(index: int) -> void:
	if index < 0 or index >= c.bag.size():
		return
	var it: Dictionary = c.bag[index]
	var slot: String = it.get("slot", "weapon")
	var old = c.equip.get(slot, {})
	c.bag.remove_at(index)
	if typeof(old) == TYPE_DICTIONARY and not old.is_empty():
		c.bag.insert(index, old)
	c.equip[slot] = it
	var s := stats()
	hp = minf(hp, s.max_hp)
	gear_changed.emit()
	GameState.save_character()


static func gold_text(copper: int) -> String:
	return "%d gold" % copper


# ---------------------------------------------------------------- every frame

func _process(delta: float) -> void:
	gcd = maxf(0.0, gcd - delta)
	for id in cds.keys():
		cds[id] = maxf(0.0, float(cds[id]) - delta)
	combat_t += delta
	fury_t = maxf(0.0, fury_t - delta)
	player.in_combat = in_combat() or _valid_target() != null
	if not in_combat():
		momentum = 0
	if not alive:
		dead_t += delta
		return
	var s := stats()
	match resource_name():
		"mana":
			res += s.res_max * GameData.tune("mana_regen") * s.regen * delta
		"focus":
			res += GameData.tune("focus_regen") * s.regen * delta
		"rage":
			if not in_combat():
				res -= GameData.tune("rage_decay") * delta
	res = clampf(res, 0.0, s.res_max)
	if not in_combat():
		hp = minf(s.max_hp, hp + s.max_hp * GameData.tune("out_of_combat_regen") * s.regen * delta)
	if not cast.is_empty():
		if player.is_moving():
			_end_cast(true)
			_fail("Interrupted")
		else:
			cast.t = float(cast.t) + delta
			if float(cast.t) >= float(cast.total):
				var id: String = cast.id
				var tgt: Monster = cast.target
				_end_cast()
				var a: Dictionary = GameData.abilities[id]
				if tgt and (not is_instance_valid(tgt) or tgt.is_dead()):
					_fail("Target is gone")
				elif tgt and _dist(tgt) > float(a.range) + tgt.size() + 2.0:
					_fail("Out of range")
				elif res < cost_of(id):
					_fail("Not enough %s" % resource_name())
				else:
					_resolve(id, tgt)
	_auto_attack(delta)
	if target and is_instance_valid(target) and target.is_dead():
		set_target(null)
	_save_t += delta
	if _dirty and _save_t > GameData.tune("save_every"):
		_save_t = 0.0
		_dirty = false
		GameState.save_character()


## interrupted: the cast didn't finish, so its wind-up stops too.
func _end_cast(interrupted: bool = false) -> void:
	if cast.is_empty():
		return
	if interrupted and not _cast_move.is_empty():
		player.cancel_move()
	if interrupted:
		_cast_move = {}
	cast = {}
	player.set_casting(false)
	cast_ended.emit()


## 0..1 through the current cast, or -1 when not casting.
func cast_progress() -> float:
	if cast.is_empty():
		return -1.0
	return clampf(float(cast.t) / float(cast.total), 0.0, 1.0)
