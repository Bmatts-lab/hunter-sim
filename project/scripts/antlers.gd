extends RefCounted
class_name Antlers
## Procedural deer antlers (replaces the non-commercial buck demo model).
## Rack space: origin midway between the pedicles, +X animal's right, +Y up, +Z forward (nose), metres at full size.
## Two styles: "typical" (white-tailed: tines rise from one main beam) and "forked" (mule / black-tailed: the beam splits, then splits again).

const SIDES := 8
const PEDICLE_X := 0.055

static var _cache := {}
static var _mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.78
		_mat.metallic_specular = 0.3
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat

## How heavy a rack is: thin and short in the first years, thick with long tines on an old buck.
const MASS := [[0.88, 0.9], [1.12, 1.08], [1.4, 1.28]]
static var _thick := 1.0
static var _long := 1.0

## tines_per_side: 1 = spike ... 5, up to 7 on an old buck. variant picks one of a few hand-shaped jitters so racks differ.
static func get_mesh(style: String, tines_per_side: int, variant: int, mass := 1) -> ArrayMesh:
	var key := "%s_%d_%d_%d" % [style, tines_per_side, variant, mass]
	if not _cache.has(key):
		_thick = MASS[mass][0]; _long = MASS[mass][1]
		_cache[key] = _build(style, tines_per_side, variant)
	return _cache[key]

## One side of a good whitetail rack, its burr at the origin: a shed antler.
static func shed(side: float) -> ArrayMesh:
	_thick = 1.15; _long = 1.1
	return _build("typical", 5, 1, [side], Vector3.ZERO)

static func _build(style: String, n: int, variant: int, sides := [1.0, -1.0], at := Vector3(PEDICLE_X, 0.0, 0.0)) -> ArrayMesh:
	var g := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var rng := RandomNumberGenerator.new()
	for side in sides:
		rng.seed = hash(Vector3i(n, variant, int(side))) + (7 if style == "forked" else 0)
		var mir := Vector3(side, 1.0, 1.0)
		var base := Vector3(at.x * side, at.y, at.z)
		# burr: the knobbly ring where antler meets pedicle
		_tube(g, [base + Vector3(0, -0.012, 0), base + Vector3(0, 0.012, 0)], 0.031, 0.027, 0.0, 0.05, 0.0, rng)
		if style == "forked": _forked(g, base, mir, n, rng)
		else: _typical(g, base, mir, n, rng)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = g.v; arr[Mesh.ARRAY_NORMAL] = g.n; arr[Mesh.ARRAY_COLOR] = g.c; arr[Mesh.ARRAY_INDEX] = g.i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material())
	return m

static func _j(rng: RandomNumberGenerator, a: float) -> float:
	return rng.randf_range(-a, a)

static func _typical(g: Dictionary, base: Vector3, mir: Vector3, n: int, rng: RandomNumberGenerator) -> void:
	if n <= 1:   # spike
		var sp := [Vector3.ZERO, Vector3(0.02, 0.07, 0.0), Vector3(0.035, 0.14, 0.03 + _j(rng, 0.02)), Vector3(0.04, 0.19, 0.05)]
		_tube(g, _place(sp, base, mir), 0.02, 0.005, 0.05, 1.0, 0.004, rng)
		return
	var beam := [Vector3.ZERO, Vector3(0.05, 0.07, -0.06), Vector3(0.15, 0.15 + _j(rng, 0.02), -0.08), Vector3(0.23, 0.21, -0.02 + _j(rng, 0.02)),
		Vector3(0.26 + _j(rng, 0.02), 0.25, 0.08), Vector3(0.22, 0.27, 0.18), Vector3(0.13 + _j(rng, 0.02), 0.27 + _j(rng, 0.02), 0.25)]
	var bp := _place(beam, base, mir)
	var curve := _tube(g, bp, 0.023, 0.006, 0.05, 1.0, 0.005, rng)
	# tines in the order they appear as a buck matures: G2, brow, G3, G4
	var tines := [
		{"t": 0.42, "d": Vector3(-0.1, 1.0, 0.12), "l": 0.2},
		{"t": 0.07, "d": Vector3(0.05, 1.0, 0.45), "l": 0.075},
		{"t": 0.64, "d": Vector3(-0.18, 1.0, 0.06), "l": 0.17},
		{"t": 0.85, "d": Vector3(-0.22, 1.0, 0.0), "l": 0.1},
		{"t": 0.93, "d": Vector3(-0.2, 1.0, 0.15), "l": 0.06},
		{"t": 0.3, "d": Vector3(0.45, 1.0, -0.2), "l": 0.055},          # a sticker point off the side of the beam
	]
	for k in mini(n - 1, tines.size()):
		var tn: Dictionary = tines[k]
		_tine(g, curve, tn.t + _j(rng, 0.03), tn.d + Vector3(_j(rng, 0.12), 0, _j(rng, 0.12)), tn.l * rng.randf_range(0.85, 1.12), mir, rng)

