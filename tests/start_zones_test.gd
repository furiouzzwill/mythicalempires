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
	_dwarf_bodies()
	for race_id in ["thalindor", "lorienvale", "gloomspire", "grimgrove", "drakefang"]:
		await _zone(race_id)
	await _hall()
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


## The dwarf heroes: Will's own models, brought down to dwarf height, with the moves they
## borrow from the Valorians' warrior, mage and ranger.
func _dwarf_bodies() -> void:
	for sex in ["male", "female"]:
		var body: Node3D = gs.build_body({"race": "thalindor", "sex": sex, "class": "warrior"})
		var want: float = gd.races.thalindor.model_height[sex]
		var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(anim != null, "a %s dwarf hero is a rigged model" % sex)
		var tall: float = KitBuilding.model_aabb(body).size.y
		check(absf(tall - want) < 0.03, "a %s dwarf hero stands %.2f m tall (%.2f)" % [sex, want, tall])
		if anim:
			for clip in ["Axe_Stance", "Running", "Charged_Slash", "Charged_Spell_Cast", "Archery_Shot", "Hit_Reaction", "dying_backwards"]:
				check(anim.has_animation(clip), "a %s dwarf hero can play %s" % [sex, clip])
		body.free()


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
	if z.land.outpost.has("kit"):
		await _kit_checks(race_id, scene, z)
	var sp: Dictionary = z.spawn
	var p: Vector3 = gp.player.global_position
	check(Vector2(p.x, p.z).distance_to(Vector2(float(sp.x), float(sp.z))) < 2.0, "%s: the hero starts at %s: %s" % [race_id, sp.zone, p])
	check(absf(p.y - scene.terrain.height(p.x, p.z)) < 1.5, "%s: standing on the ground: %.2f vs %.2f" % [race_id, p.y, scene.terrain.height(p.x, p.z)])
	check(scene.is_safe_spot(p), "%s: the outpost is safe ground" % race_id)
	check(gp.npcs.size() == 3, "%s: three people out here: %s" % [race_id, gp.npcs.keys()])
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
	await _minimap_before(gp, leader, race_id)
	check(hero.accept(qs[0].id), "%s: took %s" % [race_id, qs[0].title])
	_minimap_after(gp, qs[0], race_id)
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
	if z.land.gate.has("kit") and z.land.gate.kit.get("opens_after", "") == qs[3].id:
		check(scene.gate_open, "%s: reporting in opens the gate" % race_id)
	# quest experience alone (the kills' experience comes on top when really fighting)
	check(hero.level >= 2, "%s: the hero is level %d from the zone's quests" % [race_id, hero.level])
	# the death screen sends you back to the outpost
	check(str(z.spawn.zone) == scene.outpost.name, "%s: you come back at %s" % [race_id, z.spawn.zone])
	scene.queue_free()
	await frames(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://progress/%s.json" % who.to_lower()))


## A zone built from Meshy pieces: the keep and walls stand, every road leaves through a gap
## in the walls, the gate's doors are shut, and the bridge carries the road over the ice.
func _kit_checks(race_id: String, scene: Node3D, z: Dictionary) -> void:
	var outpost: Node = scene.get_node("Outpost")
	var kit: Dictionary = z.land.outpost.kit
	if kit.has("keep"):
		check(outpost.get_node_or_null("Keep") != null, "%s: the keep stands in the outpost" % race_id)
	var walls := outpost.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Wall"))
	if kit.has("wall"):
		check(walls.size() >= 6, "%s: a ring of wall sections: %d" % [race_id, walls.size()])
	if kit.has("tents"):
		var tents := outpost.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Tent"))
		check(tents.size() == kit.tents.size(), "%s: the camp's tents are pitched: %d" % [race_id, tents.size()])
	if z.land.has("border"):
		var border := scene.get_node_or_null("Border")
		check(border != null and border.get_child_count() >= 6, "%s: walls run along the pass's border: %d" % [race_id, 0 if border == null else border.get_child_count()])
	await physics_frame
	await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var c := Vector3(float(z.land.outpost.x), 0, float(z.land.outpost.z))
	var r := float(z.land.outpost.r)
	for line in scene.terrain.paths:
		var pts: PackedVector2Array = line
		if pts.size() < 2 or pts[0].distance_to(Vector2(c.x, c.z)) > r:
			continue
		var d := Vector3(pts[1].x - c.x, 0, pts[1].y - c.z).normalized()
		var from := c + d * (r - 4.0)
		var to := c + d * (r + 8.0)
		from.y = scene.terrain.height(from.x, from.z) + 1.2
		to.y = scene.terrain.height(to.x, to.z) + 1.2
		var q := PhysicsRayQueryParameters3D.create(from, to)
		var hit := space.intersect_ray(q)
		check(hit.is_empty(), "%s: the road toward (%.0f, %.0f) leaves through a gap in the walls%s" % [race_id, pts[1].x, pts[1].y, "" if hit.is_empty() else " (blocked by %s)" % hit.collider.get_parent().name])
	var gate := scene.get_node("CapitalGate")
	if z.land.gate.has("kit"):
		var g: Vector3 = gate.global_position
		var q := PhysicsRayQueryParameters3D.create(g + Vector3(1.5, 2, 8), g + Vector3(1.5, 2, -14))
		var hit := space.intersect_ray(q)
		var leaf := not hit.is_empty() and (_under(hit.collider, "GateLeaf") or _under(hit.collider, "GateModel"))
		check(not hit.is_empty() and (leaf or not z.land.gate.kit.has("cliff")), "%s: the gate's doors are shut (%s)" % [race_id, "nothing" if hit.is_empty() else str(hit.collider.get_path())])
		if z.land.gate.kit.has("cliff"):
			check(scene.get_node_or_null("Cliff") != null, "%s: the gate is carved into a cliff" % race_id)
			if z.land.gate.kit.has("opens_after"):
				check(not scene.gate_open, "%s: the gate stays shut before the last task" % race_id)
			else:
				check(scene.gate_open, "%s: the gate stands open from the start" % race_id)
			check(gate.get_node_or_null("IntoTheMountain") != null, "%s: a way into the mountain behind the doors" % race_id)
	for br in z.land.get("bridges", []):
		var at := Vector3(float(br.at[0]), 0, float(br.at[1]))
		var bed: float = scene.terrain.height(at.x, at.z)
		var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, bed + 10.0, at.z), Vector3(at.x, bed - 1.0, at.z))
		var hit := space.intersect_ray(q)
		check(not hit.is_empty() and hit.position.y > bed + 1.5, "%s: the bridge carries the road over the stream (%s)" % [race_id, "nothing" if hit.is_empty() else "%.1f m up" % (hit.position.y - bed)])
	if not z.land.get("streams", []).is_empty():
		check(scene.get_node_or_null("Ice") != null, "%s: the stream is frozen over" % race_id)


