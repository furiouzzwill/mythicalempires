extends SceneTree
## End-to-end check of the gameplay layer in Valoria: people and their quests, monsters,
## fighting, loot, levels, dying, the HUD windows and saving.
##   godot --headless --path . -s res://tests/gameplay_test.gd

var fails := 0
var checks := 0
var gp
var hero: Node
var scene: Node


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL ", what)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func seconds(s: float) -> void:
	await create_timer(s).timeout


func _initialize() -> void:
	hero = root.get_node("Hero")
	var gs := root.get_node("GameState")
	gs.character = {"name": "Testa", "side": "good", "race": "valoria", "sex": "female", "class": "warrior", "level": 1, "city": "Valoria"}
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress/testa.json"))
	scene = load("res://scenes/valoria_gameplay.tscn").instantiate()
	root.add_child(scene)
	await frames(3)
	gp = scene.gameplay
	await _people()
	await _minimap()
	await _first_quests()
	await _fighting()
	await _farm_quests()
	await _den_and_city()
	await _city()
	await _casting()
	await _carry_and_aim()
	await _dwarf_kits()
	await _dying()
	await _warrior_kit()
	await _ending()
	await _windows()
	await _saving()
	check(checks > 80, "the whole run happened")
	print("RESULT: %s (%d checks)" % ["PASS" if fails == 0 else "%d FAILED" % fails, checks])
	quit(fails)


## The minimap over Valoria: Tobin's "!" beside the farm, names and quest marks kept off the
## overhead view (but still seen by the main camera), and the tracker tucked under the map.
func _minimap() -> void:
	var mm = gp.hud.minimap
	check(mm != null and not mm.indoors, "Valoria has a minimap looking down on it")
	if mm == null:
		return
	await frames(2)
	var tobin := false
	for m in mm.markers():
		if m.kind == "npc" and m.id == "tobin" and m.mark == "!":
			tobin = true
	check(tobin, "Tobin's ! is on the minimap")
	var plate: Label3D = gp.npcs["tobin"].find_children("*", "Label3D", true, false)[0]
	check(plate.layers == mm.LABEL_LAYER and mm._cam.cull_mask & mm.LABEL_LAYER == 0, "names stay off the overhead view")
	check(gp.player.camera().cull_mask & mm.LABEL_LAYER != 0, "the main camera still sees them")
	check(gp.hud._tracker.offset_top > mm.offset_bottom, "the quest tracker sits under the minimap")
	check(mm._vp.get_texture() != null and mm._vp.size == Vector2i(256, 256), "the overhead view renders")
	# the big map on M
	var wm = gp.hud.world_map
	check(wm != null and not wm.visible, "the big map starts closed")
	gp.hud.toggle_map()
	await frames(2)
	check(wm.visible and wm._picture.texture != null, "M opens the big map with its overhead picture")
	check(wm.bounds.size.x >= 800.0, "it covers all of Valoria's land: %s" % wm.bounds)
	var kinds := {}
	for m in wm.markers():
		kinds[m.kind] = kinds.get(m.kind, 0) + 1
		if m.kind == "player":
			check(Rect2(Vector2.ZERO, Vector2(wm.MAP_PX, wm.MAP_PX)).has_point(m.at), "you're on the map at %s" % m.at)
	check(kinds.get("camp", 0) >= 3 and kinds.get("place", 0) >= 3 and kinds.get("npc", 0) >= 5, "camps, places and people are on it: %s" % kinds)
	var names: Array = wm.markers().filter(func(m) -> bool: return m.kind == "camp").map(func(m) -> String: return m.label)
	check(names.has("Grey Wolf"), "camps say what lives there: %s" % [names])
	check(not names.any(func(n: String) -> bool: return n.begins_with("Old Greymane")), "Old Greymane's den isn't on it before his quest")
	var before: float = wm.zoom_level()
	wm.zoom(1)
	check(wm.zoom_level() > before and wm.pan.x <= 0.0 and wm.pan.y <= 0.0, "it zooms in, staying over the map")
	wm.zoom(-1)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	gp.hud._input(esc)
	check(not wm.visible, "Esc closes it")
	await _character_window()


## The character window on C: the hero on their little stage, what they wear, the stats, and
## taking gear off and putting it back on from the bags.
func _character_window() -> void:
	var cw = gp.hud.character
	check(cw != null and not cw.visible, "the character window starts closed")
	var c := InputEventKey.new()
	c.keycode = KEY_C
	c.pressed = true
	gp.hud._unhandled_input(c)
	await frames(2)
	check(cw.visible, "C opens the character window")
	check(cw._name.text == hero.char_name and cw._sub.text.contains("Valorian"), "it names the hero: %s, %s" % [cw._name.text, cw._sub.text])
	check(cw._body != null and cw._vp.own_world_3d, "the hero stands on their own little stage")
	check(cw._cam.position.z > 2.0 and cw._cam.position.y > 0.5, "the camera frames them head to toe: %s" % cw._cam.position)
	var weapon = hero.equip.weapon
	check(weapon is Dictionary and cw._rows.weapon.name.text == weapon.name, "the weapon worn is shown: %s" % cw._rows.weapon.name.text)
	var labels: Array = cw.stat_lines().map(func(l: Array) -> String: return l[0])
	check(labels.has("Health") and labels.has("Rage") and labels.has("Armor") and labels.has("Experience") and labels.has("Money"), "the stats are all there: %s" % [labels])
	var hp_line: Array = cw.stat_lines().filter(func(l: Array) -> bool: return l[0] == "Health")[0]
	check(int(hp_line[1]) == int(hero.stats().max_hp), "health matches the hero's: %s" % hp_line[1])
	# take the weapon off from the window, and wear it again from the bags
	var power_before: float = hero.stats().power
	cw._take_off("weapon")
	check(not (hero.equip.weapon is Dictionary) and hero.stats().power < power_before, "clicking the weapon takes it off (power %.1f -> %.1f)" % [power_before, hero.stats().power])
	check(cw._rows.weapon.name.text == "Nothing" and cw._rows.weapon.cell.empty, "and the window shows the empty hand")
	var at := -1
	for i in hero.bag.size():
		if hero.bag[i] is Dictionary and hero.bag[i].get("name", "") == weapon.name:
			at = i
	check(at >= 0 and hero.equip_from_bag(at), "it went into the bags, and can be worn again")
	check(cw._rows.weapon.name.text == weapon.name and is_equal_approx(hero.stats().power, power_before), "the window keeps up")
	gp.hud._unhandled_input(c)
	check(not cw.visible, "C again closes it")


