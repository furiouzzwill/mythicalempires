extends RefCounted
## Retargets the shipped ranger clips onto the actual warrior body used by
## the shared creator so bow swaps don't swap faces, dyes or skin textures.
## Animation retargeting is the same rest-relative method as tools/borrow_clip.gd.
const FPS := 30.0
const BOW_CLIPS := ["Archery_Shot", "Back_Jump", "Draw_and_Shoot_from_Back"]
static var _cache: Dictionary = {}

static func install(body: Node3D, sex: String) -> void:
	var sk := body.find_child("Skeleton3D", true, false) as Skeleton3D
	var anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if sk == null or anim == null or not anim.has_animation_library(""):
		return
	var animation_root := anim.get_node_or_null(anim.root_node)
	if animation_root == null:
		return
	var tpath := str(animation_root.get_path_to(sk))
	var key := sex + ":" + tpath
	if not _cache.has(key):
		var source := GameState.model_scene("valoria", sex, "ranger")
		if source == null:
			return
		var donor := source.instantiate()
		var dsk := donor.find_child("Skeleton3D", true, false) as Skeleton3D
		var donor_player := donor.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var clips := {}
		if dsk and donor_player:
			for name in BOW_CLIPS:
				if donor_player.has_animation(name):
					var original := donor_player.get_animation(name)
					var clip := _retarget(original, dsk, sk, tpath)
					clip.loop_mode = original.loop_mode
					clips[name] = clip
		donor.free()
		_cache[key] = clips
	var extra: Dictionary = _cache[key]
	if extra.is_empty():
		return
	var merged := anim.get_animation_library("").duplicate() as AnimationLibrary
	for name in extra:
		if not merged.has_animation(name):
			merged.add_animation(name, extra[name])
	anim.remove_animation_library("")
	anim.add_animation_library("", merged)


static func _retarget(src: Animation, dsk: Skeleton3D, tsk: Skeleton3D, tpath: String) -> Animation:
	var rot := {}
	var pos := {}
	for t in src.get_track_count():
		var bone := String(src.track_get_path(t).get_concatenated_subnames())
		match src.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				rot[bone] = t
			Animation.TYPE_POSITION_3D:
				pos[bone] = t
	var hips := "mixamorig_Hips"
	var dh := dsk.get_bone_global_rest(dsk.find_bone(hips)).origin
	var th := tsk.get_bone_global_rest(tsk.find_bone(hips)).origin
	var hip_k := th.y / maxf(0.01, dh.y)
	var out := Animation.new()
	out.length = src.length
	out.loop_mode = Animation.LOOP_LINEAR
	# each target limb's swing onto the donor's rest direction (bone to its one child)
	var align := {}
	for b in tsk.get_bone_count():
		align[b] = Quaternion.IDENTITY
		var d := dsk.find_bone(tsk.get_bone_name(b))
		var kids := tsk.get_bone_children(b)
		if d < 0 or kids.size() != 1:
			continue
		var dk := dsk.find_bone(tsk.get_bone_name(kids[0]))
		if dk < 0 or dsk.get_bone_parent(dk) != d:
			continue
		var tdir := tsk.get_bone_global_rest(kids[0]).origin - tsk.get_bone_global_rest(b).origin
		var ddir := dsk.get_bone_global_rest(dk).origin - dsk.get_bone_global_rest(d).origin
		if tdir.length() > 0.001 and ddir.length() > 0.001:
			align[b] = Quaternion(tdir.normalized(), ddir.normalized())
	var tracks := {}
	for b in tsk.get_bone_count():
		var name := tsk.get_bone_name(b)
		if dsk.find_bone(name) >= 0:
			var i := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(i, NodePath("%s:%s" % [tpath, name]))
			tracks[name] = i
	var hip_track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(hip_track, NodePath("%s:%s" % [tpath, hips]))
	var frames := maxi(2, int(ceil(src.length * FPS)) + 1)
	for f in frames:
		var time := minf(f / FPS, src.length)
		# the donor's pose and rest in skeleton space
		var dglob := {}
		var drest := {}
		for b in dsk.get_bone_count():
			var p := dsk.get_bone_parent(b)
			var name := dsk.get_bone_name(b)
			var local: Quaternion = dsk.get_bone_rest(b).basis.get_rotation_quaternion()
			if rot.has(name):
				local = src.rotation_track_interpolate(rot[name], time)
			var rest_local := dsk.get_bone_rest(b).basis.get_rotation_quaternion()
			dglob[b] = (dglob[p] * local) if p >= 0 else local
			drest[b] = (drest[p] * rest_local) if p >= 0 else rest_local
		# the target: each bone turned from its rest as far as the donor's turned from its own
		var tglob := {}
		var trest := {}
		for b in tsk.get_bone_count():
			var p := tsk.get_bone_parent(b)
			var name := tsk.get_bone_name(b)
			var rest_local := tsk.get_bone_rest(b).basis.get_rotation_quaternion()
			trest[b] = (trest[p] * rest_local) if p >= 0 else rest_local
			var d := dsk.find_bone(name)
			if d >= 0:
				var turn: Quaternion = dglob[d] * (drest[d] as Quaternion).inverse()
				tglob[b] = (turn * (align[b] as Quaternion) * (trest[b] as Quaternion)).normalized()
				var parent: Quaternion = tglob[p] if p >= 0 else Quaternion.IDENTITY
				out.rotation_track_insert_key(tracks[name], time, (parent.inverse() * tglob[b]).normalized())
			else:
				tglob[b] = ((tglob[p] * rest_local) if p >= 0 else rest_local)
		var hp := dh
		if pos.has(hips):
			hp = src.position_track_interpolate(pos[hips], time)
		out.position_track_insert_key(hip_track, time, th + (hp - dh) * hip_k)
	return out
