extends SceneTree
## Finds a line of fire for the shooting range beside each reserve's lodge: a bench on the lodge clearing that can see
## targets at 50, 100, 200 and 300 yards, without shooting across a trail or a building. Prints the best few per reserve;
## the pick goes into Reserve.range_line().   Godot --headless --path . --script res://tools/find_range.gd
const HALF := 1024
var hd: PackedFloat32Array
var trail: Image
func h(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, 2046.9); var fz := clampf(z + HALF, 0.0, 2046.9)
	var i := int(fx); var j := int(fz); var tx := fx - i; var tz := fz - j; var k := j * 2048 + i
	return lerpf(lerpf(hd[k], hd[k + 1], tx), lerpf(hd[k + 2048], hd[k + 2049], tx), tz)
func on_trail(x: float, z: float) -> float:
	return trail.get_pixel(clampi(int((x + HALF) / 2.0), 0, trail.get_width() - 1), clampi(int((z + HALF) / 2.0), 0, trail.get_height() - 1)).r
func _init() -> void:
	for id in Reserve.ORDER:
		Reserve.select(id)
		hd = FileAccess.get_file_as_bytes(Reserve.dir() + "height.bin").to_float32_array()
		trail = Image.load_from_file(Reserve.dir() + "trail.png")
		var lp := Reserve.lodge_pos(); var lh := h(lp.x, lp.y)
		var out := []
		for ba in 36:
			for br in [15.0, 19.0, 23.0, 27.0]:
				var b: Vector2 = lp + Vector2(sin(ba * TAU / 36.0), cos(ba * TAU / 36.0)) * br
				if on_trail(b.x, b.y) > 0.15 or h(b.x, b.y) < 1.5 or absf(h(b.x, b.y) - lh) > 1.5: continue
				for a in 120:
					var d := Vector2(sin(a * TAU / 120.0), cos(a * TAU / 120.0))
					if d.dot((b - lp).normalized()) < 0.35: continue          # away from the lodge
					var eye := h(b.x, b.y) + 1.25
					var seen := []; var worst := 9.0; var cross := 0.0; var steep := 0.0
					for yd in [50.0, 100.0, 200.0, 300.0, 400.0]:
						var L: float = yd * 0.9144; var t: Vector2 = b + d * L
						if absf(t.x) > 960 or absf(t.y) > 960 or h(t.x, t.y) < 0.6: continue
						var ty := h(t.x, t.y) + 1.35; var clear := 9.0; var s := 3.0
						while s < L - 1.0:
							var q: Vector2 = b + d * s
							clear = minf(clear, lerpf(eye, ty, s / L) - h(q.x, q.y)); s += 1.5
						if clear > 0.45: seen.append(int(yd)); worst = minf(worst, clear)
						steep = maxf(steep, absf(ty - eye) / L)
					var s2 := 4.0; var xs := []
					while s2 < 280.0:
						var q: Vector2 = b + d * s2; 
						if on_trail(q.x, q.y) > 0.5: xs.append(int(s2))
						cross = maxf(cross, on_trail(q.x, q.y)); s2 += 2.0
					var score := 0.0
					for v in seen: score += {50: 3.0, 100: 3.0, 200: 3.0, 300: 2.5, 400: 0.4}[v]
					score += minf(worst, 1.2) - (2.0 if cross > 0.5 else 0.0) - steep * 4.0
					out.append([score, ba * 10, br, a * 3, seen, snappedf(worst, 0.01), snappedf(cross, 0.01), snappedf(steep, 0.001), xs.slice(0, 2)])
		out.sort_custom(func(x, y): return x[0] > y[0])
		print(id, " lodge ", lp, " trail_x ", Reserve.river_trail_x(lp.y))
		for i in 4: print("   ", out[i])
		print("  without a trail in the way:")
		var nc := out.filter(func(o): return o[6] <= 0.3)
		for i in mini(5, nc.size()): print("   ", nc[i])
	quit()