## The warrior's eight abilities on the bar with their icons, Momentum, Battle Fury, the
## bleed and the finisher.
func _warrior_kit() -> void:
	var c = gp.combat
	check(c.ability_ids().size() == 8, "the warrior has 8 abilities: %s" % [c.ability_ids()])
	check(gp.hud._slots.size() == 9 and gp.hud._slots[8].key == "9", "8 ability slots and the food slot on 9")
	check(gp.hud._slots.slice(0, 8).all(func(sl) -> bool: return sl.icon != null), "every warrior slot has its painted icon")
	var dummy = null
	for m in scene.get_tree().get_nodes_in_group("monsters"):
		if m.kind == "practice_dummy":
			dummy = m
	gp.move_player({"pos": dummy.global_position + Vector3(-2.5, 0, 0), "yaw": 0.0})
	await frames(2)
	c.select(dummy)
	check(c.momentum == 0 and is_equal_approx(c.damage_mult(), 1.0), "Momentum starts at nothing")
	for i in 7:
		var roll: Array = c._roll(1.0, false)
		c._deal(dummy, roll[0], roll[1])
	check(c.momentum == 5 and is_equal_approx(c.damage_mult(), 1.2), "Momentum stacks to 5 on one target (+20%%): %d" % c.momentum)
	c.clear_target()
	check(c.momentum == 0, "changing target starts Momentum over")
	c.select(dummy)
	c.fury_t = 5.0
	check(c.cost_of("heroic_strike") == 13.0 and is_equal_approx(c.damage_mult(), 1.3), "Battle Fury halves costs and adds 30%% damage")
	c.fury_t = 0.0
	hero.res = 100.0
	c.gcd = 0.0
	c._resolve("rend", dummy)
	check(dummy.bleed_left() > 10.0, "Rending Cut leaves the target bleeding: %.1f s" % dummy.bleed_left())
	var lv: int = hero.level
	hero.level = 7
	var wolf = _nearest("grey_wolf")
	gp.move_player({"pos": wolf.global_position + Vector3(-2.0, 0, 0), "yaw": 0.0})
	await frames(2)
	c.select(wolf)
	c.gcd = 0.0
	hero.res = 100.0
	var errors: Array = []
	c.error.connect(func(t: String) -> void: errors.append(t))
	check(not c.use_ability(6) and errors.size() > 0 and "under 20%" in str(errors[-1]), "Headsman's Chop needs the enemy under 20%%: %s" % [errors])
	hero.level = lv
	c.clear_target()
	await seconds(0.5)


func _people() -> void:
	for id in ["tobin", "marta", "brenn", "vance", "bram"]:
		check(gp.npcs.has(id), "person placed: " + id)
	check(hero.level == 1 and hero.equip.weapon != null and hero.equip.armor == null, "fresh hero: level 1, a worn weapon, plain clothes")
	check(hero.equip.weapon.name == "Worn Sword", "warrior starts with a Worn Sword: %s" % hero.equip.weapon.name)
	check(hero.marker_for("tobin") == "!", "Tobin has a quest at the start")
	check(hero.marker_for("brenn") == "", "Brenn has nothing yet")
	var p: Vector3 = gp.player.global_position
	check(Vector2(p.x, p.z).distance_to(Vector2(31.5, 112.5)) < 2.0, "the hero starts at Brightmeadow Farm: %s" % p)
	var bram: Vector3 = gp.npcs.bram.global_position
	check(bram.x < -9.0 and bram.x > -16.5 and bram.z > 18.0 and bram.z < 27.0, "Bram stands inside the smithy: %s" % bram)
	var monsters := root.get_tree().get_nodes_in_group("monsters")
	check(monsters.size() == 21, "wolves, boars and two practice dummies (Old Greymane waits for quest 5): %d" % monsters.size())
	for id in ["willa", "oswin"]:
		check(gp.npcs.has(id), "person placed: " + id)


func _first_quests() -> void:
	# walk up to Tobin and press F
	gp.move_player({"pos": gp.npcs.tobin.global_position + Vector3(-2.0, 0, 0), "yaw": 0.0})
	await frames(3)
	await process_frame
	await process_frame
	gp.valoria.interactor.use()
	await frames(2)
	check(gp.hud.is_dialog_open(), "F on Tobin opens the dialogue")
	gp.hud._accept("q1")
	check(hero.quest_state("q1") == "complete", "quest 1 taken and ready for Brenn")
	check(not gp.hud.is_dialog_open(), "the dialogue closes when Tobin has nothing more")
	await frames(1)
	check(gp.npcs.brenn._marker.visible and gp.npcs.brenn._marker.text == "?", "Brenn shows a gold ?")
	gp.hud.open_dialog(gp.npcs.brenn)
	gp.hud._complete("q1")
	check(hero.quest_state("q1") == "done", "quest 1 handed in")
	check(hero.xp == 55, "50 XP plus the Valorian 10%%: %d" % hero.xp)
	check(gp.hud.is_dialog_open() and hero.quest_state("q2") == "available", "Brenn goes straight on to quest 2")
	gp.hud._accept("q2")
	for q in ["q3", "q4"]:
		check(hero.quest_state(q) == "available", q + " opens after quest 1")
	check(hero.accept("q4"), "Marta's pelts quest")
	check(hero.quest_state("q6") == "unavailable", "quest 6 waits")
	check(gp.hud._tracker_rows.size() == 2, "the tracker lists two quests: %d" % gp.hud._tracker_rows.size())


