class_name Monster
extends Node3D
## A monster in the fields: wanders its camp, notices the hero within its aggro range (if it's
## the attacking kind), chases, bites, gives up and goes home when led too far, and comes back
## a while after it's killed.
##
## It walks on the terrain's height rather than through physics, so it never snags on fences
## and costs almost nothing when far away. The body is the creature's Meshy model when there
## is one (assets/creatures/<model>/<model>_v01.glb with idle/walk/run/attack/die clips),
## otherwise a stand-in from CreatureBody.

signal died(m: Monster)

enum { IDLE, WANDER, CHASE, RETURN, DEAD }

const SLEEP_DISTANCE := 160.0
const CREATURE_PATH := "res://assets/creatures/%s/%s_v%02d.glb"

var kind := ""
var def: Dictionary = {}
var level := 1
var max_hp := 50.0
var hp := 50.0
var home := Vector3.ZERO
var camp_center := Vector3.ZERO
var camp_radius := 8.0
var state := IDLE
var gameplay: Gameplay

var _ground: Callable
var _body: Node3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _clips := {}
var _plate: Label3D
var _wander_to := Vector3.ZERO
var _wait := 0.0
var _attack_t := 0.0
var _phase := 0.0
var _t := 0.0
var _stun := 0.0
var _root := 0.0
var _slow := 0.0
var _slow_amt := 0.0
var _respawn_t := 0.0
var _rng := RandomNumberGenerator.new()
var _engaged := false
var _lunge := 0.0
var _hit_flash := 0.0
## A bleed from Rending Cut: {"per": damage a tick, "t": till the next tick, "left": seconds}.
var _bleed := {}
const BLEED_EVERY := 2.0
## Called up in the middle of a fight by another monster (Vessa's wolves): gone for good
## once it dies or the fight ends, instead of coming back.
var summoned := false
var _called := false  # this fight's adds are out ("calls" in the zone file)
var _clear := false   # a clear line to the hero for a ranged attack
var _clear_t := 0.0


func setup(id: String, at: Vector3, center: Vector3, radius: float, gp: Gameplay, ground: Callable) -> void:
	kind = id
	def = FieldsData.monster(id)
	gameplay = gp
	_ground = ground
	camp_center = center
	camp_radius = radius
	home = at
	_rng.randomize()
	add_to_group("monsters")
	_roll_level()
	_build_body()
	_build_plate()
	global_position = Vector3(at.x, _ground.call(at.x, at.z), at.z)
	rotation.y = _rng.randf_range(-PI, PI)
	_wait = _rng.randf_range(0.5, 4.0)


func _roll_level() -> void:
	var lv: Array = def.get("levels", [1, 1])
	level = _rng.randi_range(int(lv[0]), int(lv[1]))
	max_hp = roundf((FieldsData.tune("mob_hp_base") + FieldsData.tune("mob_hp_per_level") * level) * float(def.get("hp", 1.0)))
	hp = max_hp


func display_name() -> String:
	return str(def.get("name", kind.capitalize()))


func size() -> float:
	return float(def.get("size", 1.0))


## How far from its middle a hit can land (for ranges).
func radius() -> float:
	return 0.55 * size()


func is_elite() -> bool:
	return bool(def.get("elite", false))


## Practice dummies: they take hits, show the numbers, and never fight back or fall.
func is_dummy() -> bool:
	return bool(def.get("dummy", false))


func is_alive() -> bool:
	return state != DEAD


func is_evading() -> bool:
	return state == RETURN


func is_aggressive() -> bool:
	return float(def.get("aggro", 0.0)) > 0.0


func in_combat() -> bool:
	return state == CHASE


func damage() -> float:
	return (FieldsData.tune("mob_dmg_base") + FieldsData.tune("mob_dmg_per_level") * level) * float(def.get("dmg", 1.0))


## Where to aim bolts and arrows.
func aim_point() -> Vector3:
	return global_position + Vector3(0, float(def.get("aim", 0.7)) * size(), 0)


# ---------------------------------------------------------------- body

