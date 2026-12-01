class_name ProcPlants
## Plants made in code, so they need no downloaded models: cottonwoods and sagebrush for the prairie, cattails for
## pond and lake edges. Each is returned as a PackedScene with LOD0 / LOD1 meshes for Terrain3D's instancer.

static var _cache := {}

static func scene(kind: String) -> PackedScene:
	if _cache.has(kind): return _cache[kind]
	var root := Node3D.new(); root.name = kind
	var lods: Array = _make(kind)
	for i in lods.size():
		var mi := MeshInstance3D.new(); mi.name = "LOD%d" % i; mi.mesh = lods[i]
		root.add_child(mi); mi.owner = root
	var ps := PackedScene.new(); ps.pack(root); root.free()
	_cache[kind] = ps
	return ps

static func _make(kind: String) -> Array:
	match kind:
		"cottonwood_a": return _tree(11, 1.0)
		"cottonwood_b": return _tree(29, 0.8)
		"sagebrush": return [_bush(5, 26), _bush(5, 9)]
		"cattail": return [_reeds(3, 12), _reeds(3, 4)]
	return []

# ------------------------------------------------------------ materials
static func _leaf_mat(tex: Texture2D, tint: Color, back: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex; m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85; m.metallic_specular = 0.2
	m.backlight_enabled = true; m.backlight = back
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	return m

static func _bark_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/build/bark_brown_02/bark_brown_02_albedo.jpg")
	m.normal_enabled = true; m.normal_texture = load("res://assets/build/bark_brown_02/bark_brown_02_normal.jpg")
	m.albedo_color = Color(1.0, 0.98, 0.94); m.roughness = 0.95
	return m

static func _blank(s: int) -> Image:
	var img := Image.create_empty(s, s, false, Image.FORMAT_RGBA8); img.fill(Color(1, 1, 1, 0)); return img

## Fills a leaf shape: centre, direction, half length, half width; f(t) in 0..1 along it gives the width share.
static func _leaf(img: Image, c: Vector2, dir: Vector2, hl: float, hw: float, col: Color, pointy: float) -> void:
	var side := Vector2(-dir.y, dir.x); var s := img.get_width()
	var ext := int(hl + 2.0)
	for y in range(int(c.y) - ext, int(c.y) + ext + 1):
		for x in range(int(c.x) - ext, int(c.x) + ext + 1):
			if x < 0 or y < 0 or x >= s or y >= s: continue
			var d := Vector2(x, y) - c
			var u := d.dot(dir) / hl; var v := d.dot(side)
			if absf(u) >= 1.0: continue
			var w := hw * pow(1.0 - absf(u), pointy) if pointy > 0.0 else hw * sqrt(1.0 - u * u)
			if absf(v) > w: continue
			var shade := 1.0 - 0.18 * absf(v) / maxf(w, 0.01) - (0.16 if absf(v) < 0.6 else 0.0)        # a paler blade, darker vein
			img.set_pixel(x, y, Color(col.r * shade, col.g * shade, col.b * shade, 1.0))

## Transparent pixels take the average leaf colour so mip levels don't fade to white at the edges.
static func _finish(img: Image) -> ImageTexture:
	var sum := Vector3.ZERO; var n := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5: sum += Vector3(c.r, c.g, c.b); n += 1
	sum /= maxf(n, 1)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a < 0.5: img.set_pixel(x, y, Color(sum.x, sum.y, sum.z, 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## A spray of cottonwood leaves on thin twigs.
static func _leaf_tex() -> ImageTexture:
	var img := _blank(256); var r := RandomNumberGenerator.new(); r.seed = 4
	for tw in 7:
		var a := r.randf() * TAU; var p := Vector2(128, 128)
		for k in 46:
			a += r.randf_range(-0.12, 0.12); p += Vector2(cos(a), sin(a)) * 2.3
			for q in 2:
				var px := int(p.x) + q; var py := int(p.y)
				if px >= 0 and py >= 0 and px < 256 and py < 256: img.set_pixel(px, py, Color(0.28, 0.24, 0.17, 1.0))
	for i in 150:
		var rad := sqrt(r.randf()) * 112.0; var a := r.randf() * TAU
		var c := Vector2(128, 128) + Vector2(cos(a), sin(a)) * rad
		var g := r.randf_range(0.75, 1.1)
		var col := Color(0.42, 0.5, 0.2).lerp(Color(0.68, 0.56, 0.2), pow(r.randf(), 2.2)) * g
		var d := Vector2.from_angle(r.randf() * TAU)
		_leaf(img, c, d, r.randf_range(8.0, 12.0), r.randf_range(6.0, 8.5), col, 0.75)
	return _finish(img)

static func _sage_tex() -> ImageTexture:
	var img := _blank(128); var r := RandomNumberGenerator.new(); r.seed = 9
	for i in 120:
		var x := r.randf_range(14.0, 114.0); var y := r.randf_range(8.0, 116.0)
		if absf(x - 64.0) > 18.0 + (128.0 - y) * 0.1 + y * 0.28: continue
		var lean := (x - 64.0) / 64.0
		var g := r.randf_range(0.7, 1.1)
		_leaf(img, Vector2(x, y), Vector2(lean * 0.8 + r.randf_range(-0.3, 0.3), -1).normalized(), r.randf_range(6.0, 11.0), r.randf_range(1.3, 2.2), Color(0.47 * g, 0.5 * g, 0.4 * g), 0.0)
	for i in 9:                                    # bare stems at the foot
		_leaf(img, Vector2(r.randf_range(40, 88), 112), Vector2(r.randf_range(-0.5, 0.5), -1).normalized(), 18.0, 1.4, Color(0.3, 0.26, 0.2), 0.0)
	return _finish(img)

static func _reed_tex() -> ImageTexture:
	var img := _blank(256); var r := RandomNumberGenerator.new(); r.seed = 2
	for i in 20:
		var x := r.randf_range(26.0, 230.0); var top := r.randf_range(0.45, 0.98) * 250.0; var lean := r.randf_range(-22.0, 22.0)
		var g := r.randf_range(0.7, 1.1)
		var col := Color(0.4, 0.46, 0.2).lerp(Color(0.66, 0.56, 0.32), r.randf() * 0.8) * g
		for yy in int(top):
			var t := yy / top; var cx := x + lean * t * t; var w := 2.6 * (1.0 - t * 0.8)
			for xx in range(int(cx - w), int(cx + w) + 1):
				if xx >= 0 and xx < 256: img.set_pixel(xx, 255 - yy, Color(col.r * (0.7 + 0.3 * t), col.g * (0.7 + 0.3 * t), col.b * (0.7 + 0.3 * t), 1.0))
		if i % 4 == 0 and top > 170.0:              # the brown seed head
			_leaf(img, Vector2(x + lean * 0.85, 255 - top * 0.93), Vector2(lean * 0.01, -1).normalized(), 17.0, 4.6, Color(0.3, 0.19, 0.1), 0.0)
	return _finish(img)

# ------------------------------------------------------------ meshes
static func _card(st: SurfaceTool, c: Vector3, right: Vector3, up: Vector3, nrm: Vector3, col: Color) -> void:
	var v := [c - right - up, c + right - up, c + right + up, c - right + up]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(col); st.set_normal(nrm); st.set_uv(uv[i]); st.add_vertex(v[i])

static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int) -> void:
	var d := (b - a).normalized(); var s := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.FORWARD).normalized(); var t := s.cross(d)
	var ln := a.distance_to(b)
	for i in sides:
		var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
		var n0 := s * cos(a0) + t * sin(a0); var n1 := s * cos(a1) + t * sin(a1)
		var q := [[a + n0 * ra, n0, Vector2(float(i) / sides * 2.0, 0)], [a + n1 * ra, n1, Vector2(float(i + 1) / sides * 2.0, 0)],
			[b + n1 * rb, n1, Vector2(float(i + 1) / sides * 2.0, ln * 0.7)], [b + n0 * rb, n0, Vector2(float(i) / sides * 2.0, ln * 0.7)]]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(q[k][1]); st.set_uv(q[k][2]); st.add_vertex(q[k][0])

## A cottonwood: a short forking trunk under a broad, rounded crown. [LOD0, LOD1]
static func _tree(seed_v: int, size: float) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed_v
	var wood := SurfaceTool.new(); wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood1 := SurfaceTool.new(); wood1.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tips := []
	var fork := Vector3(r.randf_range(-0.3, 0.3), 3.2 * size, r.randf_range(-0.3, 0.3))
	_limb(wood, Vector3(0, -0.6, 0), Vector3(0, 0.5, 0), 0.62 * size, 0.46 * size, 10); _limb(wood, Vector3(0, 0.5, 0), fork, 0.46 * size, 0.38 * size, 10)
	_limb(wood1, Vector3(0, -0.6, 0), fork, 0.52 * size, 0.38 * size, 5)
	var n := 5
	for i in n:
		var a := TAU * (i + r.randf_range(-0.25, 0.25)) / n
		var out := Vector3(cos(a), 0, sin(a))
		var mid := fork + (out * r.randf_range(1.2, 2.0) + Vector3.UP * r.randf_range(2.0, 3.2)) * size
		var end := mid + (out * r.randf_range(1.0, 2.2) + Vector3.UP * r.randf_range(1.8, 3.6)) * size
		_limb(wood, fork, mid, 0.26 * size, 0.17 * size, 7); _limb(wood, mid, end, 0.17 * size, 0.06 * size, 6)
		_limb(wood1, fork, end, 0.24 * size, 0.06 * size, 4)
		tips.append(end)
		for k in 4:
			var from := mid.lerp(end, r.randf_range(0.0, 0.8))
			var dir := (out * r.randf_range(0.2, 1.0) + Vector3(r.randf_range(-1, 1), r.randf_range(-0.1, 0.8), r.randf_range(-1, 1))).normalized()
			var tip := from + dir * r.randf_range(1.3, 2.5) * size
			_limb(wood, from, tip, 0.07 * size, 0.02 * size, 4)
			tips.append(tip)
	tips.append(fork + Vector3(0, 5.6 * size, 0)); tips.append(fork + Vector3(0, 3.8 * size, 0))
	var centre := fork + Vector3(0, 3.2 * size, 0)
	var tex := _leaf_tex()
	var lm := _leaf_mat(tex, Color(0.8, 0.82, 0.72), Color(0.22, 0.24, 0.08))
	var out_m := []
	for lod in 2:
		var lv := SurfaceTool.new(); lv.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rr := RandomNumberGenerator.new(); rr.seed = seed_v + 1
		for t in tips:
			var cards := 8 if lod == 0 else 3
			for k in cards:
				var c: Vector3 = t + Vector3(rr.randf_range(-1, 1), rr.randf_range(-0.7, 0.7), rr.randf_range(-1, 1)) * 0.95 * size
				var nrm := (c - centre).normalized()
				var face := (nrm + Vector3(rr.randf_range(-1, 1), rr.randf_range(-0.6, 0.6), rr.randf_range(-1, 1)) * 0.9).normalized()
				var right := face.cross(Vector3.UP if absf(face.y) < 0.95 else Vector3.RIGHT).normalized().rotated(face, rr.randf() * TAU)
				var up := face.cross(right)
				var hs := rr.randf_range(0.75, 1.15) * size * (1.0 if lod == 0 else 1.5)
				var dark := clampf(0.62 + 0.4 * (c - centre).length() / (4.0 * size), 0.55, 1.05) * rr.randf_range(0.9, 1.08)     # darker inside the crown
				_card(lv, c, right * hs, up * hs, (nrm + Vector3.UP * 0.35).normalized(), Color(dark, dark, dark * 0.96))
		var w: SurfaceTool = wood if lod == 0 else wood1
		w.generate_tangents()
		var mesh := w.commit()
		mesh.surface_set_material(0, _bark_mat())
		lv.commit(mesh)
		mesh.surface_set_material(1, lm)
		out_m.append(mesh)
	return out_m

static var _sage_m: StandardMaterial3D
static func _bush(seed_v: int, cards: int) -> ArrayMesh:
	if _sage_m == null: _sage_m = _leaf_mat(_sage_tex(), Color(1.25, 1.25, 1.15), Color(0.25, 0.26, 0.2))
	var r := RandomNumberGenerator.new(); r.seed = seed_v
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cards:
		var a := TAU * i / cards + r.randf_range(-0.2, 0.2); var rad := r.randf_range(0.0, 0.42)
		var out := Vector3(cos(a), 0, sin(a))
		var right := out.rotated(Vector3.UP, r.randf_range(0.6, 2.5))
		var h := r.randf_range(0.32, 0.5); var big := 1.0 if cards > 12 else 1.4
		var c := out * rad + Vector3(0, h * 0.92, 0)
		var up := (Vector3.UP + out * 0.45 * rad / 0.4).normalized()
		_card(st, c, right * h * 0.95 * big, up * h, (out * 0.6 + Vector3.UP * 0.8).normalized(), Color.WHITE * r.randf_range(0.85, 1.05))
	var m := st.commit(); m.surface_set_material(0, _sage_m); return m

static var _reed_m: StandardMaterial3D
static func _reeds(seed_v: int, cards: int) -> ArrayMesh:
	if _reed_m == null: _reed_m = _leaf_mat(_reed_tex(), Color(0.85, 0.88, 0.75), Color(0.2, 0.22, 0.08))
	var r := RandomNumberGenerator.new(); r.seed = seed_v
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cards:
		var a := r.randf() * TAU; var c := Vector3(r.randf_range(-0.9, 0.9), 0, r.randf_range(-0.9, 0.9))
		var h := r.randf_range(0.65, 1.0); var right := Vector3(cos(a), 0, sin(a)) * h * 0.75
		_card(st, c + Vector3(0, h * 0.95, 0), right, Vector3(0, h, 0), Vector3.UP, Color.WHITE * r.randf_range(0.82, 1.05))
	var m := st.commit(); m.surface_set_material(0, _reed_m); return m
