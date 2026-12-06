class_name Gameplay
extends Node
## Everything that makes a start zone a game rather than a place to walk around: the people
## with quests, the monster camps, the hero's fights, and the on-screen bars, quest tracker,
## dialogue, quest log and bags. Content comes from the zone's file (FieldsData):
## data/valorian_fields.json for Valoria, data/zones/<race>.json for the others.
##
## Valoria and StartZone attach it at the end of their _ready() (Valoria skips it with --demo
## or --nogameplay). It only needs the scene's player, hud, terrain (anything with
## height(x, z)) and interactor, the ENTERABLE table for people who stand inside buildings,
## and the scene's is_safe_spot(p) if it has one (where monsters give up the chase).

const SAVE_EVERY := 30.0

var valoria: Node3D
var world: Node3D
var player: Player
var world_hud: WorldHud
var terrain  # ValoriaTerrain or ZoneTerrain: anything with height(x, z)
var combat: PlayerCombat
var hud: GameplayHud
var npcs := {}
var objects := {}

var _camps_spawned := {}
var _rng := RandomNumberGenerator.new()
var _save_t := 0.0
var _check_t := 0.0
var _last_style := ""


func attach(scene: Node3D, fresh: bool = false) -> void:
	valoria = scene
	player = scene.player
	world_hud = scene.hud
	terrain = scene.terrain
	_rng.randomize()
	if not Hero.loaded or Hero.char_name != str(GameState.current().get("name", "")):
		Hero.begin(GameState.current(), fresh)
	world = Node3D.new()
	world.name = "GameplayWorld"
	scene.add_child(world)
	combat = PlayerCombat.new(self)
	combat.name = "Combat"
	add_child(combat)
	if world_hud:
		world_hud.use_gameplay_hud(combat.ability_ids().size())
	_last_style = Hero.combat_style()
	hud = GameplayHud.new()
	add_child(hud)
	hud.setup(self)
	_spawn_npcs()
	_spawn_objects()
	_spawn_camps()
	Hero.quests_changed.connect(_on_quests_changed)
	Hero.quest_event.connect(_on_quest_event)
	Hero.leveled.connect(_on_leveled)
	# the weapon in hand follows the one worn
	player.set_weapon(Hero.equip.get("weapon"))
	Hero.changed.connect(_on_hero_changed)
	player.ability_keys = false  # 1-8 are real abilities now
	combat.died.connect(func() -> void: Hero.save(Hero.farm_spawn()))
	if Hero.hp <= 0.0:
		Hero.refill()


## The ground height at a spot.
func ground(x: float, z: float) -> float:
	return terrain.height(x, z) if terrain else 0.0


## Inside the city walls (or a start zone's outpost) monsters give up the chase.
func is_safe(p: Vector3) -> bool:
	if valoria.has_method("is_safe_spot"):
		return valoria.is_safe_spot(p)
	return ValoriaTerrain.outside_city(p.x, p.z) < 0.5


func move_player(spot: Dictionary) -> void:
	var p: Vector3 = spot.pos
	player.global_position = Vector3(p.x, ground(p.x, p.z) + 0.3, p.z)
	player.velocity = Vector3.ZERO
	player.face(float(spot.get("yaw", 0.0)))


# ---------------------------------------------------------------- people and things

## Which place the scene is: "" outdoors, or an indoor place's tag ("thalindor_hall"). People
## with "in" stand only in that place; monsters, quest objects and explore spots are outdoors.
func _place() -> String:
	return str(valoria.get("place_tag")) if "place_tag" in valoria else ""


## Indoors (the King's throne room, the dwarves' hall) rather than out in the zone.
func indoors() -> bool:
	return _place() != ""


func _spawn_npcs() -> void:
	var enterable: Dictionary = {}
	if valoria.get_script():
		enterable = valoria.get_script().get_script_constant_map().get("ENTERABLE", {})
	var all: Dictionary = FieldsData.data().get("npcs", {})
	for id in all:
		var d: Dictionary = all[id]
		if str(d.get("in", "")) != _place():
			continue
		var pos: Vector3
		var face: Vector3
		if d.has("building"):
			if not enterable.has(d.building):
				continue
			var spec: Array = enterable[d.building]
			var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(spec[1]))), spec[0])
			pos = xf * Vector3(float(d["local"][0]), 0.12, float(d["local"][1]))
			face = xf * Vector3(float(d.face_local[0]), 0.12, float(d.face_local[1]))
		else:
			pos = Vector3(float(d.x), float(d.y) if d.has("y") else ground(float(d.x), float(d.z)), float(d.z))
			var f: Array = d.get("face", [d.x, float(d.z) + 1.0])
			face = Vector3(float(f[0]), pos.y, float(f[1]))
		var npc := Npc.new()
		npc.setup(id, self)
		world.add_child(npc)
		npc.global_position = pos
		npc.rest_yaw = atan2(face.x - pos.x, face.z - pos.z)
		npc.rotation.y = npc.rest_yaw
		npcs[id] = npc
		if d.get("prop", "") == "cookfire":
			var at: Array = d.get("prop_at", [pos.x + 1.5, pos.z])
			var fire := Npc.cookfire()
			world.add_child(fire)
			fire.global_position = Vector3(float(at[0]), ground(float(at[0]), float(at[1])), float(at[1]))