func _nearest(kind: String):
	var best = null
	for m in root.get_tree().get_nodes_in_group("monsters"):
		if m.kind == kind and m.is_alive() and not m.is_evading() and (best == null or m.global_position.distance_to(gp.player.global_position) < best.global_position.distance_to(gp.player.global_position)):
			best = m
	return best


func _fighting() -> void:
	gp.move_player({"pos": Vector3(80, 0, 106), "yaw": -1.57})
	await frames(5)
	var wolf = _nearest("grey_wolf")
	check(wolf != null and wolf.level >= 1 and wolf.level <= 2, "a level 1-2 wolf in the pasture")
	var hp0: float = wolf.max_hp
	wolf.global_position = gp.player.global_position + Vector3(2.0, 0, 0)
	await frames(10)
	check(wolf.in_combat(), "a wolf that close attacks on its own")
	check(gp.combat.in_combat(), "the hero is in combat")
	gp.combat.select(wolf)
	var xp0: int = hero.xp
	var copper0: int = hero.copper
	Engine.time_scale = 4.0
	var t := 0.0
	while wolf.is_alive() and t < 40.0:
		await physics_frame
		t += 1.0 / 60.0 * Engine.time_scale
		if hero.res >= 25.0 and gp.combat.gcd <= 0.0:
			gp.combat.use_ability(0)  # Heroic Strike
	Engine.time_scale = 1.0
	await frames(2)
	check(not wolf.is_alive(), "auto-attack and Heroic Strike kill the wolf (%.0f hp) in %.1f s" % [hp0, t])
	check(hero.hp < hero.stats().max_hp, "the wolf bit back")
	check(hero.xp > xp0, "experience for the kill: +%d" % (hero.xp - xp0))
	check(hero.copper > copper0, "copper from the kill")
	check(hero.progress("q2")[0] == 1, "quest 2 counts the wolf")
	check(gp.combat.target != wolf, "the dead wolf is no longer the target")
	# the rest of the pack, quickly
	for i in 5:
		var w = _nearest("grey_wolf")
		w.take_damage(9999.0, false)
		await frames(1)
	check(hero.quest_state("q2") == "complete", "six wolves: quest 2 complete")
	# Tab picks the nearest living wolf
	gp.combat.tab_target()
	check(gp.combat.target != null and gp.combat.target.kind == "grey_wolf", "Tab targets a wolf")
	gp.combat.clear_target()
	# leash: lead one too far and it goes home
	var w2 = _nearest("grey_wolf")
	w2.engage()
	gp.move_player({"pos": Vector3(w2.home.x - 60.0, 0, w2.home.z), "yaw": 0.0})
	w2.global_position = gp.player.global_position + Vector3(6, 0, 0)
	await frames(3)
	check(w2.is_evading(), "a wolf led too far from home gives up")
	await seconds(1.0)
	check(w2.hp == w2.max_hp or w2.is_evading(), "and heals on the way home")


func _farm_quests() -> void:
	gp.move_player({"pos": Vector3(60, 0, 112), "yaw": 0.0})
	await frames(5)
	gp.hud.open_dialog(gp.npcs.brenn)
	gp.hud._complete("q2")
	check(hero.quest_state("q2") == "done", "quest 2 handed in")
	check(hero.count_item("brightmeadow_loaf") == 5, "five Brightmeadow Loaves")
	check(hero.level == 2, "level 2 after quest 2: level %d, %d xp" % [hero.level, hero.xp])
	# the sheep
	hero.accept("q3")
	await frames(2)
	var sheep := []
	for id in gp.objects:
		if gp.objects[id].def.kind == "sheep":
			sheep.append(gp.objects[id])
	check(sheep.size() == 4 and sheep.all(func(s) -> bool: return s.visible and s.is_in_group("interactable")), "four sheep to find")
	for s in sheep:
		s.interact()
	await frames(2)
	check(hero.quest_state("q3") == "complete", "four sheep home")
	check(not sheep[0].is_in_group("interactable"), "a sheep sent home can't be used again")
	gp.hud.open_dialog(gp.npcs.tobin)
	gp.hud._complete("q3")
	check(hero.quest_state("q3") == "done", "quest 3 handed in")
	check(hero.quest_state("q6") == "available", "Tobin's boar quest opens at level 2 after the sheep")
	# the pelts and a choice of armor (some may have dropped in the fight already)
	hero.add_item("wolf_pelt", 5)
	var pelts: int = hero.count_item("wolf_pelt")
	check(hero.quest_state("q4") == "complete", "five pelts complete quest 4")
	check(not hero.turn_in("q4"), "can't hand in quest 4 without picking a reward")
	check(hero.turn_in("q4", 1), "picking the Hawk armor")
	check(hero.count_item("wolf_pelt") == pelts - 5, "Marta takes five pelts")
	var idx := -1
	for i in hero.bag.size():
		if hero.bag[i].has("slot") and hero.bag[i].slot == "armor":
			idx = i
	check(idx >= 0 and hero.bag[idx].name == "Worn Mail of the Hawk" and hero.bag[idx].rar == 1, "Worn Mail of the Hawk in the bag")
	var armor0: float = hero.stats().armor
	gp.combat.use_bag_item(idx)
	check(hero.equip.armor != null and hero.stats().armor > armor0, "clicking it in the bags puts it on")


