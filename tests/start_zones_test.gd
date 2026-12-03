extends SceneTree
## Each launch race starts in its own zone: the creator's race → scene → zone file wiring,
## the zone's land, outpost and gate, its people and camps, and its four quests end to end.
##   godot --headless --path . -s res://tests/start_zones_test.gd

var fails := 0
var checks := 0
var hero: Node
var gs: Node
var gd: Node
var FieldsData  # class names aren't known yet when this script is parsed: loaded in _initialize


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL ", what)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	hero = root.get_node("Hero")
	gs = root.get_node("GameState")
	gd = root.get_node("GameData")
	FieldsData = load("res://scripts/gameplay/fields_data.gd")
	_routing()
	for race_id in ["thalindor", "lorienvale", "gloomspire", "grimgrove", "drakefang"]:
		await _zone(race_id)
	await _old_save()
	# and Valorians are back on Valoria's own file
	gs.character = {"name": "Testv", "side": "good", "race": "valoria", "sex": "male", "class": "warrior", "level": 1, "city": "Valoria"}
	hero.begin(gs.character, true)
	check(FieldsData.path() == "res://data/valorian_fields.json", "a Valorian uses valorian_fields.json again")
	check(FieldsData.quest("q1").get("giver", "") == "tobin", "and gets Tobin's quests")
	print("RESULT: %s (%d checks)" % ["PASS" if fails == 0 else "%d FAILED" % fails, checks])
	quit(fails)


func _routing() -> void:
	var zones := {}
	for id in gd.races:
		var r: Dictionary = gd.races[id]
		var st: Dictionary = gd.start_for(id)
		if r.get("launch", false):
			check(r.has("start"), "%s has its own start zone" % id)
			check(ResourceLoader.exists(st.get("scene", "")), "%s's start scene exists: %s" % [id, st.get("scene", "")])
			check(FileAccess.file_exists(st.get("data", "")), "%s's zone file exists" % id)
			check(not zones.has(st.zone), "%s's start zone is its own: %s" % [id, st.zone])
			zones[st.zone] = true
		else:
			check(st.get("scene", "") == "res://scenes/valoria.tscn", "%s (not at launch) falls back to Valoria" % id)
	check(zones.size() == 6, "six launch start zones: %d" % zones.size())
	check(gd.race_ids_for_side("good").size() == 3 and gd.race_ids_for_side("dark").size() == 3, "the creator lists three races a side")
	check(gd.start_beasts("thalindor").has("Frost Wolf"), "the creator can name a zone's beasts: %s" % [gd.start_beasts("thalindor")])


