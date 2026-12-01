extends SceneTree
## Prints every animal rig's bone tree (index, parent, rest position in model space) and clips.
## Run: godot --headless --path project -s tools/inspect_rigs.gd -- coyote fox
const P := {"deer": "sketchfab/doe", "elk": "sketchfab/elk", "bear": "sketchfab/bear", "turkey": "sketchfab/turkey", "coyote": "noncommercial/coyote", "fox": "noncommercial/fox", "raccoon": "noncommercial/raccoon", "bobcat": "sketchfab/bobcat"}
func _initialize() -> void:
	await process_frame
	for n in OS.get_cmdline_user_args():
		var s: Node3D = load("res://assets/%s.glb" % P[n]).instantiate()
		root.add_child(s); await process_frame
		var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
		print("== ", n, " ", sk.get_bone_count(), " bones, skel basis ", sk.global_transform.basis, " skel origin ", sk.global_position)
		for a in ap.get_animation_list(): print("   clip ", a, " ", snappedf(ap.get_animation(a).length, 0.01))
		var x := sk.global_transform
		for b in sk.get_bone_count():
			var d := 0; var q := sk.get_bone_parent(b)
			while q >= 0: d += 1; q = sk.get_bone_parent(q)
			print("  ".repeat(d), b, " ", sk.get_bone_name(b), " ", (x * sk.get_bone_global_rest(b).origin).snapped(Vector3.ONE * 0.001))
		s.free()
	quit()
