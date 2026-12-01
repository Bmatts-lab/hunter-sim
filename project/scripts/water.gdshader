shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Lake, river and sea surface: drifting ripples, clear shallows that darken with depth, soft shoreline.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;
uniform sampler2D ripple_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.16, 0.25, 0.2);
uniform vec3 deep : source_color = vec3(0.02, 0.07, 0.09);
uniform float wind = 0.5;
varying vec3 wpos;

void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 uv = wpos.xz;
	float sp = 0.6 + wind;
	vec3 na = texture(ripple_a, uv * 0.085 + TIME * vec2(0.014, 0.009) * sp).rgb;
	vec3 nb = texture(ripple_b, uv * 0.023 - TIME * vec2(0.006, 0.011) * sp).rgb;
	float dist = length(VERTEX);
	NORMAL_MAP = mix(na, nb, 0.45);
	NORMAL_MAP_DEPTH = mix(0.5, 0.12, clamp(dist / 500.0, 0.0, 1.0)) * (0.6 + wind);
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);          // OpenGL stores depth over -1..1
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float thick = max(0.0, -v.z / v.w + VERTEX.z);          // water between the surface and what lies behind it
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(shallow, deep, clamp(thick / 5.0, 0.0, 1.0));
	ALPHA = clamp(thick * 3.0, 0.0, 1.0) * mix(0.55, 0.98, max(fres, clamp(thick / 6.0, 0.0, 1.0)));
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	METALLIC = 0.1;
}