func _den_and_city() -> void:
	gp.hud.open_dialog(gp.npcs.brenn)
	check(hero.quest_state("q5") == "available", "Brenn's den quest")
	gp.hud._accept("q5")
	await frames(2)
	var gm := root.get_tree().get_nodes_in_group("monsters").filter(func(m) -> bool: return m.kind == "old_greymane")
	check(gm.size() == 1 and gm[0].is_elite() and gm[0].level == 3, "Old Greymane prowls once quest 5 is taken")
	var shard = gp.objects.den_shard
	check(shard.visible and shard.is_in_group("interactable"), "the shard glows in the den")
	shard.interact()
	await frames(1)
	check(hero.count_item("violet_shard") == 1 and hero.quest_state("q5") == "complete", "the shard taken: quest 5 complete")
	check(not shard.visible, "the shard is gone from the den")
	hero.turn_in("q5")
	check(hero.count_item("violet_shard") == 0, "Brenn keeps the shard for now")
	for q in ["q7", "q8", "greymane"]:
		check(hero.quest_state(q) == "available", q + " opens after the den")
	hero.accept("q8")
	check(hero.count_item("violet_shard") == 1 and hero.quest_state("q8") == "complete", "Brenn hands over the shard for the Captain")
	check(hero.marker_for("vance") == "?", "Captain Vance waits with a ?")
	# into the city: discovering Valoria
	var xp0: int = hero.xp
	var lv0: int = hero.level
	gp.move_player({"pos": Vector3(0, 0, 20), "yaw": 0.0})
	await seconds(0.7)
	check(hero.explored.has("valoria") and (hero.xp > xp0 or hero.level > lv0), "50 XP for finding Valoria")
	hero.turn_in("q8")
	check(hero.quest_state("q8") == "done" and hero.count_item("violet_shard") == 0, "the shard delivered to Vance")
	# monsters don't follow you into the city
	var w = _nearest("grey_wolf")
	w.engage()
	await frames(2)
	check(w.is_evading(), "a wolf gives up at the city walls")


func _city() -> void:
	# quest 7: tusks to Bram, then quest 9 at the dummies
	hero.accept("q7")
	hero.add_item("thornback_tusk", 6)
	check(hero.quest_state("q7") == "complete", "six tusks")
	gp.hud.open_dialog(gp.npcs.bram)
	gp.hud._complete("q7")
	check(hero.quest_state("q7") == "done", "Bram takes the tusks")
	check(hero.quest_state("q9") == "available", "Bram's dummy quest opens")
	gp.hud._accept("q9")
	var oak := -1
	for i in hero.bag.size():
		if hero.bag[i].has("slot") and hero.bag[i].name.begins_with("Oak Sword"):
			oak = i
	check(oak >= 0, "Bram hands over an Oak Sword")
	gp.combat.use_bag_item(oak)
	check(hero.equip.weapon.name.begins_with("Oak Sword"), "and it goes on")
	var dummy = null
	for m in root.get_tree().get_nodes_in_group("monsters"):
		if m.kind == "practice_dummy":
			dummy = m
	check(dummy != null, "a practice dummy in the gate yard")
	gp.move_player({"pos": dummy.global_position + Vector3(-9.0, 0, 0), "yaw": 0.0})
	await frames(3)
	gp.combat.select(dummy)
	hero.res = 100.0
	check(gp.combat.use_ability(1), "Charge at the dummy")
	await seconds(1.2)
	hero.res = 100.0
	gp.combat.gcd = 0.0
	check(gp.combat.use_ability(0), "Heroic Strike on the dummy")
	gp.combat.gcd = 0.0
	hero.res = 100.0
	check(gp.combat.use_ability(2), "Whirlwind by the dummy")
	await frames(2)
	check(hero.quest_state("q9") == "complete", "three abilities on the dummies: quest 9 complete %s" % [hero.progress("q9")])
	check(dummy.is_alive() and dummy.hp == dummy.max_hp, "dummies never fall")
	check(not gp.combat.in_combat(), "dummies don't fight back")
	hero.turn_in("q9")
	# quest 10: the Captain sends you to Oswin
	check(hero.quest_state("q10") == "available" and hero.marker_for("vance") == "!", "the Captain has more for you")
	hero.accept("q10")
	check(hero.marker_for("oswin") == "?", "Oswin waits with a ?")
	var ale0: int = hero.count_item("gilded_lion_ale")
	hero.turn_in("q10")
	check(hero.count_item("gilded_lion_ale") == ale0 + 1, "an ale from Oswin")
	# Willa: the satchel and the supplies, and the ring in the well
	var slots0: int = hero.bag_slots
	check(hero.accept("q11"), "Willa's supplies")
	check(hero.bag_slots == slots0 + 6 and hero.count_item("watch_supplies") == 1, "a 6-slot satchel and the crate")
	hero.abandon("q11")
	hero.accept("q11")
	check(hero.bag_slots == slots0 + 6, "the satchel only once")
	hero.accept("wishing_well")
	await frames(2)
	var well = gp.objects.wishing_well
	check(well.visible and well.is_in_group("interactable"), "something glints in the well")
	well.interact()
	check(hero.quest_state("wishing_well") == "complete", "Willa's ring found")
	var pots: int = hero.count_item("minor_healing_potion")
	hero.turn_in("wishing_well")
	check(hero.count_item("minor_healing_potion") == pots + 3, "three potions from Willa")
	hero.turn_in("q11")
	check(hero.quest_state("q11") == "done" and hero.count_item("watch_supplies") == 0, "the crate goes to Brenn")
	# buying and selling
	hero.add_copper(100)
	var c0: int = hero.copper
	gp.hud.open_dialog(gp.npcs.willa)
	gp.hud._show_shop()
	check(gp.hud.is_shop_open() and gp.hud._bags.visible, "Willa's shop opens with the bags")
	var loaves: int = hero.count_item("brightmeadow_loaf")
	check(hero.buy(gp.npcs.willa.def.vendor.sells[0]) and hero.copper == c0 - 5 and hero.count_item("brightmeadow_loaf") == loaves + 1, "buying a loaf for 5 copper")
	var g := -1
	for i in hero.bag.size():
		if hero.bag[i].has("slot"):
			g = i
	var c1: int = hero.copper
	if g >= 0:
		gp.hud._on_bag_click(g)
		check(hero.copper > c1, "clicking gear in the bags sells it while the shop is open")
	gp.hud.close_dialog()
	gp.hud.toggle_bags()


