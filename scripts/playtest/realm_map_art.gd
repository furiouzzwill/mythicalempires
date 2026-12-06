extends Control
## Hand-authored campaign map, not a traversal or streaming terrain mesh.
const LAND := [
	Vector2(.21,.16), Vector2(.29,.11), Vector2(.36,.14), Vector2(.43,.08),
	Vector2(.54,.13), Vector2(.64,.11), Vector2(.72,.17), Vector2(.80,.15),
	Vector2(.89,.25), Vector2(.87,.34), Vector2(.96,.42), Vector2(.90,.52),
	Vector2(.94,.66), Vector2(.89,.74), Vector2(.81,.77), Vector2(.76,.86),
	Vector2(.66,.83), Vector2(.62,.91), Vector2(.55,.88), Vector2(.49,.94),
	Vector2(.43,.87), Vector2(.37,.90), Vector2(.32,.85), Vector2(.27,.86),
	Vector2(.18,.76), Vector2(.21,.68), Vector2(.12,.62), Vector2(.15,.53),
	Vector2(.10,.45), Vector2(.16,.39), Vector2(.12,.32), Vector2(.18,.26),
]
const NORTH := [Vector2(.12,.32),Vector2(.18,.26),Vector2(.21,.16),Vector2(.29,.11),Vector2(.36,.14),
	Vector2(.43,.08),Vector2(.54,.13),Vector2(.64,.11),Vector2(.72,.17),Vector2(.80,.15),Vector2(.89,.25),
	Vector2(.82,.32),Vector2(.73,.29),Vector2(.63,.35),Vector2(.53,.33),Vector2(.44,.39),
	Vector2(.34,.34),Vector2(.26,.38),Vector2(.16,.39)]
const FOREST := [Vector2(.16,.39),Vector2(.26,.38),Vector2(.34,.34),Vector2(.44,.39),
	Vector2(.53,.33),Vector2(.63,.35),Vector2(.73,.29),Vector2(.80,.38),Vector2(.76,.50),
	Vector2(.81,.58),Vector2(.70,.63),Vector2(.60,.60),Vector2(.49,.66),Vector2(.41,.61),
	Vector2(.30,.66),Vector2(.21,.68),Vector2(.12,.62),Vector2(.15,.53),Vector2(.10,.45)]
const WASTES := [Vector2(.73,.29),Vector2(.82,.32),Vector2(.89,.25),Vector2(.87,.34),Vector2(.96,.42),
	Vector2(.90,.52),Vector2(.94,.66),Vector2(.89,.74),Vector2(.81,.77),Vector2(.79,.68),
	Vector2(.81,.58),Vector2(.76,.50),Vector2(.80,.38)]

func _ready() -> void:
	resized.connect(queue_redraw)


func _points(points: Array, offset: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p * size + offset)
	return out


func _region(points: Array, color: Color) -> void:
	var p := _points(points)
	draw_colored_polygon(p, color)
	p.append(p[0])
	draw_polyline(p, Color("#e4d8a448"), 2.0, true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1d3442"))
	for x in range(1, 12):
		var vx := size.x * x / 12.0
		draw_line(Vector2(vx, 0), Vector2(vx, size.y), Color("#53718033"), 1.0)
	for y in range(1, 9):
		var vy := size.y * y / 9.0
		draw_line(Vector2(0, vy), Vector2(size.x, vy), Color("#53718033"), 1.0)
	draw_colored_polygon(_points(LAND, Vector2(0, 9)), Color("#101e27"))
	_region(LAND, Color("#8c7850"))
	_region(NORTH, Color("#69747a"))
	_region(FOREST, Color("#4d6c57"))
	_region(WASTES, Color("#80534c"))
	var land := PackedVector2Array(LAND)
	var north := PackedVector2Array(NORTH)
	var forest := PackedVector2Array(FOREST)
	var wasteland := PackedVector2Array(WASTES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4527
	for i in 425:
		var q := Vector2(rng.randf(), rng.randf())
		if not Geometry2D.is_point_in_polygon(q, land):
			continue
		var p := q * size
		var t := rng.randf_range(4.0, 13.0)
		if Geometry2D.is_point_in_polygon(q, north):
			draw_colored_polygon(PackedVector2Array([p + Vector2(-t, t / 2), p + Vector2(0, -t), p + Vector2(t, t / 2)]), Color("#a6b0af7f"))
			draw_line(p + Vector2(0, -t), p + Vector2(t, t / 2), Color("#dae0cd9a"), 1.0, true)
		elif Geometry2D.is_point_in_polygon(q, forest):
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 4), p + Vector2(0, -8), p + Vector2(4, 4)]), Color("#253e35b0"))
		elif Geometry2D.is_point_in_polygon(q, wasteland):
			draw_line(p, p + Vector2(t / 2, -t), Color("#ae7768a5"), 2.0, true)
		else:
			draw_arc(p, t, 0.3, 2.5, 6, Color("#c3b38865"), 1.0, true)
	var river := _points([Vector2(.50,.29), Vector2(.48,.39),Vector2(.54,.48),Vector2(.49,.58),
		Vector2(.52,.68), Vector2(.56,.75),Vector2(.51,.83), Vector2(.49,.94)])
	draw_polyline(river, Color("#294d5a"), 8, true)
	draw_polyline(river, Color("#6c949c"), 3, true)
	_route([Vector2(.45,.75),Vector2(.38,.72),Vector2(.32,.77),Vector2(.25,.75)], true)
	_route([Vector2(.45,.75),Vector2(.38,.64),Vector2(.42,.52),Vector2(.48,.41),Vector2(.49,.24)], false)
	_route([Vector2(.45,.75),Vector2(.60,.73),Vector2(.69,.66),Vector2(.77,.61),Vector2(.86,.51)], false)
	var compass := Vector2(size.x - 50, 55)
	draw_circle(compass, 24, Color("#e2d2a668"), false, 1.0, true)
	draw_line(compass - Vector2(0, 19), compass + Vector2(0, 19), Color("#e2d2a6"), 2.0, true)
	draw_line(compass - Vector2(18, 0), compass + Vector2(18, 0), Color("#e2d2a6"), 1.0, true)
	draw_string(UIKit.display(700), compass + Vector2(-6,-28), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#e2d2a6"))


func _route(points: Array, active: bool) -> void:
	var p := _points(points)
	for i in p.size() - 1:
		draw_dashed_line(p[i], p[i + 1], Color("#ffe0a3" if active else "#d6c6a0a0"), 2.5, 8.0, false, true)
