extends SceneTree
# Prints node tree, animation list and key bone world positions for the animal + rifle models.

func _init() -> void:
	for f in ["res://assets/sketchfab/doe.glb", "res://assets/sketchfab/buck_demo.glb"]:
		var root: Node3D = load(f).instantiate()
		get_root().add_child(root)
		print("\n=== ", f.get_file())
		_tree(root, 0)
		var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
		ap.play(ap.get_animation_list()[0]); ap.advance(0.0)
		var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
		var gx := _xf(sk, root)
		for b in sk.get_bone_count():
			var n := sk.get_bone_name(b)
			if n.contains("Head") or n.contains("Chest") or n.contains("Pelvis") or n.contains("Root") or n.contains("Ankle") or n.contains("Neck1") or n.contains("Spine1") or n.contains("Hoof"):
				print("  bone %-22s world=%s" % [n, str((gx * sk.get_bone_global_pose(b)).origin)])
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			print("  mesh ", mi.name, " skin=", mi.skin != null, " skeleton=", mi.skeleton, " aabb=", _xf(mi, root) * mi.get_aabb())
	var r: Node3D = load("res://assets/polyhaven/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62_2k.gltf").instantiate()
	print("\n=== rifle"); _tree(r, 0)
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		print("  ", mi.name, " aabb=", _xf(mi, r) * mi.get_aabb())
	quit()

func _tree(n: Node, d: int) -> void:
	if d > 6: return
	var extra := ""
	if n is Node3D: extra = " pos=%s scale=%s rot=%s" % [str(n.position), str(n.scale), str(n.rotation_degrees)]
	print("  ".repeat(d), n.name, " [", n.get_class(), "]", extra)
	for c in n.get_children(): _tree(c, d + 1)

func _xf(n: Node, root: Node) -> Transform3D:
	var t := Transform3D()
	while n != null and n != root.get_parent():
		if n is Node3D: t = n.transform * t
		n = n.get_parent()
	return t
