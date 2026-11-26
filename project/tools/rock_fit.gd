extends SceneTree
## How well the rock collision spheres fit each rock model, for a few sphere counts / radius percentiles:
##   inside  = share of the rock's surface points inside the spheres (solid where the rock is)
##   air     = median gap between the spheres' outer surface and the rock (empty space that would still be solid)
##   Godot --headless --path . --script res://tools/rock_fit.gd

const ROCKS := ["rock_moss_set_01_0", "rock_moss_set_01_3", "rock_moss_set_02_3", "pack_09"]

func _init() -> void:
	for name in ROCKS:
		var path := "res://assets/foliage/%s.tscn" % name
		var pts := ShapeFit.scene_points(path, 2500)
		var box := AABB(pts[0], Vector3.ZERO)
		for p in pts: box = box.expand(p)
		print("%s  size %s" % [name, box.size])
		for cfg in [[7, 0.8], [10, 0.85], [14, 0.85], [14, 0.9], [20, 0.9]]:
			var sph: Array = ShapeFit.rock_spheres(path, cfg[0], cfg[1])
			var inside := 0; var near := 0
			for p in pts:
				var best := INF
				for s in sph: best = minf(best, p.distance_to(s[0]) - s[1])
				if best <= 0.0: inside += 1
				if best <= 0.1: near += 1
			# outer surface of the sphere union: sample each sphere, drop samples inside another sphere
			var gaps := PackedFloat32Array()
			for s in sph:
				for i in 48:
					var y := 1.0 - 2.0 * (i + 0.5) / 48.0; var rr := sqrt(1.0 - y * y); var th := i * 2.39996
					var q: Vector3 = s[0] + Vector3(cos(th) * rr, y, sin(th) * rr) * s[1]
					var covered := false
					for o in sph:
						if o != s and q.distance_to(o[0]) < o[1] - 0.01: covered = true; break
					if covered: continue
					var dmin := INF
					for p in pts: dmin = minf(dmin, q.distance_squared_to(p))
					gaps.append(sqrt(dmin))
			gaps.sort()
			print("   k=%2d pct=%.2f  spheres %2d  inside %3.0f%%  within 10 cm %3.0f%%  air median %.2f m  p90 %.2f m" % [cfg[0], cfg[1], sph.size(), 100.0 * inside / pts.size(), 100.0 * near / pts.size(), gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.9)]])
	quit()
