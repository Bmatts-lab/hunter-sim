extends RefCounted
class_name Obstacles
## Everything solid in the world that is not the ground: tree trunks, rocks, logs, buildings, towers, camp gear.
## Shapes live in a spatial hash of 8 m cells. Each shape says what it stops (walking, bullets, an animal's view)
## and what it is made of (for impact effects). Pure GDScript, no physics engine: the queries are few and cheap.
##
## Entry layout (STRIDE floats): kind, x, z, reach, flags, p0..p6, material
##   CYL  upright cylinder: reach = radius, p0 = bottom y, p1 = top y
##   ELL  ellipsoid (rocks): reach = horizontal radius, p0 = centre y, p1 = half height
##   CAP  capsule (logs, posts, rails): p0..p2 = end A, p3..p5 = end B, p6 = radius, reach = half length + radius
##   BOX  box turned about Y: p0 = centre y, p1..p3 = half extents x/y/z, p4 = cos(yaw), p5 = sin(yaw), reach = XZ half diagonal
## x, z is the shape's centre. A shape is stored in every cell its reach circle touches, so a query only looks at
## the cells it covers itself (a line walks the cells it crosses). Each shape counts once, in its home cell, where it matters.

const CELL := 8.0
const STRIDE := 14           # the last float is the shape's tag id (see tags)
const CYL := 0
const ELL := 1
const CAP := 2
const BOX := 3
# flags
const WALK := 1      # the hunter and animals cannot pass
const SHOT := 2      # stops bullets and arrows
const SIGHT := 4     # an animal cannot see through it
const COVER := 8     # partial cover (tree trunks): each one near the line thins the view
const STAND := 16    # its flat top can be walked on (porch, steps)
const SOLID := WALK | SHOT | SIGHT
# materials
const WOOD := 0
const ROCK := 1
const CANVAS := 2
const MAT_NAMES := ["wood", "rock", "canvas"]

const STEP_UP := 0.45        # anything lower than this above your feet you step over or onto
const BODY_H := 1.7          # height of a standing body for collision

var grid := {}
var count := 0
var counts := {}             # tag -> number of shapes (for tests and the log)
var tags: Array[String] = []
var hit_mat := WOOD          # material of the last ray() hit
var hit_flags := 0

func _key(i: int, j: int) -> int: return (i + 4096) * 8192 + (j + 4096)

func _put(e: Array, tag: String) -> void:
	if not tag in tags: tags.append(tag)
	e.append(tags.find(tag))
	var pk := PackedFloat32Array(e)
	var r: float = e[3]
	for j in range(floori((e[2] - r) / CELL), floori((e[2] + r) / CELL) + 1):
		for i in range(floori((e[1] - r) / CELL), floori((e[1] + r) / CELL) + 1):
			var k := _key(i, j)
			if not grid.has(k): grid[k] = PackedFloat32Array()
			grid[k].append_array(pk)
	count += 1; counts[tag] = counts.get(tag, 0) + 1

## Is cell key the home cell of the shape at arr[k]? (so a shape stored in several cells is counted once)
func _is_home(arr: PackedFloat32Array, k: int, key: int) -> bool:
	return _key(floori(arr[k + 1] / CELL), floori(arr[k + 2] / CELL)) == key

## The cells a straight line crosses, seen from above (grid walk).
func _cells_on_line(a: Vector3, b: Vector3) -> PackedInt64Array:
	var x0 := a.x / CELL; var z0 := a.z / CELL; var x1 := b.x / CELL; var z1 := b.z / CELL
	var i := floori(x0); var j := floori(z0); var i1 := floori(x1); var j1 := floori(z1)
	var out := PackedInt64Array([_key(i, j)])
	var dx := x1 - x0; var dz := z1 - z0
	var si := 1 if dx > 0.0 else -1; var sj := 1 if dz > 0.0 else -1
	var tdx := INF if absf(dx) < 1e-12 else absf(1.0 / dx)
	var tdz := INF if absf(dz) < 1e-12 else absf(1.0 / dz)
	var tx := INF if absf(dx) < 1e-12 else (float(i + (1 if dx > 0.0 else 0)) - x0) / dx
	var tz := INF if absf(dz) < 1e-12 else (float(j + (1 if dz > 0.0 else 0)) - z0) / dz
	var guard := 0
	while (i != i1 or j != j1) and guard < 4096:
		if tx < tz: i += si; tx += tdx
		else: j += sj; tz += tdz
		out.append(_key(i, j)); guard += 1
	return out

