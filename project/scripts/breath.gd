extends MultiMeshInstance3D
class_name Breath
## On cold mornings you see them breathe: a little cloud at the nose of each animal near by, and the hunter's own.

const COLD := 5.0                # degrees C: below this breath shows
const MOST := 40
const LIFE := 1.5
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float light = 1.0;
varying vec4 v_c;
void vertex() {
	v_c = INSTANCE_CUSTOM;
	mat4 at = MODEL_MATRIX; vec3 c = at[3].xyz; float s = length(at[0].xyz);
	vec4 v = VIEW_MATRIX * vec4(c, 1.0); v.xy += VERTEX.xy * s;
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float a = atan(p.y, p.x);
	float r = length(p) * (1.0 + 0.16 * sin(a * 3.0 + v_c.g * 40.0) + 0.1 * sin(a * 5.0 - v_c.g * 70.0));
	ALBEDO = vec3(0.86, 0.89, 0.93) * light;
	ALPHA = v_c.r * exp(-r * r * 3.2) * (1.0 - smoothstep(0.7, 1.0, r));
}
"""
var m
var _puffs := []                 # [where, which way it goes, age, how big, how thick, a number of its own]
var _next := {}                  # animal -> seconds until it breathes out again
var _mine := 2.0
var _scan := 0.0
var _near := []

func setup(main) -> void:
	m = main
	var q := QuadMesh.new(); q.size = Vector2.ONE
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = MOST; mm.visible_instance_count = 0; multimesh = mm
	var s := Shader.new(); s.code = SHADER; var sm := ShaderMaterial.new(); sm.shader = s; sm.render_priority = 4; material_override = sm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-1100, -100, -1100), Vector3(2200, 800, 2200))

func update(dt: float, cold: float, thermal: bool) -> void:
	visible = not thermal
	if cold > COLD and _puffs.is_empty(): return
	var thick := clampf((COLD - cold) / 8.0, 0.0, 1.0) * 0.45 + 0.2 if cold <= COLD else 0.0
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.5; _near.clear()
		if thick > 0.0:
			for a in m.animals.deer:
				if a.visible and not a.dead and a.global_position.distance_squared_to(m.player.global_position) < (900.0 if a.sp.base in AnimalManager.SMALL else 8100.0): _near.append(a)
	for a in _near:
		if not is_instance_valid(a) or a.dead: continue
		var t: float = _next.get(a.nid, randf() * 3.0) - dt * (2.6 if a.speed > 5.0 else 1.0)
		if t < 0.0:
			t = randf_range(2.4, 3.6)
			var f := Vector3(sin(a.heading), 0, cos(a.heading)); var k: float = a.scale_f * (0.5 if a.sp.base in AnimalManager.SMALL else 1.0)
			_puff(a.bone_pos("RigHead_00") + f * 0.26 * k + Vector3.UP * 0.02, f * 0.55 + Vector3.UP * 0.12, 0.34 * k * (1.4 if a.sp.base in ["elk", "moose"] else 1.0), thick)
		_next[a.nid] = t
	_mine -= dt
	if _mine < 0.0:
		_mine = 3.6
		if thick > 0.0 and not m.weapons.aiming and m.player.riding == null:
			var cam: Camera3D = m.player.camera; _puff(cam.global_position - cam.global_basis.z * 0.42 - cam.global_basis.y * 0.17, -cam.global_basis.z * 0.45 + Vector3.UP * 0.1, 0.2, thick * 0.35)
	var wind: Vector3 = m.wind.dir * minf(m.wind.speed, 6.0) * 0.22; var n := 0
	for p in _puffs: p[2] += dt; p[0] += (p[1] * exp(-p[2] * 2.2) + Vector3(wind.x, 0.05, wind.z) * minf(1.0, p[2])) * dt
	_puffs = _puffs.filter(func(p): return p[2] < LIFE)
	for p in _puffs:
		var u: float = p[2] / LIFE; var s: float = p[3] * lerpf(0.35, 1.5, sqrt(u))
		multimesh.set_instance_transform(n, Transform3D(Basis().scaled(Vector3.ONE * s), p[0])); multimesh.set_instance_custom_data(n, Color(p[4] * smoothstep(0.0, 0.12, u) * (1.0 - u) * (1.0 - u) * 1.6, p[5], 0, 0)); n += 1
	multimesh.visible_instance_count = n
	(material_override as ShaderMaterial).set_shader_parameter("light", lerpf(0.05 if not Reserve.night_only() else 0.16, 0.95, m.world.daylight))

func _puff(at: Vector3, way: Vector3, size: float, thick: float) -> void:
	if _puffs.size() < MOST: _puffs.append([at, way, 0.0, size, thick, randf()])
