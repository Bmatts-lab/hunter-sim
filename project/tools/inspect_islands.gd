extends SceneTree
## Connected pieces of a first-person model's meshes, in view-model space (to find the parts that can move).
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	for k in OS.get_cmdline_user_args():
		var m: Node3D = load("res://scripts/weapons.gd").rifle_model({}) if k == "rifle" else ViewModels.build(k)
		root.add_child(m); await process_frame
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			if not mi.mesh is ArrayMesh: continue
			for si in mi.mesh.get_surface_count():
				var a := mi.mesh.surface_get_arrays(si); var v: PackedVector3Array = a[0]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var key := {}; var par := PackedInt32Array(); par.resize(v.size())
				for i in v.size():
					var q := Vector3i((v[i] * (20000.0 if v[i].length() < 5.0 else 500.0)).round()); par[i] = key.get(q, i); key[q] = par[i]
				var find := func(x): 
					while par[x] != x: par[x] = par[par[x]]; x = par[x]
					return x
				for t in range(0, ix.size(), 3):
					var r0: int = find.call(ix[t])
					for q in [1, 2]:
						var r1: int = find.call(ix[t + q])
						if r1 != r0: par[r1] = r0
				var box := {}; var cnt := {}
				for i in v.size():
					var r: int = find.call(i); var p: Vector3 = mi.global_transform * v[i]
					box[r] = box[r].expand(p) if box.has(r) else AABB(p, Vector3.ZERO); cnt[r] = cnt.get(r, 0) + 1
				print("== ", k, " ", mi.name, "/", si, " islands ", box.size())
				for r in box:
					var b: AABB = box[r]
					if cnt[r] > 20: print("  n%d x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % [cnt[r], b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z])
		m.queue_free()
	quit()
