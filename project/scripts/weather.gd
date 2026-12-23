extends Node3D
class_name Weather
## Rain and snow. Showers build under thick cloud, last a few minutes and move on; in the cold they fall as snow, which
## settles and slowly melts. Draws the falling drops or flakes and the splashes (plain instanced quads moved in the
## vertex shader, so it looks the same on both renderers), and darkens or whitens the ground, grass and trees.
## The host's weather is everyone's (Net sends amount/target/snow/wet/cover).

const BOX := Vector3(18, 11, 18)
const FREEZE := 2.0              # degrees: colder than this when a shower starts, and it snows

var world
var amount := 0.0                # 0 dry .. 1 pouring
var target := 0.0
var snow := false                # what is falling (or fell last)
var wet := 0.0                   # ground 0 dry .. 1 soaked
var cover := 0.0                 # ground 0 bare .. 1 snow covered
var chance := 0.1                # that a shower starts at each change of the weather
var rng := RandomNumberGenerator.new()
var falling: MultiMeshInstance3D
var splashes: MultiMeshInstance3D
var flakes: MultiMeshInstance3D
var _drift := Vector3.ZERO
var _look_t := 0.0
var _last := Vector2(-1, -1)
var _leaves := []                # [material, its own colour]
var _frost: ImageTexture        # one small picture laid over every leaf: snow, as thick as its alpha
var _frost_img: Image
var _cards := []                 # far-tree shader materials
var frozen := false              # tests hold the weather still

const FALL_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
uniform sampler2D heightmap : filter_linear, repeat_disable;
uniform vec3 drift; uniform vec3 vel; uniform vec3 box;
uniform vec2 size = vec2(0.007, 0.55);
uniform vec4 tint : source_color = vec4(0.7, 0.75, 0.8, 0.35);
uniform float flake = 0.0;
uniform float near_fade = 1.0;
varying float v_a;
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = r.xyz * box + drift * (0.8 + 0.4 * r.w);
	if (flake > 0.5) p.xz += vec2(sin(TIME * (0.7 + r.w) + r.x * 40.0), cos(TIME * (0.6 + r.x) + r.w * 40.0)) * 0.35;
	p = mod(p - cam + box * 0.5, box) - box * 0.5 + cam;
	vec3 to = p - cam; float d = length(to);
	float ground = texture(heightmap, (p.xz + 1024.5) / 2048.0).r;
	float on = step(ground, p.y);
	vec3 fwd = to / max(d, 0.01);
	vec3 dir = flake > 0.5 ? normalize(INV_VIEW_MATRIX[1].xyz) : normalize(vel);
	vec3 side = normalize(cross(dir, fwd));
	float s = on * (flake > 0.5 ? 0.6 + r.w * 0.8 : 1.0);
	// far drops are drawn a little wider (and fainter) so they don't flicker
	float wide = flake > 0.5 ? 1.0 : 1.0 + d * 0.06;
	VERTEX = p + (side * UV_OFF(UV).x * size.x * wide + dir * UV_OFF(UV).y * size.y) * s;
	v_a = (1.0 - smoothstep(box.x * 0.32, box.x * 0.5, d)) * smoothstep(near_fade * 0.5, near_fade, d) / wide;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = flake > 0.5 ? 1.0 - smoothstep(0.35, 1.0, length(q)) : (1.0 - abs(q.x)) * (1.0 - q.y * q.y);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * a * v_a;
}
"""
const SPLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
uniform sampler2D heightmap : filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(0.8, 0.85, 0.9, 0.35);
varying float v_t; varying float v_a;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	float clock = TIME * (2.6 + r.w) + r.x * 9.0; float n = floor(clock); v_t = fract(clock);
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 h = vec2(hash(r.xy + n * 0.137), hash(r.zw + n * 0.311)) * 16.0;
	vec2 p = mod(h - cam.xz + 8.0, 16.0) - 8.0 + cam.xz;
	float g = max(texture(heightmap, (p + 1024.5) / 2048.0).r, 0.0);
	float s = 0.015 + 0.05 * v_t;
	vec2 q = UV * 2.0 - 1.0;
	VERTEX = vec3(p.x + q.x * s, g + 0.02, p.y + q.y * s);
	NORMAL = vec3(0.0, 1.0, 0.0);
	v_a = (1.0 - v_t) * (1.0 - smoothstep(4.0, 8.0, length(p - cam.xz)));
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = tint.rgb;
	ALPHA = tint.a * v_a * smoothstep(0.55, 0.85, d) * (1.0 - smoothstep(0.85, 1.0, d));
}
"""