## The cells a circle touches.
func _cells_round(x: float, z: float, r: float) -> PackedInt64Array:
	var out := PackedInt64Array()
	for j in range(floori((z - r) / CELL), floori((z + r) / CELL) + 1):
		for i in range(floori((x - r) / CELL), floori((x + r) / CELL) + 1): out.append(_key(i, j))
	return out

# ------------------------------------------------------------ adding shapes
func add_cylinder(x: float, z: float, r: float, bottom: float, top: float, flags: int, mat: int, tag := "") -> void:
	_put([CYL, x, z, r, flags, bottom, top, 0, 0, 0, 0, 0, mat], tag)

func add_ellipsoid(c: Vector3, r: float, hh: float, flags: int, mat: int, tag := "") -> void:
	_put([ELL, c.x, c.z, r, flags, c.y, hh, 0, 0, 0, 0, 0, mat], tag)

func add_capsule(a: Vector3, b: Vector3, r: float, flags: int, mat: int, tag := "") -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 5.0))         # long logs are cut into pieces of <= 5 m
	for i in n:
		var p := a.lerp(b, float(i) / n); var q := a.lerp(b, float(i + 1) / n)
		var m := (p + q) * 0.5
		_put([CAP, m.x, m.z, p.distance_to(q) * 0.5 + r, flags, p.x, p.y, p.z, q.x, q.y, q.z, r, mat], tag)

func add_box(c: Vector3, half: Vector3, yaw: float, flags: int, mat: int, tag := "") -> void:
	_put([BOX, c.x, c.z, Vector2(half.x, half.z).length(), flags, c.y, half.x, half.y, half.z, cos(yaw), sin(yaw), 0, mat], tag)

## Takes out every shape for which gone(tag, x, z) is true (clearing the shooting lane, packing up a blind).
func remove(gone: Callable) -> int:
	var n := 0
	for key in grid:
		var a: PackedFloat32Array = grid[key]
		var keep := PackedFloat32Array(); var cut := false
		for k in range(0, a.size(), STRIDE):
			var tag := tags[int(a[k + 13])]
			if gone.call(tag, a[k + 1], a[k + 2]):
				cut = true
				if _is_home(a, k, key): n += 1; count -= 1; counts[tag] -= 1
			else: keep.append_array(a.slice(k, k + STRIDE))
		if cut: grid[key] = keep
	return n

# ------------------------------------------------------------ walking
## Pushes a body (feet at pos.y, given radius) out of everything that stops walking at its height. XZ only.
## Repeats until it settles: leaving one rock can push you into its neighbour.
## top_feet: when moving up or down a slope, the higher of the two footings; the body then spans both heights.
func push(pos: Vector3, radius: float, top_feet := -INF) -> Vector3:
	for it in 4:
		var before := pos
		pos = _push_once(pos, radius, top_feet)
		if (pos.x - before.x) * (pos.x - before.x) + (pos.z - before.z) * (pos.z - before.z) < 1e-8: break
	return pos

## Is a body here overlapping anything that stops walking? (a gap too narrow to settle in)
func overlaps(pos: Vector3, radius: float, top_feet := -INF) -> bool:
	for key in _cells_round(pos.x, pos.z, radius):
		var a: PackedFloat32Array = grid.get(key, PackedFloat32Array())
		for k in range(0, a.size(), STRIDE):
			if not (int(a[k + 4]) & WALK): continue
			var dx := pos.x - a[k + 1]; var dz := pos.z - a[k + 2]; var reach := a[k + 3] + radius
			if dx * dx + dz * dz >= reach * reach: continue
			if clearance(a.slice(k, k + STRIDE), pos, top_feet) < radius - 0.02: return true
	return false

