extends SceneTree
## Measures how well each rock's collision spheres fit the rock itself. The rock is voxelised (every surface
## triangle sampled, each column filled from the rock's bottom to its highest surface point), then:
##  - walk-in: the share of rock voxels a standing body could reach (not inside any sphere)
##  - bulge: how far the spheres' outer surface sticks out past the rock (invisible wall)
##   Godot --headless --path . --script res://tools/audit_rocks.gd [-- old]

const ROCKS := {"rock_moss_set_01_0": 9, "rock_moss_set_01_3": 9, "rock_moss_set_02_3": 9, "pack_09": 12}

func _init() -> void:
	var old := OS.get_cmdline_user_args().has("old")
	for name in ROCKS:
		var path := "res://assets/foliage/%s.tscn" % name
		var vox: Dictionary = ShapeFit.rock_voxels(path)
		var pts: PackedVector3Array = vox.points
		var y0: float = vox.bottom
		var sph: Array = ShapeFit.rock_spheres(path, ROCKS[name], 0.85) if old else ShapeFit.rock_solid_spheres(path, ShapeFit.SOLID_K[name], false)
		var tested := 0; var open := 0; var deep := 0.0
		for p in pts:
			if p.y < y0 + 0.45: continue          # below a step: walked over anyway
			var col := Vector2i(roundi(p.x / vox.cell), roundi(p.z / vox.cell))
			if vox.depth.get(col, 0.0) <= 0.1 or vox.top[col] - p.y <= 0.1: continue      # outer 10 cm skin: thinner than any body
			tested += 1
			var inside := false
			for s in sph:
				if p.distance_to(s[0]) <= s[1]: inside = true; break
			if not inside:
				open += 1
				deep = maxf(deep, vox.depth.get(Vector2i(roundi(p.x / vox.cell), roundi(p.z / vox.cell)), 0.0))
		var gaps := PackedFloat32Array()
		for s in sph:
			for k in 60:
				var zz := 1.0 - 2.0 * (k + 0.5) / 60.0; var rr := sqrt(1.0 - zz * zz); var ph := k * 2.39996
				var q: Vector3 = s[0] + Vector3(cos(ph) * rr, zz, sin(ph) * rr) * s[1]
				if q.y < y0 + 0.45: continue
				var covered := false
				for s2 in sph:
					if s2 != s and q.distance_to(s2[0]) < s2[1] - 0.01: covered = true; break
				if not covered: gaps.append(_gap(vox, q))
		gaps.sort()
		print("%-20s %-7s spheres %2d  size %s  walk-in %5.1f%% of %d voxels (deepest %.2f m in)  bulge: median %.2f m, 90%% %.2f m, max %.2f m" % [name, "surface" if old else "solid", sph.size(), vox.size.snapped(Vector3.ONE * 0.1), 100.0 * open / maxi(tested, 1), tested, deep, gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.9)], gaps[gaps.size() - 1]])
	quit()

## How far point q is from the rock: 0 inside, else the distance to the nearest column whose top reaches q's height.
func _gap(vox: Dictionary, q: Vector3) -> float:
	var cell: float = vox.cell; var top: Dictionary = vox.top
	var c := Vector2i(roundi(q.x / cell), roundi(q.z / cell))
	var best := INF
	if top.has(c): best = maxf(0.0, q.y - top[c])
	for r in range(1, 20):
		if (r - 1) * cell > best: break
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r: continue
				var e := c + Vector2i(dx, dz)
				if not top.has(e): continue
				best = minf(best, Vector2(Vector2(dx, dz).length() * cell, maxf(0.0, q.y - top[e])).length())
	return best
