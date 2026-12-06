extends Node
## The hero in play: level, experience, health, gear, bags, money and quests.
## Available everywhere as the Hero autoload, so it carries over between scenes, and saved
## per character to user://progress/<name>.json.
##
## Quest objectives:
##   kill     {"target": monster id, "count"}   counted when you kill one
##   use      {"target": object kind, "count"}  counted when you press F on one (sheep...)
##   collect  {"item": item id, "count"}        read from your bags, so dropping or using items counts
##   ability  {"slot": 0-3}                     use that class ability on a practice dummy
## A quest with no objectives (talk to someone, carry something) is complete as soon as you take it.

signal changed            ## health, resource, stats, money or level
signal bag_changed
signal quests_changed
signal leveled(level: int)
signal xp_gained(amount: int)
signal message(text: String, color: Color)
## kind: "accepted", "progress", "objective_done", "complete", "turned_in", "abandoned"
signal quest_event(kind: String, quest_id: String, detail: String)

const STARTER_KITS := preload("res://scripts/playtest/starter_kits.gd")
const SAVE_DIR := "user://progress"
const STACK_MAX := 20

var char_name := ""
var cls := "warrior"
var race := "valoria"
var sex := "male"
var level := 1
var xp := 0
var copper := 0
var hp := 1.0
var res := 0.0
var alive := true
var equip := {"weapon": null, "armor": null, "trinket": null}
var bag: Array = []
var bag_slots := 16
## quest id -> {"state": "active" | "done", "progress": [counts per objective]}
var quests := {}
var explored := {}
## Where the hero stood at the last save: {"pos": Vector3, "yaw": float}; empty = the farm.
var saved_spot := {}
var loaded := false
var weapon_swap_locked := false
var _shared_weapons := false


## Starts play as a character: picks up their saved progress, or a fresh start.
func begin(c: Dictionary, fresh: bool = false) -> void:
	char_name = str(c.get("name", "Hero"))
	cls = str(c.get("class", "warrior"))
	race = str(c.get("race", "valoria"))
	sex = str(c.get("sex", "male"))
	_shared_weapons = race == "valoria" and c.has("playtest_palette")
	weapon_swap_locked = false
	FieldsData.use(GameData.start_for(race).get("data", FieldsData.PATH))  # this race's start zone
	if fresh or not _load():
		_new_hero()
		if _shared_weapons:
			_grant_starting_kit(STARTER_KITS.normalize(c.get("starter_kit")))
	loaded = true
	_sync_character()
	changed.emit()
	bag_changed.emit()
	quests_changed.emit()


func uses_shared_weapons() -> bool:
	return _shared_weapons


func combat_style() -> String:
	return STARTER_KITS.combat_style(equip.get("weapon")) if _shared_weapons else cls


func _grant_starting_kit(id: String) -> void:
	var kit: Dictionary = STARTER_KITS.KITS[STARTER_KITS.normalize(id)]
	equip["weapon"] = STARTER_KITS.make_weapon(kit.primary)
	bag.append(STARTER_KITS.make_weapon(kit.backup))
	bag.append({"id": kit.supply, "count": 1})
	refill()


func _new_hero() -> void:
	level = 1
	xp = 0
	copper = 0
	bag = []
	bag_slots = int(FieldsData.tune("bag_slots"))
	quests = {}
	explored = {}
	saved_spot = {}
	equip = {"weapon": Items.make_gear(cls, "weapon", 1, 0, "", "", 0), "armor": null, "trinket": null}
	alive = true
	refill()


## Full health, and a full resource for classes that start full (mana, focus).
func refill() -> void:
	var s := stats()
	hp = s.max_hp
	var C: Dictionary = GameData.class_for(race, combat_style())
	res = s.res_max if float(C.get("resStart", 0)) > 0.0 else 0.0


## Where the hero comes into the world: the last save spot, or the start zone's spawn
## (Brightmeadow Farm for Valorians).
func spawn_point() -> Dictionary:
	if saved_spot.has("pos"):
		return saved_spot.duplicate()
	var sp: Dictionary = FieldsData.data().get("spawn", {})
	return {"pos": Vector3(float(sp.get("x", 0)), 0, float(sp.get("z", 18))), "yaw": float(sp.get("yaw", 0))}


