extends MultiMeshInstance3D
class_name Mist
## Morning mist lying on the lakes, the river and the shore: soft upright sheets that drift on the wind, thickest at
## first light and gone by mid-morning. Calm, clear mornings are the mistiest. Works in every graphics mode.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(0.8);
uniform float amount = 0.0;
uniform vec2 drift = vec2(0.0);
varying float seed;
varying float far;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	seed = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	o.xz += drift * (0.6 + 0.8 * seed) + vec2(sin(TIME * 0.05 + seed * 40.0), cos(TIME * 0.043 + seed * 31.0)) * 5.0;
	vec3 to = CAMERA_POSITION_WORLD - o; to.y = 0.0;
	far = length(to);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to / max(far, 0.01)));
	float size = 0.75 + 0.6 * seed;
	vec3 w = o + side * VERTEX.x * size + vec3(0.0, VERTEX.y * (0.7 + 0.8 * fract(seed * 7.0)), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; NORMAL = vec3(0.0, 0.0, 1.0);
	MODELVIEW_MATRIX = mat4(1.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);          // (edge smoothing can read a hair past the sheet)
	vec2 q = vec2(UV.x * 0.55 + seed * 3.1, h * 0.22 + seed * 1.7);
	float n = texture(noise, q + vec2(TIME * 0.0045, -TIME * 0.002)).r * 0.65 + texture(noise, q * 2.3 - vec2(TIME * 0.006, 0.0)).r * 0.35;
	float shape = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x) * pow(1.0 - h, 1.4) * smoothstep(0.0, 0.06, h);
	float a = shape * smoothstep(0.28, 0.72, n) * amount * smoothstep(8.0, 36.0, far) * (1.0 - smoothstep(900.0, 1300.0, far));
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	a *= clamp((-v.z / v.w + VERTEX.z) / 7.0, 0.0, 1.0);          // melts into the bank and the reeds instead of cutting them
	if (a < 0.004) { discard; }
	ALBEDO = tint; ALPHA = a;
}
"""
var today := 0.8                 # how misty this morning is
var _drift := Vector2.ZERO
var _was := 0.0

func setup(world) -> void:
	var spots: Array[Transform3D] = []
	var rr := RandomNumberGenerator.new(); rr.seed = 404
	var step: float = {"low": 58.0, "medium": 41.0, "high": 34.0}[world.quality]
	var z := -World.HALF + step
	while z < World.HALF - step:
		var x := -World.HALF + step
		while x < World.HALF - step:
			var px: float = x + rr.randf_range(-0.4, 0.4) * step; var pz: float = z + rr.randf_range(-0.4, 0.4) * step
			x += step
			if world.height_at(px, pz) > World.WATER_LEVEL + 0.4: continue
			if Reserve.cfg.sea and px < Reserve.coast_x(pz) - 130.0: continue          # not out at sea
			spots.append(Transform3D(Basis(), Vector3(px, World.WATER_LEVEL - 0.25, pz)))
		z += step
	var q := QuadMesh.new(); q.size = Vector2(52.0, 6.5); q.center_offset = Vector3(0, 3.25, 0)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = spots.size()
	for i in spots.size(): mm.set_instance_transform(i, spots[i])
	multimesh = mm
	var n := FastNoiseLite.new(); n.seed = 8; n.frequency = 0.012; n.fractal_octaves = 4
	var t := NoiseTexture2D.new(); t.noise = n; t.width = 256; t.height = 256; t.seamless = true; t.normalize = true
	var sh := Shader.new(); sh.code = SHADER
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("noise", t); material_override = m
	m.render_priority = 1                       # after the water
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1100, -20, -1100), Vector3(2200, 60, 2200))
	visible = false; today = rr.randf_range(0.6, 1.0)
	print("mist: %d sheets" % spots.size())

## morning: 0..1, how early it is. tint: the colour of the haze at this hour.
func update(dt: float, morning: float, tint: Color, wind, clear: float) -> void:
	if morning <= 0.0 and _was > 0.0: today = randf_range(0.45, 1.0)         # tomorrow is another morning
	_was = morning
	var calm := 1.0 - clampf((wind.speed - 1.5) / 7.0, 0.0, 0.75) if wind != null else 1.0
	var a := morning * today * calm * clear * 0.62
	visible = a > 0.01
	if not visible: return
	if wind != null:
		_drift += Vector2(wind.dir.x, wind.dir.z) * wind.speed * 0.12 * dt
		_drift = _drift.limit_length(40.0)                   # it leans downwind but stays over the water
	var m: ShaderMaterial = material_override
	m.set_shader_parameter("amount", a); m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b)); m.set_shader_parameter("drift", _drift)