func _push_once(pos: Vector3, radius: float, top_feet := -INF) -> Vector3:
	var lo := pos.y + STEP_UP; var hi := maxf(pos.y, top_feet) + BODY_H
	for key in _cells_round(pos.x, pos.z, radius):
			var a: PackedFloat32Array = grid.get(key, PackedFloat32Array())
			for k in range(0, a.size(), STRIDE):
				var fl := int(a[k + 4])
				if not (fl & WALK): continue
				var reach := a[k + 3] + radius
				var dx := pos.x - a[k + 1]; var dz := pos.z - a[k + 2]
				if dx * dx + dz * dz >= reach * reach: continue
				match int(a[k]):
					CYL:
						if a[k + 6] <= lo or a[k + 5] >= hi: continue
						pos = _push_circle(pos, a[k + 1], a[k + 2], a[k + 3] + radius)
					ELL:
						var y := clampf(a[k + 5], lo, hi)            # the body's height band nearest the rock's middle
						var u := (y - a[k + 5]) / a[k + 6]
						if absf(u) >= 1.0: continue
						pos = _push_circle(pos, a[k + 1], a[k + 2], a[k + 3] * sqrt(1.0 - u * u) + radius)
					CAP:
						var ax := a[k + 5]; var az := a[k + 7]; var bx := a[k + 8]; var bz := a[k + 10]
						var sx := bx - ax; var sz := bz - az; var l2 := sx * sx + sz * sz
						var t := 0.0 if l2 < 1e-8 else clampf(((pos.x - ax) * sx + (pos.z - az) * sz) / l2, 0.0, 1.0)
						var cy := lerpf(a[k + 6], a[k + 9], t); var r := a[k + 11]
						if cy + r <= lo or cy - r >= hi: continue
						pos = _push_circle(pos, ax + sx * t, az + sz * t, r + radius)
					BOX:
						var top := a[k + 5] + a[k + 7]
						if top <= lo or a[k + 5] - a[k + 7] >= hi: continue
						if (fl & STAND) and top <= pos.y + STEP_UP: continue
						pos = _push_box(pos, a, k, radius)
	return pos

func _push_circle(pos: Vector3, cx: float, cz: float, rr: float) -> Vector3:
	var dx := pos.x - cx; var dz := pos.z - cz; var d2 := dx * dx + dz * dz
	if d2 >= rr * rr: return pos
	if d2 < 1e-8: dx = 1.0; dz = 0.0; d2 = 1.0
	var d := sqrt(d2)
	pos.x = cx + dx / d * rr; pos.z = cz + dz / d * rr
	return pos

func _push_box(pos: Vector3, a: PackedFloat32Array, k: int, radius: float) -> Vector3:
	var c := a[k + 9]; var s := a[k + 10]; var hx := a[k + 6]; var hz := a[k + 8]
	var wx := pos.x - a[k + 1]; var wz := pos.z - a[k + 2]
	var lx := c * wx - s * wz; var lz := s * wx + c * wz
	var qx := clampf(lx, -hx, hx); var qz := clampf(lz, -hz, hz)
	var ex := lx - qx; var ez := lz - qz; var e2 := ex * ex + ez * ez
	if e2 >= radius * radius: return pos
	if e2 > 1e-10:
		var e := sqrt(e2)
		lx = qx + ex / e * radius; lz = qz + ez / e * radius
	elif hx - absf(lx) < hz - absf(lz):
		lx = signf(lx if lx != 0.0 else 1.0) * (hx + radius)
	else:
		lz = signf(lz if lz != 0.0 else 1.0) * (hz + radius)
	pos.x = a[k + 1] + c * lx + s * lz; pos.z = a[k + 2] - s * lx + c * lz
	return pos

## Height of a walkable top (porch, steps) under (x, z) that a body with feet at feet_y can step onto; -INF if none.
func ground(x: float, z: float, feet_y: float) -> float:
	var best := -INF
	if true:
		if true:
			var a: PackedFloat32Array = grid.get(_key(floori(x / CELL), floori(z / CELL)), PackedFloat32Array())
			for k in range(0, a.size(), STRIDE):
				if int(a[k]) != BOX or not (int(a[k + 4]) & STAND): continue
				var top := a[k + 5] + a[k + 7]
				if top > feet_y + STEP_UP + 0.01 or top <= best: continue
				var wx := x - a[k + 1]; var wz := z - a[k + 2]
				var lx := a[k + 9] * wx - a[k + 10] * wz; var lz := a[k + 10] * wx + a[k + 9] * wz
				if absf(lx) <= a[k + 6] and absf(lz) <= a[k + 8]: best = top
	return best

