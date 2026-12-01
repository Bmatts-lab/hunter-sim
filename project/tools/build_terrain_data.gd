extends SceneTree
# Build step: generates one reserve's terrain data into assets/terrain/<id>/
#   height.bin (float32), density.png, trail.png, color.png, control.bin (Terrain3D control map),
#   grass.png (R grow, G dryness), map.png (the paper map).
# Run:  godot --headless --path . -s tools/build_terrain_data.gd -- <reserve id>

const SIZE := 2048
const R := preload("res://scripts/reserve.gd")
# terrain texture slots (must match World.TEXTURES)
const T_FLOOR := 0
const T_ROCK := 1
const T_LEAVES := 2
const T_GRASS := 3
const T_SAND := 4
const T_PEBBLE := 5
const T_DIRT := 6
const T_SNOW := 7
const T_MUD := 8
const T_DRY := 9

var out := ""
var base := FastNoiseLite.new()
var ridge := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var forest := FastNoiseLite.new()
var wobble := FastNoiseLite.new()
var patch := FastNoiseLite.new()
var macro := FastNoiseLite.new()
var cfg: Dictionary
var pads := []          # [x, z, r, h]

func _init() -> void:
	var id := "cascade"
	for a in OS.get_cmdline_user_args():
		if R.DEFS.has(a): id = a
	R.select(id); cfg = R.cfg
	out = "res://assets/terrain/%s/" % id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var t0 := Time.get_ticks_msec()
	_build()
	print("done ", id, " in ", (Time.get_ticks_msec() - t0) / 1000, " s")
	quit()

func _keep(file: String) -> void:
	var f := FileAccess.open(out + file + ".import", FileAccess.WRITE); f.store_string("[remap]\n\nimporter=\"keep\"\n"); f.close()

## Height before building pads: [h, kind, water distance]
func _raw(wx: float, z: float) -> Array:
	var rl: Array = cfg.relief
	var b := base.get_noise_2d(wx, z)
	var r := ridge.get_noise_2d(wx + 10.0, z - 4.0) * 0.5 + 0.5
	# rounded-square rim so the surrounding high ground has no diagonal creases, wobbled so it is not a box
	var ex := maxf(wx, 0.0) if cfg.sea else absf(wx)
	var rim: Array = cfg.get("rim", [720.0, 1010.0])
	var edge := smoothstep(rim[0], rim[1], pow(pow(ex, 4.0) + pow(absf(z), 4.0), 0.25) + b * 90.0)
	var hills: float = rl[0] + b * rl[1] + pow(r, cfg.ridge_pow) * rl[2] + edge * rl[3]
	hills = maxf(hills, 1.5)
	# the land dips toward every water body; the one that dips it most wins, so there are no steps where two meet
	var valley := 1.0; var d := 99999.0; var kind := 0; var bottom := -1.7
	for wd in R.waters(wx, z, wobble.get_noise_2d(wx, z)):
		var v := pow(smoothstep(7.0, wd[1] * cfg.get("valley_w", 1.0), wd[0]), cfg.get("valley_pow", 0.85))
		if wd[2] == 3: v *= lerpf(0.55, 1.0, smoothstep(0.0, 500.0, wd[0]))    # low coastal plain behind the beach
		if wd[2] >= 2 and wd[0] < 4.0: bottom = minf(bottom, -1.7 - minf(9.0, (4.0 - wd[0]) * 0.09))
		if v < valley or (v == valley and wd[0] < d): valley = v; d = wd[0]; kind = wd[2]
	return [lerpf(bottom, hills, valley) + detail.get_noise_2d(wx, z) * 1.2 * valley, kind, d]

