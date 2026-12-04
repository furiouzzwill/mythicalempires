class_name MaterialLibrary
extends RefCounted
## The textured materials for every Blender-made Valoria asset, looked up by material name.
##
## The kit's GLBs only carry stand-in colours under names like "stone_white" or "slate_blue".
## apply_to_scene() swaps each one for the material defined here: tiling textures projected
## from world space (triplanar), so a wall is the same size of stone however it's scaled.

const TEX := "res://assets/textures/valoria/%s_%s.jpg"


## A texture by name: Valoria's ("rock"), or another set's by folder ("thalindor/frost_cliff").
## kind is "albedo" or "normal".
static func tex_path(name: String, kind: String) -> String:
	if "/" in name:
		return "res://assets/textures/%s_%s.jpg" % [name, kind]
	return TEX % [name, kind]

## name: texture, metres covered by one tile, and optional tint, roughness, metal, glow, two-sided
const DEFS := {
	"stone_white": {"tex": "stone_white", "tile": 2.4},
	"stone_grey": {"tex": "stone_grey", "tile": 2.4, "tint": Color(0.78, 0.78, 0.78)},
	"rock": {"tex": "rock", "tile": 3.0},
	# Smaller, softer and a little less bright than the picture, so the streets read as stone
	# without competing with the buildings. "bump" scales how deep the normal map reads.
	"cobblestone": {"tex": "cobblestone_street", "tile": 2.0, "tint": Color(0.8, 0.776, 0.744), "bump": 0.55},
	"plaster": {"tex": "plaster", "tile": 3.0},
	"plaster_in": {"tex": "plaster", "tile": 3.0, "tint": Color(0.8, 0.73, 0.62)},
	"timber": {"tex": "timber", "tile": 1.6},
	"planks": {"tex": "planks", "tile": 1.6},
	# Inside rooms. "uv" materials follow the model's own UVs (in metres), so wood grain runs along
	# a beam and boards cross the ceiling whichever way the building faces.
	"stone_in": {"tex": "stone_block", "tile": 2.0},
	"ceiling": {"tex": "ceiling_planks", "tile": 2.0, "uv": true},
	"beam": {"tex": "beam_oak", "tile": 2.0, "uv": true},
	"paint_blue": {"tex": "paint_blue", "tile": 1.6},
	"slate_blue": {"tex": "slate_blue", "tile": 2.2},
	"thatch": {"tex": "thatch", "tile": 2.0},
	"hay": {"tex": "thatch", "tile": 1.4, "tint": Color(1.1, 1.0, 0.8)},
	"iron": {"tex": "iron", "tile": 1.0, "rough": 0.45, "metal": 0.6},
	"cloth_blue": {"tex": "cloth_blue", "tile": 1.2, "two_sided": true},
	"cloth_cream": {"tex": "cloth_cream", "tile": 1.2, "two_sided": true},
	"cloth_red": {"tex": "cloth_red", "tile": 1.2, "two_sided": true},
	"leaves": {"tex": "leaves", "tile": 2.2},
	"pine_leaves": {"tex": "leaves", "tile": 2.2, "tint": Color(0.55, 0.72, 0.6)},
	"bark": {"tex": "bark", "tile": 1.6},
	"grass": {"tex": "grass", "tile": 6.0},
	"dirt": {"tex": "dirt_earth", "tile": 4.0},
	"gold": {"color": Color(0.85, 0.64, 0.26), "rough": 0.3, "metal": 1.0},
	"glass_lit": {"color": Color(1.0, 0.78, 0.45), "glow": Color(1.0, 0.7, 0.35), "glow_energy": 1.6},
	"flame": {"color": Color(1.0, 0.6, 0.2), "glow": Color(1.0, 0.5, 0.12), "glow_energy": 5.0},
	"water": {"color": Color(0.06, 0.13, 0.15), "rough": 0.05, "metal": 0.2},
	"apple": {"color": Color(0.62, 0.07, 0.05), "rough": 0.4},
	"bread": {"color": Color(0.72, 0.46, 0.2)},
	"cheese": {"color": Color(0.92, 0.72, 0.32), "rough": 0.6},
	"flower_blue": {"color": Color(0.3, 0.42, 0.95)},
	"flower_white": {"color": Color(0.96, 0.95, 0.9)},
	"shadow": {"color": Color(0.02, 0.02, 0.02)},
	"rope": {"color": Color(0.55, 0.45, 0.3)},
	"glass": {"color": Color(0.74, 0.82, 0.86, 0.16), "rough": 0.04, "alpha": true, "two_sided": true},
	"glass_day": {"color": Color(0.78, 0.86, 0.98), "glow": Color(0.7, 0.8, 0.95), "glow_energy": 0.8},
	"bottle": {"color": Color(0.1, 0.22, 0.12), "rough": 0.25},
	"leather": {"color": Color(0.35, 0.2, 0.1), "rough": 0.7},
	"embers": {"color": Color(1.0, 0.35, 0.08), "glow": Color(1.0, 0.3, 0.05), "glow_energy": 3.5},
	"pewter": {"color": Color(0.6, 0.6, 0.62), "rough": 0.4, "metal": 0.7},
	"wax": {"color": Color(0.93, 0.88, 0.76)},
	"steel": {"color": Color(0.72, 0.74, 0.78), "rough": 0.3, "metal": 0.9},
}

static var _cache := {}
## Texture sets to swap in for others (e.g. {"dirt_earth": "dirt"} to compare with the old dirt).
static var swap := {}
static var _done_meshes := {}


static func get_material(name: String) -> Material:
	if _cache.has(name):
		return _cache[name]
	var d: Dictionary = DEFS.get(name, {})
	if d.is_empty():
		return null
	var m := StandardMaterial3D.new()
	m.resource_name = name
	if d.has("tex"):
		var tex: String = swap.get(d.tex, d.tex)
		m.albedo_texture = load(TEX % [tex, "albedo"])
		m.normal_enabled = true
		m.normal_texture = load(TEX % [tex, "normal"])
		m.normal_scale = d.get("bump", 1.0)
		if not d.get("uv", false):
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_triplanar_sharpness = 4.0
		m.uv1_scale = Vector3.ONE / float(d.tile)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = d.get("tint", d.get("color", Color.WHITE))
	m.roughness = d.get("rough", 0.9)
	m.metallic = d.get("metal", 0.0)
	if d.has("glow"):
		m.emission_enabled = true
		m.emission = d.glow
		m.emission_energy_multiplier = d.get("glow_energy", 1.0)
	if d.get("alpha", false):
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.metallic_specular = 0.9
	if d.get("two_sided", false):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[name] = m
	return m


## Swap stand-in materials for the library's under a node. Meshes are shared between copies
## of the same asset, so each mesh only needs doing once.
static func apply_to_scene(root: Node) -> void:
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi in meshes:
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null or _done_meshes.has(mesh.get_rid()):
			continue
		_done_meshes[mesh.get_rid()] = true
		for i in mesh.get_surface_count():
			var old := mesh.surface_get_material(i)
			var key := old.resource_name if old else ""
			var m := get_material(key)
			if m:
				mesh.surface_set_material(i, m)