## Is anything at all within `radius` of (x, z)? (spawning, placing props, animals steering early)
func near(x: float, z: float, radius: float) -> bool:
	for key in _cells_round(x, z, radius):
			var a: PackedFloat32Array = grid.get(key, PackedFloat32Array())
			for k in range(0, a.size(), STRIDE):
				if not (int(a[k + 4]) & WALK): continue
				var dx := x - a[k + 1]; var dz := z - a[k + 2]; var rr := a[k + 3] + radius
				if dx * dx + dz * dz < rr * rr:
					if int(a[k]) == CAP or int(a[k]) == BOX:          # long shapes: test the real outline, not the reach circle
						if _outline_dist(a, k, x, z) < radius: return true
					else: return true
	return false

## Horizontal distance from (x, z) to a capsule's or box's outline (0 inside).
func _outline_dist(a: PackedFloat32Array, k: int, x: float, z: float) -> float:
	if int(a[k]) == CAP:
		var ax := a[k + 5]; var az := a[k + 7]; var sx := a[k + 8] - ax; var sz := a[k + 10] - az; var l2 := sx * sx + sz * sz
		var t := 0.0 if l2 < 1e-8 else clampf(((x - ax) * sx + (z - az) * sz) / l2, 0.0, 1.0)
		return maxf(0.0, Vector2(x - ax - sx * t, z - az - sz * t).length() - a[k + 11])
	var wx := x - a[k + 1]; var wz := z - a[k + 2]
	var lx := a[k + 9] * wx - a[k + 10] * wz; var lz := a[k + 10] * wx + a[k + 9] * wz
	return Vector2(maxf(absf(lx) - a[k + 6], 0.0), maxf(absf(lz) - a[k + 8], 0.0)).length()

# ------------------------------------------------------------ rays (bullets, sight)
## First hit along a->b by a shape having any of `mask` flags: t in [0, 1], or -1. Sets hit_mat / hit_flags.
func ray(a: Vector3, b: Vector3, mask: int) -> float:
	var best := 2.0
	var d := b - a
	var l2 := maxf(d.x * d.x + d.z * d.z, 1e-12)
	for key in _cells_on_line(a, b):
				var arr: PackedFloat32Array = grid.get(key, PackedFloat32Array())
				for k in range(0, arr.size(), STRIDE):
					if not (int(arr[k + 4]) & mask): continue
					# quick reject: the shape's reach circle is nowhere near the line (seen from above)
					var ox := arr[k + 1] - a.x; var oz := arr[k + 2] - a.z
					var tp := clampf((ox * d.x + oz * d.z) / l2, 0.0, 1.0)
					var ex := d.x * tp - ox; var ez := d.z * tp - oz; var rr := arr[k + 3]
					if ex * ex + ez * ez > rr * rr: continue
					var th := _ray_shape(arr, k, a, d)
					if th >= 0.0 and th < best:
						best = th; hit_mat = int(arr[k + 12]); hit_flags = int(arr[k + 4])
	return best if best <= 1.0 else -1.0