func _casting() -> void:
	hero.cls = "mage"
	hero.refill()
	gp.move_player({"pos": Vector3(-50, 0, 120), "yaw": 1.57})
	await frames(3)
	var boar = _nearest("thornback_boar")
	boar.global_position = gp.player.global_position + Vector3(-12.0, 0, 0)
	await frames(3)
	check(not boar.in_combat(), "boars leave you alone until hit")
	gp.combat.select(boar)
	gp.combat.gcd = 0.0
	gp.combat.auto_t = 99.0  # keep the wand quiet for this check
	check(gp.combat.use_ability(0) and not gp.combat.cast.is_empty(), "Fireball starts a cast")
	var hp0: float = boar.hp
	await seconds(1.9)
	check(gp.combat.cast.is_empty(), "the cast finishes")
	await seconds(0.8)
	check(boar.hp < hp0 or not boar.is_alive(), "the fireball lands: %.0f -> %.0f" % [hp0, boar.hp])
	check(boar.in_combat() or not boar.is_alive(), "a boar that's hit fights back")
	check(gp.combat.use_ability(1), "Ice Lance is instant")
	await seconds(0.6)
	check(boar._slow > 0.0 or not boar.is_alive(), "Ice Lance slows")
	gp.combat.gcd = 0.0
	check(gp.combat.use_ability(2), "Frost Nova")
	check(gp.combat.cds.get("frost_nova", 0.0) > 0.0, "Frost Nova goes on cooldown")
	check(not gp.combat.use_ability(3), "Blink waits for level 5")
	boar.take_damage(9999.0, false)
	hero.cls = "warrior"
	hero.refill()
	gp.combat.clear_target()


## Out of a fight the warrior's weapon rides on his back; it comes to hand when he fights
## (not just for picking a target) and goes back a few seconds after. The ranger turns side-on
## so his arrows go at the target, standing or on the run, and each arrow leaves the bow when
## the string's let go, not as the draw starts.
func _carry_and_aim() -> void:
	var c = gp.combat
	var p = gp.player
	var sk := func() -> Skeleton3D: return p.model.find_children("*", "Skeleton3D", true, false)[0]
	c.clear_target()
	gp.move_player({"pos": Vector3(-50, 0, 120), "yaw": 1.57})
	var waited := 0.0
	while c.in_combat() and waited < 20.0:  # anything still chasing gives up first
		await seconds(0.5)
		waited += 0.5
	await seconds(c.SHEATHE_AFTER + 0.5)
	check(sk.call().get_node_or_null("BackWeapon") != null and sk.call().get_node_or_null("RightHandWeapon") == null,
		"out of a fight the warrior's sword is on his back")
	var boar = _nearest("thornback_boar")
	boar.global_position = p.global_position + Vector3(-14.0, 0, 0)
	c.select(boar)
	await frames(10)
	check(sk.call().get_node_or_null("BackWeapon") != null, "picking a target doesn't draw it")
	boar.global_position = p.global_position + Vector3(-2.0, 0, 0)
	c.auto_t = 0.0
	await frames(10)
	check(sk.call().get_node_or_null("RightHandWeapon") != null and sk.call().get_node_or_null("BackWeapon") == null,
		"swinging at it brings the sword to hand")
	boar.take_damage(9999.0, false)
	c.clear_target()
	await seconds(1.0)
	check(sk.call().get_node_or_null("RightHandWeapon") != null, "still in hand just after the fight")
	await seconds(c.SHEATHE_AFTER)
	check(sk.call().get_node_or_null("BackWeapon") != null, "and back on his back a few seconds later")

	# the ranger
	var gs := root.get_node("GameState")
	hero.cls = "ranger"
	hero.refill()
	gs.character["class"] = "ranger"
	p.set_model(gs.build_body(gs.character))
	p.set_weapon(hero.equip.get("weapon", {}))
	await frames(3)
	check(sk.call().get_node_or_null("BackWeapon") != null, "the ranger's bow is on his back out of a fight")
	var dummy = _nearest("thornback_boar")
	dummy.global_position = p.global_position + Vector3(0, 0, 14.0)
	dummy.max_hp = 50000.0
	dummy.hp = 50000.0
	c.select(dummy)
	c.auto_t = 0.0
	var hp0: float = dummy.hp
	await frames(2)
	check(sk.call().get_node_or_null("LeftHandWeapon") != null, "shooting brings the bow to his left hand")
	await seconds(0.3)
	check(dummy.hp == hp0 and _arrows() == 0, "no arrow yet while he draws (%d in the air)" % _arrows())
	await seconds(0.5)
	var off := _shot_angle(p, dummy)
	check(absf(off) < 15.0, "at full draw the arrow points at the target (%.0f degrees off)" % off)
	await seconds(0.5)
	check(_arrows() > 0 or dummy.hp < hp0, "the arrow leaves the bow on the release")
	# on the run towards it: the legs face the way he runs, the shoulders turn side-on
	c.auto_t = 99.0
	await seconds(1.0)
	p.use_autopilot = true
	p.autopilot = Vector3(0, 0, 1)
	await frames(10)
	c.gcd = 0.0
	hero.res = 100.0
	check(c.use_ability(1), "Quick Shot on the move")
	await seconds(0.6)
	var run_off := _shot_angle(p, dummy)
	check(absf(run_off) < 25.0, "running at it, the shot still points at the target (%.0f degrees off)" % run_off)
	p.autopilot = Vector3.ZERO
	p.use_autopilot = false
	dummy.take_damage(99999.0, false)
	c.clear_target()
	hero.cls = "warrior"
	gs.character["class"] = "warrior"
	p.set_model(gs.build_body(gs.character))
	p.set_weapon(hero.equip.get("weapon", {}))
	hero.refill()
	await frames(3)


