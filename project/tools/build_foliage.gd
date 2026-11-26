extends SceneTree
# Flattens imported models into single meshes (one surface per material) for fast instancing.
# The conifer pack is split into separate objects by clustering its parts along X.

const OUT := "res://assets/foliage/"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var fir: Node3D = load("res://assets/sketchfab/douglas_fir.glb").instantiate()
	_save(_merge(_meshes(fir), fir), "douglas_fir")

	var pack: Node3D = load("res://assets/sketchfab/conifer_pack.glb").instantiate()
	var parts := _meshes(pack)
	# group parts whose footprint centres are close (trunk + its branch cards)
	var clusters := []
	for mi in parts:
		var c := _aabb(mi, pack).get_center(); c.y = 0
		var placed := false
		for cl in clusters:
			if cl.c.distance_to(c) < 2.5:
				cl.parts.append(mi); placed = true; break
		if not placed: clusters.append({"c": c, "parts": [mi]})
	clusters = clusters.map(func(cl): return cl.parts)
	for i in clusters.size():
		var m := _merge(clusters[i], pack)
		_save(m, "pack_%02d" % i)

	for f in ["fern_02", "shrub_02", "rock_moss_set_01", "rock_moss_set_02", "boulder_01", "tree_stump_01", "moss_01"]:
		var s: Node3D = load("res://assets/polyhaven/models/%s/%s_2k.gltf" % [f, f]).instantiate()
		var ms := _meshes(s)
		if f.begins_with("rock_moss_set"):
			for j in ms.size(): _save(_merge([ms[j]], s), "%s_%d" % [f, j])   # individual rocks
		elif f == "fern_02":
			for j in ms.size(): _save(_merge([ms[j]], s), "%s_%d" % [f, j])
		else:
			_save(_merge(ms, s), f)
	# grass: keep only the larger clumps
	var g: Node3D = load("res://assets/polyhaven/models/grass_medium_01/grass_medium_01_2k.gltf").instantiate()
	var big := []
	for mi in _meshes(g):
		if mi.name.contains("tall") or mi.name.contains("large") or mi.name.contains("mid"): big.append(mi)
	for j in big.size(): _save(_merge([big[j]], g), "grass_%d" % j)
	quit()

func _meshes(root: Node) -> Array:
	return root.find_children("*", "MeshInstance3D", true, false)

func _xf(n: Node, root: Node) -> Transform3D:
	var t := Transform3D()
	while n != null and n != root.get_parent():
		if n is Node3D: t = n.transform * t
		n = n.get_parent()
	return t

func _aabb(mi: MeshInstance3D, root: Node) -> AABB:
	return _xf(mi, root) * mi.get_aabb()

# Merge meshes into one ArrayMesh grouped by material, re-centred so the base sits at origin.
func _merge(parts: Array, root: Node) -> ArrayMesh:
	var bb: AABB
	for i in parts.size():
		var b := _aabb(parts[i], root)
		bb = b if i == 0 else bb.merge(b)
	var offset := Vector3(-bb.get_center().x, -bb.position.y, -bb.get_center().z)
	var groups := {}   # material -> SurfaceTool
	for mi: MeshInstance3D in parts:
		var xf := Transform3D(Basis(), offset) * _xf(mi, root)
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(s)
			if not groups.has(mat):
				var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); groups[mat] = st
			groups[mat].append_from(mi.mesh, s, xf)
	var im := ImporterMesh.new()
	for mat in groups:
		var st: SurfaceTool = groups[mat]
		st.index()
		var arrays := st.commit_to_arrays()
		var m: Material = mat
		if m is BaseMaterial3D and (m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.albedo_texture != null and _looks_foliage(m)):
			m = m.duplicate()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, m)
	im.generate_lods(25.0, 60.0, [])   # automatic distance LODs
	return im.get_mesh()

func _looks_foliage(m: BaseMaterial3D) -> bool:
	var n := (m.resource_name + str(m.albedo_texture.resource_path)).to_lower()
	return n.contains("leaf") or n.contains("branch") or n.contains("needle") or n.contains("fern") or n.contains("grass") or n.contains("shrub") or n.contains("foli")

func _save(mesh: ArrayMesh, name: String) -> void:
	var mi := MeshInstance3D.new(); mi.name = name; mi.mesh = mesh
	var ps := PackedScene.new(); ps.pack(mi)
	ResourceSaver.save(ps, OUT + name + ".tscn")
	var tris := 0
	for s in mesh.get_surface_count():
		tris += mesh.surface_get_array_index_len(s) / 3
	var mats := []
	for s in mesh.get_surface_count():
		var m = mesh.surface_get_material(s)
		mats.append("%s[%s]" % [m.resource_name if m else "none", "cut" if m is BaseMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else "opaque"])
	var lods: int = 1
	print("%-22s size=%s tris=%d lods=%d mats=%s" % [name, str(mesh.get_aabb().size), tris, lods, ", ".join(mats)])