func _ray_shape(e: PackedFloat32Array, k: int, a: Vector3, d: Vector3) -> float:
	match int(e[k]):
		CYL:
			var ox := a.x - e[k + 1]; var oz := a.z - e[k + 2]; var r := e[k + 3]
			var A := d.x * d.x + d.z * d.z; var C := ox * ox + oz * oz - r * r
			var t0 := 0.0; var t1 := 1.0
			if A < 1e-10:
				if C > 0.0: return -1.0
			else:
				var B := 2.0 * (ox * d.x + oz * d.z)
				var disc := B * B - 4.0 * A * C
				if disc < 0.0: return -1.0
				var sq := sqrt(disc)
				t0 = (-B - sq) / (2.0 * A); t1 = (-B + sq) / (2.0 * A)
				if t1 < 0.0 or t0 > 1.0: return -1.0
				t0 = maxf(t0, 0.0); t1 = minf(t1, 1.0)
			return _clip_y(a.y, d.y, t0, t1, e[k + 5], e[k + 6])
		ELL:
			var s := e[k + 3] / e[k + 6]                      # squash y so the ellipsoid becomes a sphere
			var o := Vector3(a.x - e[k + 1], (a.y - e[k + 5]) * s, a.z - e[k + 2])
			var dd := Vector3(d.x, d.y * s, d.z)
			var A := dd.dot(dd); var B := 2.0 * o.dot(dd); var C := o.dot(o) - e[k + 3] * e[k + 3]
			if A < 1e-12: return 0.0 if C < 0.0 else -1.0
			var disc := B * B - 4.0 * A * C
			if disc < 0.0: return -1.0
			var sq := sqrt(disc)
			var t0 := (-B - sq) / (2.0 * A); var t1 := (-B + sq) / (2.0 * A)
			if t1 < 0.0 or t0 > 1.0: return -1.0
			return maxf(t0, 0.0)
		CAP:
			var p := Vector3(e[k + 5], e[k + 6], e[k + 7]); var q := Vector3(e[k + 8], e[k + 9], e[k + 10]); var r := e[k + 11]
			var cp := Geometry3D.get_closest_points_between_segments(a, a + d, p, q)
			var gap := cp[0].distance_to(cp[1])
			if gap >= r: return -1.0
			var L2 := d.length_squared()
			if L2 < 1e-12: return 0.0
			var t := (cp[0] - a).dot(d) / L2
			return clampf(t - sqrt(r * r - gap * gap) / sqrt(L2), 0.0, 1.0)     # back up from the closest point to the surface
		BOX:
			var c := e[k + 9]; var sn := e[k + 10]
			var wx := a.x - e[k + 1]; var wz := a.z - e[k + 2]
			var o := Vector3(c * wx - sn * wz, a.y - e[k + 5], sn * wx + c * wz)
			var dl := Vector3(c * d.x - sn * d.z, d.y, sn * d.x + c * d.z)
			var h := Vector3(e[k + 6], e[k + 7], e[k + 8])
			var tin := 0.0; var tout := 1.0
			for ax in 3:
				if absf(dl[ax]) < 1e-9:
					if absf(o[ax]) > h[ax]: return -1.0
				else:
					var ta := (-h[ax] - o[ax]) / dl[ax]; var tb := (h[ax] - o[ax]) / dl[ax]
					tin = maxf(tin, minf(ta, tb)); tout = minf(tout, maxf(ta, tb))
					if tin > tout: return -1.0
			return tin
	return -1.0

## Part [t0, t1] of a line (y = ay + dy * t) inside the height band [lo, hi]: returns where it enters, or -1.
func _clip_y(ay: float, dy: float, t0: float, t1: float, lo: float, hi: float) -> float:
	if absf(dy) < 1e-9:
		return t0 if ay >= lo and ay <= hi else -1.0
	var ta := (lo - ay) / dy; var tb := (hi - ay) / dy
	var tin := maxf(t0, minf(ta, tb)); var tout := minf(t1, maxf(ta, tb))
	return tin if tin <= tout else -1.0

## How hidden b is from a: 99 when something solid is in the way, else the number of trunks close to the line.
func sight_cover(a: Vector3, b: Vector3) -> int:
	if ray(a, b, SIGHT) >= 0.0: return 99
	var n := 0
	var dx := b.x - a.x; var dz := b.z - a.z; var len2 := dx * dx + dz * dz
	if len2 < 1.0: return 0
	for key in _cells_on_line(a, b):
		var arr: PackedFloat32Array = grid.get(key, PackedFloat32Array())
		for i in range(0, arr.size(), STRIDE):
			if not (int(arr[i + 4]) & COVER) or not _is_home(arr, i, key): continue
			var ox := arr[i + 1] - a.x; var oz := arr[i + 2] - a.z
			var tp := clampf((ox * dx + oz * dz) / len2, 0.03, 0.97)
			var px := dx * tp - ox; var pz := dz * tp - oz
			if a.y + (b.y - a.y) * tp < arr[i + 6] and px * px + pz * pz < 1.6 * 1.6: n += 1
	return n

## Every shape with this tag ("" = all) as raw entries (tests and debug drawing).
func shapes(tag := "") -> Array:
	var out := []
	var want := tags.find(tag) if tag != "" else -1
	if tag != "" and want < 0: return out
	for key in grid:
		var arr: PackedFloat32Array = grid[key]
		for k in range(0, arr.size(), STRIDE):
			if want >= 0 and int(arr[k + 13]) != want: continue
			if _is_home(arr, k, key): out.append(arr.slice(k, k + STRIDE))
	return out