static func _forked(g: Dictionary, base: Vector3, mir: Vector3, n: int, rng: RandomNumberGenerator) -> void:
	if n <= 1:
		var sp := [Vector3.ZERO, Vector3(0.03, 0.07, -0.01), Vector3(0.05, 0.13, 0.01), Vector3(0.06, 0.18, 0.04 + _j(rng, 0.02))]
		_tube(g, _place(sp, base, mir), 0.02, 0.005, 0.05, 1.0, 0.004, rng)
		return
	# main beam up and out to the first fork
	var beam := [Vector3.ZERO, Vector3(0.06, 0.08, -0.05), Vector3(0.16, 0.17 + _j(rng, 0.02), -0.06), Vector3(0.22 + _j(rng, 0.02), 0.24, -0.03)]
	var bp := _place(beam, base, mir)
	_tube(g, bp, 0.023, 0.017, 0.05, 0.55, -1.0, rng)
	var f: Vector3 = beam[3]
	# front and back branches from the fork
	var front := [f, f + Vector3(0.03, 0.08, 0.1), f + Vector3(0.0 + _j(rng, 0.02), 0.19, 0.17)]
	var back := [f, f + Vector3(0.07, 0.09, -0.02), f + Vector3(0.1 + _j(rng, 0.02), 0.22 + _j(rng, 0.03), -0.01)]
	if n == 2:
		front[2] = f + Vector3(0.0, 0.15, 0.13)
		back[2] = f + Vector3(0.08, 0.17, -0.02)
	var fc := _tube(g, _place(front, base, mir), 0.016, 0.006, 0.55, 1.0, 0.004, rng)
	var bc := _tube(g, _place(back, base, mir), 0.016, 0.006, 0.55, 1.0, 0.004, rng)
	if n >= 3:   # back branch forks again
		_tine(g, bc, 0.45, Vector3(-0.15, 1.0, -0.35 + _j(rng, 0.1)), 0.12 * rng.randf_range(0.85, 1.1), mir, rng)
	if n >= 4:   # front branch forks again
		_tine(g, fc, 0.5, Vector3(0.1, 1.0, 0.5 + _j(rng, 0.1)), 0.09 * rng.randf_range(0.85, 1.1), mir, rng)
	if n >= 6:   # an extra point low on the back branch
		_tine(g, bc, 0.22, Vector3(0.6, 1.0, 0.1), 0.07, mir, rng)
	if n >= 5:   # small brow (eye guard)
		var c := _sample([bp[0], bp[1], bp[2]], 4)
		_tine(g, {"p": c, "r": [0.022, 0.021, 0.02, 0.02, 0.019, 0.019, 0.019, 0.018, 0.018], "c0": 0.05, "c1": 0.2}, 0.3, Vector3(-0.1, 0.8, 1.0), 0.045, mir, rng)

## mirror a right-side point list to the given side and move it onto the pedicle
static func _place(pts: Array, base: Vector3, mir: Vector3) -> Array:
	var out := []
	for p: Vector3 in pts: out.append(base + p * mir)
	return out

