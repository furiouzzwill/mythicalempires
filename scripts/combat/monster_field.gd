class_name MonsterField
extends Node3D
## All the monsters in a map. The map says where each spawn camp sits (camps: spawn id ->
## [Vector2 centre (x, z), radius]); what lives there, how many and at what levels comes from
## the spawns in data/game_data.json. Runs every monster's brain each frame.

signal monster_died(monster: Monster, heroes: Array)

var monsters: Array[Monster] = []
## The heroes monsters can see and fight (HeroCombat nodes).
var heroes: Array = []
var _rng := RandomNumberGenerator.new()


func setup(terrain, camps: Dictionary, seed_value: int = 99) -> void:
	_rng.seed = seed_value
	for sp in GameData.spawns:
		var id: String = sp.get("id", "")
		if not camps.has(id):
			continue
		var camp: Array = camps[id]
		var centre: Vector2 = camp[0]
		var radius: float = camp[1]
		var r_min := float(sp.get("rMin", 0.0)) * radius / maxf(float(sp.get("r", radius)), 1.0)
		var lv: Array = sp.get("lv", [1, 1])
		for i in int(sp.get("n", 1)):
			var a := _rng.randf() * TAU
			var d := r_min + _rng.randf() * (radius - r_min)
			var x := centre.x + cos(a) * d
			var z := centre.y + sin(a) * d
			var m := Monster.new()
			m.name = "%s_%d" % [sp.get("type", "monster"), i]
			add_child(m)
			m.setup(self, sp.get("type", "wolf"), _rng.randi_range(int(lv[0]), int(lv[1])), Vector3(x, terrain.height(x, z), z), terrain, _rng)
			m.died.connect(_on_died)
			monsters.append(m)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	for m in monsters:
		m.tick(dt, heroes)


func _on_died(m: Monster) -> void:
	var credit: Array = []
	for h in m.threat:
		if is_instance_valid(h):
			credit.append(h)
	monster_died.emit(m, credit)


## Living monsters within a distance of a point, nearest first.
func living_near(p: Vector3, radius: float) -> Array[Monster]:
	var out: Array[Monster] = []
	for m in monsters:
		if not m.is_dead() and Vector2(m.position.x - p.x, m.position.z - p.z).length() <= radius:
			out.append(m)
	out.sort_custom(func(a, b): return a.position.distance_squared_to(p) < b.position.distance_squared_to(p))
	return out