func setup(w, heights: Texture2D, quality: String) -> void:
	world = w; rng.seed = int(Time.get_unix_time_from_system())
	chance = float(Reserve.cfg.air.clouds) * 0.3
	var few: bool = quality == "low" or world.compat
	falling = _field(2400 if few else 4600, FALL_SHADER, heights)
	var m: ShaderMaterial = falling.material_override
	m.set_shader_parameter("box", BOX)
	flakes = _field(2000 if few else 3800, FALL_SHADER, heights)
	m = flakes.material_override
	m.set_shader_parameter("box", BOX); m.set_shader_parameter("flake", 1.0); m.set_shader_parameter("size", Vector2(0.03, 0.03))
	splashes = _field(260 if few else 500, SPLASH_SHADER, heights)
	_frost_img = Image.create_empty(4, 4, false, Image.FORMAT_RGBA8); _frost_img.fill(Color(0.83, 0.84, 0.86, 0.0)); _frost = ImageTexture.create_from_image(_frost_img)
	for i in world.terrain.assets.get_mesh_count(): _gather(world.terrain.assets.get_mesh_asset(i))
	if not Game.testing and Game.settings.get("precip", true) and rng.randf() < chance: begin(rng.randf_range(0.4, 0.9), true)
	new_season()

## The ground as this time of year leaves it.
func new_season() -> void:
	cover = float(Season.def().snow)
	if cover > 0.0: wet = 0.0
	snow = temperature(world.time_of_day) < FREEZE
	_look_t = 0.0

func _field(n: int, code: String, heights: Texture2D) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q
	mm.instance_count = n
	var r := RandomNumberGenerator.new(); r.seed = 5
	for i in n:
		mm.set_instance_transform(i, Transform3D()); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
	var sh := Shader.new(); sh.code = code.replace("UV_OFF(UV)", "(UV - 0.5)")
	var sm := ShaderMaterial.new(); sm.shader = sh; sm.set_shader_parameter("heightmap", heights); sm.render_priority = 10
	mi.material_override = sm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-3000, -1000, -3000), Vector3(6000, 3000, 6000)); mi.visible = false
	add_child(mi); return mi

## Remembers the leaf materials of a plant, so that snow can lie on them.
func _gather(ma) -> void:
	if ma == null or ma.scene_file == null: return
	var n: Node = ma.scene_file.instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		for si in mi.mesh.get_surface_count():
			var mat = mi.get_surface_override_material(si) if mi.get_surface_override_material(si) else mi.mesh.surface_get_material(si)
			if mi.material_override: mat = mi.material_override
			if mat is BaseMaterial3D and mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and not _leaves.any(func(e): return e[0] == mat):
				_leaves.append([mat, mat.albedo_color])
				mat.detail_enabled = true; mat.detail_albedo = _frost; mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			elif mat is ShaderMaterial and not mat in _cards: _cards.append(mat)
	n.free()

# ------------------------------------------------------------ what the weather does
func temperature(hour: float) -> float:
	return float(Reserve.cfg.air.temp) + float(Season.def().temp) + 7.0 * sin((hour - 9.0) / 24.0 * TAU)

## Starts a shower of this strength (at once: it is already falling).
func begin(strength: float, at_once := false) -> void:
	if amount < 0.02: snow = temperature(world.time_of_day) < FREEZE
	target = strength
	world.cover_target = maxf(world.cover_target, 0.92)
	if at_once:
		amount = strength; world.cover = 0.92
		if snow: cover = maxf(cover, strength * 0.7)
		else: wet = maxf(wet, 0.8)

func stop() -> void: target = 0.0

## Every few minutes, with the change of cloud: does a shower begin or end?
func roll() -> void:
	if frozen or Game.testing: return
	if target > 0.0:
		if rng.randf() < 0.55: target = 0.0
		else: target = rng.randf_range(0.3, 1.0); world.cover_target = 0.93
	elif Game.settings.get("precip", true) and rng.randf() < chance: begin(rng.randf_range(0.35, 1.0))

## The hunter slept some hours: other weather, and what fell has had time to dry or settle.
func skip(hours: float) -> void:
	if frozen or Game.testing: return
	amount = 0.0; target = 0.0
	wet = maxf(0.0, wet - hours * 0.4); cover = maxf(float(Season.def().snow), cover - hours * 0.12 * float(temperature(world.time_of_day) > FREEZE))
	if Game.settings.get("precip", true) and rng.randf() < chance * 1.3: begin(rng.randf_range(0.35, 1.0), true)

