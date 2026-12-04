extends Node3D
## Valoria with the gameplay layer on top: NPCs, quests, monsters and combat.
##
## For testing and screenshots: loads scenes/valoria.tscn (which attaches its own Gameplay)
## with a test hero. To just play, run the game from the character creator, or Valoria itself.
##
## Command-line options (after --):
##   --fresh                  start a new character's progress (ignores the save)
##   --class=mage             play a class (warrior, mage, ranger) with the test hero
##   --sex=female             ...as a woman
##   --at=x,z[,yaw]           start somewhere else
##   --tour=folder            stage a series of moments, save a screenshot of each, and quit:
##                            farm, dialog, fight, log, bags, den, captain, dummies, shop, tavern, smithy,
##                            boar (the warrior's full bar, Momentum and Battle Fury on a boar),
##                            weapon (a close look at the weapon in hand: a sword for a warrior,
##                            the staff or bow for the others), carry (the staff or bow on the back),
##                            ruin (the Miller's Ruin with its acolytes, quest 12), vessa (the
##                            fight with Vessa once she's called her wolves), king (quest 13
##                            taken, the arrow pointing up to the castle)
##   --only=a,b               with --tour: just these moments
##   --film=carry|archery     play a short scene for recording with --write-movie, then quit:
##                            carry (a warrior's sword on his back, drawn for a fight and put
##                            back after), archery (a ranger's bow on his back, then shooting a
##                            boar: auto shots, Quick Shot and Aimed Shot, side on)

const VALORIA := "res://scenes/valoria.tscn"
const TOUR := ["farm", "dialog", "fight", "log", "bags", "den", "captain", "dummies", "shop", "tavern", "smithy", "boar", "weapon", "carry", "ruin", "vessa", "king"]
const MAIN_PATH := ["q1", "q2", "q3", "q4", "q5", "q6", "q7", "q8"]

var world: Node3D
var gameplay: Gameplay


func _ready() -> void:
	var cls := arg("class")
	var sex := arg("sex")
	if cls != "" or sex != "" or GameState.character.is_empty():
		var c := GameState.current().duplicate()
		if cls != "":
			c["class"] = cls
		if sex in ["male", "female"]:
			c["sex"] = sex
		GameState.character = c
	var tour := arg("tour")
	Hero.begin(GameState.current(), arg("fresh") != "" or tour != "")
	var at := arg("at")
	if at != "":
		var b := at.split(",")
		GameState.spawn = {"pos": Vector3(float(b[0]), 0, float(b[1])), "yaw": float(b[2]) if b.size() > 2 else 0.0}
	elif GameState.spawn.is_empty():
		GameState.spawn = Hero.spawn_point()
	world = load(VALORIA).instantiate()
	add_child(world)
	gameplay = world.gameplay
	if tour != "":
		_tour(tour)
	elif arg("film") != "":
		_film(arg("film"))


static func arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--%s" % key:
			return "yes"
		if a.begins_with("--%s=" % key):
			return a.split("=", true, 1)[1]
	return ""


# ---------------------------------------------------------------- the screenshot tour

