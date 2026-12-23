extends MultiMeshInstance3D
class_name TrackSystem
## Hoof prints left by moving deer: a ring buffer of small ground quads drawn as one MultiMesh.
## Reading a print (E) tells you what made it and when, and highlights the trail it belongs to
## (including fresh prints that animal keeps laying down, so you can follow it).

const MAX := 6000
const SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_never;
uniform float snow = 0.0;
varying float hl;
varying float a0;
varying float a1;
void vertex() {
	hl = COLOR.r; a0 = COLOR.a; a1 = fract(float(INSTANCE_ID) * 0.618);
	// a hair nearer to the eye than it is, so that uneven ground doesn't swallow it (it stays where it is on the screen)
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.006 - min(0.05 / max(length(v.xyz), 0.1), 0.05);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * (1.0 + hl * 2.0);
	vec2 q = vec2(abs(p.x) - 0.36, p.y);
	float w = 0.30 * mix(0.45, 1.0, smoothstep(-0.9, 0.7, -q.y));
	float d = length(vec2(q.x / w, q.y / 0.92));
	float hole = 1.0 - smoothstep(0.8, 1.0, d);
	float rim = smoothstep(0.85, 1.05, d) * (1.0 - smoothstep(1.05, 1.5, d));
	float halo = hl * (1.0 - smoothstep(0.2, 1.0, length(UV * 2.0 - 1.0))) * 0.35;
	float dist = length(VERTEX);
	float fade = 1.0 - smoothstep(mix(mix(22.0, 60.0, hl), 75.0, snow), mix(mix(32.0, 80.0, hl), 110.0, snow), dist);
	if (snow > 0.0) {                                               // punched through the snow: one ragged hole, and a drag mark behind it
		vec2 u = UV * 2.0 - 1.0; float rag = 0.09 * sin(u.x * 13.0 + a1 * 40.0) + 0.07 * sin(u.y * 17.0 + a1 * 70.0);
		float in_ = length(vec2(u.x / 0.5, (u.y - 0.12) / 0.62)) + rag;
		float drag = (1.0 - smoothstep(0.12, 0.3, abs(u.x + rag * 0.5))) * smoothstep(-1.0, -0.55, u.y) * (1.0 - smoothstep(-0.4, 0.0, u.y));
		hole = mix(hole, max(1.0 - smoothstep(0.72, 0.95, in_), drag * 0.45), snow);
		rim = mix(rim, smoothstep(0.85, 1.0, in_) * (1.0 - smoothstep(1.0, 1.5, in_)), snow);
	}
	float a = max(max(hole * 0.92, rim * 0.45), halo) * a0 * fade;
	if (a < 0.03) discard;
	vec3 dirt = mix(vec3(0.16, 0.12, 0.08), vec3(0.05, 0.04, 0.03), hole);
	dirt = mix(dirt, mix(vec3(0.55, 0.6, 0.68), vec3(0.03, 0.045, 0.075), hole), snow);
	ALBEDO = mix(dirt, vec3(0.95, 0.62, 0.15), hl * 0.6);
	EMISSION = vec3(1.0, 0.55, 0.1) * hl * (hole + rim + halo * 2.0) * 1.5;
	ROUGHNESS = 1.0;
	ALPHA = a;
}
"""

var world
var clock := 0.0                 # game hours since the hunt began (never wraps)
var pos := PackedVector3Array()
var xf: Array[Transform3D] = []
var head := PackedFloat32Array()
var stamp := PackedFloat32Array()
var spd := PackedFloat32Array()
var owner_id := PackedInt64Array()
var flags := PackedByteArray()   # bit0 male, bit1 large print, bit2 bleeding
var kind := PackedStringArray()  # species key of whoever made the print
var count := 0
var next := 0
var highlighted := PackedInt32Array()
var follow_id := 0
var read_log: Array = []

func setup(w) -> void:
	world = w
	var q := QuadMesh.new(); q.size = Vector2(0.1, 0.14); q.orientation = PlaneMesh.FACE_Y
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true
	mm.mesh = q; mm.instance_count = MAX; mm.visible_instance_count = 0
	multimesh = mm
	var mat := ShaderMaterial.new(); var sh := Shader.new(); sh.code = SHADER; mat.shader = sh
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1100, -100, -1100), Vector3(2200, 800, 2200))
	pos.resize(MAX); head.resize(MAX); stamp.resize(MAX); spd.resize(MAX); owner_id.resize(MAX); flags.resize(MAX); xf.resize(MAX); kind.resize(MAX)

## How much snow lies: prints in it are bigger, blue-grey holes you can see from much farther off.
var _snow := -1.0
func set_snow(cover: float) -> void:
	var s := smoothstep(0.35, 0.7, cover)
	if absf(s - _snow) < 0.02: return
	if _snow >= 0.0 and (s > 0.5) != (_snow > 0.5):                  # it snowed, or thawed: the prints that are there change size
		var k := 2.0 if s > 0.5 else 0.5
		for i in count: xf[i] = Transform3D(xf[i].basis.scaled(Vector3.ONE * k), xf[i].origin); _put(i, multimesh.get_instance_color(i).r > 0.5)
		highlighted = PackedInt32Array(range(count).filter(func(i): return multimesh.get_instance_color(i).r > 0.5))
	_snow = s; (material_override as ShaderMaterial).set_shader_parameter("snow", s)

func add(d, p: Vector3, h: float, speed: float, foot: bool, age_h := 0.0) -> void:
	var i := next; next = (next + 1) % MAX; count = mini(count + 1, MAX)
	var n: Vector3 = world.normal_at(p.x, p.z)
	var f := Vector3(sin(h), 0, cos(h)); f = (f - n * f.dot(n)).normalized()
	var r := n.cross(f).normalized()
	var big: bool = d.male and d.weight_kg > lerpf(d.sp.weight_m[0], d.sp.weight_m[1], 0.3)
	var s: float = (1.18 if big else (1.05 if d.male else 0.92)) * d.sp.print * (2.5 if _snow > 0.5 else 1.25)
	var o := p + r * (0.075 if foot else -0.075) * s
	o.y = world.height_at(o.x, o.z) + 0.03
	xf[i] = Transform3D(Basis(r, n, f).scaled(Vector3.ONE * s), o)
	pos[i] = o; head[i] = h; stamp[i] = clock - age_h; spd[i] = speed
	owner_id[i] = d.get_instance_id()
	kind[i] = d.sp.key
	flags[i] = int(d.male) | (int(big) << 1) | (int(d.bleed_rate > 0.0 or d.state == "wounded") << 2)
	_put(i, owner_id[i] == follow_id)
	multimesh.visible_instance_count = count

func _put(i: int, hl: bool) -> void:
	var t := xf[i]
	if hl:
		t = Transform3D(t.basis.scaled(Vector3.ONE * 3.0), t.origin + Vector3(0, 0.45, 0))   # float just above the grass tops
		highlighted.append(i)
	multimesh.set_instance_transform(i, t)
	multimesh.set_instance_color(i, Color(1.0 if hl else 0.0, 0, 0, 1))

## Lay an older trail behind a deer so tracks exist from the moment the hunt starts.
func seed_trail(d, n := 30) -> void:
	var pts := []
	var p: Vector3 = d.global_position; var h: float = d.heading + PI
	var rng := RandomNumberGenerator.new(); rng.seed = d.get_instance_id()
	for k in n:
		h += rng.randf_range(-0.35, 0.35)
		var np := p + Vector3(sin(h), 0, cos(h)) * 1.5
		if world.height_at(np.x, np.z) < world.WATER_LEVEL + 0.1 or world.slope_at(np.x, np.z) > 0.5 or world.tree_near(np.x, np.z, 0.5):
			h += 1.2; continue
		p = np; p.y = world.height_at(p.x, p.z)
		pts.append([p, h + PI, (k + 1) * 0.035])
	for k in range(pts.size() - 1, -1, -1):
		add(d, pts[k][0], pts[k][1], 1.0, k % 2 == 0, pts[k][2])

func nearest(p: Vector3, r: float) -> int:
	var best := -1; var bd := r * r
	for i in count:
		var dx := pos[i].x - p.x; var dz := pos[i].z - p.z
		var dd := dx * dx + dz * dz
		if dd < bd: bd = dd; best = i
	return best

## The nearest print with blood beside it.
func nearest_blood(p: Vector3, r: float) -> int:
	var best := -1; var bd := r * r
	for i in count:
		if not flags[i] & 4: continue
		var dd := Vector2(pos[i].x - p.x, pos[i].z - p.z).length_squared()
		if dd < bd: bd = dd; best = i
	return best

static func compass_name(h: float) -> String:
	var b := fposmod(rad_to_deg(atan2(sin(h), -cos(h))), 360.0)
	return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][int(round(b / 45.0)) % 8]

## Read print i: returns the text shown to the player, logs it and highlights the trail ahead.
func inspect(i: int, tod: float) -> String:
	for k in highlighted: _put(k, false)
	highlighted.clear()
	follow_id = owner_id[i]
	var k := i
	for step in count:
		if owner_id[k] == follow_id and stamp[k] >= stamp[i]: _put(k, true)
		k = (k + 1) % MAX
		if k == next: break
	var fl := flags[i]
	var sp: Dictionary = AnimalManager.SPECIES[kind[i]]
	var size_txt: String = ("Large print, likely a mature %s" % sp.male.to_lower()) if fl & 2 else (("Medium print, %s or young %s" % [sp.female.to_lower(), sp.male.to_lower()]) if fl & 1 else ("Small print, %s or yearling" % sp.female.to_lower()))
	if sp.base == "bear": size_txt = "Large paw print" if fl & 2 else "Paw print"
	if sp.base in ["coyote", "fox"]: size_txt = "Oval four-toed print with claw marks, the size of a %s" % ("small dog's" if sp.base == "coyote" else "cat's")
	if sp.base == "raccoon": size_txt = "Five-toed prints like little hands"
	if sp.base == "bobcat": size_txt = "Round four-toed print, no claw marks: a cat"
	if sp.base == "turkey": size_txt = "Three-toed print, long middle toe: a tom" if fl & 1 else "Three-toed print: a hen or young bird"
	var gait := "Walking" if spd[i] < 2.2 else ("Trotting" if spd[i] < 7.0 else "Running")
	var age_m := (clock - stamp[i]) * 60.0
	var age := "under a minute old" if age_m < 1.0 else ("about %d min old" % int(age_m) if age_m < 90.0 else "about %.1f h old" % (age_m / 60.0))
	var dir := compass_name(head[i])
	var text := "%s tracks\n%s\n%s · %s · heading %s" % [sp.name, size_txt, gait, age, dir]
	var who = instance_from_id(owner_id[i]) if fl & 4 else null
	if fl & 4: text += "\nBlood: " + (who.blood_sign() if who != null else "this animal is wounded.")
	text += "\nTrail highlighted (%d prints)" % highlighted.size()
	var hh := int(tod) % 24; var mm := int(fmod(tod, 1.0) * 60.0)
	read_log.append({"x": pos[i].x, "z": pos[i].z,
		"line": "[%02d:%02d]  %s · %s · %s · %s · heading %s%s" % [hh, mm, sp.name, size_txt, gait, age, dir, "  · BLOOD" if fl & 4 else ""]})
	if read_log.size() > 60: read_log.pop_front()
	return text