## Dwarves play each class their own way: a hammer-and-shield Warrior with a Grudge, the
## Crossbowman and the Runesmith, none of them sharing an ability with the Valorian classes.
func _dwarf_kits() -> void:
	var c = gp.combat
	var p = gp.player
	var gs := root.get_node("GameState")
	var data := root.get_node("GameData")
	var keep := {"race": hero.race, "cls": hero.cls, "level": hero.level}
	for cls in ["warrior", "ranger", "mage"]:
		var mine: Array = data.class_for("thalindor", cls).abilities
		var theirs: Array = data.class_for("valoria", cls).abilities
		check(mine.size() == theirs.size() and mine.all(func(id) -> bool: return not id in theirs),
			"the dwarf %s has %d abilities of their own: %s" % [cls, mine.size(), mine])
	check(data.class_for("thalindor", "ranger").name == "Crossbowman" and data.class_for("thalindor", "mage").name == "Runesmith"
		and data.class_for("valoria", "ranger").name == "Ranger", "dwarves play the Crossbowman and the Runesmith")
	hero.race = "thalindor"
	gs.character["race"] = "thalindor"
	hero.level = 10
	gp.move_player({"pos": KIT_SPOT, "yaw": 0.0})
	await frames(3)
	var o: Vector3 = p.global_position

	# ---- the Warrior
	await _be(gs, p, "warrior")
	var a = await _mob(o + Vector3(2.2, 0, 0))
	c.select(a)
	check(_use(c, 0) and c._sunder.has(a) and a.hp < a.max_hp, "Hammer Blow hurts and sunders")
	check(_use(c, 2) and a._stun > 1.5, "Shield Bash stuns")
	c.grudge = 0
	for i in 3:
		c.take_hit(a, 5.0)
	check(c.grudge == 3, "every hit taken is a Grudge (%d)" % c.grudge)
	_use(c, 0)
	check(c.grudge == 0, "the next ability spends the Grudge")
	var ahead = await _mob(o + Vector3(4.0, 0, 0.5))
	var behind = await _mob(o + Vector3(-4.0, 0, 0))
	p.face_point(ahead.global_position)
	check(_use(c, 3) and ahead._slow > 0.0 and behind._slow == 0.0, "Shockwave slows what's in front, not behind")
	hero.hp = float(hero.stats().max_hp)
	var hp0: float = hero.hp
	c.take_hit(a, 60.0)
	var plain: float = hp0 - hero.hp
	hero.hp = hp0
	check(_use(c, 4), "Stoneform")
	c.take_hit(a, 60.0)
	check(hp0 - hero.hp < plain * 0.7, "Stoneform takes the edge off: %.0f instead of %.0f" % [hp0 - hero.hp, plain])
	hero.hp = float(hero.stats().max_hp) * 0.3
	var low: float = hero.hp
	check(_use(c, 5), "Hearty Ale")
	c.take_hit(a, 5.0)
	await seconds(2.0)
	check(hero.hp > low + float(hero.stats().max_hp) * 0.05 and not c._hots.is_empty(), "the ale heals over time, through a hit")
	var full_hit := await _damage_by(c, 6, true)
	var low_hit := await _damage_by(c, 6, false)
	check(low_hit > full_hit * 1.4, "Avenging Blow hits harder when he's hurt: %.0f against %.0f" % [low_hit, full_hit])
	hero.refill()
	check(_use(c, 7), "Wrath of the Mountain")
	var ahp: float = a.hp
	c.take_hit(a, 40.0)
	check(a.hp < ahp - 10.0, "an enemy that hits him takes it back (%.0f)" % (ahp - a.hp))
	var end = await _mob(o + Vector3(12.0, 0, 0))
	var mid = await _mob(o + Vector3(6.0, 0, 0.4))
	c.select(end)
	c.cds.clear()
	check(_use(c, 1), "Shield Rush")
	await seconds(1.0)
	check(mid._stun > 0.0 and end._stun > 0.0, "Shield Rush knocks down everything on the way and the target")

	# ---- the Crossbowman
	await _be(gs, p, "ranger")
	check(p.weapon != null and String(p.weapon.name) == "StandInCrossbow", "the Crossbowman carries a crossbow (%s)" % (p.weapon.name if p.weapon else "none"))
	var t = await _mob(o + Vector3(10.0, 0, 0))
	var back = await _mob(o + Vector3(15.0, 0, 0.3))
	c.select(t)
	check(_use(c, 0), "Piercing Bolt")
	await seconds(1.6)
	check(t.hp < t.max_hp and back.hp < back.max_hp, "the bolt goes through into the one behind (%.0f %.0f, %s %s)" % [t.max_hp - t.hp, back.max_hp - back.hp, t.global_position - o, back.global_position - o])
	check(p.weapon != null and "fore" in p.weapon.get_parent(), "shooting brings the crossbow up to the shoulder")
	var near = await _mob(o + Vector3(10.0, 0, 2.5))
	check(_use(c, 1), "Blackpowder Bolt")
	await seconds(1.6)
	check(near.hp < near.max_hp, "the blast catches the one beside it")
	check(_use(c, 2) and c._ground.size() == 1, "Iron Trap is set")
	var walker = await _mob(o + Vector3(8.0, 0, 8.0))
	walker._root = 0.0
	walker.global_position = o
	await frames(3)
	check(walker._root > 2.0 and c._ground.is_empty(), "the first one to step on it is caught")
	check(_use(c, 3), "Rapid Reload")
	c.auto_t = 0.0
	await frames(2)
	check(c.auto_t < 1.6, "Rapid Reload shoots twice as often (next in %.1f s)" % c.auto_t)

	# ---- the Runesmith
	await _be(gs, p, "mage")
	check(p.weapon != null and String(p.weapon.name) == "warrior_mace_worn_v01", "the Runesmith carries a hammer")
	var r1 = await _mob(o + Vector3(9.0, 0, 0))
	var r2 = await _mob(o + Vector3(9.0, 0, 4.0))
	c.select(r1)
	check(_use(c, 0), "Lightning Rune")
	await seconds(1.2)
	check(r1.hp < r1.max_hp and r2.hp < r2.max_hp, "the lightning jumps to the next enemy")
	r1.hp = r1.max_hp
	check(_use(c, 1) and not c.cast.is_empty(), "Rune of Fire is cast")
	await seconds(1.3)
	check(c._ground.size() == 1, "the rune burns on the ground")
	await seconds(2.2)
	check(r1.hp < r1.max_hp, "enemies on it burn")
	check(_use(c, 2) and c.shield > 0.0, "Rune of Warding")
	var whp: float = hero.hp
	c.take_hit(r1, 30.0)
	check(is_equal_approx(hero.hp, whp), "the ward soaks up the hit")
	r1._stun = 0.0
	check(_use(c, 3), "Thunder Hammer")
	await seconds(1.0)
	check(r1._stun > 0.5, "the hammer stuns")

	_park_mobs()
	c.attackers.clear()
	c.clear_target()
	c.buffs.clear()
	c.shield = 0.0
	hero.race = keep.race
	gs.character["race"] = keep.race
	hero.level = keep.level
	await _be(gs, p, keep.cls)
	await seconds(0.5)