func _under(n: Node, name_start: String) -> bool:
	while n:
		if String(n.name).begins_with(name_start):
			return true
		n = n.get_parent()
	return false


## Thalindor's hall inside the mountain: the king, the way out, and floor under your feet
## all the way from the tunnel up the dais to the throne.
const WALKWAY_Z := -28.0


func _hall() -> void:
	gs.character = {"name": "Zthall", "side": "good", "race": "thalindor", "sex": "male", "class": "warrior", "level": 1, "city": "Thalindor"}
	var scene: Node3D = load("res://scenes/thalindor_hall.tscn").instantiate()
	root.add_child(scene)
	await frames(4)
	check(scene.get_node_or_null("KingDurin") != null, "hall: King Durin is in his hall")
	check(scene.king.title == "King Durin Stoneheart" and scene.king.lines.size() >= 3, "hall: and he has things to say")
	var p: Vector3 = scene.player.global_position
	check(p.z > 30.0 and absf(p.y) < 1.0, "hall: the hero starts in the gate tunnel: %s" % p)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	if ResourceLoader.exists("res://assets/world/thalindor/thalindor_arch_v01.glb"):
		check(scene.get_node_or_null("Arch") != null, "hall: the gate arch stands over the tunnel's mouth")
	for spot in [Vector3(0, 0, 36), Vector3(0, 0, 15), Vector3(0, 0, 0), Vector3(5, 0, -60), Vector3(20, 0, -28), Vector3(0, 0, -92)]:
		var q := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 4, 0), spot + Vector3(0, -6, 0))
		q.exclude = [scene.player.get_rid()]
		var hit := space.intersect_ray(q)
		check(not hit.is_empty() and absf(hit.position.y - spot.y) < 0.6, "hall: floor underfoot at %s (%s)" % [spot, "none" if hit.is_empty() else "%.2f" % hit.position.y])
	# up the steps to the king: the floor climbs steadily from the platform to where he stands
	var last := -1.0
	var kz: float = scene.king.position.z
	for k in 9:
		var z := lerpf(-93.0, kz + 1.0, k / 8.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(0.6, 12, z), Vector3(0.6, -2, z))
		q.exclude = [scene.player.get_rid()]
		var hit := space.intersect_ray(q)
		var y: float = -9.0 if hit.is_empty() else hit.position.y
		check(y >= last - 0.05 and y - last < 2.0, "hall: a walkable way up to the throne at z=%.1f (%.2f after %.2f)" % [z, y, last])
		last = y
	check(absf(last - scene.king.position.y) < 0.6, "hall: the steps reach the king's floor: %.2f vs %.2f" % [last, scene.king.position.y])
	if ResourceLoader.exists("res://assets/world/thalindor/thalindor_dais_v01.glb"):
		for n in ["RoyalStair", "Dais", "Throne", "Crest"]:
			check(scene.get_node_or_null(n) != null, "hall: Will's %s stands at the end of the hall" % n)
	if ResourceLoader.exists("res://assets/world/thalindor/thalindor_sconce_v01.glb"):
		var sconces := scene.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Sconce"))
		check(sconces.size() >= 30, "hall: sconces burn along the walls: %d" % sconces.size())
	# the chasm is walled off by the low walls on the causeway's edge
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(0, 0.5, -60), Vector3(12, 0.5, -60))
	check(not space.intersect_ray(q2).is_empty(), "hall: a low wall keeps you out of the chasm")
	if ResourceLoader.exists("res://assets/world/thalindor/thalindor_long_wall_v01.glb"):
		var low := scene.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("LowWall")).size()
		check(low >= 60, "hall: Will's long wall lines the chasm edges: %d sections" % low)
	var exits := scene.get_children().filter(func(n: Node) -> bool: return n is Area3D)
	check(exits.size() >= 2, "hall: a way out and a catch for falls: %d" % exits.size())
	# the dwarves' home: its shopkeepers stand here, the pass's people and beasts don't
	var gp = scene.gameplay
	check(gp != null, "hall: the game runs inside the mountain")
	if gp:
		for id in ["fp_dorrin", "fp_hilda", "fp_orrin"]:
			check(gp.npcs.has(id), "hall: %s keeps shop here" % id)
			if gp.npcs.has(id):
				check(gp.npcs[id].def.has("vendor"), "hall: %s sells things" % id)
		check(not gp.npcs.has("fp_haldrek") and not gp.npcs.has("fp_torvik"), "hall: the pass's people stay outside")
		# Will's rigged dwarves: everyone in the hall has a body that moves
		for id in ["fp_dorrin", "fp_hilda", "fp_orrin"]:
			if gp.npcs.has(id) and ResourceLoader.exists("res://assets/characters/npcs/%s_v01.glb" % id):
				var who = gp.npcs[id]  # (untyped: the test compiles before the game's autoloads)
				check(who._anim != null and who._anim.is_playing(), "hall: %s stands idling in Will's model" % id)
				check(absf(who._height - float(who.def.model_height)) < 0.05, "hall: %s is dwarf-sized: %.2f m" % [id, who._height])
		if ResourceLoader.exists("res://assets/characters/npcs/durin_v01.glb"):
			var ka := scene.king.find_child("AnimationPlayer", true, false) as AnimationPlayer
			check(ka != null and ka.is_playing(), "hall: King Durin idles (with the idle borrowed for him)")
		check(scene.get_tree().get_nodes_in_group("monsters").is_empty(), "hall: no beasts inside")
		if ResourceLoader.exists("res://assets/world/thalindor/thalindor_emberforge_v01.glb"):
			# Will's Emberforge Hall is the whole room: solid, lit, Dorrin at its anvil
			var ef := scene.get_node_or_null("Emberforge")
			check(ef != null, "hall: Will's Emberforge Hall is the Deep Forges")
			if ef and ResourceLoader.exists("res://assets/world/thalindor/thalindor_emberforge_split_v01.glb"):
				var painted := 0
				for mi in ef.find_children("*", "MeshInstance3D", true, false):
					for i in mi.mesh.get_surface_count():
						var o = mi.get_surface_override_material(i)
						if o and o.albedo_texture and o.albedo_texture.resource_path.contains("cavern_rock"):
							painted += 1
				check(painted == 1, "hall: its rock shell wears the hall's cavern rock: %d" % painted)
			check(scene.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Forge") or String(n.name).begins_with("ToolRack")).is_empty(), "hall: and the old forge pieces are gone")
			var anvil: Vector3 = scene.get_node("GreatAnvil").global_position
			check(gp.npcs.fp_dorrin.global_position.distance_to(anvil) < 2.0, "hall: Dorrin works its anvil")
			# (from inside his own body, so the ray only finds what's under his feet)
			var stand := PhysicsRayQueryParameters3D.create(gp.npcs.fp_dorrin.global_position + Vector3(0, 0.5, 0), gp.npcs.fp_dorrin.global_position + Vector3(0, -1.5, 0))
			var under := space.intersect_ray(stand)
			check(not under.is_empty() and absf(under.position.y - gp.npcs.fp_dorrin.global_position.y) < 0.15, "hall: Dorrin stands on its floor: %s" % [under.get("position")])
		elif ResourceLoader.exists("res://assets/world/thalindor/thalindor_forge_v01.glb"):
			var forges := scene.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Forge"))
			check(forges.size() == 3, "hall: three of Will's forges in the Deep Forges: %d" % forges.size())
			check(scene.get_node_or_null("GreatAnvil") != null, "hall: the great anvil in the middle of the floor")
			for store in [["IngotStore", "thalindor_ingot_store_v01", 1], ["CoalChest", "thalindor_coal_chest_v01", 2]]:
				if ResourceLoader.exists("res://assets/world/thalindor/%s.glb" % store[1]):
					var m := scene.get_children().filter(func(c: Node) -> bool: return String(c.name).begins_with(store[0])).size()
					check(m == store[2], "hall: Will's %s in the Deep Forges: %d" % [store[0], m])
			for rack in [["ToolRack", "thalindor_tool_rack_v01"], ["WeaponRack", "thalindor_weapon_rack_v01"]]:
				if ResourceLoader.exists("res://assets/world/thalindor/%s.glb" % rack[1]):
					var n := scene.get_children().filter(func(c: Node) -> bool: return String(c.name).begins_with(rack[0])).size()
					check(n >= 3, "hall: Will's %s in the Deep Forges: %d" % [rack[0], n])
			var anvil: Vector3 = scene.get_node("GreatAnvil").global_position
			check(gp.npcs.fp_dorrin.global_position.distance_to(anvil) < 3.5, "hall: Dorrin works the great anvil")
		var forge: Vector3 = gp.npcs.fp_dorrin.global_position
		check(forge.x > 40.0 and absf(forge.y) < 0.5, "hall: the blacksmith is in the Deep Forges: %s" % forge)
		# walk from the causeway down the side walkway into the forges: floor all the way
		for x in [10.0, 30.0, 35.0, 40.0, 41.0, -38.0, -39.5]:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 4, WALKWAY_Z), Vector3(x, -6, WALKWAY_Z))
			q.exclude = [scene.player.get_rid()]
			var hit := space.intersect_ray(q)
			check(not hit.is_empty() and absf(hit.position.y) < 0.6, "hall: floor on the way to the side halls at x=%s" % x)
		if ResourceLoader.exists("res://assets/world/thalindor/thalindor_hearthstone_v01.glb"):
			# west: Will's Hearthstone Hall and Golden Hammer Armory either side of a lane
			var tavern := scene.get_node_or_null("Hearthstone")
			var shop := scene.get_node_or_null("Armory")
			check(tavern != null and shop != null, "hall: Will's tavern and shop stand off the west walkway")
			if tavern and shop:
				check(tavern.global_position.z < WALKWAY_Z and shop.global_position.z > WALKWAY_Z, "hall: the tavern on the lane's north side, the shop on its south")
			check(scene.get_node_or_null("Strongbox") != null, "hall: Will's Strongbox is Hilda's counter")
			for room in [tavern, shop]:  # in the hall's own stone: its floor and walls repainted
				var kinds := {}
				if room:
					for mi in room.find_children("*", "MeshInstance3D", true, false):
						for i in mi.mesh.get_surface_count():
							var o = mi.get_surface_override_material(i)
							if o and o.albedo_texture:
								kinds[o.albedo_texture.resource_path.get_file().get_basename()] = true
				check(kinds.has("ashlar_albedo") and kinds.has("brick_albedo"), "hall: %s's floor and walls are the hall's ashlar and brick: %s" % [room.name if room else "?", kinds.keys()])
			# walk in off the lane: floor in the lane, up into the tavern between its tables, and into the shop
			for spot in [Vector2(-40.0, WALKWAY_Z), Vector2(-44.7, WALKWAY_Z - 3.6), Vector2(-41.0, WALKWAY_Z + 3.4)]:
				var fq := PhysicsRayQueryParameters3D.create(Vector3(spot.x, 3, spot.y), Vector3(spot.x, -3, spot.y))
				fq.exclude = [scene.player.get_rid()]
				var fh := space.intersect_ray(fq)
				check(not fh.is_empty() and fh.position.y < 0.9, "hall: a floor to walk on at %s: %s" % [spot, fh.get("position")])
			var into := PhysicsRayQueryParameters3D.create(Vector3(-41.4, 1.4, WALKWAY_Z), Vector3(-41.4, 1.4, WALKWAY_Z - 5.0))
			into.exclude = [scene.player.get_rid()]
			check(space.intersect_ray(into).is_empty(), "hall: the tavern lies open to the lane")
			var hp: Vector3 = gp.npcs.fp_hilda.global_position
			var box: Vector3 = scene.get_node("Strongbox").global_position
			check(hp.z > box.z and absf(hp.x - box.x) < 1.0 and hp.z - box.z < 2.0, "hall: Hilda stands behind her counter: %s" % hp)
			var op: Vector3 = gp.npcs.fp_orrin.global_position
			check(tavern != null and op.z < tavern.global_position.z - 2.0, "hall: Orrin keeps the bar at the back of the tavern: %s" % op)
			for who in ["fp_hilda", "fp_orrin"]:  # standing on the floor, not in it or above it
				var w: Vector3 = gp.npcs[who].global_position
				var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(w + Vector3(0, 0.5, 0), w + Vector3(0, -1.5, 0)))
				check(not under.is_empty() and absf(under.position.y - w.y) < 0.15, "hall: %s stands on the floor: %s" % [who, under.get("position")])
		else:
			# west: Hilda's little shop, and the Stone Flagon through the door on its right
			var through := PhysicsRayQueryParameters3D.create(Vector3(-39, 1.2, WALKWAY_Z - 2.0), Vector3(-39, 1.2, WALKWAY_Z - 9.0))
			through.exclude = [scene.player.get_rid()]
			check(space.intersect_ray(through).is_empty(), "hall: the door from the shop into the tavern is open")
			var tq := PhysicsRayQueryParameters3D.create(Vector3(-46, 4, -42), Vector3(-46, -6, -42))
			var thit := space.intersect_ray(tq)
			check(not thit.is_empty() and absf(thit.position.y) < 0.6, "hall: the tavern has a floor")
			var hp: Vector3 = gp.npcs.fp_hilda.global_position
			check(hp.x < -40.0 and hp.x > -46.0 and absf(hp.z - WALKWAY_Z) < 1.0, "hall: Hilda keeps the shop just off the walkway: %s" % hp)
		var q3 := PhysicsRayQueryParameters3D.create(Vector3(31, 2, WALKWAY_Z), Vector3(40, 2, WALKWAY_Z))
		var block := space.intersect_ray(q3)
		check(block.is_empty() or block.collider.get_parent().has_method("refresh_marker"), "hall: the doorway into the forges is open")
		scene.gameplay.save_now()
		check(hero.saved_spot.has("pos") and (hero.saved_spot.pos as Vector3).z < -100.0, "hall: saving inside keeps you at the gate outside: %s" % hero.saved_spot.get("pos"))
	scene.queue_free()
	await frames(3)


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