func farm_spawn() -> Dictionary:
	var sp: Dictionary = FieldsData.data().get("spawn", {})
	return {"pos": Vector3(float(sp.get("x", 0)), 0, float(sp.get("z", 18))), "yaw": float(sp.get("yaw", 0))}


# ---------------------------------------------------------------- stats

func race_fx() -> Dictionary:
	return GameData.races.get(race, {}).get("fx", {})


func gear(key: String) -> float:
	var t := 0.0
	for slot in equip:
		if equip[slot] is Dictionary:
			t += float(equip[slot].get(key, 0.0))
	return t


## Everything combat needs, worked out from class, level, race and gear.
func stats() -> Dictionary:
	var C: Dictionary = GameData.class_for(race, combat_style())
	var fx := race_fx()
	var L := level
	return {
		"max_hp": roundi((float(C.get("hp", 100)) + float(C.get("hpPerLevel", 20)) * (L - 1)) * float(fx.get("hp", 1.0)) + gear("hp")),
		"power": float(C.get("power", 14)) + float(C.get("powerPerLevel", 3)) * (L - 1) + gear("dmg"),
		"armor": float(C.get("armor", 0)) + gear("armor"),
		"crit": FieldsData.tune("crit_chance") + float(fx.get("crit", 0.0)) + gear("crit"),
		"regen": float(fx.get("regen", 1.0)) * (1.0 + gear("regen")),
		"res_max": float(C.get("resMax", 100)) + (10.0 * (L - 1) if C.get("resource", "") == "mana" else 0.0),
		"ability": float(fx.get("ability", 1.0)),
		"taken": float(fx.get("taken", 1.0)),
		"xp": float(fx.get("xp", 1.0)),
		"speed": float(fx.get("speed", 1.0)),
	}


func resource_name() -> String:
	return str(GameData.class_for(race, combat_style()).get("resource", "mana"))


func xp_needed() -> int:
	return FieldsData.xp_to_next(level)


## Adds experience (the race's bonus included) and levels up as many times as it covers.
## Returns the experience actually gained.
func gain_xp(base: float) -> int:
	var cap := int(FieldsData.tune("level_cap"))
	if level >= cap:
		return 0
	var amount := roundi(base * stats().xp)
	if amount <= 0:
		return 0
	xp += amount
	xp_gained.emit(amount)
	while level < cap and xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		if level >= cap:
			xp = 0
		refill()
		_sync_character()
		leveled.emit(level)
	changed.emit()
	return amount


func add_copper(n: int) -> void:
	copper += n
	changed.emit()


func _sync_character() -> void:
	if GameState.character.get("name", "") == char_name:
		GameState.character["level"] = level


# ---------------------------------------------------------------- bags

func count_item(id: String) -> int:
	var n := 0
	for it in bag:
		if not Items.is_gear(it) and it.get("id", "") == id:
			n += int(it.get("count", 1))
	return n


func free_slots() -> int:
	return bag_slots - bag.size()


## Puts count of a stackable item in the bags. Returns how many fit.
func add_item(id: String, count: int = 1) -> int:
	var def := FieldsData.item(id)
	var cap := 9999 if def.get("kind", "") == "quest" else STACK_MAX
	var left := count
	for it in bag:
		if left <= 0:
			break
		if not Items.is_gear(it) and it.get("id", "") == id and int(it.count) < cap:
			var room := cap - int(it.count)
			var put := mini(room, left)
			it.count = int(it.count) + put
			left -= put
	# a quest item always goes in, even with full bags: it takes a slot past the end until
	# there's room again, so a boss's drop or a quest's papers are never lost
	var quest: bool = def.get("kind", "") == "quest"
	while left > 0 and (free_slots() > 0 or quest):
		var put := mini(cap, left)
		bag.append({"id": id, "count": put})
		left -= put
	var added := count - left
	if added > 0:
		bag_changed.emit()
		_collect_changed(id)
	if left > 0:
		message.emit("Your bags are full", UIKit.ERROR)
	return added