## Shapes within `radius` of p (XZ).
func shapes_near(p: Vector3, radius: float) -> Array:
	var out := []
	var n := ceili(radius / CELL) + 1
	var ci := floori(p.x / CELL); var cj := floori(p.z / CELL)
	for dj in range(-n, n + 1):
		for di in range(-n, n + 1):
			var key := _key(ci + di, cj + dj)
			var arr: PackedFloat32Array = grid.get(key, PackedFloat32Array())
			for k in range(0, arr.size(), STRIDE):
				if _is_home(arr, k, key) and Vector2(arr[k + 1] - p.x, arr[k + 2] - p.z).length() < radius + arr[k + 3]: out.append(arr.slice(k, k + STRIDE))
	return out

## Gap between a body (feet at pos, radius 0) and a shape's outline at the body's height band; INF when out of the band.
## Uses exactly the same rules as push(), so a body that push() kept out always has clearance >= its radius.
static func clearance(e: PackedFloat32Array, pos: Vector3, top_feet := -INF) -> float:
	var lo := pos.y + STEP_UP; var hi := maxf(pos.y, top_feet) + BODY_H
	match int(e[0]):
		CYL:
			if e[6] <= lo or e[5] >= hi: return INF
			return Vector2(pos.x - e[1], pos.z - e[2]).length() - e[3]
		ELL:
			var u := (clampf(e[5], lo, hi) - e[5]) / e[6]
			if absf(u) >= 1.0: return INF
			return Vector2(pos.x - e[1], pos.z - e[2]).length() - e[3] * sqrt(1.0 - u * u)
		CAP:
			var ax := e[5]; var az := e[7]; var sx := e[8] - ax; var sz := e[10] - az; var l2 := sx * sx + sz * sz
			var t := 0.0 if l2 < 1e-8 else clampf(((pos.x - ax) * sx + (pos.z - az) * sz) / l2, 0.0, 1.0)
			var cy := lerpf(e[6], e[9], t)
			if cy + e[11] <= lo or cy - e[11] >= hi: return INF
			return Vector2(pos.x - ax - sx * t, pos.z - az - sz * t).length() - e[11]
		_:
			var top := e[5] + e[7]
			if top <= lo or e[5] - e[7] >= hi: return INF
			if (int(e[4]) & STAND) and top <= pos.y + STEP_UP: return INF
			var wx := pos.x - e[1]; var wz := pos.z - e[2]
			var lx := e[9] * wx - e[10] * wz; var lz := e[10] * wx + e[9] * wz
			var ox := absf(lx) - e[6]; var oz := absf(lz) - e[8]
			if ox <= 0.0 and oz <= 0.0: return maxf(ox, oz)
			return Vector2(maxf(ox, 0.0), maxf(oz, 0.0)).length()

## Lowest point of a shape.
static func bottom_of(e: PackedFloat32Array) -> float:
	match int(e[0]):
		CYL: return e[5]
		ELL: return e[5] - e[6]
		CAP: return minf(e[6], e[9]) - e[11]
		_: return e[5] - e[7]

## Highest point of a shape.
static func top_of(e: PackedFloat32Array) -> float:
	match int(e[0]):
		CYL: return e[6]
		ELL: return e[5] + e[6]
		CAP: return maxf(e[6], e[9]) + e[11]
		_: return e[5] + e[7]

## A see-through mesh of a shape, for checking that shapes match the models.
static func ghost(e: PackedFloat32Array, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match int(e[0]):
		CYL:
			var cm := CylinderMesh.new(); cm.top_radius = e[3]; cm.bottom_radius = e[3]; cm.height = e[6] - e[5]
			mi.mesh = cm; mi.position = Vector3(e[1], (e[5] + e[6]) * 0.5, e[2])
		ELL:
			var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; mi.mesh = sm
			mi.transform = Transform3D(Basis.from_scale(Vector3(e[3], e[6], e[3])), Vector3(e[1], e[5], e[2]))
		CAP:
			var p := Vector3(e[5], e[6], e[7]); var q := Vector3(e[8], e[9], e[10])
			var cm := CapsuleMesh.new(); cm.radius = e[11]; cm.height = p.distance_to(q) + 2.0 * e[11]; mi.mesh = cm
			mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, (q - p).normalized())), (p + q) * 0.5)
		BOX:
			var bm := BoxMesh.new(); bm.size = Vector3(e[6], e[7], e[8]) * 2.0; mi.mesh = bm
			mi.transform = Transform3D(Basis(Vector3.UP, atan2(e[10], e[9])), Vector3(e[1], e[5], e[2]))
	return mi