## Play as a class (the current race), with a full bar and nothing on cooldown.
const KIT_SPOT := Vector3(-46, 0, 128)


func _be(gs, p, cls: String) -> void:
	_park_mobs()
	gp.move_player({"pos": KIT_SPOT, "yaw": 0.0})  # back where the class's checks start (a rush moves him)
	gp.combat.clear_target()
	hero.cls = cls
	gs.character["class"] = cls
	p.set_model(gs.build_body(gs.character))
	p.set_weapon(hero.equip.get("weapon", {}))
	hero.refill()
	gp.combat.cds.clear()
	await frames(3)


## Moves the kit checks' monsters well out of the way and lets them be used again.
func _park_mobs() -> void:
	var i := 0
	for m in get_nodes_in_group("monsters"):
		if m.has_meta("kit_test"):
			m.remove_meta("kit_test")
			var far: Vector3 = gp.player.global_position + Vector3(250.0, 0, i * 6.0)
			m.global_position = Vector3(far.x, gp.ground(far.x, far.z), far.z)
			m.home = m.global_position
			m.camp_center = m.global_position
			m.state = m.IDLE
			m._root = 999.0
			gp.combat.attackers.erase(m)
			i += 1


## A tough monster held in place at a spot, for the kit checks.
func _mob(at: Vector3):
	for m in get_nodes_in_group("monsters"):
		if m.is_alive() and not m.is_dummy() and not m.has_meta("kit_test") and m.kind in ["thornback_boar", "grey_wolf"]:
			m.set_meta("kit_test", true)
			m.global_position = Vector3(at.x, gp.ground(at.x, at.z), at.z)
			m.home = m.global_position  # home is here now, so it doesn't leash off
			m.camp_center = m.global_position
			m.camp_radius = 0.0  # and it doesn't wander off the spot
			m.state = m.IDLE
			m._stun = 0.0
			m._slow = 0.0
			m.max_hp = 50000.0
			m.hp = 50000.0
			m._root = 999.0
			await frames(1)
			return m
	check(false, "a monster to test on")
	return null


## Use an ability right away: full resource, no global cooldown.
func _use(c, slot: int) -> bool:
	c.gcd = 0.0
	hero.res = float(hero.stats().res_max)
	return c.use_ability(slot)


## How much an ability takes off a fresh monster, at full health or nearly dead.
func _damage_by(c, slot: int, full: bool) -> float:
	var m = await _mob(gp.player.global_position + Vector3(0, 0, 2.2))
	c.select(m)
	c.cds.clear()
	hero.hp = float(hero.stats().max_hp) * (1.0 if full else 0.1)
	c.grudge = 0
	c._rng.seed = 7  # the same roll (and crit or not) both times
	var before: float = m.hp
	_use(c, slot)
	await frames(1)
	return before - m.hp


## Arrows in flight.
func _arrows() -> int:
	var n := 0
	for node in gp.world.get_children():
		if "to_pos" in node and "on_hit" in node:
			n += 1
	return n


## How far (degrees) the arrow on the string points from the target: string hand to bow hand.
func _shot_angle(p, m) -> float:
	var bow: Vector3 = p.hand_point("Left")
	var draw: Vector3 = p.hand_point("Right")
	var aim := bow - draw
	var want: Vector3 = m.global_position - p.global_position
	return rad_to_deg(wrapf(atan2(aim.x, aim.z) - atan2(want.x, want.z), -PI, PI))


func _dying() -> void:
	var w = _nearest("grey_wolf")
	gp.move_player({"pos": w.global_position + Vector3(1.5, 0, 0), "yaw": 0.0})
	hero.hp = 1.0
	w.engage()
	var t := 0.0
	while hero.alive and t < 6.0:
		await physics_frame
		t += 1.0 / 60.0
	check(not hero.alive, "the hero can die")
	check(gp.hud._death.visible, "the death screen shows")
	await seconds(0.3)
	check(w.is_evading() or not w.in_combat(), "monsters leave a dead hero")
	check(not gp.combat.can_release(), "a short wait before coming back")
	gp.combat.dead_t = 10.0
	gp.combat.release()
	await frames(2)
	check(hero.alive and hero.hp == hero.stats().max_hp, "back with full health")
	var p: Vector3 = gp.player.global_position
	check(Vector2(p.x, p.z).distance_to(Vector2(31.5, 112.5)) < 2.0, "back at Brightmeadow Farm")
	check(not gp.hud._death.visible, "the death screen closes")
	# food
	hero.hp = 20.0
	await seconds(5.5)
	var before: float = hero.hp
	var loaves: int = hero.count_item("brightmeadow_loaf")
	gp.combat.use_bag_item(gp.combat.first_consumable())
	check(hero.count_item("brightmeadow_loaf") == loaves - 1 and not gp.combat.hot.is_empty(), "eating a loaf")
	await seconds(1.0)
	check(hero.hp > before + 10.0, "the loaf heals over time: %.0f -> %.0f" % [before, hero.hp])