func _zone(race_id: String) -> void:
	var r: Dictionary = gd.races[race_id]
	var st: Dictionary = gd.start_for(race_id)
	var who := "Zt" + race_id.substr(0, 6)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress/%s.json" % who.to_lower()))
	gs.character = {"name": who, "side": r.side, "race": race_id, "sex": "male", "class": "warrior", "level": 1, "city": r.city}
	# what the creator does on "Enter"
	hero.begin(gs.character)
	gs.spawn = hero.spawn_point()
	check(FieldsData.path() == st.data, "%s: the hero uses %s" % [race_id, st.data])
	var scene: Node3D = load(st.scene).instantiate()
	root.add_child(scene)
	await frames(4)
	var z: Dictionary = FieldsData.data()
	var gp = scene.gameplay
	check(gp != null, "%s: gameplay is running" % race_id)
	check(z.get("race", "") == race_id and z.get("zone", "") == st.zone, "%s: the zone file is %s's" % [race_id, st.zone])
	check(z.has("tuning") and z.get("items", {}).has("minor_healing_potion"), "%s: shared tuning and items come along" % race_id)
	check(scene.get_node_or_null("Outpost") != null and scene.get_node("Outpost").get_child_count() > 20, "%s: the outpost is built" % race_id)
	check(scene.get_node_or_null("CapitalGate") != null, "%s: the capital's gate stands at the end of the road" % race_id)
	var sp: Dictionary = z.spawn
	var p: Vector3 = gp.player.global_position
	check(Vector2(p.x, p.z).distance_to(Vector2(float(sp.x), float(sp.z))) < 2.0, "%s: the hero starts at %s: %s" % [race_id, sp.zone, p])
	check(absf(p.y - scene.terrain.height(p.x, p.z)) < 1.5, "%s: standing on the ground: %.2f vs %.2f" % [race_id, p.y, scene.terrain.height(p.x, p.z)])
	check(scene.is_safe_spot(p), "%s: the outpost is safe ground" % race_id)
	check(gp.npcs.size() == 3, "%s: three people: %s" % [race_id, gp.npcs.keys()])
	var camps: Array = z.camps
	var want: int = int(camps[0].n) + int(camps[1].n)
	check(get_nodes_in_group("monsters").size() == want, "%s: two camps of %d beasts (the elite waits): %d" % [race_id, want, get_nodes_in_group("monsters").size()])
	check(not scene.is_safe_spot(Vector3(float(camps[0].x), 0, float(camps[0].z))), "%s: the camps aren't safe" % race_id)
	for c in camps:
		var at := Vector2(float(c.x), float(c.z))
		check(at.length() < scene.terrain.size - 20.0, "%s: camp %s is inside the zone" % [race_id, c.id])
	# the four quests, start to finish
	var qs: Array = z.quests
	var leader: String = qs[0].giver
	check(hero.marker_for(leader) == "!", "%s: the leader has a quest waiting" % race_id)
	check(hero.accept(qs[0].id), "%s: took %s" % [race_id, qs[0].title])
	for i in 6:
		hero.notify_kill(qs[0].objectives[0].target)
	check(hero.quest_state(qs[0].id) == "complete", "%s: six kills finish it" % race_id)
	check(hero.turn_in(qs[0].id), "%s: handed in" % race_id)
	check(hero.accept(qs[1].id), "%s: took %s" % [race_id, qs[1].title])
	hero.add_item(qs[1].objectives[0].item, 5)
	check(hero.quest_state(qs[1].id) == "complete", "%s: five drops finish it" % race_id)
	check(hero.turn_in(qs[1].id, 0), "%s: handed in, armour chosen" % race_id)
	check(hero.accept(qs[2].id), "%s: took %s" % [race_id, qs[2].title])
	await frames(2)
	check(get_nodes_in_group("monsters").size() == want + 1, "%s: the elite shows up" % race_id)
	hero.notify_kill(qs[2].objectives[0].target)
	check(hero.turn_in(qs[2].id, 0), "%s: elite slain and handed in" % race_id)
	check(hero.accept(qs[3].id) and hero.quest_state(qs[3].id) == "complete", "%s: off to the capital's gate" % race_id)
	check(qs[3].ender != leader and gp.npcs.has(qs[3].ender), "%s: someone at the gate to report to" % race_id)
	var warden: Vector3 = gp.npcs[qs[3].ender].global_position
	check(warden.distance_to(scene.get_node("CapitalGate").global_position) < 25.0, "%s: the warden stands by the gate" % race_id)
	check(hero.turn_in(qs[3].id), "%s: reported in" % race_id)
	# quest experience alone (the kills' experience comes on top when really fighting)
	check(hero.level >= 2, "%s: the hero is level %d from the zone's quests" % [race_id, hero.level])
	# the death screen sends you back to the outpost
	check(str(z.spawn.zone) == scene.outpost.name, "%s: you come back at %s" % [race_id, z.spawn.zone])
	scene.queue_free()
	await frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress/%s.json" % who.to_lower()))


## A dwarf saved while every race still started in Valoria comes back at Stonegate Watch,
## keeping his level but not Valoria's quests or spot.
func _old_save() -> void:
	var c := {"name": "Ztold", "side": "good", "race": "thalindor", "sex": "male", "class": "warrior", "level": 1, "city": "Thalindor"}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://progress"))
	var f := FileAccess.open("user://progress/ztold.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"v": 1, "name": "Ztold", "class": "warrior", "race": "thalindor", "level": 3, "xp": 10,
		"quests": {"q1": {"state": "done", "progress": []}}, "spot": [31.5, 2.0, 112.5, 0.0]}))
	f = null
	hero.begin(c)
	check(hero.level == 3, "old save: level kept")
	check(hero.quests.is_empty(), "old save: Valoria's quests dropped: %s" % [hero.quests.keys()])
	check(hero.spawn_point().pos.distance_to(Vector3(0, 0, 38)) < 1.0, "old save: starts at Stonegate Watch: %s" % hero.spawn_point())
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress/ztold.json"))