func remove_item(id: String, count: int = 1) -> int:
	var left := count
	for i in range(bag.size() - 1, -1, -1):
		if left <= 0:
			break
		var it = bag[i]
		if Items.is_gear(it) or it.get("id", "") != id:
			continue
		var take := mini(int(it.count), left)
		it.count = int(it.count) - take
		left -= take
		if int(it.count) <= 0:
			bag.remove_at(i)
	var removed := count - left
	if removed > 0:
		bag_changed.emit()
		_collect_changed(id)
	return removed


func add_gear(it: Dictionary) -> bool:
	if free_slots() <= 0:
		message.emit("Your bags are full", UIKit.ERROR)
		return false
	bag.append(it)
	bag_changed.emit()
	return true


## Wears a piece of gear from the bags; what was worn goes back in its place.
func equip_from_bag(index: int) -> bool:
	if index < 0 or index >= bag.size() or not Items.is_gear(bag[index]):
		return false
	var it: Dictionary = bag[index]
	if _shared_weapons and it.slot == "weapon" and (weapon_swap_locked or not alive):
		message.emit("Swap weapons once you're out of combat.", UIKit.ERROR)
		return false
	var old_style := combat_style()
	var old = equip.get(it.slot)
	var hp_frac := hp / maxf(1.0, stats().max_hp)
	equip[it.slot] = it
	if old is Dictionary:
		bag[index] = old
	else:
		bag.remove_at(index)
	hp = hp_frac * stats().max_hp
	_adjust_weapon_resource(old_style)
	bag_changed.emit()
	changed.emit()
	return true


func _adjust_weapon_resource(previous_style: String) -> void:
	if combat_style() != previous_style:
		var kit: Dictionary = GameData.class_for(race, combat_style())
		res = stats().res_max if float(kit.get("resStart", 0)) > 0.0 else 0.0
	else:
		res = minf(res, stats().res_max)


func unequip(slot: String) -> bool:
	if _shared_weapons and slot == "weapon":
		message.emit("Equip a different weapon from your bag to swap.", UIKit.ERROR)
		return false
	if not (equip.get(slot) is Dictionary) or free_slots() <= 0:
		return false
	bag.append(equip[slot])
	equip[slot] = null
	hp = minf(hp, stats().max_hp)
	bag_changed.emit()
	changed.emit()
	return true


func destroy(index: int) -> void:
	if index < 0 or index >= bag.size():
		return
	var it: Dictionary = bag[index]
	bag.remove_at(index)
	bag_changed.emit()
	if not Items.is_gear(it):
		_collect_changed(it.get("id", ""))


# ---------------------------------------------------------------- quests

## "unavailable", "available", "active", "complete" (ready to hand in) or "done".
func quest_state(id: String) -> String:
	if quests.has(id):
		var q: Dictionary = quests[id]
		if q.state == "done":
			return "done"
		return "complete" if is_complete(id) else "active"
	return "available" if can_accept(id) else "unavailable"


func can_accept(id: String) -> bool:
	var q := FieldsData.quest(id)
	if q.is_empty() or quests.has(id):
		return false
	if level < int(q.get("min_level", 1)):
		return false
	for r in q.get("requires", []):
		if quest_state(r) != "done":
			return false
	return true


func accept(id: String) -> bool:
	if not can_accept(id):
		return false
	var q := FieldsData.quest(id)
	var progress := []
	for o in q.get("objectives", []):
		progress.append(0)
	quests[id] = {"state": "active", "progress": progress}
	for pair in q.get("start_items", []):
		add_item(pair[0], int(pair[1]))
	for spec in q.get("start_gear", []):
		var g := Items.from_spec(cls, spec)
		if add_gear(g):
			message.emit("You receive: %s. Open your bags (B) to put it on." % Items.name_of(g), Items.color_of(g))
	var sb: Dictionary = q.get("start_bag", {})
	if not sb.is_empty() and not explored.has("bag_" + id):
		explored["bag_" + id] = true
		bag_slots += int(sb.get("slots", 0))
		message.emit("You receive: %s (%d more bag slots)" % [sb.get("name", "a bag"), int(sb.get("slots", 0))], Color("#1eff00"))
		bag_changed.emit()
	_refresh_collect(id)
	quest_event.emit("accepted", id, "")
	quests_changed.emit()
	if is_complete(id) and not q.get("objectives", []).is_empty():
		quest_event.emit("complete", id, "")
	return true


