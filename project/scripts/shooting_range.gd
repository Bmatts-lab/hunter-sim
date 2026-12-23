extends Node3D
class_name ShootingRange
## The range beside every lodge: a covered bench, straw butts for bows, paper targets out to 300 and steel plates that
## ring out to 400, with wind flags along the lane. Bullets reach it through crossing() / strike(), called from
## WeaponSystem; what they did to the paper is in `card`, which the HUD draws.

const EYE := 1.25                     # a shooter crouched or seated at the bench
## [kind, distance in the player's unit, metres right of the centre line, size]: size is the paper's width in inches,
## or the plate's radius in metres
const SPECS := [["straw", 20.0, 3.4, 24.0], ["straw", 30.0, -4.4, 24.0], ["straw", 40.0, 5.2, 24.0],
	["paper", 50.0, -2.5, 24.0], ["paper", 100.0, 2.0, 24.0], ["paper", 200.0, -2.4, 36.0], ["paper", 300.0, 2.6, 36.0],
	["steel", 100.0, 4.6, 0.13], ["steel", 200.0, -5.4, 0.18], ["steel", 300.0, 6.2, 0.24], ["steel", 400.0, -0.6, 0.32]]
const INCH := 0.0254
const MAX_HOLES := 40

var world
var bench := Vector3.ZERO             # the shooter's feet
var dir := Vector3.FORWARD            # down range, level
var side := Vector3.RIGHT             # to the shooter's right
var length := 0.0                     # to the furthest target
var targets := []
var card = null                       # the paper hit last: {name, size, ring, holes: [Vector2 in inches]}
var _flags := []
var _paper_sh: Shader
var _steel_sh: Shader

## Ground kept clear of trees, rocks and logs, so the targets can be seen: a strip widening a little down range.
static func in_lane(x: float, z: float, margin := 0.0) -> bool:
	var r := Reserve.range_line()
	var q := Vector2(x - r[0], z - r[1])
	var d := Vector2(sin(r[2]), cos(r[2]))
	var s := q.dot(d)
	return s > -8.0 and s < 385.0 and absf(q.cross(d)) < 6.0 + maxf(s, 0.0) * 0.016 + margin

func build(st) -> void:
	world = st.world
	var r := Reserve.range_line()
	dir = Vector3(sin(r[2]), 0.0, cos(r[2])); side = Vector3(-dir.z, 0.0, dir.x)
	bench = Vector3(r[0], world.height_at(r[0], r[1]), r[1])
	_shelter(st)
	for sp in SPECS:
		var dist: float = Game.u(sp[1])
		var g: Vector3 = bench + dir * dist + side * float(sp[2])
		g.y = world.height_at(g.x, g.z)
		if g.y < world.WATER_LEVEL + 0.4: continue
		# on taller posts where the ground in between would hide it
		for lift in [0.0, 0.35, 0.7, 1.05]:
			var c := g + Vector3(0, 1.3 + lift, 0)
			if not _seen(c): continue
			if sp[0] == "steel": _steel(st, sp, dist, g, c)
			else: _paper(st, sp, dist, g, c)
			length = maxf(length, dist)
			break
	for d in [35.0, 120.0, 230.0]:
		if d < length: _flag(st, bench + dir * d - side * (5.0 + d * 0.012))
	st.points.append({"kind": "range", "name": "Shooting Range", "pos": bench, "radius": 2.0})
	print("range: %d targets: %s" % [targets.size(), ", ".join(targets.map(func(t): return "%s %d" % [t.kind, int(t.range)]))])

## Is the line from the bench to c clear of the ground?
func _seen(c: Vector3) -> bool:
	var eye := bench + Vector3(0, EYE, 0)
	var n := int(eye.distance_to(c) / 1.5)
	for i in range(2, n - 1):
		var q := eye.lerp(c, float(i) / n)
		if world.height_at(q.x, q.z) > q.y - 0.4: return false
	return true

## Is the hunter standing at the bench?
func at_bench(p: Vector3) -> bool:
	return Vector2(p.x - bench.x, p.z - bench.z).length() < 2.0