func _build_body() -> void:
	var slug: String = def.get("model", "")
	var scene: PackedScene = null
	for v in range(9, 0, -1):
		var path := CREATURE_PATH % [slug, slug, v]
		if slug != "" and ResourceLoader.exists(path):
			scene = load(path)
			break
	if scene:
		# the model goes in a pivot, lifted so its feet stand on the ground (Meshy models are
		# centred on their middle) and scaled by model_scale
		var model := scene.instantiate() as Node3D
		var k := float(def.get("model_scale", 1.0))
		var low_y := 0.0
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			low_y = minf(low_y, (mi as MeshInstance3D).get_aabb().position.y)
		model.scale = Vector3.ONE * k
		model.position.y = -low_y * k
		_body = Node3D.new()
		_body.add_child(model)
		var skels := model.find_children("*", "Skeleton3D", true, false)
		_skeleton = skels[0] if not skels.is_empty() else null
		_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _anim:
			_clips = pick_clips(_anim.get_animation_list())
			for key in ["idle", "walk", "run"]:
				if _clips.has(key):
					_anim.get_animation(_clips[key]).loop_mode = Animation.LOOP_LINEAR
	else:
		_body = CreatureBody.build(def.get("body", "wolf"), Color(str(def.get("color", "#8a8f96"))), {"bound": def.get("bound", false), "scars": def.get("scars", false), "glow": def.get("bolt", "#a868ff")})
	_body.scale = Vector3.ONE * size()
	add_child(_body)


## Which of a model's clips to use for idle, walk, run, attack and die. Meshy names them like
## "wolf_walk_forward" and "wolf_run_fight_forward"; sideways and backward ones are skipped,
## and calm walks are preferred over fighting ones.
static func pick_clips(names: PackedStringArray) -> Dictionary:
	var out := {}
	for key in ["idle", "walk", "run", "attack", "die"]:
		var best := ""
		var best_score := -99
		for n in names:
			var low := String(n).to_lower()
			var hit: bool = key in low or (key == "die" and "death" in low) or (key == "idle" and ("alert" in low or "breath" in low))
			if not hit:
				continue
			var score := 10
			for side in ["left", "right", "back"]:
				if side in low:
					score -= 5
			if key in ["walk", "idle"] and "fight" in low:
				score -= 2
			if score > best_score:
				best = n
				best_score = score
		if best != "":
			out[key] = best
	return out


func _build_plate() -> void:
	_plate = Label3D.new()
	_plate.font = UIKit.display(700)
	_plate.font_size = 34
	_plate.pixel_size = 0.004
	_plate.outline_size = 9
	_plate.outline_modulate = Color(0, 0, 0, 0.8)
	_plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plate.position.y = float(def.get("height", 1.55)) * size() + 0.25
	_plate.visible = false
	add_child(_plate)
	_refresh_plate()


func _refresh_plate() -> void:
	_plate.text = "%s%s" % [display_name(), "  (Elite)" if is_elite() else ""]
	_plate.modulate = Color("#ff8a5a") if (is_aggressive() or in_combat()) else Color("#ffe27a")


func set_targeted(on: bool) -> void:
	if _plate:
		_plate.visible = on and is_alive()


# ---------------------------------------------------------------- thinking

