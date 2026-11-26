extends RefCounted
class_name ShapeFit
## Collision shapes measured from model geometry (no game state, so tools can use it too).

static var _cache := {}

## Baked results (scripts/collision_fits.gd, written by tools/bake_fits.gd), so loading a reserve does no fitting.
static func _baked(key: String):
	var script: GDScript = load("res://scripts/collision_fits.gd") if ResourceLoader.exists("res://scripts/collision_fits.gd") else null
	if script == null: return null
	var data: Dictionary = script.get_script_constant_map().get("DATA", {})
	if not data.has(key): return null
	var v: Array = data[key]
	if key.begins_with("log|"): return v
	var out := []
	for s in v: out.append([Vector3(s[0], s[1], s[2]), s[3]])
	return out

## Bounding box of all meshes under `n`, in n's own space.
static func node_aabb(n: Node) -> AABB:
	var box := AABB(); var first := true
	for item in _meshes(n):
		var b: AABB = item[1] * (item[0] as MeshInstance3D).mesh.get_aabb()
		box = b if first else box.merge(b); first = false
	return box

## [[MeshInstance3D, transform in n's space], ...] for every mesh under n (n included).
static func _meshes(n: Node) -> Array:
	var out := []
	var mis: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D: mis.append(n)
	for mi: MeshInstance3D in mis:
		if mi.mesh == null: continue
		var xf := Transform3D()
		var p: Node = mi
		while p != n and p is Node3D: xf = (p as Node3D).transform * xf; p = p.get_parent()
		out.append([mi, xf])
	return out

