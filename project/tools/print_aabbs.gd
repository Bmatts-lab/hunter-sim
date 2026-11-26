extends SceneTree
## Prints the bounding box of every scattered foliage model and Poly Haven prop (for sizing collision shapes).
##   Godot --headless --path . --script res://tools/print_aabbs.gd

func _box(n: Node) -> AABB:
	var box := AABB(); var first := true
	var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: mis.append(n)
	for mi: MeshInstance3D in mis:
		if mi.mesh == null: continue
		var xf := Transform3D(); var p: Node = mi
		while p != n and p is Node3D: xf = (p as Node3D).transform * xf; p = p.get_parent()
		if mi == n: xf = Transform3D()
		var b: AABB = xf * mi.mesh.get_aabb()
		box = b if first else box.merge(b); first = false
	return box

func _init() -> void:
	for f in ["douglas_fir", "pack_00", "pack_01", "pack_02", "pack_03", "pack_04", "pack_06", "pack_07", "shrub_02",
			"rock_moss_set_01_0", "rock_moss_set_01_3", "rock_moss_set_02_3", "pack_09", "tree_stump_01", "pack_05"]:
		var n: Node = load("res://assets/foliage/%s.tscn" % f).instantiate()
		print("%-22s %s" % [f, _box(n)]); n.free()
	var md := "res://assets/polyhaven/models/"
	for f in ["dead_tree_trunk/dead_tree_trunk_2k", "dead_tree_trunk_02/dead_tree_trunk_02_1k", "tree_stump_02/tree_stump_02_1k",
			"wooden_picnic_table/wooden_picnic_table_1k", "stone_fire_pit/stone_fire_pit_1k", "wooden_barrels_01/wooden_barrels_01_1k",
			"wooden_crate_01/wooden_crate_01_1k", "ammo_box/ammo_box_1k", "Lantern_01/Lantern_01_1k", "wooden_axe/wooden_axe_1k"]:
		if not ResourceLoader.exists(md + f + ".gltf"): print("missing ", f); continue
		var n: Node = load(md + f + ".gltf").instantiate()
		print("%-22s %s" % [f.get_file(), _box(n)]); n.free()
	# trunk radius of the trees near the ground: widest mesh extent below 1 m
	for f in ["douglas_fir", "pack_00", "pack_01", "pack_02", "pack_03", "pack_04", "pack_06", "pack_07", "tree_stump_01", "pack_05"]:
		var n: Node = load("res://assets/foliage/%s.tscn" % f).instantiate()
		var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D: mis.append(n)
		var rmax := 0.0; var rs := []
		for mi: MeshInstance3D in mis:
			if mi.mesh == null: continue
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var xf := Transform3D(); var p: Node = mi
				while p != n and p is Node3D: xf = (p as Node3D).transform * xf; p = p.get_parent()
				if mi == n: xf = Transform3D()
				for v in verts:
					var w: Vector3 = xf * v
					if w.y > 0.3 and w.y < 1.3: rs.append(Vector2(w.x, w.z).length())
		rs.sort()
		if rs.size(): print("%-22s trunk radius 0.3-1.3 m: median %.2f  p90 %.2f  max %.2f  (%d verts)" % [f, rs[rs.size() / 2], rs[int(rs.size() * 0.9)], rs[-1], rs.size()])
		n.free()
	quit()
