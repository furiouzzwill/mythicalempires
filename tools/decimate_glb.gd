## Cuts a GLB's triangle count with Godot's own simplifier (the one it uses to make lighter
## versions of a mesh for distance), keeping its UVs, normals and textures: it only drops
## triangles and the points nothing uses any more. For Meshy downloads that skipped Remesh
## and came out with a million triangles or more, when Blender isn't around.
##
##   godot --headless --path . -s res://tools/decimate_glb.gd -- in.glb out.glb 40000
##
## Then shrink its textures with tools/shrink_glb.py. Like Blender's decimate, it can soften
## big flat walls; Meshy's Remesh (which re-bakes the textures) is still the better choice
## for whole buildings.
extends SceneTree


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		printerr("usage: -- in.glb out.glb triangles")
		quit(1)
		return
	var src: String = args[0]
	var dst: String = args[1]
	var target := int(args[2])
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(src, state) != OK:
		printerr("can't read ", src)
		quit(1)
		return
	var total := 0
	for gm in state.meshes:
		var im: ImporterMesh = gm.mesh
		for s in im.get_surface_count():
			total += _tris(im.get_surface_arrays(s))
	var ratio := minf(1.0, float(target) / maxf(1.0, float(total)))
	var after := 0
	for gm in state.meshes:
		var im: ImporterMesh = gm.mesh
		if ratio < 1.0:
			im.generate_lods(25.0, 60.0, [])
		var out := ImporterMesh.new()
		out.set_blend_shape_mode(im.get_blend_shape_mode())
		for s in im.get_surface_count():
			var arrays := im.get_surface_arrays(s)
			var want := int(_tris(arrays) * ratio) * 3
			var best: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			# the lighter version closest to the wanted size (never far below it)
			for l in im.get_surface_lod_count(s):
				var idx := im.get_surface_lod_indices(s, l)
				if idx.size() >= want * 0.75 and absi(idx.size() - want) < absi(best.size() - want):
					best = idx
			arrays = _compact(arrays, best)
			after += _tris(arrays)
			out.add_surface(im.get_surface_primitive_type(s), arrays, [], {},
				im.get_surface_material(s), im.get_surface_name(s), 0)
		gm.mesh = out
	# drop the file's old data: writing makes it again from the meshes and pictures
	state.buffers = []
	state.buffer_views = []
	state.accessors = []
	if doc.write_to_filesystem(state, dst) != OK:
		printerr("can't write ", dst)
		quit(1)
		return
	print("%d -> %d triangles" % [total, after])
	quit()


static func _tris(arrays: Array) -> int:
	var idx = arrays[Mesh.ARRAY_INDEX]
	return (idx.size() if idx != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3


## The surface with these triangles only, and only the points they use.
static func _compact(arrays: Array, idx: PackedInt32Array) -> Array:
	var n := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var remap := PackedInt32Array()
	remap.resize(n)
	remap.fill(-1)
	var keep := PackedInt32Array()
	var new_idx := PackedInt32Array()
	new_idx.resize(idx.size())
	for i in idx.size():
		var v := idx[i]
		if remap[v] < 0:
			remap[v] = keep.size()
			keep.append(v)
		new_idx[i] = remap[v]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for a in Mesh.ARRAY_MAX:
		var src = arrays[a]
		if src == null or a == Mesh.ARRAY_INDEX:
			continue
		var per := 1
		match a:
			Mesh.ARRAY_TANGENT:
				per = 4
			Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS:
				per = src.size() / n
		var dst = src.duplicate()
		dst.resize(keep.size() * per)
		for i in keep.size():
			for k in per:
				dst[i * per + k] = src[keep[i] * per + k]
		out[a] = dst
	out[Mesh.ARRAY_INDEX] = new_idx
	return out
