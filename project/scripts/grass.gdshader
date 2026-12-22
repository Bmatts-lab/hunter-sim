shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert_wrap, specular_disabled;

// Height (R32F, metres) and the grass map (R = how much grows, G = dryness, B = height) covering the whole reserve.
uniform sampler2D heightmap : filter_linear, repeat_disable;
uniform sampler2D grass_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D blade_tex : filter_linear_mipmap, repeat_disable;
uniform float world_size = 2048.0;
uniform float radius = 42.0;
uniform float wind_strength = 0.6;
uniform vec2 wind_dir = vec2(1.0, 0.0);
uniform vec3 base_color : source_color = vec3(0.07, 0.10, 0.035);
uniform vec3 tip_color : source_color = vec3(0.36, 0.42, 0.17);
uniform vec3 dry_color : source_color = vec3(0.52, 0.46, 0.26);
uniform float dry_amount = 0.2;
uniform float wet = 0.0;
uniform float snow = 0.0;
uniform vec4 bare[8];                                  // x, z, radius: floors where nothing grows (a blind, the range's bench)
uniform int bare_n = 0;
uniform vec4 pressed = vec4(0.0, 0.0, 0.0, 0.0);      // x, z, radius, on: where a carcass has flattened the grass

varying float v_tip;
varying float v_var;
varying float v_dry;
varying float v_flower;
varying float v_thin;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 to_uv(vec2 xz) { return (xz + world_size * 0.5) / world_size; }
vec2 height_uv(vec2 xz) { return (xz + world_size * 0.5 + 0.5) / world_size; }       // height samples sit on texel centres

void vertex() {
	// clump origin in world space (instance origin); jitter + rotation come from a world-position hash
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 local = VERTEX - origin;
	float h1 = hash(origin.xz), h2 = hash(origin.xz + 17.3), h3 = hash(origin.xz - 9.1);
	origin.xz += (vec2(h1, h2) - 0.5) * 0.36;
	float ang = h3 * 6.2831;
	local.xz = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * local.xz;

	vec2 uv = to_uv(origin.xz);
	float ground = texture(heightmap, height_uv(origin.xz)).r;
	vec3 gm = texture(grass_map, uv).rgb;
	float grow = gm.r;
	float dist = distance(origin.xz, CAMERA_POSITION_WORLD.xz);
	grow *= 1.0 - smoothstep(radius * 0.7, radius, dist);
	v_thin = max(smoothstep(radius * 0.4, radius * 0.85, dist), 1.0 - smoothstep(0.12, 0.5, gm.r));
	float s = grow * (0.45 + h1 * 0.7) * (0.55 + gm.b * 0.9);
	if (grow < 0.1) s = 0.0;
	s *= 1.0 - 0.55 * smoothstep(0.35, 1.0, snow);                 // pressed down and half buried, the weaker tufts altogether
	if (h2 < snow * 0.9 - 0.2) s = 0.0;

	s *= 1.0 - 0.75 * pressed.w * (1.0 - smoothstep(pressed.z * 0.6, pressed.z, distance(origin.xz, pressed.xy)));
	for (int i = 0; i < bare_n; i++) { if (distance(origin.xz, bare[i].xy) < bare[i].z) { s = 0.0; } }

	// wind: tips sway, blades bend more with height
	float tip = clamp(1.0 - UV.y, 0.0, 1.0);
	float t = TIME * 1.7 + dot(origin.xz, wind_dir) * 0.15;
	float gust = sin(t) * 0.6 + sin(t * 2.3 + h2 * 6.0) * 0.4;
	local.xz += wind_dir * gust * wind_strength * tip * tip * 0.25;
	VERTEX = vec3(origin.x, ground - 0.03, origin.z) + local * s;
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), NORMAL, 0.25));
	v_tip = tip;
	v_var = h2;
	// dry, straw-coloured clumps: patches from the map plus scattered singles
	v_dry = clamp(smoothstep(0.35, 0.8, gm.g + (h3 - 0.5) * 0.5) * dry_amount * 2.2 + step(0.9, h2) * 0.6, 0.0, 1.0);
	// a few clumps carry flower heads; colour picked by a hash (0 = none)
	float patchy = hash(floor(origin.xz / 14.0));
	v_flower = (h1 > 0.93 - step(0.72, patchy) * 0.14 && gm.g < 0.75) ? 0.25 + floor(h3 * 3.0) * 0.25 : 0.0;
}

void fragment() {
	vec4 bt = texture(blade_tex, UV);
	float fl = bt.g * step(0.01, v_flower);
	ALPHA = max(bt.a, fl);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	vec3 c = mix(base_color, tip_color, v_tip);
	c *= (0.8 + 0.4 * v_var) * max(bt.r, 0.6);                 // per-clump variation
	c = mix(c, dry_color * (0.75 + 0.35 * v_var), v_dry * smoothstep(0.0, 0.5, v_tip));
	c = mix(c, mix(mix(base_color, tip_color, 0.75), dry_color * 0.85, v_dry * 0.8), v_thin * 0.8);      // short, sparse grass: no dark feet
	vec3 fcol = v_flower < 0.3 ? vec3(0.95, 0.85, 0.2) : (v_flower < 0.6 ? vec3(0.92, 0.92, 0.88) : vec3(0.55, 0.4, 0.85));
	c = mix(c, fcol, fl);
	c *= 1.0 - 0.14 * wet;
	c = mix(c, vec3(0.74, 0.72, 0.68), snow * mix(0.35, 0.8, v_tip) * (0.7 + 0.3 * v_var));
	ALBEDO = c;
	ROUGHNESS = mix(0.85, 0.55, wet);
	BACKLIGHT = vec3(0.25, 0.32, 0.12) * v_tip;
	AO = mix(mix(0.35, 1.0, v_tip), 1.0, v_thin);
	AO_LIGHT_AFFECT = 0.6;
}