# ------------------------------------------------------------ shots
## The first target a shot's step a->b passes through: {t, target, u, v} (u right and v up of its centre, in metres), or null.
func crossing(a: Vector3, b: Vector3):
	var sa := (a - bench).dot(dir); var sb := (b - bench).dot(dir)
	if sb < 5.0 or sa > length + 8.0 or sb <= sa: return null
	var best = null
	for tg in targets:
		var s: float = tg.along
		if s < sa or s > sb: continue
		var t := (s - sa) / (sb - sa)
		if best != null and t >= best.t: continue
		var off: Vector3 = a.lerp(b, t) - tg.centre
		var u := off.dot(side); var v := off.y
		if (tg.kind == "steel" and u * u + v * v < tg.r * tg.r) or (tg.kind != "steel" and absf(u) < tg.half and absf(v) < tg.half):
			best = {"t": t, "target": tg, "u": u, "v": v}
	return best

## Marks the hit and sounds it. Straw and steel stop the shot; paper lets it through.
func strike(h: Dictionary, arrow: bool, line: Vector3, audio) -> void:
	var tg: Dictionary = h.target
	tg.holes.append(Vector2(h.u, h.v) / INCH)
	if tg.holes.size() > MAX_HOLES: tg.holes.pop_front()
	var pts := PackedVector2Array(tg.holes); pts.resize(MAX_HOLES)
	tg.mat.set_shader_parameter("holes", pts); tg.mat.set_shader_parameter("count", tg.holes.size())
	if tg.kind == "steel":
		tg.swing_v += 1.6
		if audio: audio.play_at("gong", tg.centre, 2.0, 2500.0, tg.dist / 340.0, 60.0, 0.55 + 0.09 / tg.r)      # bigger plates ring lower
		return
	card = {"name": "%d %s" % [int(tg.range), Game.unit()], "size": tg.size, "ring": tg.ring, "holes": tg.holes}
	if tg.kind == "paper" and int(tg.range) == 100 and tight(tg.holes): grouped.emit()
	if arrow and tg.kind == "straw": _stick(tg, tg.centre + side * float(h.u) + Vector3.UP * float(h.v), line)

signal grouped                       # the last three shots at 100 are within two inches of each other
static func tight(holes: Array) -> bool:
	if holes.size() < 3: return false
	var l := holes.slice(-3)
	return maxf(maxf(l[0].distance_to(l[1]), l[1].distance_to(l[2])), l[0].distance_to(l[2])) <= 2.0

## Fresh paper everywhere, arrows pulled, plates repainted.
func reset() -> void:
	card = null
	for tg in targets:
		tg.holes.clear(); tg.mat.set_shader_parameter("count", 0)
		for a in tg.arrows: a.queue_free()
		tg.arrows.clear()

## What the paper says, in words: group size, and where the group sits against the centre.
static func reading(holes: Array) -> String:
	if holes.is_empty(): return ""
	var mid := Vector2.ZERO; var spread := 0.0
	for i in holes.size():
		mid += holes[i] / holes.size()
		for j in i: spread = maxf(spread, holes[i].distance_to(holes[j]))
	var k := 1.0 if Game.yards() else 2.54
	var un := "in" if Game.yards() else "cm"
	var where := []
	if absf(mid.y) >= 0.25: where.append("%.1f %s %s" % [absf(mid.y) * k, un, "high" if mid.y > 0.0 else "low"])
	if absf(mid.x) >= 0.25: where.append("%.1f %s %s" % [absf(mid.x) * k, un, "right" if mid.x > 0.0 else "left"])
	var out := "%d shot%s" % [holes.size(), "" if holes.size() == 1 else "s"]
	if holes.size() > 1: out += "  ·  group %.1f %s" % [spread * k, un]
	return out + "\n" + (", ".join(where) if where.size() else "dead centre")