## branch a tine off a sampled curve at fraction t (0..1 along it)
static func _tine(g: Dictionary, curve: Dictionary, t: float, dir: Vector3, length: float, mir: Vector3, rng: RandomNumberGenerator) -> void:
	var p: PackedVector3Array = curve.p
	var idx := clampi(int(round(t * (p.size() - 1))), 0, p.size() - 1)
	var s := p[idx]
	var r: float = curve.r[mini(idx, curve.r.size() - 1)]
	var d := (dir * mir).normalized(); length *= _long
	var bend := Vector3(_j(rng, 0.2), 0, _j(rng, 0.2)) * mir
	var pts := [s - d * r * 0.6, s + d * length * 0.45, s + (d + bend * 0.5).normalized() * length * 0.8, s + (d + bend).normalized() * length]
	var c0: float = lerpf(curve.c0, curve.c1, float(idx) / maxf(1.0, p.size() - 1))
	_tube(g, pts, r * 0.72 / _thick, 0.004, c0, 1.0, 0.003, rng)          # (r is already as thick as this rack is)

## Catmull-Rom resample of a control polyline
static func _sample(ctrl: Array, per_seg: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := ctrl.size()
	for i in n - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]; var p1: Vector3 = ctrl[i]; var p2: Vector3 = ctrl[i + 1]; var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		for k in per_seg:
			var t := float(k) / per_seg
			var t2 := t * t; var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(ctrl[n - 1])
	return out

## sweep a tapered tube along the control points; colour runs dark base -> ivory tip (c0..c1 in 0..1).
## tip_r < 0 leaves the end open (it continues into branches). Returns {p, r, c0, c1} for branching.
static func _tube(g: Dictionary, ctrl: Array, r0: float, r1: float, c0: float, c1: float, tip_r: float, rng: RandomNumberGenerator) -> Dictionary:
	var pts := _sample(ctrl, 5)
	var m := pts.size()
	var radii := []
	var v: PackedVector3Array = g.v
	var start := v.size()
	var normal := Vector3.ZERO
	for i in m:
		var tan := (pts[mini(i + 1, m - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i == 0:
			normal = tan.cross(Vector3.FORWARD if absf(tan.z) < 0.9 else Vector3.RIGHT).normalized()
		else:
			normal = (normal - tan * normal.dot(tan)).normalized()   # parallel transport keeps the rings from twisting
		var bin := tan.cross(normal)
		var f := float(i) / (m - 1)
		var r := lerpf(r0, r1, pow(f, 0.85)) * lerpf(_thick, 1.0, f * 0.6)
		radii.append(r)
		var col := _col(lerpf(c0, c1, f))
		for s in SIDES:
			var a := TAU * s / SIDES
			var dir := normal * cos(a) + bin * sin(a)
			var bump := 1.0 + (0.12 * (1.0 - f) * sin(a * 3.0 + i * 1.7 + rng.randf()) if c0 < 0.3 else 0.0)   # pearling near the base
			g.v.append(pts[i] + dir * r * bump)
			g.n.append(dir)
			g.c.append(col)
	for i in m - 1:
		for s in SIDES:
			var a0 := start + i * SIDES + s
			var a1 := start + i * SIDES + (s + 1) % SIDES
			var b0 := a0 + SIDES
			var b1 := a1 + SIDES
			g.i.append_array([a0, b0, a1, a1, b0, b1])
	if tip_r >= 0.0:
		var tan := (pts[m - 1] - pts[m - 2]).normalized()
		var tip: int = g.v.size()
		g.v.append(pts[m - 1] + tan * (r1 + tip_r)); g.n.append(tan); g.c.append(_col(c1))
		var last := start + (m - 1) * SIDES
		for s in SIDES:
			g.i.append_array([last + s, tip, last + (s + 1) % SIDES])
	return {"p": pts, "r": radii, "c0": c0, "c1": c1}

static func _col(t: float) -> Color:
	var dark := Color(0.4, 0.31, 0.22)    # sRGB: weathered brown near the burr ...
	var mid := Color(0.58, 0.48, 0.35)
	var tip := Color(0.84, 0.79, 0.68)    # ... polished ivory tips
	return dark.lerp(mid, t / 0.55) if t < 0.55 else mid.lerp(tip, pow((t - 0.55) / 0.45, 1.5))