## How far animals see / hear / smell in this weather (factors).
func sight() -> float: return 1.0 - amount * (0.38 if snow else 0.25)
func hearing() -> float: return 1.0 - amount * (0.15 if snow else 0.4)
func smell() -> float: return 1.0 - amount * (0.25 if snow else 0.4)

func text() -> String:
	if amount < 0.08: return ""
	var what := "snow" if snow else "rain"
	return ("Light " + what) if amount < 0.4 else (what.capitalize() if amount < 0.75 else "Heavy " + what)

func update(dt: float, wind) -> void:
	if not frozen:
		var goal := target if world.cover > 0.72 else 0.0
		amount = move_toward(amount, goal, dt * 0.012)
		if amount > 0.02 and not snow: wet = minf(1.0, wet + dt * amount / 45.0); cover = maxf(0.0, cover - dt * amount / 200.0)
		else: wet = maxf(0.0, wet - dt / 420.0)
		if amount > 0.02 and snow: cover = minf(1.0, cover + dt * amount / 200.0)
		elif temperature(world.time_of_day) > FREEZE: cover = maxf(0.0, cover - dt / 900.0)
		cover = maxf(cover, float(Season.def().snow))                # late in the season it lies until spring
	var vel := Vector3(0, -1.4, 0) if snow else Vector3(0, -8.5, 0)
	if wind != null: vel += Vector3(wind.dir.x, 0, wind.dir.z) * minf(wind.speed, 8.0) * (0.5 if snow else 0.45)
	_drift += vel * dt
	if amount <= 0.01: _drift = Vector3.ZERO
	var show: bool = amount > 0.01 and not world.thermal
	falling.visible = show and not snow; flakes.visible = show and snow; splashes.visible = falling.visible
	if show:
		var mi := flakes if snow else falling
		mi.multimesh.visible_instance_count = int(mi.multimesh.instance_count * clampf(amount, 0.12, 1.0))
		var m: ShaderMaterial = mi.material_override
		m.set_shader_parameter("drift", _drift); m.set_shader_parameter("vel", vel)
		var light := lerpf(0.1 if not Reserve.night_only() else 0.22, 1.0, world.daylight)
		m.set_shader_parameter("tint", Color(0.86 * light, 0.88 * light, 0.92 * light, 0.95) if snow else Color(0.62 * light, 0.67 * light, 0.73 * light, 0.5))
		# through a scope the nearest drops would be huge blurs: start them farther out
		var cam := get_viewport().get_camera_3d()
		m.set_shader_parameter("near_fade", clampf(60.0 / cam.fov, 0.8, 9.0) if cam else 1.0)
		if not snow:
			var sm: ShaderMaterial = splashes.material_override
			sm.set_shader_parameter("tint", Color(0.75 * light, 0.8 * light, 0.85 * light, 0.5))
			splashes.multimesh.visible_instance_count = int(splashes.multimesh.instance_count * clampf(amount, 0.1, 1.0))
	_look_t -= dt
	if _look_t <= 0.0: _look_t = 0.5; _dress()

## Darkens or whitens the ground, the grass and the trees.
func _dress() -> void:
	if absf(_last.x - wet) < 0.004 and absf(_last.y - cover) < 0.004: return
	_last = Vector2(wet, cover)
	var mat = world.terrain.material
	mat.set_shader_param("hs_wet", wet); mat.set_shader_param("hs_snow", cover)
	if world.grass:
		var g: ShaderMaterial = world.grass.material_override
		g.set_shader_parameter("wet", wet); g.set_shader_parameter("snow", cover)
	var s := smoothstep(0.1, 0.9, cover)
	_frost_img.fill(Color(0.88, 0.85, 0.78, s * 0.42)); _frost.update(_frost_img)
	for e in _leaves:
		var c: Color = e[1]
		e[0].albedo_color = Color(c.r, c.g, c.b, c.a)* Color(1.0 - wet * 0.15, 1.0 - wet * 0.15, 1.0 - wet * 0.15, 1.0)
	for e in world.structures.roofs:
		var rc: Color = e[1]
		e[0].albedo_color = rc.lerp(Color(2.2, 2.3, 2.45), s * 0.85)
	for m in _cards: m.set_shader_parameter("snow", s)

func pack() -> Array: return [amount, target, snow, wet, cover]
func unpack(a: Array) -> void:
	if a.size() < 5: return
	target = a[1]; snow = a[2]
	amount = a[0] if absf(amount - float(a[0])) > 0.1 else amount
	wet = a[3]; cover = a[4]