func update(dt: float, wind) -> void:
	for tg in targets:
		if tg.kind != "steel" or (absf(tg.swing) < 1e-4 and absf(tg.swing_v) < 1e-4): continue
		tg.swing_v += (-tg.swing * 38.0 - tg.swing_v * 0.9) * dt
		tg.swing = clampf(tg.swing + tg.swing_v * dt, -1.1, 1.1)
		tg.node.rotation.x = tg.swing                    # knocked away from the shooter
	if wind == null: return
	var k := clampf(wind.speed / 6.0, 0.0, 1.0)
	for f in _flags:
		f.rotation = Vector3(0.0, atan2(wind.dir.x, wind.dir.z), 0.0)
		var droop: Node3D = f.get_child(0)
		droop.rotation.x = lerpf(1.35, 0.12, sqrt(k))        # hangs in a calm, streams out in a breeze
		(droop.get_child(0) as MeshInstance3D).set_instance_shader_parameter("blow", 0.25 + k)

# ------------------------------------------------------------ building it
func _shelter(st) -> void:
	var r: Node3D = st._root(bench, atan2(-dir.x, -dir.z))         # local -Z is down range
	var bark: Material = st._m("bark_brown_02", 0.6); var planks: Material = st._m("weathered_brown_planks", 0.8)
	for sx in [-1.0, 1.0]:
		for z in [-1.7, 1.3]:
			var foot: Vector3 = r.transform * Vector3(sx * 1.9, 0, z)
			var gy: float = world.height_at(foot.x, foot.z) - bench.y
			var top := 2.95 if z < 0.0 else 2.45
			st._log(r, Vector3(sx * 1.9, gy - 0.5, z), Vector3(sx * 1.9, top, z), 0.08, bark, 10)
			st._scap(r, Vector3(sx * 1.9, gy, z), Vector3(sx * 1.9, top, z), 0.08, Obstacles.WALK | Obstacles.SHOT)
		st._log(r, Vector3(sx * 1.9, 2.99, -1.95), Vector3(sx * 1.9, 2.41, 1.55), 0.07, bark, 8)
	st._log(r, Vector3(-2.1, 2.88, -1.7), Vector3(2.1, 2.88, -1.7), 0.07, bark, 8)
	st._log(r, Vector3(-2.1, 2.38, 1.3), Vector3(2.1, 2.38, 1.3), 0.07, bark, 8)
	st._box(r, Vector3(4.7, 0.08, 4.1), Vector3(0, 2.83, -0.2), st._m("roof_slates_02", 0.6), Vector3(9.5, 0, 0))
	st._sbox(r, Vector3(0, 2.83, -0.2), Vector3(4.7, 0.5, 4.1), Obstacles.SHOT | Obstacles.SIGHT, Obstacles.WOOD)
	# the bench: a heavy plank top on log legs, a sandbag, a box of shells and a stool pushed to one side
	st._box(r, Vector3(1.9, 0.07, 0.62), Vector3(0, 0.8, -1.0), planks)
	for sx in [-0.8, 0.8]:
		for z in [-1.2, -0.8]: st._log(r, Vector3(sx, -0.4, z), Vector3(sx, 0.77, z), 0.055, bark, 8)
	st._sbox(r, Vector3(0, 0.4, -1.0), Vector3(1.9, 0.86, 0.62), Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD)
	var bag := MeshInstance3D.new(); var bm := CapsuleMesh.new(); bm.radius = 0.06; bm.height = 0.34; bag.mesh = bm
	bag.material_override = st._flat(Color(0.45, 0.39, 0.27), 1.0); bag.rotation_degrees = Vector3(0, 0, 90)
	bag.position = Vector3(0.0, 0.88, -1.08); bag.scale = Vector3(1, 1, 1.35); r.add_child(bag)
	st._prop(r, "ammo_box", Vector3(0.7, 0.835, -1.02), 0.3)
	st._prop(r, "tree_stump_02", Vector3(1.25, -0.02, 0.35))
	st._scyl(r, Vector3(1.25, 0, 0.35), 0.35, -1.0, 0.3, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "prop")
	st._box(r, Vector3(2.2, 0.34, 0.05), Vector3(0, 2.2, 1.42), st._m("wood_planks_dirt", 0.9, Color(0.42, 0.3, 0.22)))
	var lbl := Label3D.new(); lbl.text = "SHOOTING RANGE"; lbl.font_size = 64; lbl.pixel_size = 0.0034
	lbl.modulate = Color(0.95, 0.88, 0.7); lbl.outline_modulate = Color(0.1, 0.07, 0.04); lbl.outline_size = 10; lbl.position = Vector3(0, 2.2, 1.455); r.add_child(lbl)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(0.42, 0.31, 0.18); lamp.omni_range = 6.0; lamp.position = Vector3(-0.7, 2.2, -0.3); r.add_child(lamp); st._lamps.append(lamp)