func _build() -> void:
	var seed_v: int = cfg.seed
	base.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; base.seed = seed_v
	base.frequency = 0.0011; base.fractal_type = FastNoiseLite.FRACTAL_FBM; base.fractal_octaves = 6
	ridge.seed = seed_v + 11; ridge.frequency = 0.0008; ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED; ridge.fractal_octaves = 4
	detail.seed = seed_v + 37; detail.frequency = 0.02; detail.fractal_octaves = 3
	forest.seed = seed_v + 23; forest.frequency = 0.0042; forest.fractal_octaves = 3
	wobble.seed = seed_v + 46; wobble.frequency = 0.011; wobble.fractal_octaves = 2
	patch.seed = seed_v + 5; patch.frequency = 0.035; patch.fractal_octaves = 3
	macro.seed = seed_v + 99; macro.frequency = 0.006; macro.fractal_octaves = 3

	for p in R.pads():
		pads.append([p[0], p[1], p[2], maxf(_raw(p[0], p[1])[0], 2.6)])

	# trail distance field at 2 m / px
	var T := SIZE / 2
	var tdist := PackedFloat32Array(); tdist.resize(T * T); tdist.fill(99.0)
	for tr in R.trails():
		for pt in tr.pts:
			var cx := int((pt.x + SIZE / 2.0) / 2.0); var cy := int((pt.y + SIZE / 2.0) / 2.0)
			for dy in range(-7, 8):
				for dx in range(-7, 8):
					var px := cx + dx; var py := cy + dy
					if px < 0 or py < 0 or px >= T or py >= T: continue
					var d := Vector2(px * 2.0 + 1.0 - SIZE / 2.0 - pt.x, py * 2.0 + 1.0 - SIZE / 2.0 - pt.y).length()
					if d < tdist[py * T + px]: tdist[py * T + px] = d
	var t_img := Image.create_empty(T, T, false, Image.FORMAT_L8)
	for y in T:
		for x in T:
			var v := clampf(1.0 - tdist[y * T + x] / 12.0, 0.0, 1.0)
			t_img.set_pixel(x, y, Color(v, v, v))
	t_img.save_png(ProjectSettings.globalize_path(out + "trail.png")); _keep("trail.png")

	# ---- heights
	var heights := PackedFloat32Array(); heights.resize(SIZE * SIZE)
	var kinds := PackedByteArray(); kinds.resize(SIZE * SIZE)
	var padt := PackedByteArray(); padt.resize(SIZE * SIZE)      # 0..255: how much a pixel belongs to a pad
	for y in SIZE:
		var z := float(y) - SIZE / 2.0
		for x in SIZE:
			var wx := float(x) - SIZE / 2.0
			var rw := _raw(wx, z)
			var h: float = rw[0]
			for p in pads:
				var dd := Vector2(wx - p[0], z - p[1]).length()
				if dd < p[2] + 16.0:
					var t := 1.0 - smoothstep(p[2], p[2] + 16.0, dd)
					h = lerpf(h, p[3], t); padt[y * SIZE + x] = int(t * 255.0)
			# trails are trodden slightly into the ground
			var tv := tdist[(y / 2) * T + (x / 2)]
			if tv < 3.0 and h > 0.3: h -= 0.12 * (1.0 - tv / 3.0)
			heights[y * SIZE + x] = h
			kinds[y * SIZE + x] = rw[1]
	var fb := FileAccess.open(out + "height.bin", FileAccess.WRITE); fb.store_buffer(heights.to_byte_array()); fb.close()
	print("heights")

	# ---- forest density (R) at 1/4 resolution: 0 = meadow, 1 = dense timber
	var D := SIZE / 4
	var dens_a := PackedFloat32Array(); dens_a.resize(D * D)
	var d_img := Image.create_empty(D, D, false, Image.FORMAT_L8)
	var snowline: float = cfg.snowline; var treeline: float = cfg.treeline
	var alpine := snowline < 5000.0
	var low := 1.2 if R.id != "northwoods" else 1.9
	for y in D:
		for x in D:
			var px := x * 4; var py := y * 4
			var wx := float(px) - SIZE / 2.0; var z := float(py) - SIZE / 2.0
			var h := heights[py * SIZE + px]
			var hx := heights[py * SIZE + mini(px + 4, SIZE - 1)] - h
			var hz := heights[mini(py + 4, SIZE - 1) * SIZE + px] - h
			var slope := sqrt(hx * hx + hz * hz) / 4.0
			var n := forest.get_noise_2d(wx, z) + float(cfg.forest)
			var dens := smoothstep(-0.15, 0.22, n)
			dens *= smoothstep(low, low + 2.8, h)
			dens *= 1.0 - smoothstep(0.7, 1.1, slope)
			dens *= 1.0 - smoothstep(treeline, treeline + (45.0 if alpine else 35.0), h) * (1.0 if alpine else 0.6)
			if cfg.sea: dens *= smoothstep(20.0, 120.0, wx - R.coast_x(z))                      # open, wind-swept shore
			dens *= smoothstep(3.0, 11.0, tdist[mini(py / 2, T - 1) * T + mini(px / 2, T - 1)])   # trails stay clear
			dens *= 1.0 - padt[py * SIZE + px] / 255.0
			dens_a[y * D + x] = dens
			d_img.set_pixel(x, y, Color(dens, dens, dens))
	d_img.save_png(ProjectSettings.globalize_path(out + "density.png")); _keep("density.png")

	# ---- control map, colour map, grass map, paper map
	var ctl := PackedByteArray(); ctl.resize(SIZE * SIZE * 4)
	var c_img := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var G := SIZE / 2
	var g_img := Image.create_empty(G, G, false, Image.FORMAT_RGB8)
	var m_img := Image.create_empty(G, G, false, Image.FORMAT_RGB8)
	var tn: Dictionary = cfg.tint
	var w := PackedFloat32Array(); w.resize(10)
	var dry_ground: float = cfg.get("dry_ground", 0.5)
	for y in SIZE:
		var z := float(y) - SIZE / 2.0
		for x in SIZE:
			var wx := float(x) - SIZE / 2.0
			var i := y * SIZE + x
			var h := heights[i]
			var hx := heights[y * SIZE + mini(x + 1, SIZE - 1)] - heights[y * SIZE + maxi(x - 1, 0)]
			var hz := heights[mini(y + 1, SIZE - 1) * SIZE + x] - heights[maxi(y - 1, 0) * SIZE + x]
			var slope := sqrt(hx * hx + hz * hz) * 0.5
			# bilinear forest density
			var fx := clampf(x / 4.0, 0.0, D - 1.001); var fy := clampf(y / 4.0, 0.0, D - 1.001)
			var ix := int(fx); var iy := int(fy); var ax := fx - ix; var ay := fy - iy
			var dens := lerpf(lerpf(dens_a[iy * D + ix], dens_a[iy * D + mini(ix + 1, D - 1)], ax), lerpf(dens_a[mini(iy + 1, D - 1) * D + ix], dens_a[mini(iy + 1, D - 1) * D + mini(ix + 1, D - 1)], ax), ay)
			var n1 := patch.get_noise_2d(wx, z) * 0.5 + 0.5
			var n2 := macro.get_noise_2d(wx, z) * 0.5 + 0.5
			var kind := kinds[i]
			var tv := tdist[(y / 2) * T + (x / 2)]
			var pad := padt[i] / 255.0
			var fr := smoothstep(0.2, 0.55, dens)
			var snow := 0.0
			if alpine: snow = smoothstep(-14.0, 14.0, h + (n2 - 0.5) * 36.0 - snowline) * (1.0 - 0.6 * smoothstep(0.9, 1.4, slope))
			var sand := (1.0 - smoothstep(1.6, 3.0, h)) if kind == 3 else 0.0
			var shore := (1.0 - smoothstep(0.25, 1.3, h)) if kind != 3 else 0.0
			var wet := (smoothstep(0.3, 0.9, h) * (1.0 - smoothstep(1.5, 2.6, h))) if kind != 3 else 0.0
			var trail := 1.0 - smoothstep(0.8, 2.4, tv)
			var rocky := smoothstep(0.55, 0.95, slope)
			if alpine: rocky = maxf(rocky, smoothstep(treeline + 25.0, treeline + 80.0, h) * (0.35 + 0.5 * n1))
			var dryg := smoothstep(0.42, 0.72, n2 + (n1 - 0.5) * 0.3) * dry_ground
			w[T_GRASS] = (1.0 - fr) * (1.0 - dryg)
			w[T_DRY] = (1.0 - fr) * dryg
			w[T_FLOOR] = fr * (0.5 + 0.5 * n1)
			w[T_LEAVES] = fr * (0.5 - 0.42 * n1)
			w[T_ROCK] = rocky * 3.0
			w[T_SAND] = sand * 4.0
			w[T_PEBBLE] = shore * 4.0
			w[T_MUD] = wet * 1.5 * (1.0 - fr * 0.5)
			w[T_DIRT] = maxf(trail * 5.0, smoothstep(0.55, 1.0, pad) * (0.25 + 1.3 * smoothstep(0.35, 0.75, n1)))     # worn patches in the yard
			w[T_SNOW] = snow * 4.5
			var b1 := 0; var b2 := 1
			if w[1] > w[0]: b1 = 1; b2 = 0
			for k in range(2, 10):
				if w[k] > w[b1]: b2 = b1; b1 = k
				elif w[k] > w[b2]: b2 = k
			var blend := int(clampf(w[b2] / maxf(w[b1] + w[b2], 0.0001), 0.0, 0.5) * 255.0)
			ctl.encode_u32(i * 4, (b1 << 27) | (b2 << 22) | (blend << 14))
			# colour tint (multiplied with the ground textures) + roughness modifier in alpha
			var c: Color = (tn.meadow as Color).lerp(tn.meadow2, n2)
			c = c.lerp(tn.forest, fr)
			c = c.lerp(tn.wet, maxf(wet, shore) * 0.8)
			c = c.lerp(Color(1, 1, 1), maxf(maxf(snow, sand), maxf(trail, rocky)))
			c = c * (0.9 + 0.2 * n1)
			c.a = clampf(0.5 - 0.22 * maxf(wet, shore) - 0.1 * snow, 0.0, 1.0)
			c_img.set_pixel(x, y, c)
			if x % 2 == 0 and y % 2 == 0:
				var grow := (1.0 - smoothstep(0.25, 0.6, dens)) * smoothstep(0.35, 1.2, h) * (1.0 - smoothstep(0.5, 0.85, slope))
				grow *= (1.0 - smoothstep(0.2, 0.5, trail)) * (1.0 - smoothstep(0.1, 0.5, sand)) * (1.0 - smoothstep(0.15, 0.5, snow)) * (1.0 - 0.8 * smoothstep(0.6, 1.0, pad))
				if alpine: grow *= 1.0 - 0.7 * smoothstep(treeline + 30.0, treeline + 90.0, h)
				var dry := clampf(n2 * 0.8 + n1 * 0.3 - wet * 0.6 + (0.25 if alpine and h > treeline else 0.0), 0.0, 1.0)
				g_img.set_pixel(x / 2, y / 2, Color(grow, dry, clampf(0.6 + wet * 0.5 - (0.3 if alpine and h > treeline else 0.0), 0.0, 1.0)))
				# paper map
				var mc: Color
				if h < -0.15: mc = Color(0.2, 0.36, 0.44).lerp(Color(0.26, 0.45, 0.53), smoothstep(-2.0, -0.15, h))
				else:
					mc = Color(0.69, 0.7, 0.5).lerp(Color(0.28, 0.4, 0.26), dens)
					mc = mc.lerp(Color(0.6, 0.58, 0.54), rocky * 0.7)
					mc = mc.lerp(Color(0.95, 0.96, 0.98), snow)
					mc = mc.lerp(Color(0.86, 0.8, 0.6), sand * 0.8)
					var up := heights[maxi(y - 4, 0) * SIZE + maxi(x - 4, 0)]
					mc = mc * clampf(0.8 + (up - h) * 0.1, 0.5, 1.25)
					if absf(fposmod(h + 1000.0, 20.0) - 10.0) > 9.3: mc = mc * 0.78
					if tv < 2.2: mc = Color(0.48, 0.3, 0.16)
					if pad > 0.9: mc = mc.lerp(Color(0.62, 0.5, 0.36), 0.6)
				m_img.set_pixel(x / 2, y / 2, mc)
	var fc := FileAccess.open(out + "control.bin", FileAccess.WRITE); fc.store_buffer(ctl); fc.close()
	c_img.save_png(ProjectSettings.globalize_path(out + "color.png")); _keep("color.png")
	g_img.save_png(ProjectSettings.globalize_path(out + "grass.png")); _keep("grass.png")
	m_img.save_png(ProjectSettings.globalize_path(out + "map.png")); _keep("map.png")
	var fi := FileAccess.open(out + "pads.json", FileAccess.WRITE); fi.store_string(JSON.stringify(pads)); fi.close()
	print("maps written to ", out)