## Objective progress, with collect objectives read from the bags.
func progress(id: String) -> Array:
	if not quests.has(id):
		return []
	return quests[id].progress


func is_complete(id: String) -> bool:
	if not quests.has(id):
		return false
	var q := FieldsData.quest(id)
	var objs: Array = q.get("objectives", [])
	var p: Array = quests[id].progress
	for i in objs.size():
		if int(p[i]) < int(objs[i].get("count", 1)):
			return false
	return true


## Hands a quest in: takes its items, gives its rewards. choice picks a "choice" reward.
func turn_in(id: String, choice: int = -1) -> bool:
	if quest_state(id) != "complete":
		return false
	var q := FieldsData.quest(id)
	var r: Dictionary = q.get("rewards", {})
	var choices: Array = r.get("choice", [])
	if not choices.is_empty() and (choice < 0 or choice >= choices.size()):
		return false
	var gear_out: Array = []
	for spec in r.get("items", []):
		if spec is Dictionary:
			gear_out.append(Items.from_spec(cls, spec))
	if not choices.is_empty():
		gear_out.append(Items.from_spec(cls, choices[choice]))
	var stacks: Array = []
	for spec in r.get("items", []):
		if spec is Array:
			stacks.append(spec)
	# room for the rewards once the quest's own items are taken
	var freed := 0
	for o in q.get("objectives", []):
		if o.get("type", "") == "collect" and count_item(o.item) <= int(o.count):
			freed += 1
	if free_slots() + freed < gear_out.size() + stacks.size():
		message.emit("Make room in your bags first", UIKit.ERROR)
		return false
	for o in q.get("objectives", []):
		if o.get("type", "") == "collect":
			remove_item(o.item, int(o.count))
	for pair in q.get("take_items", []):
		remove_item(pair[0], int(pair[1]))
	quests[id].state = "done"
	for g in gear_out:
		add_gear(g)
		message.emit("You receive: " + Items.name_of(g), Items.color_of(g))
	for pair in stacks:
		add_item(pair[0], int(pair[1]))
		message.emit("You receive: %s x%d" % [FieldsData.item(pair[0]).get("name", pair[0]), int(pair[1])], Color("#e8e8e8"))
	if r.has("copper"):
		add_copper(int(r.copper))
		message.emit("You receive: " + Items.money(int(r.copper)), Color("#ffd76a"))
	quest_event.emit("turned_in", id, "")
	if r.has("xp"):
		gain_xp(float(r.xp))
	quests_changed.emit()
	return true


func abandon(id: String) -> void:
	if not quests.has(id) or quests[id].state == "done":
		return
	var q := FieldsData.quest(id)
	quests.erase(id)
	for o in q.get("objectives", []):
		if o.get("type", "") == "collect" and FieldsData.item(o.item).get("kind", "") == "quest" and not _item_wanted_elsewhere(o.item):
			remove_item(o.item, count_item(o.item))
	for pair in q.get("start_items", []):
		remove_item(pair[0], int(pair[1]))
	quest_event.emit("abandoned", id, "")
	quests_changed.emit()


func _item_wanted_elsewhere(item: String) -> bool:
	for id in quests:
		if quests[id].state != "active":
			continue
		for o in FieldsData.quest(id).get("objectives", []):
			if o.get("item", "") == item:
				return true
	return false


## Quests in progress (not yet handed in), in the order they were taken.
func active_quests() -> Array:
	var out := []
	for id in quests:
		if quests[id].state == "active":
			out.append(id)
	return out


func notify_kill(monster_id: String) -> void:
	_count("kill", monster_id)


func notify_use(kind: String) -> void:
	_count("use", kind)


## A class ability (bar slot 0-3) landed on a practice dummy.
func notify_ability(slot: int) -> void:
	for id in active_quests():
		var objs: Array = FieldsData.quest(id).get("objectives", [])
		var p: Array = quests[id].progress
		var was := is_complete(id)
		for i in objs.size():
			var o: Dictionary = objs[i]
			if o.get("type", "") == "ability" and int(o.get("slot", -1)) == slot and int(p[i]) < int(o.get("count", 1)):
				p[i] = int(p[i]) + 1
				_announce(id, i, was)
				break


