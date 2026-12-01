shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
// Far-away trees: crossed pictures. Every picture is lit the same whichever way it faces, so a tree has no light
// half and dark half; a gentle gradient across the crown keeps it round.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(0.62, 0.64, 0.6, 1.0);
uniform float snow = 0.0;
void fragment() {
	vec4 t = texture(tex, UV);
	ALPHA = t.a; ALPHA_SCISSOR_THRESHOLD = 0.45;
	vec3 c = t.rgb * tint.rgb;
	ALBEDO = mix(c, c * 1.6 + vec3(0.13, 0.14, 0.16), snow * 0.85);
	ROUGHNESS = 0.95;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(up * 0.75 + vec3(0.0, 0.0, 0.45));
}