## The end of the Valorian zone (Grok's quests 12 and 13): the acolytes at the Miller's Ruin
## cast from range, Vessa calls her wolves at half health and drops the Sealed Orders, the
## arrow points up to the castle, and King Aldric takes the orders in his throne room.
func _ending() -> void:
	gp.combat.clear_target()
	hero.level = maxi(hero.level, 3)
	var none := true
	for m in get_nodes_in_group("monsters"):
		if m.kind in ["gloomspire_acolyte", "vessa"]:
			none = false
	check(none, "no acolytes at the Ruin before quest 12")
	check(hero.quest_state("q12") == "available" and hero.marker_for("vance") == "!", "the Captain sends you to the Miller's Ruin")
	hero.accept("q12")
	await frames(2)
	var acolytes := []
	var vessa = null
	for m in get_nodes_in_group("monsters"):
		if m.kind == "gloomspire_acolyte":
			acolytes.append(m)
		elif m.kind == "vessa":
			vessa = m
	check(acolytes.size() == 6 and vessa != null, "six acolytes and Vessa at the Ruin: %d" % acolytes.size())
	var ruin := Vector3(-130.0, 0, 215.0)  # MillersRuin.AT (the test can't name game classes that need the autoloads)
	check(vessa != null and Vector2(vessa.global_position.x - ruin.x, vessa.global_position.z - ruin.z).length() < 12.0, "Vessa by her altar")
	# an acolyte on the open side throws bolts from where it stands
	var a = acolytes[0]
	for m in acolytes:
		if m.global_position.z > a.global_position.z:
			a = m
	var out: Vector3 = a.global_position - ruin
	out.y = 0.0
	gp.move_player({"pos": a.global_position + out.normalized() * 10.0, "yaw": 0.0})
	hero.refill()
	await frames(3)
	var hp0: float = hero.hp
	var p0: Vector3 = a.global_position
	a.engage()
	await seconds(3.0)
	check(Vector2(a.global_position.x - p0.x, a.global_position.z - p0.z).length() < 0.5, "an acolyte keeps its distance and casts")
	check(hero.hp < hp0, "its shadow bolts hit: %d -> %d" % [hp0, hero.hp])
	for m in acolytes:
		m.take_damage(999999.0, false)
	await frames(2)
	check(hero.progress("q12")[0] == 6, "six acolytes down: %s" % [hero.progress("q12")])
	# Vessa calls two bound wolves when she's down past half, once
	hero.refill()
	vessa.engage()
	vessa.take_damage(vessa.max_hp * 0.55, false)
	await frames(2)
	var wolves := []
	for m in get_nodes_in_group("monsters"):
		if m.kind == "shadowbound_wolf" and m.is_alive():
			wolves.append(m)
	check(wolves.size() == 2 and wolves[0].in_combat(), "Vessa calls two wolves into the fight: %d" % wolves.size())
	vessa.take_damage(5.0, false)
	await frames(1)
	var again := 0
	for m in get_nodes_in_group("monsters"):
		if m.kind == "shadowbound_wolf" and m.is_alive():
			again += 1
	check(again == 2, "only once a fight")
	vessa.take_damage(999999.0, false)
	for w in wolves:
		w.take_damage(999999.0, false)
	await frames(2)
	check(hero.count_item("sealed_orders") == 1 and hero.quest_state("q12") == "complete", "Vessa drops the Sealed Orders")
	check(wolves[0]._respawn_t == INF, "her wolves don't come back")
	gp.combat.clear_target()
	# the orders go to the King
	hero.turn_in("q12")
	check(hero.quest_state("q13") == "available", "Vance sends you to the King")
	hero.accept("q13")
	check(hero.count_item("sealed_orders") == 1, "carrying the orders up to the castle")
	var aim: Vector3 = gp.hud.quest_target("q13")
	check(Vector2(aim.x, aim.z).distance_to(Vector2(0, -175)) < 1.0, "the arrow points up to the castle gate: %s" % aim)
	# a quest item still goes in with full bags
	var items = load("res://scripts/gameplay/items.gd")
	var fill := 0
	while hero.free_slots() > 0 and fill < 40:
		hero.add_gear(items.make_gear(hero.cls, "armor", 1, 0))
		fill += 1
	check(hero.add_item("sealed_orders", 1) == 1, "a quest item fits even in full bags")
	hero.remove_item("sealed_orders", 1)
	for i in range(hero.bag.size() - 1, -1, -1):
		if hero.bag[i].has("slot") and hero.free_slots() < 4:
			hero.destroy(i)
	# King Aldric in his throne room
	var throne: Node3D = load("res://scenes/throne_room.tscn").instantiate()
	root.add_child(throne)
	await frames(3)
	var tg = throne.gameplay
	check(tg != null and tg.npcs.has("aldric"), "King Aldric stands in the throne room with quests")
	check(throne.get_node_or_null("KingAldric") == null, "and only one of him")
	check(hero.marker_for("aldric") == "?", "a gold ? over the King")
	check(tg != null and tg.hud.quest_target("q13").distance_to(tg.npcs.aldric.global_position) < 0.1, "the arrow points to him inside")
	var gear0 := 0
	for it in hero.bag:
		if it.has("slot"):
			gear0 += 1
	check(hero.turn_in("q13", 0), "handing the King the orders")
	var gear1 := 0
	for it in hero.bag:
		if it.has("slot"):
			gear1 += 1
	check(hero.quest_state("q13") == "done" and hero.count_item("sealed_orders") == 0 and gear1 == gear0 + 1, "he keeps the orders and gives a reward")
	throne.queue_free()
	await frames(3)


func _windows() -> void:
	gp.hud.toggle_quest_log()
	await frames(2)
	check(gp.hud._log.visible and gp.hud._log_list.get_child_count() > 0, "the quest log opens with quests in it")
	gp.hud.toggle_quest_log()
	gp.hud.toggle_bags()
	await frames(2)
	check(gp.hud._bags.visible and gp.hud._bag_grid.get_child_count() == hero.bag_slots, "the bags show every slot")
	gp.hud.toggle_bags()
	hero.accept("greymane")
	hero.abandon("greymane")
	check(hero.quest_state("greymane") == "available", "abandoning puts the quest back")


func _saving() -> void:
	gp.save_now()
	var lv: int = hero.level
	var xp: int = hero.xp
	var done: Array = hero.quests.keys().filter(func(k) -> bool: return hero.quests[k].state == "done")
	var armor: String = hero.equip.armor.name
	hero.level = 1
	hero.quests = {}
	hero.begin(root.get_node("GameState").current(), false)
	check(hero.level == lv and hero.xp == xp, "level and XP come back from the save")
	check(done.all(func(k) -> bool: return hero.quest_state(k) == "done"), "finished quests come back")
	check(hero.equip.armor != null and hero.equip.armor.name == armor, "worn gear comes back")
	check(hero.saved_spot.has("pos"), "the spot is saved")
