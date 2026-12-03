class_name FightPilot
extends Node
## Plays the hero by itself for tests, screenshots and recorded clips: picks the nearest
## monster, opens with what reaches (Charge, Fireball...), closes to the class's range and uses
## its abilities as they come ready, big cooldowns first.
##   godot --path . scenes/valoria.tscn -- --view=wolves --fight
## Stops after max_kills kills (0 = never).

var hero: HeroCombat
var player: Player
var max_kills := 0
var kills := 0
var _t := 0.0


func _init(h: HeroCombat) -> void:
	hero = h
	player = h.player


func _ready() -> void:
	hero.field.monster_died.connect(_on_died)


func _on_died(_m: Monster, credit: Array) -> void:
	if credit.has(hero):
		kills += 1


## Ability slots, longest cooldown first, then dearest first; a nearly dead target gets the
## quick instant finisher instead of a slow cast.
func _order(t: Monster) -> Array:
	var ids := hero.ability_ids()
	var slots := range(ids.size())
	var finish := t.hp < t.max_hp * 0.3
	slots.sort_custom(func(a, b):
		var x: Dictionary = GameData.abilities[ids[a]]
		var y: Dictionary = GameData.abilities[ids[b]]
		if float(x.cd) != float(y.cd):
			return float(x.cd) > float(y.cd)
		if finish and float(x.cast) != float(y.cast):
			return float(x.cast) < float(y.cast)
		return float(x.cost) > float(y.cost)
	)
	return slots


func _physics_process(delta: float) -> void:
	if max_kills > 0 and kills >= max_kills:
		player.use_autopilot = false
		set_physics_process(false)
		return
	player.use_autopilot = true
	player.autopilot = Vector3.ZERO
	if not hero.alive:
		if hero.can_rise():
			hero.rise()
		return
	var t := hero._valid_target()
	if t == null:
		var near := hero.field.living_near(player.global_position, 60.0)
		if near.is_empty():
			return
		hero.set_target(near[0])
		t = near[0]
	var to := t.position - player.global_position
	to.y = 0
	var dist := to.length()
	if not hero.cast.is_empty() or player.is_dashing():
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		for i in _order(t):
			if _try(i, dist, t):
				return
	var want := float(hero.cls.auto.range) * 0.8 if hero.cls.auto.kind == "melee" else 18.0
	if dist > want + t.size():
		player.autopilot = to.normalized()


func _try(slot: int, dist: float, t: Monster) -> bool:
	var id: String = hero.ability_ids()[slot]
	var a: Dictionary = GameData.abilities[id]
	if hero.level() < int(a.level) or hero.cooldown_left(id) > 0.0 or hero.res < hero.cost_of(id):
		return false
	if float(a.cast) > 0.0 and player.is_moving():
		return false  # stop first (it does, a frame later) rather than be told to stand still
	match str(a.target):
		"enemy", "at_target":
			if dist > float(a.range) + t.size() or dist < float(a.get("minRange", 0.0)):
				return false
			if a.has("below") and t.hp > t.max_hp * float(a.below):
				return false
			if a.has("bleed") and t.bleed_left(hero) > 3.0:
				return false
		"around":
			if dist > float(a.radius) + t.size() - 0.5:
				return false
		"self":
			if id == "battle_fury":
				pass  # pop it whenever there's a fight
			elif id != "last_stand" or hero.hp > hero.stats().max_hp * 0.4:
				return false  # no hopping about; heal only when low
	hero.use_ability(slot)
	return true
