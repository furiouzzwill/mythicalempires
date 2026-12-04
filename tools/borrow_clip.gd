## Gives a rigged model a clip it doesn't have, taken from another rig with the same bone
## names (Meshy's Mixamo skeleton): for when Meshy's export left one out (the Ironbeard
## Highking came with a walk and a run but no idle) and the motion library isn't to hand.
##
##   godot --headless --path . -s res://tools/borrow_clip.gd -- donor.glb Clip target.glb out.res
##   godot ... -- donor.glb Clip1,Clip2,... target.glb out_moves.res
## With several clips (comma-separated) it saves an AnimationLibrary, adding to the one already
## at out_moves.res, so one library can gather clips from several donors (GameState adds a
## <model>_moves.res beside a hero model to the model's own clips).
##
## Two Meshy rigs name their bones alike but each bone's rest can point another way (their
## toes differ by up to 150 degrees), so the rotations can't be copied as they are. Each frame
## is worked out in the skeleton's space instead: every limb of the target is first swung to
## point where the donor's points at rest (a model rigged with its arms lower still moves its
## arms where the donor does), then turned as far as the donor's bone has turned from its own
## rest, and taken back to the target's parent bones. The hips' travel is scaled to the
## target's hip height. Bones the donor doesn't have (a cape, braids) keep their rest. A single
## clip is saved as an Animation for the target's AnimationPlayer (Npc and ThroneKing pick up
## <model>_idle.res beside a model that has no idle of its own). It prints how far the two
## rest poses' arms and legs differ.
extends SceneTree

const FPS := 30.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 4:
		printerr("usage: -- donor.glb Clip[,Clip...] target.glb out.res")
		quit(1)
		return
	var donor: Node = load(args[0]).instantiate()
	var target: Node = load(args[2]).instantiate()
	var dsk: Skeleton3D = donor.find_children("*", "Skeleton3D", true, false)[0]
	var tsk: Skeleton3D = target.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = donor.find_child("AnimationPlayer", true, false)
	var names := args[1].split(",", false)
	_check_pose(dsk, tsk)
	var tpath := String(target.get_path_to(tsk))
	var err := OK
	if names.size() == 1 and not args[3].ends_with("_moves.res"):
		var src: Animation = ap.get_animation(names[0])
		if src == null:
			printerr("no clip %s in %s: %s" % [names[0], args[0], ap.get_animation_list()])
			quit(1)
			return
		var one := _retarget(src, dsk, tsk, tpath)
		err = ResourceSaver.save(one, args[3])
		print("%s from %s: %.2f s, saved %s (%s)" % [names[0], args[0].get_file(), src.length, args[3], error_string(err)])
	else:
		var lib: AnimationLibrary = load(args[3]) if ResourceLoader.exists(args[3]) else AnimationLibrary.new()
		for n in names:
			var src: Animation = ap.get_animation(n)
			if src == null:
				printerr("  no clip %s in %s" % [n, args[0].get_file()])
				continue
			if lib.has_animation(n):
				lib.remove_animation(n)
			var made := _retarget(src, dsk, tsk, tpath)
			made.loop_mode = src.loop_mode
			lib.add_animation(n, made)
			print("  %s from %s: %.2f s" % [n, args[0].get_file(), src.length])
		err = ResourceSaver.save(lib, args[3])
		print("saved %s with %d clips (%s)" % [args[3], lib.get_animation_list().size(), error_string(err)])
	donor.free()
	target.free()
	quit(0 if err == OK else 1)


## The donor's clip src worked onto the target's skeleton (tracks on tpath:<bone>).
func _retarget(src: Animation, dsk: Skeleton3D, tsk: Skeleton3D, tpath: String) -> Animation:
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


## How far apart the two rigs' arms and legs point at rest (degrees): small is good.
func _check_pose(a: Skeleton3D, b: Skeleton3D) -> void:
	for pair in [["mixamorig_LeftArm", "mixamorig_LeftForeArm"], ["mixamorig_RightArm", "mixamorig_RightForeArm"], ["mixamorig_LeftUpLeg", "mixamorig_LeftLeg"], ["mixamorig_Spine", "mixamorig_Neck"]]:
		var da := _dir(a, pair[0], pair[1])
		var db := _dir(b, pair[0], pair[1])
		if da != Vector3.ZERO and db != Vector3.ZERO:
			print("  rest %s: %.1f degrees apart" % [pair[0], rad_to_deg(da.angle_to(db))])


func _dir(sk: Skeleton3D, from: String, to: String) -> Vector3:
	var i := sk.find_bone(from)
	var j := sk.find_bone(to)
	if i < 0 or j < 0:
		return Vector3.ZERO
	return (sk.get_bone_global_rest(j).origin - sk.get_bone_global_rest(i).origin).normalized()