## A stand at the target's place whose +Z faces the shooter, so its +X is the shooter's right.
func _frame(st, g: Vector3) -> Node3D:
	return st._root(g, atan2(-dir.x, -dir.z))

func _paper(st, sp: Array, dist: float, g: Vector3, c: Vector3) -> void:
	var r := _frame(st, g); var w: float = sp[3] * INCH; var cy := c.y - g.y
	var planks: Material = st._m("weathered_brown_planks", 1.4)
	if sp[0] == "straw":          # two bales on a plank stand behind the face
		var hay: Material = st._hay_mat()
		for y in 2: st._box(r, Vector3(1.15, 0.5, 0.45), Vector3(0, cy - 0.27 + y * 0.52, -0.26), hay)
		st._box(r, Vector3(1.3, cy - 0.5, 0.5), Vector3(0, (cy - 0.56) * 0.5, -0.27), planks)
		st._sbox(r, Vector3(0, cy * 0.5 + 0.1, -0.3), Vector3(1.25, cy + 0.8, 0.5), Obstacles.SOLID, Obstacles.WOOD, 0.0, "butt")
	else:
		for sx in [-1.0, 1.0]:
			st._box(r, Vector3(0.05, cy + w * 0.5 + 0.55, 0.05), Vector3(sx * (w * 0.5 + 0.03), (cy + w * 0.5 - 0.45) * 0.5, -0.04), planks)
			st._scap(r, Vector3(sx * (w * 0.5 + 0.03), 0, -0.04), Vector3(sx * (w * 0.5 + 0.03), cy + w * 0.5, -0.04), 0.04, Obstacles.WALK, Obstacles.WOOD, "butt")
		st._box(r, Vector3(w + 0.11, 0.05, 0.04), Vector3(0, cy + w * 0.5 + 0.05, -0.04), planks)
		st._box(r, Vector3(w + 0.02, w + 0.02, 0.01), Vector3(0, cy, -0.02), st._flat(Color(0.5, 0.4, 0.28), 1.0))
	var ring := 2.0 if sp[3] < 30.0 else 3.0
	var mat := ShaderMaterial.new(); mat.shader = _paper_shader()
	mat.set_shader_parameter("size_in", sp[3]); mat.set_shader_parameter("ring", ring); mat.set_shader_parameter("count", 0)
	var face := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(w, w); face.mesh = qm; face.material_override = mat
	face.position = Vector3(0, cy, 0.0); r.add_child(face)
	_board(st, r, int(sp[1]), Vector3(0, cy + w * 0.5 + (0.2 if sp[0] != "straw" else 0.38), -0.03))
	_night_lamp(st, r, cy + w * 0.5 + 0.5)
	targets.append({"kind": sp[0], "range": sp[1], "dist": dist, "along": (c - bench).dot(dir), "centre": c, "half": w * 0.5, "size": sp[3], "ring": ring,
		"holes": [], "arrows": [], "mat": mat, "node": r})

