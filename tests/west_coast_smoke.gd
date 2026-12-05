extends SceneTree
## godot --headless --path . --fixed-fps 60 -s res://tests/west_coast_smoke.gd
const River = preload("res://scripts/frontier/coast_river.gd")
const SCENE := "res://scenes/frontier/west_coast.tscn"

# These are test inputs, never shown as a route to the player.
const COVE_EXIT := [Vector2(26, -56), Vector2(30, -42), Vector2(43, -38),
	Vector2(57, -36), Vector2(75, -30), Vector2(87, -25), Vector2(92, -23), Vector2(111, -12)]

var world: Node3D
var ok := true


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	world = (load(SCENE) as PackedScene).instantiate()
	root.add_child(world)
	current_scene = world
	for i in range(32):
		await physics_frame
	_expect(world.player.is_on_floor(), "Traveler spawned on solid beach")
	_expect(world.stage == 0 and world.checkpoint == "wreck", "Wakes at the wreck without quest progress")
	_expect(not world.settlement_found and not world.tracker.visible, "No settlement name, quest, or distance at spawn")
	_expect(world.header.text.contains("UNKNOWN SHORE"), "Starting location is unidentified")
	_expect(world.ground.trail_distance(world.points.wreck) > 40.0, "No marked road starts at the wreck")
	var valley: float = world.ground.height(Vector2(106, -15))
	_expect(world.ground.height(Vector2(111, -87)) - valley > 20.0, "North ridge rises above the approach")
	_expect(world.ground.height(Vector2(112, 52)) - valley > 20.0, "South ridge rises above the approach")
	_expect(absf(world.ground.surface_height(Vector2(96.0, -23.0))
		- world.ground.surface_height(Vector2(95.999, -23.0))) < 0.02, "Terrain stays continuous across chunk boundaries")
	_expect(world.player.model != null, "Existing hero controller and model")
	var start_chunk: Vector2i = world.ground.key_at(world.points.wreck)
	await _press(KEY_F)
	_expect(world.stage == 0 and not world.settlement_found, "No automatic quest at the wreck")
	_expect(await _walk(world.clue_points.sailcloth), "Reached the first sailcloth marker")
	await _press(KEY_F)
	_expect(world._message.contains("knotted") and world.stage == 0, "Inspecting the sailcloth gives an optional clue, not a quest")
	for point: Vector2 in COVE_EXIT:
		if not await _walk(point):
			_expect(false, "Explored through the cove to " + str(point))
			quit(1)
			return
		if point.distance_to(world.clue_points.cairn) <= 2.0:
			await _press(KEY_F)
			_expect(world._message.contains("fire ring") and world.stage == 0, "Cairn hints at the next landmark")
		if point.is_equal_approx(world.clue_points.camp):
			await _press(KEY_F)
			_expect(world._message.contains("Bootprints") and world.stage == 0, "Campsite hints at tracks toward town")
	_expect(not world.settlement_found and not world.tracker.visible, "Exploration stays unmarked before reaching town")
	_expect(not world.ground.find_children("*", "MultiMeshInstance3D", true, false).is_empty(),
		"Vegetation streams into the valley ahead of the player")
	var route: PackedVector3Array = world.ground.ridge_route
	for point: Vector3 in route:
		if not await _walk(Vector2(point.x, point.z)):
			_expect(false, "Ridge switchback is walkable at " + str(point))
			quit(1)
			return
	_expect(world.player.global_position.y > 24.0, "Climbed to the abandoned high camp on foot")
	await _press(KEY_F)
	_expect(world.cache_looted and int(world.crafting.stock.get("rations", 0)) == 2
		and int(world.crafting.stock.get("ridge_quartz", 0)) == 1, "Ridge cache gives the expedition supplies")
	await _press(KEY_F)
	_expect(world._message.contains("dust") and int(world.crafting.stock.get("rations", 0)) == 2,
		"Cache cannot be looted twice")
	_expect(world.stage == 0 and not world.tracker.visible, "The optional detour does not start the story")
	for i in range(route.size() - 2, -1, -1):
		var point := route[i]
		if not await _walk(Vector2(point.x, point.z)):
			_expect(false, "Ridge switchback can be descended at " + str(point))
			quit(1)
			return
	_expect(await _walk(Vector2(111, -12)), "Returned to the lower trail")
	var gather := {"loose_stone": "stone", "cut_pine": "wood", "rusted_seam": "ore"}
	for id: String in gather:
		var key: String = gather[id]
		_expect(await _walk(world.crafting.node_at(id)), "Reached " + id + " on foot")
		await _press(KEY_F)
		_expect(int(world.crafting.stock.get(key, 0)) == 2, "Gathered two " + key)
		await _press(KEY_F)
		_expect(int(world.crafting.stock.get(key, 0)) == 2, "Depleted node does not give duplicate " + key)
	_expect(not world.gather_props.rusted_seam.visible, "Depleted ore disappears")
	world.crafting.cooldown["rusted_seam"] = 0.03
	for i in range(5):
		await process_frame
	_expect(world.gather_props.rusted_seam.visible, "Ore returns when the cooldown expires")
	_expect(not world.crafting.craft("definitely_missing"), "Unknown recipe cannot modify inventory")
	_expect((world.enclosure.upper - world.enclosure.lower).is_equal_approx(Vector2(85, 65)),
		"Expanded wall footprint is 85 by 65 meters")
	_expect(await _walk(Vector2(108.3, River.BRIDGE.y)), "Reached the bridge approach from the forest")
	_expect(await _walk(River.BRIDGE), "Crossed onto the bridge on foot")
	_expect(world.player.is_on_floor() and absf(world.player.global_position.y - River.DECK_Y) < 0.30,
		"The bridge deck supports the traveler above the river")
	_expect(world.ground.surface_height(River.BRIDGE) < River.water_y(River.BRIDGE.y) - 0.40,
		"The riverbed passes under the bridge")
	_expect(not world.ground.find_children("RiverSurface", "MeshInstance3D", true, false).is_empty(),
		"Flowing water streams in with the approach")
	_expect(absf(world.ground.surface_height(Vector2(River.center(-48.0), -48.0))
		- world.ground.surface_height(Vector2(River.center(-48.0), -48.001))) < 0.02,
		"River banks stay continuous across terrain chunks")
	world.player.autopilot = Vector3.FORWARD
	for i in range(57):
		await physics_frame
	world.player.autopilot = Vector3.ZERO
	var rail_z: float = world.player.global_position.z
	_expect(rail_z > River.BRIDGE.y - River.DECK_WIDTH * 0.5 and rail_z < River.BRIDGE.y - 1.4,
		"Bridge rail keeps the traveler on the deck")
	_expect(await _walk_route([River.BRIDGE, Vector2(121.8, River.BRIDGE.y)]),
		"Walked off the bridge to the outside of the west gate")
	_expect(not world.settlement_found, "Town name stays unknown until crossing its boundary")
	_expect(await _walk(Vector2(126.2, -8.1)), "Walked through the open west gate")
	_expect(await _walk(world.points.town), "Reached the first story settlement on foot")
	await process_frame
	_expect(world.settlement_found and world.tracker.visible, "Town objective appears only after discovery")
	_expect(not world.ground.find_children("Townsperson_*", "Node3D", true, false).is_empty(),
		"Townsperson models stream in")
	_expect(world.ground.find_children("Set_market_stall", "Node3D", true, false).size() == 1,
		"The market uses the painted stall asset")
	_expect(await _walk_route([Vector2(128.5, -8.1), Vector2(128.5, -16.3)]), "Reached the west wall beside the gate")
	world.player.autopilot = Vector3.LEFT
	for i in range(81):
		await physics_frame
	world.player.autopilot = Vector3.ZERO
	_expect(world.player.global_position.x > 124.0 and world.player.global_position.x < 125.3,
		"The west wall blocks entry outside the gate")
	_expect(await _walk_route([Vector2(128.5, -8.1), world.points.town]), "Returned to the square from the wall")
	await _press(KEY_F)
	_expect(world.stage == 0 and world.hall_referred, "The watch directs travelers to Town Hall without starting the story")
	var outside: Vector3 = world.hall_point(Vector3(0, 0, 6.6))
	var doorway: Vector3 = world.hall_point(Vector3(0, 0, 4.85))
	var interior: Vector3 = world.hall_point(Vector3(0, 0, 1.75))
	var clerk: Vector3 = world.hall_point(Vector3(0, 0, -1.30))
	for p: Vector3 in [outside, doorway, interior, clerk]:
		if not await _walk(Vector2(p.x, p.z)):
			_expect(false, "Town Hall door and aisle are walkable at " + str(p))
			quit(1)
			return
	var here_hall: Vector3 = world.player.global_position
	_expect(world.inside_hall(Vector2(here_hall.x, here_hall.z)) and world.player.is_on_floor(), "Entered Town Hall on foot")
	await _press(KEY_F)
	_expect(world.stage == 1 and world._message.contains("both Realms"), "Town Steward starts the shared quest")
	for p: Vector3 in [interior, doorway, outside]:
		if not await _walk(Vector2(p.x, p.z)):
			_expect(false, "Can walk out through the same doorway")
			quit(1)
			return
	_expect(world.housing_sites.size() == 4, "Four homes laid out along the housing lane")
	_expect(await _walk_route([Vector2(166, -7), Vector2(157, -7), Vector2(157, -17),
		Vector2(164, -20), world.crafting.forge]), "Reached the settlement forge on foot")
	await _press(KEY_F)
	_expect(world.forge_menu.visible and not world.recipe_buttons.iron_shortblade.disabled,
		"Forge opens and recognizes gathered materials")
	world.recipe_buttons.iron_shortblade.pressed.emit()
	_expect(int(world.crafting.stock.get("shortblade", 0)) == 1
		and int(world.crafting.stock.get("ore", -1)) == 0
		and int(world.crafting.stock.get("wood", -1)) == 1, "Forge crafts the blade and spends only its recipe")
	world.recipe_buttons.iron_shortblade.pressed.emit()
	_expect(int(world.crafting.stock.get("shortblade", 0)) == 1 and int(world.crafting.stock.get("wood", -1)) == 1,
		"Unaffordable recipe neither consumes wood nor creates a duplicate blade")
	world.recipe_buttons.stone_hatchet.pressed.emit()
	_expect(int(world.crafting.stock.get("hatchet", 0)) == 1
		and int(world.crafting.stock.get("stone", -1)) == 0, "Gathered stone makes a second useful recipe")
	await _press(KEY_ESCAPE)
	_expect(not world.forge_menu.visible and world.player.is_physics_processing(), "Close returns control to the player")
	_expect(await _walk_route([Vector2(164, -20), Vector2(157, -17), Vector2(157, -6), world.service_sites.market]), "Walked from forge to market stalls")
	await _press(KEY_F)
	_expect(world.active_service == "market" and world.service_buttons.buy.visible, "Market offers the NPC vendor menu")
	world.service_buttons.buy.pressed.emit()
	_expect(int(world.crafting.stock.get("rations", 0)) == 3 and int(world.crafting.stock.get("coin", 0)) == 2,
		"Vendor exchange debits coins and adds one ration")
	await _press(KEY_ESCAPE)
	_expect(await _walk_route([Vector2(157, -7), Vector2(157, -17), Vector2(164, -20), Vector2(174, -20), world.service_sites.tannery]), "Reached the tannery yard on foot")
	await _press(KEY_F)
	_expect(world.active_service == "tannery" and world.recipe_buttons.rough_leather.visible
		and not world.recipe_buttons.iron_shortblade.visible, "Tannery exposes the appropriate recipe only")
	world.recipe_buttons.rough_leather.pressed.emit()
	_expect(int(world.crafting.stock.get("leather", 0)) == 1 and int(world.crafting.stock.get("hide", 0)) == 1,
		"Tannery converts cache rawhide into leather")
	await _press(KEY_ESCAPE)
	_expect(await _walk_route([Vector2(174, -20), Vector2(164, -20), Vector2(157, -17),
		Vector2(157, -7), Vector2(142, -7), Vector2(142, 2.5), Vector2(144, 12), Vector2(146, 18)]),
		"Walked from Crafting Yard around the market to Hearth Lane")
	var house_lane := [Vector2(150, 18.5), Vector2(162, 19), Vector2(180, 16), Vector2(194, 15)]
	for i in range(world.housing_sites.size()):
		var plot: Vector2 = world.housing_sites[i]
		var door := plot + Vector2(0, 3.6 if i < 2 else -3.6)
		_expect(await _walk_route([house_lane[i], door, plot]), "Walked through home %d's front door" % (i + 1))
		_expect(world._district_inside(plot), "Entered an actual housing interior")
		_expect(await _walk_route([door, house_lane[i]]), "Walked back out of the home")
	_expect(await _walk_route([Vector2(198, 9), Vector2(197, -4), Vector2(187, 2),
		Vector2(171, 1), Vector2(164, -7), Vector2(151, -7)]),
		"Residential lane loops past Town Hall back to Market Street")
	var trade: Vector2 = world.district_sites.trading_post
	_expect(await _walk_route([trade + Vector2(0, 4.4), trade + Vector2(0, 1.5)]),
		"Entered Trading Post through its doorway")
	_expect(await _walk(world.service_sites.trade), "Reached the trading counter")
	await _press(KEY_F)
	_expect(world.active_service == "trade" and world.service_blurb.text.contains("not connected"),
		"Trading post clearly labels its auction preview")
	await _press(KEY_ESCAPE)
	_expect(await _walk(world.service_sites.storage), "Storage is beside the trading counter")
	await _press(KEY_F)
	_expect(world.active_service == "storage", "Storage opens its own menu")
	world.service_buttons.deposit.pressed.emit()
	_expect(int(world.crafting.stored.get("leather", 0)) == 1 and not world.crafting.stock.has("leather"),
		"Deposit moves materials out of the pack")
	world.service_buttons.withdraw.pressed.emit()
	_expect(int(world.crafting.stock.get("leather", 0)) == 1 and world.crafting.stored.is_empty(),
		"Withdrawal returns materials without duplication")
	await _press(KEY_ESCAPE)
	_expect(await _walk_route([trade + Vector2(0, 1.5), Vector2(trade.x, -8)]), "Exited the Trading Post")
	var tavern: Vector2 = world.district_sites.tavern
	_expect(await _walk_route([Vector2(tavern.x, -8), tavern + Vector2(0, 5), world.service_sites.inn]),
		"Walked through the tavern doorway to the innkeeper")
	await _press(KEY_F)
	_expect(world.active_service == "inn", "Inn opens its own rest menu")
	world.service_buttons.rest.pressed.emit()
	_expect(world.inn_bound, "Resting sets a local inn recall point")
	await _press(KEY_ESCAPE)
	await _press(KEY_R)
	var inn_here: Vector3 = world.player.global_position
	_expect(not world._district_inside(Vector2(inn_here.x, inn_here.z)) and absf(inn_here.x - tavern.x) < 0.2,
		"Recall returns outside the inn")
	_expect(await _walk(world.points.town), "Returned to the plaza")
	var targets := {"shrine": 2, "fort": 3}
	for i in range(1, world.ground.route.size()):
		var point: Vector2 = world.ground.route[i]
		if not await _walk(point):
			_expect(false, "Reached trail waypoint %d" % i)
			quit(1)
			return
		if is_equal_approx(point.x, 214.0):
			_expect(world.player.global_position.x > world.enclosure.upper.x, "Walked out through the east gate")
		for id: String in targets:
			if point.is_equal_approx(world.points[id]):
				await _press(KEY_F)
				_expect(world.stage == targets[id], "%s responds to F in the right order" % id)
	_expect(not world.ground.chunks.has(start_chunk), "Beach chunk unloaded several sectors inland")
	_expect(world.ground.chunks.size() <= 49, "Streaming resident window stays bounded")
	_expect(world.checkpoint == "shrine", "Shrine became the session checkpoint")
	await _press(KEY_R)
	var crafting_check: RefCounted = load("res://scripts/frontier/coast_crafting.gd").new()
	crafting_check.grant("wood", 2)
	crafting_check.grant("hide", 1)
	_expect(crafting_check.craft("rough_leather") and crafting_check.craft("trail_buckler")
		and int(crafting_check.stock.get("buckler", 0)) == 1, "Tannery leather feeds the forge buckler recipe")
	var here: Vector3 = world.player.global_position
	_expect(Vector2(here.x, here.z).distance_to(world.points.shrine) < 0.5, "R returns to the attuned shrine")
	_expect(world.stage == 3, "Recall retains route progress")
	print("Western Landing smoke: ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)


func _walk_route(route: Array) -> bool:
	for target: Vector2 in route:
		if not await _walk(target):
			return false
	return true


func _walk(to: Vector2) -> bool:
	world.player.use_autopilot = true
	for i in range(770):
		var p: Vector3 = world.player.global_position
		var delta := to - Vector2(p.x, p.z)
		if delta.length() < 0.65:
			world.player.autopilot = Vector3.ZERO
			await physics_frame
			return true
		world.player.autopilot = Vector3(delta.x, 0, delta.y).normalized()
		await physics_frame
	var p: Vector3 = world.player.global_position
	push_error("Stuck at %s going to %s" % [str(p), str(to)])
	return false


func _press(key: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.pressed = true
	Input.parse_input_event(e)
	await process_frame
	await process_frame
	var release := InputEventKey.new()
	release.physical_keycode = key
	Input.parse_input_event(release)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		ok = false
		push_error(label)
	else:
		print("OK: " + label)