func _physics_process(delta: float) -> void:
	_t += delta
	_tick_bleed(delta)
	if is_dummy():
		_hit_flash = maxf(0.0, _hit_flash - delta)
		_body.rotation.x = sin(_hit_flash * 18.0) * _hit_flash * 0.5
		return
	if state == DEAD:
		_respawn_t -= delta
		if _respawn_t <= 0.0:
			_respawn()
		return
	var player := gameplay.player if gameplay else null
	if player == null:
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	if dist > SLEEP_DISTANCE and state != CHASE and state != RETURN:
		return
	_stun = maxf(0.0, _stun - delta)
	_root = maxf(0.0, _root - delta)
	_slow = maxf(0.0, _slow - delta)
	_attack_t = maxf(0.0, _attack_t - delta)
	_lunge = maxf(0.0, _lunge - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	var speed := float(def.get("speed", 5.0))
	if _slow > 0.0:
		speed *= 1.0 - _slow_amt
	var move := Vector3.ZERO
	match state:
		IDLE, WANDER:
			if is_aggressive() and Hero.alive and dist < _aggro_range() and not gameplay.is_safe(player.global_position):
				engage()
			elif state == IDLE:
				_wait -= delta
				if _wait <= 0.0:
					var a := _rng.randf_range(-PI, PI)
					var r := sqrt(_rng.randf()) * camp_radius
					_wander_to = camp_center + Vector3(cos(a) * r, 0, sin(a) * r)
					state = WANDER
			else:
				var d := _wander_to - global_position
				d.y = 0.0
				if d.length() < 0.6:
					state = IDLE
					_wait = _rng.randf_range(2.5, 7.0)
				else:
					move = d.normalized() * speed * 0.22
		CHASE:
			if not Hero.alive or gameplay.is_safe(player.global_position):
				_go_home()
			elif (global_position - home).length() > FieldsData.tune("leash") and dist > 4.0:
				_go_home()
			else:
				var reach := 1.4 * size() + 0.55
				# casters stop at their range, if nothing stands in the way, and throw bolts
				var ranged := float(def.get("ranged", 0.0))
				var cast := ranged > 0.0 and dist <= ranged and _clear_shot(player, delta)
				if not cast and dist > reach:
					if _stun <= 0.0 and _root <= 0.0:
						move = to_player.normalized() * speed
				elif _stun <= 0.0 and _attack_t <= 0.0:
					_attack_t = float(def.get("every", 2.0))
					if cast:
						_cast(player)
					else:
						_bite(player)
				if dist > 0.1:
					_face(to_player, delta, 10.0)
		RETURN:
			var d := home - global_position
			d.y = 0.0
			hp = minf(max_hp, hp + max_hp * delta * 0.5)
			if summoned:  # the fight's over: it fades back into the shadows
				_fade_out()
				return
			if d.length() < 0.8:
				hp = max_hp
				state = IDLE
				_wait = 1.0
				_called = false
				_refresh_plate()
			else:
				move = d.normalized() * speed * 1.2
	if _stun > 0.0 or (_root > 0.0 and state == CHASE):
		move = Vector3.ZERO
	if move.length() > 0.01:
		var next := global_position + move * delta
		next.y = _ground.call(next.x, next.z)
		global_position = next
		_phase += move.length() * delta * 2.4 / maxf(0.6, size())
		if state != CHASE:
			_face(move, delta, 6.0)
	else:
		global_position.y = _ground.call(global_position.x, global_position.z)
	_animate(move.length() / maxf(1.0, speed), delta)


func _aggro_range() -> float:
	var r := float(def.get("aggro", 0.0))
	# lower-level heroes get noticed from further away, higher ones from closer
	return clampf(r + (level - Hero.level) * 1.0, 3.0, r + 6.0)


func _face(dir: Vector3, delta: float, rate: float) -> void:
	var target := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target, clampf(rate * delta, 0.0, 1.0))


## Starts fighting the hero (seeing them, or being hit).
func engage() -> void:
	if state == DEAD or state == RETURN or is_dummy():
		return
	if state != CHASE:
		state = CHASE
		_attack_t = minf(_attack_t, 0.6)
		_engaged = true
		_refresh_plate()
		if gameplay:
			gameplay.monster_engaged(self)


func _go_home() -> void:
	state = RETURN
	_engaged = false
	_refresh_plate()
	if gameplay:
		gameplay.monster_left(self)


## Whether the hero can be hit from here: nothing solid (a wall, a hill) in between.
## Checked a few times a second.
func _clear_shot(player: Node3D, delta: float) -> bool:
	_clear_t -= delta
	if _clear_t > 0.0:
		return _clear
	_clear_t = 0.3
	var from := aim_point()
	var to := player.global_position + Vector3(0, 1.1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + (to - from) * 0.92)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	_clear = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return _clear