func _count(kind: String, target: String) -> void:
	for id in active_quests():
		var objs: Array = FieldsData.quest(id).get("objectives", [])
		var p: Array = quests[id].progress
		var was := is_complete(id)
		for i in objs.size():
			var o: Dictionary = objs[i]
			if o.get("type", "") == kind and o.get("target", "") == target and int(p[i]) < int(o.count):
				p[i] = int(p[i]) + 1
				_announce(id, i, was)
				break


## True if an active quest still needs more of this item (quest items only drop then).
func wants_item(item: String) -> bool:
	for id in active_quests():
		var objs: Array = FieldsData.quest(id).get("objectives", [])
		for o in objs:
			if o.get("type", "") == "collect" and o.get("item", "") == item and count_item(item) < int(o.count):
				return true
	return false


## True if an active quest has a "use" objective for this kind that isn't finished.
func wants_use(kind: String) -> bool:
	for id in active_quests():
		var objs: Array = FieldsData.quest(id).get("objectives", [])
		var p: Array = quests[id].progress
		for i in objs.size():
			if objs[i].get("type", "") == "use" and objs[i].get("target", "") == kind and int(p[i]) < int(objs[i].count):
				return true
	return false


func _collect_changed(item: String) -> void:
	for id in active_quests():
		var objs: Array = FieldsData.quest(id).get("objectives", [])
		for i in objs.size():
			if objs[i].get("type", "") == "collect" and objs[i].get("item", "") == item:
				var was := is_complete(id)
				var before := int(quests[id].progress[i])
				_refresh_collect(id)
				if int(quests[id].progress[i]) > before:
					_announce(id, i, was)
				elif int(quests[id].progress[i]) != before:
					quests_changed.emit()


func _refresh_collect(id: String) -> void:
	var objs: Array = FieldsData.quest(id).get("objectives", [])
	for i in objs.size():
		if objs[i].get("type", "") == "collect":
			quests[id].progress[i] = mini(count_item(objs[i].item), int(objs[i].count))


func _announce(id: String, i: int, was_complete: bool) -> void:
	var o: Dictionary = FieldsData.quest(id).get("objectives", [])[i]
	var n := int(quests[id].progress[i])
	quest_event.emit("progress", id, "%s: %d/%d" % [objective_label(o), n, int(o.count)])
	if n >= int(o.count):
		quest_event.emit("objective_done", id, objective_label(o))
	if not was_complete and is_complete(id):
		quest_event.emit("complete", id, "")
	quests_changed.emit()


func objective_label(o: Dictionary) -> String:
	if o.has("label"):
		return o.label
	match o.get("type", ""):
		"collect":
			return FieldsData.item(o.get("item", "")).get("name", "Item")
		"ability":
			var ids: Array = GameData.class_for(race, combat_style()).get("abilities", [])
			var slot := int(o.get("slot", 0))
			var n: String = GameData.abilities.get(ids[slot], {}).get("name", "Ability") if slot < ids.size() else "Ability"
			return n + " on a dummy"
	return str(o.get("target", "?")).capitalize()


## For a person's head: "!" (has a quest for you), "?" (you can hand one in), "…" (one of
## theirs is in progress) or "".
func marker_for(npc_id: String) -> String:
	var waiting := false
	for id in FieldsData.quest_ids():
		var q := FieldsData.quest(id)
		var st := quest_state(id)
		if q.get("ender", "") == npc_id and st == "complete":
			return "?"
		if q.get("ender", "") == npc_id and st == "active":
			waiting = true
	for id in FieldsData.quest_ids():
		if FieldsData.quest(id).get("giver", "") == npc_id and quest_state(id) == "available":
			return "!"
	return "…" if waiting else ""


## What a person has to say about quests: [{id, kind}] with kind "turn_in", "offer" or "waiting".
func quest_options(npc_id: String) -> Array:
	var out := []
	for id in FieldsData.quest_ids():
		var q := FieldsData.quest(id)
		var st := quest_state(id)
		if q.get("ender", "") == npc_id and st == "complete":
			out.append({"id": id, "kind": "turn_in"})
	for id in FieldsData.quest_ids():
		var q := FieldsData.quest(id)
		if q.get("giver", "") == npc_id and quest_state(id) == "available":
			out.append({"id": id, "kind": "offer"})
	for id in FieldsData.quest_ids():
		var q := FieldsData.quest(id)
		if q.get("ender", "") == npc_id and quest_state(id) == "active":
			out.append({"id": id, "kind": "waiting"})
	return out