## The minimap: the overhead view, the leader's "!", and once the first quest is taken, where
## it wants you to go (on the map, or an arrow on its rim).
func _minimap_before(gp, leader: String, race_id: String) -> void:
	var mm = gp.hud.minimap
	check(mm != null and mm.visible, "%s: there's a minimap" % race_id)
	if mm == null:
		return
	check(not mm.indoors and mm._cam != null, "%s: the minimap looks down on the zone" % race_id)
	await frames(2)
	await process_frame
	check(mm._zone.text != "", "%s: the minimap names the place: %s" % [race_id, mm._zone.text])
	var seen := false
	for m in mm.markers():
		if m.kind == "npc" and m.id == leader and m.mark == "!":
			seen = true
	var d: float = gp.npcs[leader].global_position.distance_to(gp.player.global_position)
	check(seen or d > mm.view_range(), "%s: the leader's ! is on the minimap (%.0f m away)" % [race_id, d])


func _minimap_after(gp, q: Dictionary, race_id: String) -> void:
	var mm = gp.hud.minimap
	if mm == null:
		return
	var kinds: Array = []
	for m in mm.markers():
		if m.id == q.id:
			kinds.append(m.kind)
	check(kinds.has("quest") or kinds.has("quest_edge"), "%s: the minimap shows where %s is" % [race_id, q.title])
	# and on the big map, a gold ring where the quest is
	gp.hud.toggle_map()
	var ring := false
	for m in gp.hud.world_map.markers():
		if m.kind == "quest" and m.id == q.id:
			ring = Rect2(Vector2.ZERO, Vector2(gp.hud.world_map.MAP_PX, gp.hud.world_map.MAP_PX)).has_point(m.at)
	check(gp.hud.world_map.visible and ring, "%s: the big map rings where %s is" % [race_id, q.title])
	gp.hud.toggle_map()
	check(not gp.hud.world_map.visible, "%s: M again closes the big map" % race_id)
	var before: float = mm.view_range()
	mm.zoom(1)
	check(mm.view_range() > before and is_equal_approx(mm._cam.size, mm.view_range() * 2.0), "%s: the minimap zooms out" % race_id)
	mm.zoom(-1)
