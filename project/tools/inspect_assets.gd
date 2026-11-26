extends SceneTree
# Prints size, triangle count and bones for each imported model.

func _init() -> void:
	var files := [
		"res://assets/sketchfab/doe.glb", "res://assets/sketchfab/buck_demo.glb", "res://assets/sketchfab/douglas_fir.glb",
		"res://assets/sketchfab/conifer_pack.glb", "res://assets/polyhaven/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62_2k.gltf",
		"res://assets/polyhaven/models/fern_02/fern_02_2k.gltf", "res://assets/polyhaven/models/grass_medium_01/grass_medium_01_2k.gltf",
		"res://assets/polyhaven/models/rock_moss_set_01/rock_moss_set_01_2k.gltf", "res://assets/polyhaven/models/dead_tree_trunk/dead_tree_trunk_2k.gltf",
	]
	for f in files:
		var ps: PackedScene = load(f)
		if ps == null:
			print("FAILED ", f); continue
		var root: Node3D = ps.instantiate()
		get_root().add_child(root)
		var aabb := AABB(); var first := true; var tris := 0; var meshes := []
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = mi.mesh
			for s in m.get_surface_count():
				var arr = m.surface_get_arrays(s)
				var idx = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx else arr[Mesh.ARRAY_VERTEX].size()) / 3
			var b: AABB = _xf(mi, root) * mi.get_aabb()
			aabb = b if first else aabb.merge(b); first = false
			meshes.append("%s(%d surf)" % [mi.name, m.get_surface_count()])
		print("\n== ", f.get_file(), "  size=", aabb.size, " pos=", aabb.position, " tris=", tris, " meshes=", meshes.size())
		print("   ", ", ".join(meshes.slice(0, 25)))
		for sk in root.find_children("*", "Skeleton3D", true, false):
			var names := []
			for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
			print("   bones(", names.size(), "): ", ", ".join(names))
	quit()

func _xf(n: Node, root: Node) -> Transform3D:
	var t := Transform3D()
	while n != null and n != root.get_parent():
		if n is Node3D: t = n.transform * t
		n = n.get_parent()
	return t