# ---------------------------------------------------------------- buying and selling

## Buys one thing a vendor sells: {"item": id} or {"gear": spec}, with a "price" in copper.
func buy(entry: Dictionary) -> bool:
	var price := int(entry.get("price", 0))
	if copper < price:
		message.emit("You don't have enough money", UIKit.ERROR)
		return false
	if entry.has("gear"):
		var g := Items.from_spec(cls, entry.gear)
		if not add_gear(g):
			return false
		message.emit("You bought: " + Items.name_of(g), Items.color_of(g))
	else:
		if add_item(entry.item, 1) <= 0:
			return false
		message.emit("You bought: " + str(FieldsData.item(entry.item).get("name", entry.item)), Color("#e8e8e8"))
	copper -= price
	changed.emit()
	return true


## Sells what's in a bag slot (one of a stack). Quest items can't be sold.
func sell(index: int) -> bool:
	if index < 0 or index >= bag.size():
		return false
	var it: Dictionary = bag[index]
	var price := Items.sell_price(it)
	if price <= 0:
		message.emit("No one will buy that", UIKit.ERROR)
		return false
	if Items.is_gear(it):
		bag.remove_at(index)
		bag_changed.emit()
	else:
		remove_item(it.id, 1)
	copper += price
	message.emit("Sold %s for %s" % [Items.name_of(it), Items.money(price)], Color("#ffd76a"))
	changed.emit()
	return true


# ---------------------------------------------------------------- saving

func save_path() -> String:
	var slug := char_name.to_lower().strip_edges().replace(" ", "_")
	return "%s/%s.json" % [SAVE_DIR, slug if slug != "" else "hero"]


func save(spot: Dictionary = {}) -> void:
	if not loaded:
		return
	if spot.has("pos"):
		saved_spot = spot
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	var out := {
		"v": 1, "name": char_name, "class": cls, "race": race, "level": level, "xp": xp,
		"copper": copper, "hp": hp, "res": res, "equip": equip, "bag": bag, "bag_slots": bag_slots,
		"quests": quests, "explored": explored, "zone": FieldsData.path(),
	}
	if saved_spot.has("pos"):
		var p: Vector3 = saved_spot.pos
		out["spot"] = [p.x, p.y, p.z, float(saved_spot.get("yaw", 0.0))]
	var f := FileAccess.open(save_path(), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(out, " "))


func _load() -> bool:
	if not FileAccess.file_exists(save_path()):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path()))
	if typeof(d) != TYPE_DICTIONARY or d.get("class", "") != cls or d.get("race", race) != race:
		return false
	# saved somewhere else (e.g. before this race had its own start zone): keep the hero, but
	# start at this zone's spawn and drop quests this zone doesn't have
	var same_zone: bool = str(d.get("zone", FieldsData.PATH)) == FieldsData.path()
	level = int(d.get("level", 1))
	xp = int(d.get("xp", 0))
	copper = int(d.get("copper", 0))
	equip = {"weapon": null, "armor": null, "trinket": null}
	for slot in d.get("equip", {}):
		equip[slot] = d.equip[slot]
	bag = d.get("bag", [])
	for it in bag:
		if it.has("count"):
			it.count = int(it.count)
	bag_slots = int(d.get("bag_slots", FieldsData.tune("bag_slots")))
	quests = {}
	var qs: Dictionary = d.get("quests", {})
	for id in qs:
		if FieldsData.quest(id).is_empty():
			continue
		var p: Array = []
		for v in qs[id].get("progress", []):
			p.append(int(v))
		quests[id] = {"state": qs[id].get("state", "active"), "progress": p}
	explored = d.get("explored", {})
	saved_spot = {}
	if d.has("spot") and same_zone:
		var s: Array = d.spot
		saved_spot = {"pos": Vector3(s[0], s[1], s[2]), "yaw": float(s[3])}
	alive = true
	hp = clampf(float(d.get("hp", 1)), 1.0, stats().max_hp)
	res = clampf(float(d.get("res", 0)), 0.0, stats().res_max)
	return true