func _tour(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var only := arg("only")
	await get_tree().create_timer(2.5).timeout
	for step in TOUR:
		if only != "" and not step in only.split(","):
			continue
		await _stage(step)
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var path := "%s/%s.png" % [folder, step]
		get_viewport().get_texture().get_image().save_png(path)
		print("saved screenshot: ", path)
		gameplay.hud.close_dialog()
		gameplay.hud._log.visible = false
		gameplay.hud._bags.visible = false
	get_tree().quit()


# ---------------------------------------------------------------- short scenes to record

func _film(what: String) -> void:
	var gp := gameplay
	var p := gp.player
	gp.hud.visible = false
	await _wait(0.5)
	match what:
		"carry":
			_view(Vector3(76.0, 0, 103.0), -1.2, 3.6, -0.16)
			p.cam_yaw += 0.7  # behind his right shoulder
			await _wait(1.8)
			p.use_autopilot = true
			p.autopilot = Vector3(-sin(1.2), 0, -cos(1.2)) * 0.4  # a walk
			await _wait(2.0)
			p.autopilot = Vector3.ZERO
			await _wait(0.4)
			var wolf := _closest("grey_wolf")
			wolf.global_position = p.global_position + Vector3(-sin(1.2), 0, -cos(1.2)) * 2.6
			wolf.max_hp = 4000.0
			wolf.hp = 4000.0
			gp.combat.select(wolf)
			wolf.engage()
			p.cam_yaw += 0.9  # round to his side for the swings
			Hero.res = 60.0
			await _wait(1.2)
			gp.combat.use_ability(0)
			await _wait(2.6)
			wolf.take_damage(99999.0, false)
			gp.combat.clear_target()
			p.cam_yaw -= 1.3
			await _wait(4.4)
		"archery":
			Hero.level = 10
			_view(Vector3(76.0, 0, 103.0), -1.2, 3.4, -0.12)
			p.cam_yaw += 2.2  # his left side and back, where the bow rides
			await _wait(2.0)
			p.cam_yaw -= 0.75
			p.cam_distance = 7.5
			p.cam_pitch = -0.2
			var boar := _closest("thornback_boar")
			boar.global_position = p.global_position + Vector3(-sin(1.2), 0, -cos(1.2)) * 13.0
			boar.max_hp = 50000.0
			boar.hp = 50000.0
			gp.combat.select(boar)
			gp.combat.auto_t = 0.0
			await _wait(5.0)
			Hero.res = 100.0
			gp.combat.gcd = 0.0
			gp.combat.auto_t = 3.0
			gp.combat.use_ability(1)  # Quick Shot
			await _wait(1.8)
			Hero.res = 100.0
			gp.combat.gcd = 0.0
			gp.combat.auto_t = 4.0
			gp.combat.use_ability(0)  # Aimed Shot
			await _wait(3.6)
			boar.take_damage(99999.0, false)
			gp.combat.clear_target()
			await _wait(4.0)
	get_tree().quit()


func _closest(kind: String) -> Monster:
	var best: Monster = null
	var at := gameplay.player.global_position
	for m in get_tree().get_nodes_in_group("monsters"):
		if m.kind == kind and m.is_alive() and (best == null or m.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = m
	return best


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _view(pos: Vector3, yaw: float, dist: float, pitch: float) -> void:
	gameplay.move_player({"pos": pos, "yaw": yaw})
	var p := gameplay.player
	p.cam_distance = dist
	p.cam_pitch = pitch


## Takes and finishes quests straight away, to set up a later moment.
func _finish(ids: Array) -> void:
	for id in ids:
		if Hero.quest_state(id) == "done":
			continue
		if Hero.quest_state(id) == "available":
			Hero.accept(id)
		var objs: Array = FieldsData.quest(id).get("objectives", [])
		for i in objs.size():
			var o: Dictionary = objs[i]
			if o.get("type", "") == "collect":
				Hero.add_item(o.item, maxi(0, int(o.count) - Hero.count_item(o.item)))
			elif Hero.quests.has(id):
				Hero.quests[id].progress[i] = int(o.count)
		Hero.turn_in(id, 0)


func _stage(step: String) -> void:
	var gp := gameplay
	var p := gp.player
	match step:
		"farm":
			_view(Vector3(29.0, 0, 113.0), -1.75, 7.0, -0.22)
			await _wait(1.0)
		"dialog":
			_view(Vector3(35.4, 0, 114.4), -1.62, 4.0, -0.14)
			await _wait(0.6)
			gp.talk_to(gp.npcs.tobin)
		"fight":
			for q in ["q1"]:
				Hero.accept(q)
				Hero.turn_in(q)
			for q in ["q2", "q3", "q4"]:
				Hero.accept(q)
			Hero.notify_kill("grey_wolf")
			Hero.notify_kill("grey_wolf")
			Hero.add_item("wolf_pelt", 2)
			Hero.add_item("brightmeadow_loaf", 5)
			_view(Vector3(82.0, 0, 103.0), -1.2, 7.2, -0.3)
			await _wait(0.4)
			var best: Monster = null
			for m in get_tree().get_nodes_in_group("monsters"):
				if m.kind == "grey_wolf" and (best == null or m.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
					best = m
			best.global_position = p.global_position + Vector3(2.4, 0, -1.0)
			gp.combat.select(best)
			best.engage()
			Hero.res = 60.0
			await _wait(1.6)
			gp.combat.use_ability(0)
			await _wait(0.35)
		"log":
			gp.hud.toggle_quest_log()
		"bags":
			Hero.add_item("minor_healing_potion", 2)
			Hero.add_gear(Items.make_gear(Hero.cls, "armor", 2, 1, "hp"))
			Hero.add_gear(Items.make_gear(Hero.cls, "trinket", 3, 2, "crit", "Greymane Fang"))
			Hero.add_gear(Items.make_gear(Hero.cls, "weapon", 2, 0, "", "", 1))
			Hero.add_copper(137)
			gp.hud.toggle_bags()
		"den":
			for i in 6:
				Hero.notify_kill("grey_wolf")
			Hero.turn_in("q2")
			Hero.accept("q5")
			for m in get_tree().get_nodes_in_group("monsters"):
				if m.camp_center.distance_to(Vector3(131, 0, 66)) < 1.0:
					m.global_position = Vector3(140, 0, 60)  # keep the den wolves out of the way
			_view(Vector3(118.5, 0, 75.0), -0.93, 6.5, -0.25)
			await _wait(1.0)
		"captain":
			Hero.add_item("violet_shard", 1)
			Hero.turn_in("q5")
			Hero.accept("q8")
			_view(Vector3(-0.5, 0, 19.0), -2.54, 5.5, -0.12)
			await _wait(1.0)
		"dummies":
			_finish(MAIN_PATH)
			Hero.accept("q9")
			for i in Hero.bag.size():
				if Items.is_gear(Hero.bag[i]) and Hero.bag[i].name.begins_with("Oak"):
					Hero.equip_from_bag(i)
					break
			var dummy: Monster = null
			for m in get_tree().get_nodes_in_group("monsters"):
				if m.kind == "practice_dummy" and (dummy == null or m.global_position.z < dummy.global_position.z):
					dummy = m
			_view(dummy.global_position + Vector3(-2.6, 0, 0.4), -1.75, 5.0, -0.18)
			await _wait(0.5)
			gp.combat.select(dummy)
			Hero.res = 100.0
			gp.combat.use_ability(0)
			await _wait(1.3)
			Hero.res = 100.0
			gp.combat.use_ability(2)
			await _wait(0.25)
		"shop":
			_finish(MAIN_PATH)
			Hero.add_gear(Items.make_gear(Hero.cls, "armor", 2, 0, "", "", 1))
			_view(Vector3(11.6, 0, 7.4), -1.62, 3.4, -0.2)
			await _wait(0.6)
			gp.talk_to(gp.npcs.willa)
			gp.hud._show_shop()
		"smithy":
			_finish(["q1", "q2", "q3", "q5"])
			Hero.accept("q7")
			Hero.add_item("thornback_tusk", 6)
			_view(Vector3(-11.4, 0, 24.0), 0.5, 3.0, -0.12)
			await _wait(1.0)
		"boar":
			Hero.level = 10  # every ability open, to see the whole bar
			_view(Vector3(-62.0, 0, 112.0), -0.8, 6.0, -0.22)
			await _wait(0.4)
			var boar: Monster = null
			for m in get_tree().get_nodes_in_group("monsters"):
				if m.kind == "thornback_boar" and (boar == null or m.global_position.distance_to(p.global_position) < boar.global_position.distance_to(p.global_position)):
					boar = m
			boar.global_position = p.global_position + Vector3(1.4, 0, -2.0)
			boar.max_hp = 5000.0  # a tough one, so it's still standing for the picture
			boar.hp = 5000.0
			gp.combat.select(boar)
			boar.engage()
			Hero.res = 100.0
			gp.combat.use_ability(7)  # Battle Fury
			await _wait(1.6)
			for i in 3:
				Hero.res = 100.0
				gp.combat.gcd = 0.0
				gp.combat.use_ability([0, 2, 0][i])
				await _wait(1.1)
			gp.combat.gcd = 0.0
			Hero.res = 100.0
			gp.combat.use_ability(0)
			await _wait(0.45)
		"weapon":
			var wname: String = "Worn Sword" if Hero.cls == "warrior" else "Worn " + str(GameData.items.bases[Hero.cls].weapon[0])
			Hero.add_gear(Items.make_gear(Hero.cls, "weapon", 1, 0, "", wname))
			for i in Hero.bag.size():
				if Items.is_gear(Hero.bag[i]) and Hero.bag[i].name == wname:
					Hero.equip_from_bag(i)
					break
			gp.combat.clear_target()
			_view(Vector3(0.0, 0, 14.0), 0.0, 2.4, -0.06)
			p.cam_yaw += 2.5  # round to his front, the sword hand towards us
			p.set_combat_ready(true)
			await _wait(1.5)
		"carry":
			gp.combat.clear_target()
			p.set_combat_ready(false)
			_view(Vector3(0.0, 0, 14.0), 0.0, 2.6, -0.12)
			p.cam_yaw += 0.6  # behind and a little to the side
			await _wait(1.5)
		"ruin", "vessa", "king":
			Hero.level = maxi(Hero.level, 4)
			_finish(MAIN_PATH + ["q9", "q10", "q11"])
			Hero.accept("q12")
			await _wait(0.6)
			if step == "ruin":  # from the edge of the hollow, just out of the acolytes' sight
				var at := MillersRuin.AT
				var from := Vector3(at.x + 15.0, 0, at.y + 17.0)
				_view(from, atan2(from.x - at.x, from.z - at.y), 7.5, -0.26)
				await _wait(1.5)
			elif step == "vessa":  # from behind her altar, the mill beyond her
				Hero.refill()
				var v := _closest("vessa")
				var back := -Vector3(sin(v.rotation.y), 0, cos(v.rotation.y))
				var from := v.global_position + back * 7.0
				_view(from, atan2(back.x, back.z), 6.5, -0.2)
				p.cam_yaw += 0.35
				await _wait(0.4)
				gp.combat.select(v)
				v.engage()
				v.take_damage(v.max_hp * 0.55, false)  # down past half: she calls her wolves
				await _wait(2.2)
			else:
				_finish(["q12"])
				Hero.accept("q13")
				_view(Vector3(0.0, 0, -120.0), 0.0, 6.0, -0.16)  # on the royal road below the castle
				await _wait(1.2)
		"tavern":
			_finish(MAIN_PATH)
			Hero.accept("q10")
			_view(Vector3(-32.2, 0, -18.3), 1.62, 3.4, -0.16)
			await _wait(1.0)