func _spawn_objects() -> void:
	if _place() != "":
		return
	var all: Dictionary = FieldsData.data().get("objects", {})
	for id in all:
		var d: Dictionary = all[id]
		var o := QuestObject.new()
		o.position = Vector3(float(d.x), ground(float(d.x), float(d.z)), float(d.z))
		o.rotation.y = _rng.randf_range(-PI, PI)
		o.setup(id, self)
		world.add_child(o)
		objects[id] = o
		if d.get("rocks", false) and valoria.has_method("place_on_ground"):
			# a few boulders around the den's mouth
			for k in 5:
				var a := TAU * k / 5.0 + 0.4
				var r := _rng.randf_range(3.4, 4.4)
				valoria.place_on_ground("rock_%s" % ["a", "b", "c"][k % 3], float(d.x) + cos(a) * r, float(d.z) + sin(a) * r, _rng.randf_range(0, 360), _rng.randf_range(0.6, 1.0), "mesh", 0.3)


func _spawn_camps() -> void:
	if _place() != "":
		return
	for camp in FieldsData.data().get("camps", []):
		if _camps_spawned.has(camp.id):
			continue
		var after: String = camp.get("after", "")
		if after != "" and not Hero.quest_state(after) in ["active", "complete", "done"]:
			continue
		_camps_spawned[camp.id] = true
		if camp.has("spots"):  # monsters that stand in set places, like the practice dummies
			for i in camp.spots.size():
				var sp: Array = camp.spots[i]
				var at := Vector3(float(sp[0]), 0, float(sp[1]))
				var m := Monster.new()
				m.name = "%s_%d" % [camp.monster, i]
				world.add_child(m)
				m.setup(camp.monster, at, at, 0.0, self, ground)
				m.rotation.y = deg_to_rad(float(sp[2]) if sp.size() > 2 else 0.0)
				m.died.connect(_on_monster_died)
			continue
		var center := Vector3(float(camp.x), 0, float(camp.z))
		var r := float(camp.get("r", 8))
		for i in int(camp.get("n", 1)):
			var a := _rng.randf_range(-PI, PI)
			var d := sqrt(_rng.randf()) * r
			var m := Monster.new()
			m.name = "%s_%d" % [camp.monster, i]
			world.add_child(m)
			var wander := float(FieldsData.monster(camp.monster).get("wander", r))
			m.setup(camp.monster, center + Vector3(cos(a) * d, 0, sin(a) * d), center, wander, self, ground)
			m.died.connect(_on_monster_died)


## Adds a boss calls in mid-fight (Monster "calls"): they appear either side of it and join the
## fight at once, and leave for good when they die or the fight ends.
func call_adds(boss: Monster, id: String, n: int) -> void:
	if id == "" or not FieldsData.data().get("monsters", {}).has(id):
		return
	for i in n:
		var a := boss.rotation.y + PI * 0.5 + PI * i
		var at := boss.global_position + Vector3(sin(a), 0, cos(a)) * 2.6
		var m := Monster.new()
		m.name = "%s_called_%d" % [id, i]
		m.summoned = true
		world.add_child(m, true)
		m.setup(id, at, at, 0.0, self, ground)
		m.died.connect(_on_monster_died)
		CombatFx.burst(world, at + Vector3(0, 0.6, 0), Color("#9a60ff"), 12, 1.0)
		m.engage()


func talk_to(npc: Npc) -> void:
	if not Hero.alive:
		return
	hud.open_dialog(npc)


# ---------------------------------------------------------------- fights

func monster_engaged(m: Monster) -> void:
	combat.attackers[m] = true


func monster_left(m: Monster) -> void:
	combat.attackers.erase(m)


## An ability went off at (or hit) a monster: practice dummies count it for quest 9.
func ability_used(id: String, tgt: Monster) -> void:
	if tgt and is_instance_valid(tgt) and tgt.is_dummy():
		var slot := combat.ability_ids().find(id)
		if slot >= 0:
			Hero.notify_ability(slot)