func _steel(st, sp: Array, dist: float, g: Vector3, c: Vector3) -> void:
	var r := _frame(st, g); var rad: float = sp[3]; var cy := c.y - g.y
	var iron: Material = st._flat(Color(0.2, 0.19, 0.18), 0.6, 0.6)
	var top := cy + rad + 0.28; var hw := rad + 0.22
	st._log(r, Vector3(-hw, top, 0), Vector3(hw, top, 0), 0.022, iron, 8)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]: st._log(r, Vector3(sx * hw, top, 0), Vector3(sx * (hw + 0.12), -0.4, sz * 0.45), 0.02, iron, 8)
		st._scap(r, Vector3(sx * hw, 0, 0), Vector3(sx * hw, top, 0), 0.08, Obstacles.WALK, Obstacles.WOOD, "butt")
	var hang := Node3D.new(); hang.position = Vector3(0, top, 0); r.add_child(hang)
	for sx in [-1.0, 1.0]: st._log(hang, Vector3(sx * rad * 0.55, 0, 0), Vector3(sx * rad * 0.55, -0.28 - rad * 0.16, 0), 0.007, iron, 5)
	st._log(hang, Vector3(0, -0.28 - rad, -0.014), Vector3(0, -0.28 - rad, -0.002), rad, iron, 40)
	var mat := ShaderMaterial.new(); mat.shader = _steel_shader(); mat.set_shader_parameter("rad_in", rad / INCH); mat.set_shader_parameter("count", 0)
	var face := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(rad, rad) * 2.0; face.mesh = qm; face.material_override = mat
	face.position = Vector3(0, -0.28 - rad, 0.001); hang.add_child(face)
	_board(st, r, int(sp[1]), Vector3(0, top + 0.17, 0))
	_night_lamp(st, r, top + 0.35)
	targets.append({"kind": "steel", "range": sp[1], "dist": dist, "along": (c - bench).dot(dir), "centre": c, "r": rad, "holes": [], "arrows": [],
		"mat": mat, "node": hang, "swing": 0.0, "swing_v": 0.0})

## The little board with the distance on it.
func _board(st, r: Node3D, n: int, at: Vector3) -> void:
	st._box(r, Vector3(0.34, 0.2, 0.02), at, st._flat(Color(0.85, 0.83, 0.75), 0.9))
	var l := Label3D.new(); l.text = str(n); l.font_size = 64; l.pixel_size = 0.0026; l.modulate = Color(0.1, 0.09, 0.08); l.outline_size = 0
	l.position = at + Vector3(0, 0, 0.013); r.add_child(l)

func _night_lamp(st, r: Node3D, y: float) -> void:
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.9, 0.72); l.omni_range = 4.5; l.position = Vector3(0, y, 0.9); r.add_child(l); st._lamps.append(l)

func _flag(st, p: Vector3) -> void:
	var y: float = world.height_at(p.x, p.z)
	if y < world.WATER_LEVEL: return
	var r: Node3D = st._root(Vector3(p.x, y, p.z), 0.0)
	st._log(r, Vector3(0, -0.4, 0), Vector3(0, 2.3, 0), 0.014, st._flat(Color(0.75, 0.75, 0.72), 0.5, 0.3), 6)
	var turn := Node3D.new(); turn.position = Vector3(0, 2.26, 0); r.add_child(turn)
	var droop := Node3D.new(); turn.add_child(droop)
	var cloth := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.002, 0.16, 0.9); bm.subdivide_depth = 14
	cloth.mesh = bm; cloth.position = Vector3(0, 0, 0.45); droop.add_child(cloth)
	var sm := ShaderMaterial.new(); var sh := Shader.new()
	sh.code = "shader_type spatial; instance uniform float blow = 0.5; void vertex() { float s = VERTEX.z + 0.45; VERTEX.x += sin(s * 9.0 - TIME * (5.0 + blow * 9.0)) * 0.06 * s * blow; } void fragment() { ALBEDO = vec3(0.95, 0.3, 0.04); ROUGHNESS = 0.9; }"
	sm.shader = sh; cloth.material_override = sm
	_flags.append(turn)

## An arrow left standing in the straw.
func _stick(tg: Dictionary, at: Vector3, line: Vector3) -> void:
	var a := Node3D.new(); add_child(a)
	a.global_transform = Transform3D(Basis.looking_at(line, Vector3.UP), at + line * 0.18)         # -Z is the way it flew
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.0042; cm.bottom_radius = 0.0042; cm.height = 0.72; cm.radial_segments = 6
	mi.mesh = cm; mi.material_override = ViewModels.mat(Color(0.09, 0.09, 0.1), 0.5); mi.rotation_degrees.x = 90; mi.position.z = 0.36; a.add_child(mi)
	for k in 3:
		var v := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.001, 0.022, 0.07); v.mesh = bm
		v.material_override = ViewModels.mat(Color(0.95, 0.4, 0.08) if k == 0 else Color(0.95, 0.95, 0.9), 0.8)
		v.basis = Basis(Vector3.BACK, k * TAU / 3.0); v.position = v.basis * Vector3(0, 0.013, 0.0) + Vector3(0, 0, 0.66); a.add_child(v)
	tg.arrows.append(a)
	if tg.arrows.size() > 12: tg.arrows.pop_front().queue_free()

