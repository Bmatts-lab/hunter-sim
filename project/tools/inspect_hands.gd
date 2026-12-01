extends SceneTree
## Prints the hunter model's arm and hand bones and how the mesh surfaces are split.
func _init() -> void:
	var m: Node3D = load("res://assets/characters/steve/hunter.glb").instantiate()
	root.add_child(m)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	print("skel ", sk.name, " bones ", sk.get_bone_count(), " scale ", sk.global_transform.basis.get_scale())
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		if "Arm" in n or "Hand" in n or "Shoulder" in n or "Spine" in n:
			var p := sk.get_bone_parent(b)
			print(b, " ", n, " parent ", sk.get_bone_name(p) if p >= 0 else "-", "  rest ", (sk.global_transform * sk.get_bone_global_rest(b)).origin, " poseY ", (sk.get_bone_global_rest(b).basis.y))
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		print(mi.name, " skin binds ", mi.skin.get_bind_count() if mi.skin else -1)
		for si in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(si)
			var mat := mi.mesh.surface_get_material(si)
			print("  surf ", si, " verts ", a[0].size(), " bones/vert ", a[Mesh.ARRAY_BONES].size() / a[0].size() if a[Mesh.ARRAY_BONES] else 0, " mat ", mat.resource_name, " uv2 ", a[Mesh.ARRAY_TEX_UV2] != null)
			var used := {}
			var bo = a[Mesh.ARRAY_BONES]; var w = a[Mesh.ARRAY_WEIGHTS]; var k: int = bo.size() / a[0].size()
			for v in a[0].size():
				var best := 0; for j in k:
					if w[v * k + j] > w[v * k + best]: best = j
				var bn: String = mi.skin.get_bind_name(bo[v * k + best]) if mi.skin.get_bind_name(bo[v * k + best]) else sk.get_bone_name(mi.skin.get_bind_bone(bo[v * k + best]))
				if "Left" in bn and ("Hand" in bn or "Arm" in bn): used[bn] = used.get(bn, 0) + 1
			print("   ", used)
	quit()
