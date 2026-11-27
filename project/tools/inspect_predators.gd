extends SceneTree
## Prints the predator models' key bones, clips, sizes and clip travel speed (v0.10 night map).
## Run: godot --headless --path project -s tools/inspect_predators.gd
func _initialize() -> void:
	await process_frame
	for n in ["fox", "coyote", "raccoon"]:
		var s: Node3D = load("res://assets/noncommercial/%s.glb" % n).instantiate()
		root.add_child(s)
		await process_frame
		var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		print("== ", n, " bones ", sk.get_bone_count(), " skel scale ", sk.global_transform.basis.get_scale())
		if n == "raccoon":
			var names := []
			for b in sk.get_bone_count(): names.append(sk.get_bone_name(b))
			print("  ", ", ".join(names))
		for b in sk.get_bone_count():
			var bn := sk.get_bone_name(b)
			if bn.get_slice("_", 0) in ["Head", "Neck1", "Chest", "Spine1", "Pelvis", "Root"] or bn.to_lower().begins_with("head") or bn.to_lower().begins_with("hip") or bn.to_lower().begins_with("spine") or bn.to_lower().begins_with("neck"):
				print("    ", bn, " rest world ", (sk.global_transform * sk.get_bone_global_rest(b).origin).snapped(Vector3.ONE * 0.001))
		var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
		for mi: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			var bb: AABB = mi.global_transform * mi.get_aabb()
			lo = lo.min(bb.position); hi = hi.max(bb.end)
		print("  mesh bounds ", lo.snapped(Vector3.ONE * 0.01), " .. ", hi.snapped(Vector3.ONE * 0.01))
		for a in ap.get_animation_list():
			var an := ap.get_animation(a)
			ap.play(a); ap.seek(0.0, true); await process_frame
			var b0 := sk.find_bone("Pelvis_00")
			if b0 < 0: b0 = 1
			var p0 := sk.global_transform * sk.get_bone_global_pose(b0).origin
			ap.seek(an.length * 0.999, true); await process_frame
			var p1 := sk.global_transform * sk.get_bone_global_pose(b0).origin
			print("  clip ", a, " len ", snappedf(an.length, 0.01), " pelvis travel ", (p1 - p0).snapped(Vector3.ONE * 0.01), " = ", snappedf((p1 - p0).length() / an.length, 0.01), " m/s")
		s.queue_free()
	quit()