func _on_monster_died(m: Monster) -> void:
	combat.attackers.erase(m)
	if combat.target == m:
		combat.clear_target()
	var d := m.def
	var base := 0.0
	if d.has("xp_flat"):
		base = float(d.xp_flat)
	else:
		var x: Array = d.get("xp", [20, 10])
		base = float(x[0]) + float(x[1]) * m.level
	var diff := m.level - Hero.level
	if diff <= -5:
		base = 0.0
	elif diff <= -3:
		base *= 0.4
	var gained := Hero.gain_xp(base)
	if gained > 0:
		CombatFx.float_text(world, m.aim_point() + Vector3(0, 1.3, 0), "+%d XP" % gained, CombatFx.XP)
	var c: Array = d.get("copper", [0, 0])
	var coins := _rng.randi_range(int(c[0]), int(c[1]))
	if coins > 0:
		Hero.add_copper(coins)
		Hero.message.emit("+" + Items.money(coins), Color("#ffd76a"))
	for drop in d.get("drops", []):
		if drop.has("quest") and not Hero.wants_item(drop.item):
			continue
		if _rng.randf() < float(drop.get("chance", 1.0)):
			if Hero.add_item(drop.item, 1) > 0:
				Hero.message.emit("You receive: " + str(FieldsData.item(drop.item).get("name", drop.item)), Color("#f6dc9a"))
	var gear_chance := 1.0 if m.is_elite() else FieldsData.tune("gear_drop_chance")
	if _rng.randf() < gear_chance:
		var rar := 1 if m.is_elite() else _roll_rarity(m.level)
		var g := Items.make_gear(Hero.cls, ["weapon", "armor", "trinket"][_rng.randi() % 3], m.level, rar, "", "", -1, _rng)
		if Hero.add_gear(g):
			Hero.message.emit("You receive: " + Items.name_of(g), Items.color_of(g))
			if Items.score(g) > Items.score(Hero.equip.get(g.slot)):
				Hero.message.emit("Better than what you wear. Open your bags (B) to put it on.", Color("#a8ffc8"))
	Hero.notify_kill(m.kind)


func _roll_rarity(lv: int) -> int:
	var ok := []
	var total := 0.0
	for r in GameData.rarity:
		if int(r.get("minLevel", 0)) <= lv:
			ok.append(r)
			total += float(r.weight)
	var x := _rng.randf() * total
	for r in ok:
		x -= float(r.weight)
		if x < 0.0:
			return GameData.rarity.find(r)
	return 0


# ---------------------------------------------------------------- quests, levels, saving

func _on_hero_changed() -> void:
	if _last_style != Hero.combat_style():
		_last_style = Hero.combat_style()
		if world_hud:
			world_hud.use_gameplay_hud(combat.ability_ids().size())
		if hud:
			hud.refresh_weapon_skills()
	if player and is_instance_valid(player):
		player.set_weapon(Hero.equip.get("weapon"))


func _on_quests_changed() -> void:
	for id in npcs:
		npcs[id].refresh_marker()
	_spawn_camps()


func _on_quest_event(kind: String, _id: String, _detail: String) -> void:
	if kind in ["accepted", "turned_in", "abandoned"]:
		save_now()


func _on_leveled(level: int) -> void:
	CombatFx.pillar(world, player.global_position)
	for id in npcs:
		npcs[id].refresh_marker()
	save_now()


func save_now() -> void:
	if not Hero.alive:
		Hero.save(Hero.farm_spawn())
	elif valoria.has_method("save_spot"):  # indoors: you come back outside its door
		Hero.save(valoria.save_spot())
	elif player and is_instance_valid(player) and player.is_inside_tree():
		Hero.save({"pos": player.global_position, "yaw": player.cam_yaw})


func _process(delta: float) -> void:
	if player == null:
		return
	_save_t += delta
	if _save_t > SAVE_EVERY:
		_save_t = 0.0
		save_now()
	_check_t += delta
	if _check_t > 0.5:
		_check_t = 0.0
		_check_explore()


func _check_explore() -> void:
	if _place() != "":
		return
	var p := player.global_position
	for e in FieldsData.data().get("explore", []):
		if Hero.explored.has(e.id):
			continue
		var found := false
		if e.has("x"):  # a spot: {"x", "z", "r"}
			found = Vector2(p.x - float(e.x), p.z - float(e.z)).length() < float(e.get("r", 15))
		elif e.get("city", false):
			found = is_safe(p)
		if found:
			Hero.explored[e.id] = true
			var got := Hero.gain_xp(float(e.get("xp", 0)))
			if got > 0:
				Hero.message.emit("+%d XP for finding %s" % [got, e.name], CombatFx.XP)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		save_now()