## Every vertex of the meshes under n, in n's own space (thinned evenly to at most `cap` points).
static func mesh_points(n: Node, cap := 3000) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for item in _meshes(n):
		var mesh: Mesh = (item[0] as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			for v in (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array): pts.append(item[1] * v)
	if pts.size() > cap:
		var thin := PackedVector3Array(); var step := float(pts.size()) / cap
		for i in cap: thin.append(pts[int(i * step)])
		pts = thin
	return pts

static func scene_points(path: String, cap := 3000) -> PackedVector3Array:
	var n: Node = load(path).instantiate()
	var pts := mesh_points(n, cap); n.free()
	return pts

## A rock model as k spheres hugging its surface (k-means on its vertices; each radius = the pct-th percentile
## of its points' distances). Spheres stay right however the rock is turned or tilted. [[centre, radius], ...]
static func rock_spheres(path: String, k := 10, pct := 0.85, use_baked := true) -> Array:
	var key := "%s|%d|%.2f" % [path, k, pct]
	if _cache.has(key): return _cache[key]
	if use_baked:
		var b = _baked(key)
		if b != null: _cache[key] = b; return b
		push_warning("ShapeFit: no baked fit for %s - run tools/bake_fits.gd" % key)
	var pts := scene_points(path, 2500)
	var cs: Array[Vector3] = [pts[0]]
	while cs.size() < k:                       # farthest-point start, so the clusters spread over the whole rock
		var far := 0; var fd := -1.0
		for i in pts.size():
			var dmin := INF
			for c in cs: dmin = minf(dmin, pts[i].distance_squared_to(c))
			if dmin > fd: fd = dmin; far = i
		cs.append(pts[far])
	var member := PackedInt32Array(); member.resize(pts.size())
	for it in 12:
		var sums: Array[Vector3] = []; var cnt := PackedInt32Array(); sums.resize(k); cnt.resize(k)
		for j in k: sums[j] = Vector3.ZERO
		for i in pts.size():
			var best := 0; var bd := INF
			for j in k:
				var d := pts[i].distance_squared_to(cs[j])
				if d < bd: bd = d; best = j
			member[i] = best; sums[best] += pts[i]; cnt[best] += 1
		for j in k: if cnt[j] > 0: cs[j] = sums[j] / cnt[j]
	var out := []
	for j in k:
		var ds := PackedFloat32Array()
		for i in pts.size(): if member[i] == j: ds.append(pts[i].distance_to(cs[j]))
		if ds.size() < 6: continue
		ds.sort()
		out.append([cs[j], ds[mini(ds.size() - 1, int(ds.size() * pct))]])
	_cache[key] = out
	return out

## Trunk line of a log model lying along X: [x0, x1, cy, cz, r] with the length from the 2nd..98th percentile of x
## and a radius (60th percentile) that ignores branch stubs.
static func log_fit(path: String, use_baked := true) -> Array:
	var key := "log|" + path
	if _cache.has(key): return _cache[key]
	if use_baked:
		var b = _baked(key)
		if b != null: _cache[key] = b; return b
	if not ResourceLoader.exists(path): return []
	var pts := scene_points(path, 4000)
	var xs := PackedFloat32Array(); var ys := PackedFloat32Array(); var zs := PackedFloat32Array()
	for p in pts: xs.append(p.x); ys.append(p.y); zs.append(p.z)
	xs.sort(); ys.sort(); zs.sort()
	var cy := ys[ys.size() / 2]; var cz := zs[zs.size() / 2]
	var rs := PackedFloat32Array()
	for p in pts: rs.append(Vector2(p.y - cy, p.z - cz).length())
	rs.sort()
	var fit := [xs[int(xs.size() * 0.02)], xs[int(xs.size() * 0.98)], cy, cz, rs[int(rs.size() * 0.6)]]
	_cache[key] = fit
	return fit

## A rock model as a solid: every surface triangle is sampled and each column of a `cell`-sized grid is filled
## from the rock's lowest point up to its highest surface point there (rocks rest on the ground, so whatever
## is under the top is rock). Returns {points (voxel centres), top {Vector2i: y}, depth {Vector2i: m from the
## footprint's edge}, bottom, cell, size}.
static func rock_voxels(path: String, cell := 0.1) -> Dictionary:
	var key := "vox|%s|%.2f" % [path, cell]
	if _cache.has(key): return _cache[key]
	var n: Node = load(path).instantiate()
	var top := {}; var bottom := INF
	var lo := Vector3.INF; var hi := -Vector3.INF
	var step := cell * 0.6
	for item in _meshes(n):
		var mesh: Mesh = (item[0] as MeshInstance3D).mesh
		var xf: Transform3D = item[1]
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var tri_n: int = (idx.size() if idx != null and idx.size() > 0 else v.size()) / 3
			for t in tri_n:
				var a: Vector3; var b: Vector3; var c: Vector3
				if idx != null and idx.size() > 0: a = xf * v[idx[t * 3]]; b = xf * v[idx[t * 3 + 1]]; c = xf * v[idx[t * 3 + 2]]
				else: a = xf * v[t * 3]; b = xf * v[t * 3 + 1]; c = xf * v[t * 3 + 2]
				var m := ceili(maxf(maxf(a.distance_to(b), b.distance_to(c)), c.distance_to(a)) / step)
				for i in m + 1:
					for j in m + 1 - i:
						var p := a + (b - a) * (float(i) / m if m > 0 else 0.0) + (c - a) * (float(j) / m if m > 0 else 0.0)
						var k := Vector2i(roundi(p.x / cell), roundi(p.z / cell))
						top[k] = maxf(top.get(k, -INF), p.y)
						bottom = minf(bottom, p.y)
						lo = lo.min(p); hi = hi.max(p)
	n.free()
	# close pinholes in the footprint: an empty cell boxed in on all four sides is rock
	for pass_i in 3:
		var add := {}
		var keys := top.keys()
		var xs := {}
		for k: Vector2i in keys:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var e: Vector2i = k + d
				if top.has(e) or add.has(e) or xs.has(e): continue
				xs[e] = true
				var hits := 0; var sum := 0.0
				for dd: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					for r in range(1, 5):
						var f: Vector2i = e + dd * r
						if top.has(f): hits += 1; sum += top[f]; break
				if hits == 4: add[e] = sum / 4.0
		if add.is_empty(): break
		top.merge(add)
	# distance of each column from the footprint's edge (breadth-first from the edge cells)
	var depth := {}; var queue: Array[Vector2i] = []
	for k: Vector2i in top:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not top.has(k + d): depth[k] = cell * 0.5; queue.append(k); break
	var qi := 0
	while qi < queue.size():
		var k: Vector2i = queue[qi]; qi += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var e: Vector2i = k + d
			if top.has(e) and not depth.has(e): depth[e] = depth[k] + cell; queue.append(e)
	var pts := PackedVector3Array()
	for k: Vector2i in top:
		var y := bottom + cell * 0.5
		while y <= top[k]:
			pts.append(Vector3(k.x * cell, y, k.y * cell)); y += cell
	var out := {"points": pts, "top": top, "depth": depth, "bottom": bottom, "cell": cell, "size": hi - lo}
	_cache[key] = out
	return out

## A rock as k spheres that fill its whole volume (k-means on the voxels of rock_voxels; each radius reaches
## its farthest voxel), so nothing can stand inside a rock the way it could between surface-hugging spheres.
## Spheres stay right however the rock is turned or tilted. [[centre, radius], ...]
const SOLID_K := {"rock_moss_set_01_0": 24, "rock_moss_set_01_3": 24, "rock_moss_set_02_3": 20, "pack_09": 40}
static func rock_solid_spheres(path: String, k := 18, use_baked := true) -> Array:
	var key := "solid|%s|%d" % [path, k]
	if _cache.has(key): return _cache[key]
	if use_baked:
		var b = _baked(key)
		if b != null: _cache[key] = b; return b
		push_warning("ShapeFit: no baked fit for %s - run tools/bake_fits.gd" % key)
	var vox := rock_voxels(path, 0.1)
	var all: PackedVector3Array = vox.points
	var cell: float = vox.cell
	var pts := PackedVector3Array()          # thin the voxels evenly for the clustering
	var every := maxi(1, all.size() / 6000)
	for i in range(0, all.size(), every): pts.append(all[i])
	var cs: Array[Vector3] = [pts[0]]
	while cs.size() < k:
		var far := 0; var fd := -1.0
		for i in pts.size():
			var dmin := INF
			for c in cs: dmin = minf(dmin, pts[i].distance_squared_to(c))
			if dmin > fd: fd = dmin; far = i
		cs.append(pts[far])
	for it in 20:
		var sums: Array[Vector3] = []; var cnt := PackedInt32Array(); sums.resize(k); cnt.resize(k)
		for j in k: sums[j] = Vector3.ZERO
		for p in pts:
			var best := 0; var bd := INF
			for j in k:
				var d := p.distance_squared_to(cs[j])
				if d < bd: bd = d; best = j
			sums[best] += p; cnt[best] += 1
		for j in k: if cnt[j] > 0: cs[j] = sums[j] / cnt[j]
	# start: each radius reaches every voxel nearest to that centre (full cover, but the spheres bulge out)
	var rad := PackedFloat32Array(); rad.resize(k)
	for p in all:
		var best := 0; var bd := INF
		for j in k:
			var d := p.distance_squared_to(cs[j])
			if d < bd: bd = d; best = j
		rad[best] = maxf(rad[best], sqrt(bd))
	# then shrink each sphere, biggest first, to the least that still covers every voxel no other sphere covers.
	# The outer `skin` of the rock needn't be covered: every body is far wider than that.
	var skin := 0.1
	var need := PackedVector3Array()
	for p in all:
		var c := Vector2i(roundi(p.x / cell), roundi(p.z / cell))
		if vox.depth.get(c, 0.0) > skin and vox.top[c] - p.y > skin: need.append(p)
	var count := PackedInt32Array(); count.resize(need.size())
	for i in need.size():
		for j in k: if need[i].distance_to(cs[j]) <= rad[j]: count[i] += 1
	var order := range(k)
	order.sort_custom(func(a, b): return rad[a] > rad[b])
	for j: int in order:
		var keep := 0.0
		for i in need.size():
			var d := need[i].distance_to(cs[j])
			if d <= rad[j] and count[i] == 1: keep = maxf(keep, d)
		for i in need.size():
			var d := need[i].distance_to(cs[j])
			if d <= rad[j] and d > keep: count[i] -= 1
		rad[j] = keep
	var out := []
	for j in k:
		if rad[j] > 0.0: out.append([cs[j], rad[j] + 0.03])
	_cache[key] = out
	return out
