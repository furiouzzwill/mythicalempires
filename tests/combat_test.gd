extends SceneTree
## Each class fights the Valorian Fields wolves by itself (FightPilot) and must win: kills,
## experience, a level-up, loot, death and rising again, and the save file.
##   godot --headless --fixed-fps 60 --path . -s res://tests/combat_test.gd

var fails := 0


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	var save := ProjectSettings.globalize_path("user://characters.json")
	DirAccess.remove_absolute(save)
	for cls in ["warrior", "mage", "ranger"]:
		await _fight(cls)
		await _every_ability(cls)
	await _death_and_rise()
	DirAccess.remove_absolute(save)
	print("RESULT: %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	quit(fails)


func _world(cls: String, race: String = "valoria") -> Node3D:
	var gs := root.get_node("GameState")
	gs.character = {"name": "Test" + cls.capitalize(), "side": "good", "race": race, "sex": "male",
		"class": cls, "level": 1, "city": "Valoria"}
	var world: Node3D = load("res://scenes/valoria.tscn").instantiate()
	root.add_child(world)
	return world


func _fight(cls: String) -> void:
	var world := _world(cls)
	for i in 20:
		await physics_frame
	var hero = world.hero
	var player = world.player
	check(world.monsters.monsters.size() == 12, "%s: 12 monsters in Valorian Fields" % cls)
	var camp: Vector2 = world.CAMPS.valoria_wolves[0]
	player.global_position = Vector3(camp.x + 26.0, world.terrain.height(camp.x + 26.0, camp.y) + 0.5, camp.y)
	var pilot = load("res://scripts/combat/fight_pilot.gd").new(hero)
	pilot.max_kills = 4
	world.add_child(pilot)
	var used := {}
	var deaths := 0
	var frames := 0
	var top_momentum := 0
	var acted := false
	hero.died.connect(func(): deaths += 1)
	hero.ability_used.connect(func(id): used[id] = true)
	while pilot.kills < 4 and frames < 60 * 150:
		await physics_frame
		frames += 1
		top_momentum = maxi(top_momentum, hero.momentum)
		acted = acted or player.is_acting()
	var c: Dictionary = hero.c
	print("     %s: %d kills in %.0f s, level %d, %d xp, %d gold, %d items, %d deaths, hp %d/%d, used %s" % [
		cls, pilot.kills, frames / 60.0, hero.level(), int(c.xp), int(c.gold), c.bag.size(), deaths,
		int(hero.hp), int(hero.stats().max_hp), used.keys()])
	check(pilot.kills >= 4, "%s: killed 4 wolves" % cls)
	check(hero.level() >= 2, "%s: reached level 2" % cls)
	check(int(c.gold) > 0, "%s: looted gold" % cls)
	check(used.size() >= 1, "%s: used abilities in a real fight" % cls)
	if cls == "mage":
		check(player.model != null and player.model.scene_file_path.contains("valorian_male_mage")
			and player.animator != null and player.animator.has_move("fireball_cast"), "mage: robed mage body with its spell animations")
		check(acted, "mage: spells play their animations")
	if cls == "warrior":
		check(player.animator != null and player.weapon != null, "warrior: animated, axe in hand")
		check(acted, "warrior: swings play their animations")
		check(top_momentum >= 3, "warrior: Momentum builds on one enemy (reached %d)" % top_momentum)
		# the weapon in hand follows the one equipped: its own model, or the nearest material made
		for want in [["Mace", "Worn", "warrior_mace_worn_v01"], ["Sword", "Runed", "warrior_sword_worn_v01"],
				["Axe", "Worn", "warrior_axe_worn_v01"]]:
			c.bag.append({"id": "test_%s_%s" % [want[0], want[1]], "slot": "weapon", "rar": 0, "ilvl": 1,
				"name": "%s %s" % [want[1], want[0]], "base": want[0], "mat": want[1], "dmg": 1.0})
			hero.equip(c.bag.size() - 1)
			await process_frame
			var shown: String = str(player.weapon.name) if player.weapon else "none"
			check(shown == want[2], "warrior: equipping a %s %s shows %s (got %s)" % [want[1], want[0], want[2], shown])
	# equip: anything in the bag can be worn and the old piece goes back in the bag
	if not c.bag.is_empty():
		var it: Dictionary = c.bag[0]
		var before: int = c.bag.size()
		hero.equip(0)
		check(c.equip[it.slot] == it and c.bag.size() <= before, "%s: equipped %s" % [cls, it.name])
	var saved = JSON.parse_string(FileAccess.get_file_as_string("user://characters.json"))
	var mine: Array = saved.characters.filter(func(x): return x.name == c.name) if saved else []
	check(mine.size() == 1 and int(mine[0].level) == hero.level(), "%s: progress saved (level %s)" % [cls, mine[0].level if mine.size() else "?"])
	pilot.queue_free()
	player.use_autopilot = false
	world.queue_free()
	await process_frame


## At level 5 with a full bar, every ability of the class does what it says.
func _every_ability(cls: String) -> void:
	var world := _world(cls)
	for i in 20:
		await physics_frame
	var hero = world.hero
	var player = world.player
	hero.c.level = 10
	var boar = null
	for m in world.monsters.monsters:
		if m.type == "boar":
			boar = m
			break
	var ids: Array = hero.ability_ids()
	for slot in ids.size():
		var id: String = ids[slot]
		var a: Dictionary = root.get_node("GameData").abilities[id]
		# stand at a fitting distance from a fresh boar
		boar._respawn()
		var gap := 3.0
		if a.has("minRange"):
			gap = float(a.minRange) + 4.0
		elif a.target in ["enemy", "at_target"] and float(a.range) > 10.0:
			gap = 14.0
		var at: Vector3 = boar.position + Vector3(gap, 0, 0)
		player.global_position = Vector3(at.x, world.terrain.height(at.x, at.z) + 0.2, at.z)
		player.velocity = Vector3.ZERO
		for i in 6:
			await physics_frame
		hero.set_target(boar)
		hero.gcd = 0.0
		hero.cds.clear()
		hero.res = hero.stats().res_max
		hero.hp = hero.stats().max_hp * 0.5
		hero.fury_t = 0.0
		if a.has("below"):
			boar.hp = boar.max_hp * 0.15
		var hp_before: float = hero.hp
		var boar_before: float = boar.hp
		var pos_before: Vector3 = player.global_position
		hero.use_ability(slot)
		for i in 150:
			await physics_frame
		var moved: float = Vector2(player.global_position.x - pos_before.x, player.global_position.z - pos_before.z).length()
		var ok := false
		var what := ""
		match str(a.target):
			"self":
				if a.has("heal"):
					ok = hero.hp > hp_before + 1.0
					what = "healed %d -> %d" % [hp_before, hero.hp]
				elif a.has("duration"):
					ok = hero.fury_t > 0.0 and hero.cost_of("heroic_strike") < float(root.get_node("GameData").abilities.heroic_strike.cost)
					what = "%.1f s of fury left, Crushing Blow costs %d" % [hero.fury_t, hero.cost_of("heroic_strike")]
				else:
					ok = moved > 5.0
					what = "moved %.1f m" % moved
			_:
				ok = boar.hp < boar_before or boar.is_dead()
				what = "boar %d -> %d hp" % [boar_before, boar.hp]
				if a.has("bleed"):
					ok = ok and (boar.bleed_left(hero) > 0.0 or boar.is_dead())
					what += ", bleeding %.1f s" % boar.bleed_left(hero)
		if id == "charge":
			var gap_after: float = hero._dist(boar)
			ok = ok and moved > 3.0 and (gap_after < 4.5 or boar.is_dead())
			what += ", leapt %.1f m and landed %.1f m from it" % [moved, gap_after]
		check(ok, "%s: %s (%s)" % [cls, a.name, what])
	if cls == "warrior":
		# Leaping Strike gets you in; it mustn't kill a level 1 wolf by itself, even at level 10
		# on a crit with Battle Fury up and Momentum full
		var gd = root.get_node("GameData")
		var s: Dictionary = hero.stats()
		var worst: float = s.power * float(gd.abilities.charge.coef) * s.ability * 1.1 * GameData_tune("crit_mult") \
			* (1.0 + float(gd.abilities.battle_fury.damage)) \
			* (1.0 + float(gd.classes.warrior.passive.perStack) * float(gd.classes.warrior.passive.max))
		var wolf_hp: float = roundf((GameData_tune("mob_hp_base") + GameData_tune("mob_hp_per_level")) * float(gd.monsters.wolf.hp))
		check(worst < wolf_hp, "Leaping Strike can't one-shot a level 1 wolf (biggest hit %d, wolf %d hp)" % [worst, wolf_hp])
	world.queue_free()
	await process_frame


## Stand in the boar camp at level 1 with no gear and let the wolves and boars win.
func _death_and_rise() -> void:
	var world := _world("mage")
	for i in 20:
		await physics_frame
	var hero = world.hero
	var player = world.player
	hero.c.equip = {"weapon": {}, "armor": {}, "trinket": {}}
	var camp: Vector2 = world.CAMPS.valoria_wolves[0]
	# pull every wolf at once
	for m in world.monsters.monsters:
		if m.type == "wolf":
			m.hurt(1.0, hero)
	player.global_position = Vector3(camp.x, world.terrain.height(camp.x, camp.y) + 0.5, camp.y)
	var frames := 0
	while hero.alive and frames < 60 * 90:
		await physics_frame
		frames += 1
	check(not hero.alive, "the pack kills a bare level 1 mage (%.0f s)" % (frames / 60.0))
	check(world.hud.combat._death.visible, "the death screen shows")
	check(not hero.can_rise(), "can't rise straight away")
	for i in int(60 * GameData_tune("respawn_delay")) + 10:
		await physics_frame
	check(hero.can_rise(), "can rise after the delay")
	hero.rise()
	await physics_frame
	check(hero.alive and hero.hp >= hero.stats().max_hp - 1.0, "risen with full health")
	check(player.global_position.distance_to(Vector3(0, player.global_position.y, 22)) < 1.0, "risen at the south gate")
	for i in 60 * 20:
		await physics_frame
	var chasing := 0
	for m in world.monsters.monsters:
		if m.state == 2:  # Monster.State.CHASE
			chasing += 1
	check(chasing == 0, "the wolves gave up and went home (%d still chasing)" % chasing)
	check(not world.hud.combat._death.visible, "the death screen is gone")
	world.queue_free()
	await process_frame


func GameData_tune(k: String) -> float:
	return root.get_node("GameData").tune(k)