## Paper: 1-inch grid, black bull with a white ring, orange centre. Hits flake to bright yellow, so they can be seen
## through a scope from the bench (as the real "splatter" targets do).
func _paper_shader() -> Shader:
	if _paper_sh != null: return _paper_sh
	_paper_sh = Shader.new()
	_paper_sh.code = """shader_type spatial;
uniform float size_in = 24.0; uniform float ring = 2.0; uniform int count = 0; uniform vec2 holes[40];
float line(float d, float w, float aa) { return 1.0 - smoothstep(w, w + aa, abs(d)); }
void fragment() {
	vec2 p = (UV - 0.5) * vec2(size_in, -size_in);
	float r = length(p); float aa = max(fwidth(p.x), fwidth(p.y)) * 1.2 + 0.001;
	vec3 c = vec3(0.92, 0.9, 0.83);
	vec2 g = abs(fract(p + 0.5) - 0.5);
	c = mix(c, vec3(0.55, 0.62, 0.66), max(line(g.x, 0.02, aa), line(g.y, 0.02, aa)) * 0.55 * (1.0 - smoothstep(0.15, 0.5, aa)));
	float bull = 1.0 - smoothstep(ring * 2.0, ring * 2.0 + aa, r);
	c = mix(c, vec3(0.03), bull);
	c = mix(c, vec3(0.9), line(r - ring, 0.05, aa) * bull);
	for (int i = 3; i < 6; i++) { c = mix(c, vec3(0.05), line(r - ring * float(i), 0.05, aa) * 0.9); }
	float mid = 1.0 - smoothstep(ring * 0.4, ring * 0.4 + aa, r);
	c = mix(c, vec3(1.0, 0.36, 0.04), mid);
	c = mix(c, vec3(0.05), line(min(abs(p.x), abs(p.y)), 0.03, aa) * mid);
	vec3 glow = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec2 q = p - holes[i]; float d = length(q);
		float rag = 0.5 + 0.12 * sin(atan(q.y, q.x + 0.0001) * 7.0 + float(i) * 2.4);
		float halo = 1.0 - smoothstep(rag, rag + aa, d);
		c = mix(c, vec3(0.86, 1.0, 0.1), halo); glow = mix(glow, vec3(0.2, 0.26, 0.0), halo);
		float h = 1.0 - smoothstep(0.17, 0.17 + aa, d); c = mix(c, vec3(0.0), h); glow *= 1.0 - h;
	}
	ALBEDO = c * c; EMISSION = glow * 0.5; ROUGHNESS = 0.95; SPECULAR = 0.1;
}
"""
	return _paper_sh

## Steel: white paint, knocked off to bare grey where it has been hit.
func _steel_shader() -> Shader:
	if _steel_sh != null: return _steel_sh
	_steel_sh = Shader.new()
	_steel_sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform float rad_in = 6.0; uniform int count = 0; uniform vec2 holes[40];
void fragment() {
	vec2 p = (UV - 0.5) * vec2(rad_in, -rad_in) * 2.0;
	if (length(p) > rad_in) { discard; }
	vec3 c = vec3(0.82, 0.82, 0.8); float bare = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 q = p - holes[i]; float a = atan(q.y, q.x + 0.0001); float d = length(q);
		float s = 0.75 + 0.35 * sin(a * 9.0 + float(i) * 1.7) * sin(a * 5.0 + float(i));
		bare = max(bare, 1.0 - smoothstep(s, s + 0.25, d));
	}
	ALBEDO = mix(c, vec3(0.16, 0.16, 0.17), bare); METALLIC = bare * 0.7; ROUGHNESS = mix(0.7, 0.45, bare);
}
"""
	return _steel_sh
