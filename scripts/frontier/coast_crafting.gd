extends RefCounted
## Session-only inventory and production rules. No dependency on character saves,
## guild ownership, visuals, or a future server's persistence layer.
const CONTENT := "res://data/frontier/crafting.json"

var labels: Dictionary = {}
var nodes: Dictionary[String, Dictionary] = {}
var recipes: Dictionary[String, Dictionary] = {}
var stock: Dictionary[String, int] = {}
var cooldown: Dictionary[String, float] = {}
var forge: Vector2


func _init() -> void:
	var config := JSON.parse_string(FileAccess.get_file_as_string(CONTENT)) as Dictionary
	labels = config.items
	for row: Dictionary in config.nodes:
		nodes[str(row.id)] = row
	for row: Dictionary in config.recipes:
		recipes[str(row.id)] = row
	forge = Vector2(float(config.forge[0]), float(config.forge[1]))


func grant(id: String, amount: int) -> void:
	if amount > 0 and labels.has(id):
		stock[id] = int(stock.get(id, 0)) + amount


func item_name(id: String) -> String:
	return str(labels.get(id, id))


func node_at(id: String) -> Vector2:
	var v: Array = nodes[id].at
	return Vector2(float(v[0]), float(v[1]))


func gather(id: String) -> String:
	if not nodes.has(id):
		return ""
	if cooldown.has(id):
		return "This spot is depleted. Check back later."
	var row: Dictionary = nodes[id]
	var item := str(row.item)
	var amount := int(row["yield"])
	grant(item, amount)
	cooldown[id] = float(row.regrow)
	return "Gathered %d × %s." % [amount, item_name(item)]


func advance(delta: float) -> Array[String]:
	var regrown: Array[String] = []
	for id: String in cooldown.keys():
		cooldown[id] -= delta
		if cooldown[id] <= 0.0:
			regrown.append(id)
			cooldown.erase(id)
	return regrown


func can_craft(id: String) -> bool:
	if not recipes.has(id):
		return false
	var required: Dictionary = recipes[id].cost
	for item: String in required:
		if int(stock.get(item, 0)) < int(required[item]):
			return false
	return true


func craft(id: String) -> bool:
	# Validate the entire recipe before changing any count.
	if not can_craft(id):
		return false
	var row: Dictionary = recipes[id]
	for item: String in row.cost:
		stock[item] -= int(row.cost[item])
	grant(str(row.item), 1)
	return true


func owned_text() -> String:
	var parts := PackedStringArray()
	for id: String in labels:
		if int(stock.get(id, 0)) > 0:
			parts.append("%d %s" % [stock[id], item_name(id)])
	return " · ".join(parts)


func costs_text(id: String) -> String:
	var parts := PackedStringArray()
	var req: Dictionary = recipes[id].cost
	for item: String in req:
		parts.append("%s %d/%d" % [item_name(item), int(stock.get(item, 0)), int(req[item])])
	return "   ·   ".join(parts)