## A bolt of shadow (or whatever "bolt" colour the zone file gives) thrown at the hero. It
## hits where they are when it lands, for the same damage as a bite.
func _cast(player: Node3D) -> void:
	_lunge = 0.3
	if _anim and _clips.has("attack"):
		_anim.play(_clips.attack, 0.1)
	var col := Color(str(def.get("bolt", "#9a5cff")))
	var from := aim_point() + global_transform.basis.z * 0.5 * size()
	CombatFx.burst(get_parent(), from, col, 6, 0.4)
	var hero := player
	var aim := func() -> Vector3:
		return hero.global_position + Vector3(0, 1.1, 0) if is_instance_valid(hero) else from
	var land := func() -> void:
		if gameplay and is_instance_valid(hero) and Hero.alive:
			CombatFx.burst(hero.get_parent(), hero.global_position + Vector3(0, 1.1, 0), col, 8, 0.6)
			gameplay.combat.take_hit(self, damage())
	CombatFx.projectile(get_parent(), from, aim, col, 15.0, land, "bolt", 0.16 + 0.04 * size())


func _bite(player: Node3D) -> void:
	_lunge = 0.3
	if _anim and _clips.has("attack"):
		_anim.play(_clips.attack, 0.1)
	CombatFx.swish(get_parent(), global_position + Vector3(0, 0.75 * size(), 0) + global_transform.basis.z * 0.9 * size(), rotation.y - 0.7, Color("#ffe0c0"), 0.6 * size())
	if gameplay:
		gameplay.combat.take_hit(self, damage())


# ---------------------------------------------------------------- getting hurt

## ctl may hold "stun", "root", "slow" and "slow_for" seconds, and "dot" for a bleed tick.
func take_damage(amount: float, crit: bool, ctl: Dictionary = {}) -> void:
	if state == DEAD:
		return
	if state == RETURN:
		CombatFx.float_text(get_parent(), aim_point() + Vector3(0, 0.8, 0), "Evade", CombatFx.MISS)
		return
	if is_dummy():
		_hit_flash = 0.45
		CombatFx.float_text(get_parent(), aim_point() + Vector3(0, 1.0, 0), str(roundi(amount)), CombatFx.CRIT if crit else CombatFx.DAMAGE, crit)
		return
	hp -= amount
	_hit_flash = 0.15
	var col: Color = Color("#ff6a5a") if ctl.get("dot", false) else (CombatFx.CRIT if crit else CombatFx.DAMAGE)
	CombatFx.float_text(get_parent(), aim_point() + Vector3(0, 0.8 * size(), 0), str(roundi(amount)), col, crit)
	CombatFx.burst(get_parent(), aim_point(), Color("#ffe8c0") if not crit else CombatFx.CRIT, 5, 0.7)
	if ctl.has("stun"):
		_stun = maxf(_stun, float(ctl.stun))
	if ctl.has("root"):
		_root = maxf(_root, float(ctl.root))
	if ctl.has("slow"):
		_slow = maxf(_slow, float(ctl.get("slow_for", 4.0)))
		_slow_amt = float(ctl.slow)
	if hp <= 0.0:
		_die()
	else:
		engage()
		_maybe_call()


## A boss with "calls" ({"at": 0.5, "monster": "shadowbound_wolf", "n": 2, "say": "..."}) calls
## its adds once a fight, when its health drops to that share.
func _maybe_call() -> void:
	var c: Dictionary = def.get("calls", {})
	if c.is_empty() or _called or hp > max_hp * float(c.get("at", 0.5)) or gameplay == null:
		return
	_called = true
	if c.has("say"):
		CombatFx.float_text(get_parent(), aim_point() + Vector3(0, 1.4 * size(), 0), str(c.say), Color("#d8a8ff"), true)
	gameplay.call_adds(self, str(c.get("monster", "")), int(c.get("n", 1)))


## Bleed for total damage over seconds, a tick every two seconds (a fresh cut replaces the old).
func add_bleed(total: float, seconds: float) -> void:
	if state == DEAD:
		return
	var ticks := maxf(1.0, round(seconds / BLEED_EVERY))
	_bleed = {"per": total / ticks, "t": BLEED_EVERY, "left": seconds}


## Seconds of bleeding left (0 = none).
func bleed_left() -> float:
	return float(_bleed.get("left", 0.0))


