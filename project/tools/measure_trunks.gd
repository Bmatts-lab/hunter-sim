extends SceneTree
## How thick each tree's trunk really is: slices the bark surface of the drawn mesh (LOD0, as Terrain3D
## uses it) at 0.4-2.0 m above its base and reports the ring's centre and radius at scale 1.
## `Godot --headless --path . -s res://tools/measure_trunks.gd` -> the numbers in World.TRUNK_FIT.

const NAMES := {0: "douglas_fir", 1: "pack_00", 2: "pack_01", 3: "pack_02", 4: "pack_03", 6: "pack_06", 7: "pack_07", 20: "cottonwood_a", 21: "cottonwood_b"}
const HEIGHTS := [0.4, 0.8, 1.2, 1.6, 2.0]

func _init() -> void:
	for id in NAMES:
		var nm: String = NAMES[id]
		var root: Node = ProcPlants.scene(nm).instantiate() if id >= 20 else load("res://assets/foliage/%s_lod.tscn" % nm).instantiate()
		var tris := []           # [a, b, c] bark triangles
		for mi in _meshes(root):
			if id < 20 and mi.name != "LOD0": continue
			for si in mi.mesh.get_surface_count():
				var mat = mi.mesh.surface_get_material(si)
				var mname := str(mat.resource_name).to_lower() if mat else ""
				if id >= 20 and mat is StandardMaterial3D and mat.albedo_texture: mname = mat.albedo_texture.resource_path.to_lower()
				if not ("bark" in mname): continue
				var arr = mi.mesh.surface_get_arrays(si)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ix = arr[Mesh.ARRAY_INDEX]
				if ix == null or ix.size() == 0:
					ix = PackedInt32Array(); for i in v.size(): ix.append(i)
				for t in range(0, ix.size(), 3): tris.append([v[ix[t]], v[ix[t + 1]], v[ix[t + 2]]])
		var miny := INF
		for t in tris: for p in t: miny = minf(miny, p.y)
		var line := "%d %s (%d tris):" % [id, nm, tris.size()]
		for h in HEIGHTS:
			var y: float = miny + h
			var pts := []
			for t in tris:
				for e in [[t[0], t[1]], [t[1], t[2]], [t[2], t[0]]]:
					var a: Vector3 = e[0]; var b: Vector3 = e[1]
					if (a.y - y) * (b.y - y) < 0.0:
						var k := (y - a.y) / (b.y - a.y)
						pts.append(Vector2(lerpf(a.x, b.x, k), lerpf(a.z, b.z, k)))
			# the trunk: the cut points nearest the model's axis (low branches cut the plane further out)
			var near := pts.filter(func(q): return q.length() < 1.4)
			if near.size() < 3: line += " [%.1f: -]" % h; continue
			var c := Vector2.ZERO
			for q in near: c += q
			c /= near.size()
			var rr := []
			for q in near: rr.append((q - c).length())
			rr.sort()
			line += " [%.1f: n=%d c=(%.2f,%.2f) mean=%.2f max=%.2f]" % [h, near.size(), c.x, c.y, rr.reduce(func(s, x): return s + x, 0.0) / rr.size(), rr[-1]]
		print(line)
	quit()

func _meshes(n: Node) -> Array:
	var out := []
	if n is MeshInstance3D and n.mesh: out.append(n)
	for c in n.get_children(): out += _meshes(c)
	return out
