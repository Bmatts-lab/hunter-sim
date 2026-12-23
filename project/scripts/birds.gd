extends Node3D
class_name Birds
## Birds in the sky. In the fall, flights of Canada geese cross the reserve on their way south, honking. And ravens find
## what has died: when an animal has been lying a while they circle over it, which shows a hunter from far off where to
## look. They lift away when somebody walks up.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;          // dark shapes against the sky
uniform float light = 1.0;
void vertex() {
	// UV.x: how far out on the wing (0 at the body, 1 at the tip). Custom data: phase, beats, size of the beat, how high the tips are held
	float k = UV.x;
	VERTEX.y += (sin(INSTANCE_CUSTOM.r * 6.283 + TIME * INSTANCE_CUSTOM.g - k * 1.1) * INSTANCE_CUSTOM.b + INSTANCE_CUSTOM.a) * k * (0.55 + 0.45 * k);
}
void fragment() { ALBEDO = COLOR.rgb * COLOR.rgb * light; }
"""
const RAVENS := 5                    # over one carcass
const OVER := 3                      # carcasses with ravens at the same time
const LYING := 0.7                   # hours before they find it

var m
var world
var geese: MultiMeshInstance3D
var ravens: MultiMeshInstance3D
var honk: AudioStreamPlayer3D
var flock := {}                      # {pos, dir, speed, n, left}
var next_geese := 120.0
var rings := []                      # [{of: animal, p: centre, h: height, t: age, up: 0..1 while they lift away}]
var _look_t := 0.0
var _caw_t := 6.0
var _told := false
var _t := 0.0

func setup(main) -> void:
	m = main; world = m.world
	var sh := Shader.new(); sh.code = SHADER; var mat := ShaderMaterial.new(); mat.shader = sh
	geese = _many(_bird(1.65, 0.62, 0.42, Color(0.3, 0.26, 0.22), Color(0.05, 0.05, 0.05), Color(0.26, 0.23, 0.2)), 25, mat)
	ravens = _many(_bird(1.35, 0.5, 0.0, Color(0.03, 0.03, 0.035), Color(0.02, 0.02, 0.02), Color(0.035, 0.035, 0.045)), RAVENS * OVER, mat)
	honk = AudioStreamPlayer3D.new(); honk.stream = m.sfx.streams.geese; honk.unit_size = 70.0; honk.max_distance = 1100.0; honk.max_db = 0.0; honk.volume_db = -4.0
	honk.attenuation_filter_cutoff_hz = 20500.0; add_child(honk)
	next_geese = randf_range(70.0, 260.0)

func _many(mesh: Mesh, n: int, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = false; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-2500, -200, -2500), Vector3(5000, 1400, 5000)); add_child(mi); return mi

## A bird facing -Z: a spindle for the body, a neck if it has a long one, a tail, and two wings that bend in the shader.
func _bird(span: float, long: float, neck: float, body: Color, head: Color, wing: Color) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, col: Color, ka := 0.0, kb := 0.0, kc := 0.0):
		var n := (b - a).cross(c - a).normalized(); if n.y < 0.0: n = -n
		for v in [[a, ka], [b, kb], [c, kc]]: st.set_color(col); st.set_normal(n); st.set_uv(Vector2(v[1], 0)); st.add_vertex(v[0])
	var spindle := func(z0: float, z1: float, r: float, at: float, col: Color):
		var zc := lerpf(z0, z1, at); var ring := [Vector3(r, 0, zc), Vector3(0, r, zc), Vector3(-r, 0, zc), Vector3(0, -r, zc)]
		for i in 4: tri.call(Vector3(0, 0, z0), ring[i], ring[(i + 1) % 4], col); tri.call(Vector3(0, 0, z1), ring[(i + 1) % 4], ring[i], col)
	spindle.call(-long * 0.5, long * 0.5, long * 0.17, 0.4, body)
	if neck > 0.0: spindle.call(-long * 0.42 - neck, -long * 0.3, 0.045, 0.2, head)
	else: spindle.call(-long * 0.5 - 0.1, -long * 0.3, 0.05, 0.45, head)
	tri.call(Vector3(0, 0, long * 0.32), Vector3(-0.09, 0, long * 0.5 + 0.13), Vector3(0.09, 0, long * 0.5 + 0.13), body if neck > 0.0 else head)
	var w := span * 0.5
	for s in [-1.0, 1.0]:
		var a := Vector3(s * 0.04, 0.02, -long * 0.22); var b := Vector3(s * 0.04, 0.02, long * 0.2)
		var c := Vector3(s * w * 0.48, 0.02, -long * 0.3); var d := Vector3(s * w * 0.48, 0.02, long * 0.16)
		var e := Vector3(s * w, 0.02, -long * 0.02); var f := Vector3(s * w * 0.93, 0.02, long * 0.14)
		tri.call(a, c, b, wing, 0.05, 0.48, 0.05); tri.call(b, c, d, wing, 0.05, 0.48, 0.48)
		tri.call(c, e, d, wing.darkened(0.25), 0.48, 1.0, 0.48); tri.call(d, e, f, wing.darkened(0.25), 0.48, 1.0, 0.93)
	return st.commit()

func update(dt: float, p: Vector3) -> void:
	_t += dt
	(geese.material_override as ShaderMaterial).set_shader_parameter("light", lerpf(0.04, 1.0, world.daylight))
	_fly_geese(dt, p); _circle(dt, p)

# ------------------------------------------------------------ geese
## A flight comes over: from the north, heading south, within a few hundred yards of the hunter.
func send_geese(p: Vector3) -> void:
	var a := randf_range(-0.6, 0.6); var dir := Vector3(sin(a), 0, cos(a))                 # +Z is south
	var side := Vector3(dir.z, 0, -dir.x); var over := p + side * randf_range(-220.0, 220.0)
	var high := p.y + randf_range(65.0, 105.0); var at := over - dir * 950.0; at.y = maxf(high, _ground(at) + 45.0)
	flock = {"pos": at, "dir": dir, "speed": randf_range(16.0, 19.0), "n": randi_range(9, 23), "high": high, "left": 1900.0, "lead": randf_range(0.35, 0.65)}
	for i in flock.n: geese.multimesh.set_instance_custom_data(i, Color(randf(), randf_range(19.0, 22.0), 0.34, 0.06))
	geese.multimesh.visible_instance_count = flock.n; honk.global_position = at; honk.play(randf() * 6.0)

func _ground(q: Vector3) -> float: return world.height_at(clampf(q.x, -1000.0, 1000.0), clampf(q.z, -1000.0, 1000.0))

func _fly_geese(dt: float, p: Vector3) -> void:
	if flock.is_empty():
		next_geese -= dt
		if next_geese > 0.0: return
		var hr: float = world.time_of_day; var busy := (hr > 5.0 and hr < 10.0) or (hr > 16.0 and hr < 19.5)
		next_geese = randf_range(260.0, 620.0) * (1.0 if busy else 1.8) * (3.0 if Season.winter() else 1.0)
		if world.daylight > 0.15 and world.weather.amount < 0.3: send_geese(p)
		return
	flock.left -= flock.speed * dt; flock.pos += flock.dir * flock.speed * dt
	flock.pos.y = move_toward(flock.pos.y, maxf(flock.high, maxf(_ground(flock.pos), _ground(flock.pos + flock.dir * 160.0)) + 45.0), dt * 6.0)          # over the ridges, not through them
	if flock.left <= 0.0:
		flock = {}; geese.multimesh.visible_instance_count = 0; honk.stop(); return
	honk.global_position = flock.pos
	if not honk.playing: honk.play()
	honk.volume_db = lerpf(-30.0, -4.0, clampf(minf(flock.left, 1900.0 - flock.left) / 250.0, 0.0, 1.0))
	var dir: Vector3 = flock.dir; var side := Vector3(dir.z, 0, -dir.x); var face := Basis(-side, Vector3.UP, -dir)
	for i in int(flock.n):                                                        # a V with one leg longer than the other, never quite straight
		var left: bool = i % 2 == 0 if i < int(flock.n * flock.lead) * 2 else flock.lead < 0.5
		var row := (i + 1) / 2
		var q: Vector3 = flock.pos - dir * row * 2.6 + side * row * 2.1 * (-1.0 if left else 1.0)
		q += Vector3(sin(_t * 0.31 + i * 1.7) * 0.5, sin(_t * 0.43 + i * 2.3) * 0.6, cos(_t * 0.27 + i) * 0.5)
		geese.multimesh.set_instance_transform(i, Transform3D(face.scaled(Vector3.ONE * 1.2), q))

# ------------------------------------------------------------ ravens
func _circle(dt: float, p: Vector3) -> void:
	_look_t -= dt
	if _look_t < 0.0: _look_t = 2.0; _find(p)
	var k := 0
	for r in rings:
		r.t += dt
		var close: bool = Vector2(r.p.x - p.x, r.p.z - p.z).length() < 30.0 or not is_instance_valid(r.of) or world.daylight < 0.12
		if close: r.up = minf(1.0, r.up + dt * 0.12)
		for i in RAVENS:
			var s := 1.0 if i % 2 else -1.0; var w := (0.34 + 0.05 * i); var a: float = i * 1.31 + _t * w * s
			var rad: float = (9.0 + 4.6 * i) * (1.0 + r.up * 5.0); var y: float = r.h + i * 3.4 + sin(_t * 0.2 + i * 2.0) * 3.0 + r.up * 70.0
			var q: Vector3 = r.p + Vector3(cos(a) * rad, y, sin(a) * rad); var go := Vector3(-sin(a), 0, cos(a)) * s
			var bank := Basis(go, -0.42 * s * (1.0 - r.up))                                     # leaning into the circle
			var b := bank * Basis(go.cross(Vector3.UP).normalized(), Vector3.UP, -go)
			var grow: float = clampf(r.t / 6.0, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, r.up))
			ravens.multimesh.set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * maxf(grow, 0.001) * 1.8), q))
			var beat: bool = r.up > 0.0 or fmod(_t + i * 3.7, 11.0) < 1.6                       # mostly they soar
			ravens.multimesh.set_instance_custom_data(k, Color(i * 0.21, 17.0 if beat else 0.0, 0.26 if beat else 0.02, 0.16)); k += 1
	rings = rings.filter(func(r): return r.up < 1.0)
	if k != ravens.multimesh.visible_instance_count: ravens.multimesh.visible_instance_count = k
	_caw_t -= dt
	if _caw_t < 0.0:
		_caw_t = randf_range(9.0, 24.0)
		if rings.size():
			var r: Dictionary = rings[randi() % rings.size()]
			if r.up == 0.0 and r.p.distance_to(p) < 650.0:
				m.sfx.play_at("raven", r.p + Vector3(0, r.h, 0), -5.0, 900.0, 0.0, 45.0, randf_range(0.94, 1.06))
				if not _told and r.p.distance_to(p) > 60.0:
					_told = true; m.hud.show_toast("Ravens are circling to the %s. They have found something dead." % m._bearing_name(r.p), 6.0)

func _find(p: Vector3) -> void:
	if world.daylight < 0.25 or Reserve.night_only(): return
	for a in m.animals.deer:
		if not a.dead or a.floating or rings.size() >= OVER or rings.any(func(r): return is_instance_valid(r.of) and r.of == a): continue
		if not a.has_meta("died_clock"): a.set_meta("died_clock", m.animals.tracks.clock)
		if m.animals.tracks.clock - float(a.get_meta("died_clock")) < LYING: continue
		var d: float = a.global_position.distance_to(p)
		if d < 60.0 or d > 1100.0: continue
		rings.append({"of": a, "p": a.global_position, "h": randf_range(44.0, 56.0), "t": 0.0, "up": 0.0})