func _tick_bleed(delta: float) -> void:
	if _bleed.is_empty():
		return
	if state == DEAD:
		_bleed = {}
		return
	_bleed.left = float(_bleed.left) - delta
	_bleed.t = float(_bleed.t) - delta
	if float(_bleed.t) <= 0.0:
		_bleed.t = BLEED_EVERY
		take_damage(float(_bleed.per), false, {"dot": true})
	if float(_bleed.left) <= 0.0:
		_bleed = {}


func _die() -> void:
	hp = 0.0
	_bleed = {}
	state = DEAD
	_plate.visible = false
	_respawn_t = float(def.get("respawn", FieldsData.tune("mob_respawn")))
	if summoned:
		_respawn_t = INF
		get_tree().create_timer(9.0).timeout.connect(queue_free)
	died.emit(self)
	if _anim and not _clips.has("die"):
		_anim.stop()
	if _anim and _clips.has("die"):
		_anim.play(_clips.die, 0.1)
		var t0 := create_tween()
		t0.tween_interval(6.0)
		t0.tween_property(_body, "position:y", -1.2 * size(), 2.0)
		return
	var t := create_tween()
	t.tween_property(_body, "rotation:z", PI / 2.0, 0.35).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(_body, "position:y", 0.25 * size(), 0.35)
	t.tween_interval(6.0)
	t.tween_property(_body, "position:y", -1.2 * size(), 2.0)


## A summoned add leaving when the fight ends.
func _fade_out() -> void:
	state = DEAD
	_plate.visible = false
	_respawn_t = INF
	if gameplay:
		gameplay.monster_left(self)
	CombatFx.burst(get_parent(), aim_point(), Color("#9a60ff"), 8, 0.8)
	var t := create_tween()
	t.tween_property(_body, "scale", Vector3.ONE * 0.01, 0.5)
	t.tween_callback(queue_free)


func _respawn() -> void:
	_called = false
	var a := _rng.randf_range(-PI, PI)
	var r := sqrt(_rng.randf()) * camp_radius
	home = camp_center + Vector3(cos(a) * r, 0, sin(a) * r)
	global_position = Vector3(home.x, _ground.call(home.x, home.z), home.z)
	_roll_level()
	_body.rotation = Vector3.ZERO
	_body.position = Vector3.ZERO
	_body.scale = Vector3.ONE * 0.01
	var t := create_tween()
	t.tween_property(_body, "scale", Vector3.ONE * size(), 0.6)
	state = IDLE
	_wait = 2.0
	_refresh_plate()


# ---------------------------------------------------------------- moving the body

func _animate(speed01: float, _delta: float) -> void:
	if _anim:
		var v := speed01 * float(def.get("speed", 5.0))
		var want := "idle"
		if speed01 > 0.6:
			want = "run"
		elif speed01 > 0.05:
			want = "walk"
		if want == "run" and not _clips.has("run"):
			want = "walk"
		if want == "walk" and not _clips.has("walk"):
			want = "idle"
		if _clips.has(want):
			if _anim.current_animation != _clips[want] and not (_lunge > 0.0 and _clips.has("attack") and _anim.current_animation == _clips.attack):
				_anim.play(_clips[want], 0.2)
			# match the legs to the ground speed (about 1.3 m/s walking, 6 m/s running)
			_anim.speed_scale = clampf(v / 1.3, 0.5, 1.8) if want == "walk" else (clampf(v / 6.0, 0.6, 1.6) if want == "run" else 1.0)
		elif _anim.is_playing():
			# no idle clip: stand in the model's resting pose
			_anim.stop()
			if _skeleton:
				_skeleton.reset_bone_poses()
		if not _clips.has("attack"):
			# no bite clip: lunge the whole body forward and dip it
			var k := sin(clampf(_lunge / 0.3, 0.0, 1.0) * PI)
			_body.position = Vector3(0, 0, k * 0.35 * size())
			_body.rotation.x = k * 0.12
		return
	CreatureBody.animate(_body, _phase, clampf(speed01 * 1.4, 0.0, 1.0), _t)
	var body := _body.get_node_or_null("Body") as Node3D
	if body:
		# lunge forward and dip the head on a bite
		var k := sin(clampf(_lunge / 0.3, 0.0, 1.0) * PI)
		body.position.z = k * 0.28
		body.rotation.x = k * 0.18
