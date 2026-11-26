extends SceneTree
# Detailed look at the bow and turkey rigs.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var S := "res://assets/sketchfab/"
	# recurve bow: where the limb tips and the string bone sit
	var r: Node3D = load(S + "recurve.glb").instantiate(); root.add_child(r)
	await process_frame
	var sk: Skeleton3D = r.find_children("*", "Skeleton3D", true, false)[0]
	for bn in ["Main_17", "Bone.001_15", "Bone.016_0", "IK up_16", "Main Down_36", "Bone.017_33", "Bone.032_18", "IK down_34", "String_35"]:
		var i := sk.find_bone(bn)
		print("recurve bone ", bn, " parent=", sk.get_bone_name(sk.get_bone_parent(i)) if sk.get_bone_parent(i) >= 0 else "-", " global=", (sk.global_transform * sk.get_bone_global_pose(i)).origin)
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		print("recurve mesh ", mi.name, " skin=", mi.skin != null, " parent=", mi.get_parent().name, " gxf=", mi.global_transform.origin, " scale=", mi.global_transform.basis.get_scale())
	r.queue_free()
	# compound bow: the transform shared by its parts
	var c: Node3D = load(S + "compound.glb").instantiate(); root.add_child(c)
	await process_frame
	var cm: MeshInstance3D = c.find_child("Grip_Low_blinn1_0", true, false)
	print("compound grip gxf basis=", cm.global_transform.basis, " origin=", cm.global_transform.origin)
	var same := true
	for mi in c.find_children("*", "MeshInstance3D", true, false):
		if not mi.global_transform.is_equal_approx(cm.global_transform): same = false
	print("compound parts share one transform: ", same)
	c.queue_free()
	# turkey: size, facing, root motion
	var t: Node3D = load(S + "turkey.glb").instantiate(); root.add_child(t)
	await process_frame
	var tsk: Skeleton3D = t.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = t.find_children("*", "AnimationPlayer", true, false)[0]
	ap.play(ap.get_animation_list()[0]); ap.seek(0.0, true)
	await process_frame
	for bn in ["_rootJoint", "Head_020", "Back.001_014", "Back.002_015", "Nexk_016", "IKFoot.L_09", "Grab_03"]:
		var i := tsk.find_bone(bn)
		if i >= 0: print("turkey bone ", bn, " parent=", tsk.get_bone_name(tsk.get_bone_parent(i)) if tsk.get_bone_parent(i) >= 0 else "-", " global=", (tsk.global_transform * tsk.get_bone_global_pose(i)).origin)
	print("turkey skeleton path=", t.get_path_to(tsk), " scale=", tsk.global_transform.basis.get_scale())
	var names := []
	for i in tsk.get_bone_count():
		var n := tsk.get_bone_name(i)
		if not n.contains("end") and (n.contains("Leg") or n.contains("Foot") or n.contains("Tail") or n.contains("Wing") or n.contains("Body") or n.contains("Spine") or n.contains("Hip") or n.contains("Chest") or n.contains("Thigh")): names.append(n)
	print("turkey limb bones: ", ", ".join(names.slice(0, 50)))
	for an in ap.get_animation_list():
		var a := ap.get_animation(an)
		var moved := []
		for tr in a.get_track_count():
			if a.track_get_type(tr) == Animation.TYPE_POSITION_3D and a.track_get_key_count(tr) > 1:
				var p0: Vector3 = a.track_get_key_value(tr, 0); var p1: Vector3 = a.track_get_key_value(tr, a.track_get_key_count(tr) - 1)
				var mx := 0.0
				for k in a.track_get_key_count(tr): mx = maxf(mx, (a.track_get_key_value(tr, k) - p0).length())
				if mx > 0.01: moved.append("%s end-start=%.3f max=%.3f" % [str(a.track_get_path(tr)).get_slice(":", 1), (p1 - p0).length(), mx])
		print("turkey anim ", an, " len=", a.length, " loop=", a.loop_mode, " tracks=", a.get_track_count(), " moving position tracks: ", moved.slice(0, 12))
	for mi in t.find_children("*", "MeshInstance3D", true, false):
		print("turkey mesh ", mi.name, " skin=", mi.skin != null, " parent=", mi.get_parent().name)
	quit()
